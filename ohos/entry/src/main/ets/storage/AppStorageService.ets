import { preferences } from '@kit.ArkData';
import { asset } from '@kit.AssetStoreKit';
import { util } from '@kit.ArkTS';
import { BusinessError } from '@kit.BasicServicesKit';
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  AppSettings,
  AuthCredentials,
  AuthMode,
  DEFAULT_BASE_URL,
  DEFAULT_GLASS_INTENSITY,
  DEFAULT_THEME_COLOR,
  ThemeMode
} from '../model/Types';
import { normalizeHexColor, snapGlassIntensity } from '../theme/ThemeTokens';

const DOMAIN = 0x0000;
const TAG = 'MyonStorage';
const PREF_NAME = 'myon_console_prefs';

const KEY_THEME_MODE = 'theme_mode';
const KEY_AUTO_HIDE_NAV = 'auto_hide_nav';
const KEY_BASE_URL = 'base_url';
const KEY_AUTH_MODE = 'auth_mode';
const KEY_GLASS_INTENSITY = 'glass_intensity';
const KEY_APP_ACCENT = 'app_accent_hex';

const ALIAS_CLIENT_ID = 'myon.cf.client_id';
const ALIAS_CLIENT_SECRET = 'myon.cf.client_secret';
const ALIAS_ADMIN_TOKEN = 'myon.admin.token';

function strToBytes(value: string): Uint8Array {
  const encoder = new util.TextEncoder();
  return encoder.encodeInto(value);
}

function bytesToStr(bytes: Uint8Array): string {
  const decoder = util.TextDecoder.create('utf-8', { ignoreBOM: true });
  return decoder.decodeToString(bytes, { stream: false });
}

export class AppStorageService {
  private static pref: preferences.Preferences | null = null;
  private static appContext: common.Context | null = null;

