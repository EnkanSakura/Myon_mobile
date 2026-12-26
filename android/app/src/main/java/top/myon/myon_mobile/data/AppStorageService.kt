package top.myon.myon_mobile.data

import android.content.Context
import android.util.Base64
import android.util.Log
import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import com.google.crypto.tink.Aead
import com.google.crypto.tink.KeyTemplates
import com.google.crypto.tink.RegistryConfiguration
import com.google.crypto.tink.aead.AeadConfig
import com.google.crypto.tink.integration.android.AndroidKeysetManager
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.withContext
import top.myon.myon_mobile.model.AppSettings
import top.myon.myon_mobile.model.AuthCredentials
import top.myon.myon_mobile.model.AuthMode
import top.myon.myon_mobile.model.DEFAULT_BASE_URL
import top.myon.myon_mobile.model.DEFAULT_THEME_COLOR
import top.myon.myon_mobile.model.ThemeMode
import top.myon.myon_mobile.ui.theme.normalizeHexColor

private val Context.settingsDataStore: DataStore<Preferences> by preferencesDataStore(name = "myon_console_prefs")

/**
 * 本地配置与敏感凭据存储：
 * - 普通应用偏好使用 Jetpack DataStore；
 * - 鉴权凭据使用 Google Tink (AES-256-GCM) + Android Keystore 主密钥加密落盘（替代已弃用的 EncryptedSharedPreferences）。
 */
class AppStorageService(private val appContext: Context) {

    companion object {
        private const val TAG = "MyonStorage"
        private const val TINK_KEYSET_PREF = "myon_tink_keyset_prefs"
        private const val TINK_KEYSET_NAME = "myon_master_keyset"
        private const val MASTER_KEY_URI = "android-keystore://myon_console_master_key"
        private const val SECRETS_PREF = "myon_secrets_store"

        private val KEY_THEME_MODE = stringPreferencesKey("theme_mode")
        private val KEY_AUTO_HIDE_NAV = booleanPreferencesKey("auto_hide_nav")
        private val KEY_BASE_URL = stringPreferencesKey("base_url")
        private val KEY_AUTH_MODE = stringPreferencesKey("auth_mode")
        private val KEY_APP_ACCENT = stringPreferencesKey("app_accent_hex")

        private const val ALIAS_CLIENT_ID = "myon.cf.client_id"
        private const val ALIAS_CLIENT_SECRET = "myon.cf.client_secret"
        private const val ALIAS_ADMIN_TOKEN = "myon.admin.token"
    }

    @Volatile
    private var cachedAead: Aead? = null

    private fun getOrCreateAead(): Aead {
        cachedAead?.let { return it }
        synchronized(this) {
            cachedAead?.let { return it }
            AeadConfig.register()
            val handle = try {
                buildKeysetHandle()
            } catch (err: Exception) {
                Log.w(TAG, "Keyset load failed, resetting encrypted credentials", err)
                appContext.getSharedPreferences(TINK_KEYSET_PREF, Context.MODE_PRIVATE).edit().clear().apply()
                appContext.getSharedPreferences(SECRETS_PREF, Context.MODE_PRIVATE).edit().clear().apply()
                buildKeysetHandle()
            }
            val primitive = handle.getPrimitive(RegistryConfiguration.get(), Aead::class.java)
            cachedAead = primitive
            return primitive
        }
    }

    private fun buildKeysetHandle() = AndroidKeysetManager.Builder()
        .withSharedPref(appContext, TINK_KEYSET_NAME, TINK_KEYSET_PREF)
        .withKeyTemplate(KeyTemplates.get("AES256_GCM"))
        .withMasterKeyUri(MASTER_KEY_URI)
        .build()
        .keysetHandle

    suspend fun loadSettings(): AppSettings = withContext(Dispatchers.IO) {
        runCatching {
            val prefs = appContext.settingsDataStore.data.first()
            val baseUrl = (prefs[KEY_BASE_URL] ?: DEFAULT_BASE_URL).trim().ifEmpty { DEFAULT_BASE_URL }
            AppSettings(
                themeMode = ThemeMode.fromWire(prefs[KEY_THEME_MODE]),
                autoHideNav = prefs[KEY_AUTO_HIDE_NAV] ?: true,
                baseUrl = baseUrl,
                authMode = AuthMode.fromWire(prefs[KEY_AUTH_MODE]),
                accentHex = normalizeHexColor(prefs[KEY_APP_ACCENT] ?: DEFAULT_THEME_COLOR)
            )
        }.getOrElse {
            Log.w(TAG, "loadSettings failed", it)
            AppSettings()
        }
    }

    suspend fun saveSettings(settings: AppSettings) = withContext(Dispatchers.IO) {
        runCatching {
            appContext.settingsDataStore.edit { prefs ->
                prefs[KEY_THEME_MODE] = settings.themeMode.wire
                prefs[KEY_AUTO_HIDE_NAV] = settings.autoHideNav
                prefs[KEY_BASE_URL] = settings.baseUrl.trim().ifEmpty { DEFAULT_BASE_URL }
                prefs[KEY_AUTH_MODE] = settings.authMode.wire
                prefs[KEY_APP_ACCENT] = normalizeHexColor(settings.accentHex)
            }
        }.onFailure {
            Log.e(TAG, "saveSettings failed", it)
        }
    }

    private fun writeSecret(alias: String, secret: String) {
        val prefs = appContext.getSharedPreferences(SECRETS_PREF, Context.MODE_PRIVATE)
        val trimmed = secret.trim()
        if (trimmed.isEmpty()) {
            prefs.edit().remove(alias).apply()
            return
        }
        val aead = getOrCreateAead()
        val encrypted = aead.encrypt(
            trimmed.toByteArray(Charsets.UTF_8),
            alias.toByteArray(Charsets.UTF_8)
        )
        val encoded = Base64.encodeToString(encrypted, Base64.NO_WRAP)
        prefs.edit().putString(alias, encoded).apply()
    }

    private fun readSecret(alias: String): String {
        val prefs = appContext.getSharedPreferences(SECRETS_PREF, Context.MODE_PRIVATE)
        val encoded = prefs.getString(alias, null) ?: return ""
        return runCatching {
            val cipherBytes = Base64.decode(encoded, Base64.NO_WRAP)
            val plainBytes = getOrCreateAead().decrypt(
                cipherBytes,
                alias.toByteArray(Charsets.UTF_8)
            )
            String(plainBytes, Charsets.UTF_8)
        }.getOrElse {
            Log.w(TAG, "readSecret $alias failed", it)
            ""
        }
    }

    suspend fun loadCredentials(): AuthCredentials = withContext(Dispatchers.IO) {
        AuthCredentials(
            clientId = readSecret(ALIAS_CLIENT_ID),
            clientSecret = readSecret(ALIAS_CLIENT_SECRET),
            adminToken = readSecret(ALIAS_ADMIN_TOKEN)
        )
    }

    suspend fun saveCredentials(creds: AuthCredentials) = withContext(Dispatchers.IO) {
        writeSecret(ALIAS_CLIENT_ID, creds.clientId)
        writeSecret(ALIAS_CLIENT_SECRET, creds.clientSecret)
        writeSecret(ALIAS_ADMIN_TOKEN, creds.adminToken)
    }

    suspend fun clearCredentials() = withContext(Dispatchers.IO) {
        val prefs = appContext.getSharedPreferences(SECRETS_PREF, Context.MODE_PRIVATE)
        prefs.edit()
            .remove(ALIAS_CLIENT_ID)
            .remove(ALIAS_CLIENT_SECRET)
            .remove(ALIAS_ADMIN_TOKEN)
            .apply()
    }
}