  static init(context: common.Context): void {
    AppStorageService.appContext = context.getApplicationContext();
    try {
      AppStorageService.pref = preferences.getPreferencesSync(AppStorageService.appContext, { name: PREF_NAME });
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'init preferences failed: %{public}s', JSON.stringify(err));
    }
  }

  static getCacheDir(): string {
    return AppStorageService.appContext ? AppStorageService.appContext.cacheDir : '';
  }

  static loadSettings(): AppSettings {
    const p = AppStorageService.pref;
    let rawTheme = 'system';
    let rawAuth = 'service_token';
    let rawBaseUrl = DEFAULT_BASE_URL;
    let accentHex = DEFAULT_THEME_COLOR;
    let autoHideNav = true;
    let glassIntensity = DEFAULT_GLASS_INTENSITY;
    if (p) {
      try {
        rawTheme = String(p.getSync(KEY_THEME_MODE, 'system'));
        rawAuth = String(p.getSync(KEY_AUTH_MODE, 'service_token'));
        rawBaseUrl = String(p.getSync(KEY_BASE_URL, DEFAULT_BASE_URL));
        accentHex = normalizeHexColor(String(p.getSync(KEY_APP_ACCENT, DEFAULT_THEME_COLOR)));
        autoHideNav = Boolean(p.getSync(KEY_AUTO_HIDE_NAV, true));
        const rawGlass = Number(p.getSync(KEY_GLASS_INTENSITY, DEFAULT_GLASS_INTENSITY));
        if (Number.isFinite(rawGlass)) {
          glassIntensity = snapGlassIntensity(rawGlass);
        }
      } catch (err) {
        hilog.warn(DOMAIN, TAG, 'read preferences failed: %{public}s', JSON.stringify(err));
      }
    }
    const themeMode: ThemeMode = rawTheme === 'light' || rawTheme === 'dark' ? rawTheme : 'system';
    const authMode: AuthMode = rawAuth === 'admin_token' ? 'admin_token' : 'service_token';
    const baseUrl = rawBaseUrl.trim().length > 0 ? rawBaseUrl.trim() : DEFAULT_BASE_URL;

    const settings: AppSettings = {
      themeMode: themeMode,
      autoHideNav: autoHideNav,
      glassIntensity: glassIntensity,
      baseUrl: baseUrl,
      authMode: authMode,
      accentHex: accentHex
    };
    return settings;
  }

  static saveSettings(settings: AppSettings): void {
    const p = AppStorageService.pref;
    if (!p) {
      return;
    }
    try {
      p.putSync(KEY_THEME_MODE, settings.themeMode);
      p.putSync(KEY_AUTO_HIDE_NAV, settings.autoHideNav);
      p.putSync(KEY_BASE_URL, settings.baseUrl.trim());
      p.putSync(KEY_AUTH_MODE, settings.authMode);
      p.putSync(KEY_GLASS_INTENSITY, snapGlassIntensity(settings.glassIntensity));
      p.putSync(KEY_APP_ACCENT, normalizeHexColor(settings.accentHex));
      p.flush();
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'saveSettings failed: %{public}s', JSON.stringify(err));
    }
  }

  private static async writeSecret(alias: string, secret: string): Promise<void> {
    const trimmed = secret.trim();
    if (trimmed.length === 0) {
      await AppStorageService.removeSecret(alias);
      return;
    }
    const attr: asset.AssetMap = new Map();
    attr.set(asset.Tag.ALIAS, strToBytes(alias));
    attr.set(asset.Tag.SECRET, strToBytes(trimmed));
    attr.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_FIRST_UNLOCKED);
    attr.set(asset.Tag.CONFLICT_RESOLUTION, asset.ConflictResolution.OVERWRITE);
    try {
      await asset.add(attr);
    } catch (error) {
      const err = error as BusinessError;
      hilog.error(DOMAIN, TAG, 'asset add %{public}s failed: %{public}d %{public}s', alias, err.code, err.message);
      throw new Error(`凭据保存失败（${err.code}）`);
    }
  }

  private static async readSecret(alias: string): Promise<string> {
    const query: asset.AssetMap = new Map();
    query.set(asset.Tag.ALIAS, strToBytes(alias));
    query.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL);
    try {
      const res: Array<asset.AssetMap> = await asset.query(query);
      if (res.length === 0) {
        return '';
      }
      const raw = res[0].get(asset.Tag.SECRET);
      if (raw instanceof Uint8Array) {
        return bytesToStr(raw);
      }
      return '';
    } catch (error) {
      const err = error as BusinessError;
      // 24000002 = NOT_FOUND
      if (err.code === 24000002) {
        return '';
      }
      hilog.warn(DOMAIN, TAG, 'asset query %{public}s failed: %{public}d %{public}s', alias, err.code, err.message);
      return '';
    }
  }

  private static async removeSecret(alias: string): Promise<void> {
    const query: asset.AssetMap = new Map();
    query.set(asset.Tag.ALIAS, strToBytes(alias));
    try {
      await asset.remove(query);
    } catch (error) {
      const err = error as BusinessError;
      if (err.code !== 24000002) {
        hilog.warn(DOMAIN, TAG, 'asset remove %{public}s failed: %{public}d %{public}s', alias, err.code, err.message);
      }
    }
  }

  static async loadCredentials(): Promise<AuthCredentials> {
    const clientId = await AppStorageService.readSecret(ALIAS_CLIENT_ID);
    const clientSecret = await AppStorageService.readSecret(ALIAS_CLIENT_SECRET);
    const adminToken = await AppStorageService.readSecret(ALIAS_ADMIN_TOKEN);
    const creds: AuthCredentials = {
      clientId: clientId,
      clientSecret: clientSecret,
      adminToken: adminToken
    };
    return creds;
  }

  static async saveCredentials(creds: AuthCredentials): Promise<void> {
    await AppStorageService.writeSecret(ALIAS_CLIENT_ID, creds.clientId);
    await AppStorageService.writeSecret(ALIAS_CLIENT_SECRET, creds.clientSecret);
    await AppStorageService.writeSecret(ALIAS_ADMIN_TOKEN, creds.adminToken);
  }

  static async clearCredentials(): Promise<void> {
    await AppStorageService.removeSecret(ALIAS_CLIENT_ID);
    await AppStorageService.removeSecret(ALIAS_CLIENT_SECRET);
    await AppStorageService.removeSecret(ALIAS_ADMIN_TOKEN);
  }
}
