package top.myon.myon_mobile.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.launch
import top.myon.myon_mobile.data.ApiClient
import top.myon.myon_mobile.data.AppStorageService
import top.myon.myon_mobile.model.*
import top.myon.myon_mobile.ui.components.*
import top.myon.myon_mobile.ui.theme.FontScale
import top.myon.myon_mobile.ui.theme.LayoutMetrics
import top.myon.myon_mobile.ui.theme.MyonThemeTokens
import top.myon.myon_mobile.ui.theme.Spacing

@Composable
fun AuthScreen(
    apiClient: ApiClient,
    storage: AppStorageService,
    settings: AppSettings,
    onBack: () -> Unit,
    onConnected: (AppSettings, Boolean) -> Unit,
    onCleared: () -> Unit
) {
    val colors = MyonThemeTokens.colors
    val scope = rememberCoroutineScope()
    val scrollState = rememberScrollState()
    val scrolled by remember { derivedStateOf { scrollState.value > 8 } }
    val margin = LayoutMetrics.horizontalMargin(LocalConfiguration.current.screenWidthDp)

    var baseUrl by remember { mutableStateOf(settings.baseUrl.ifBlank { DEFAULT_BASE_URL }) }
    var authMode by remember { mutableStateOf(settings.authMode) }
    var clientId by remember { mutableStateOf("") }
    var clientSecret by remember { mutableStateOf("") }
    var adminToken by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }
    var statusMessage by remember { mutableStateOf("") }
    var statusTone by remember { mutableStateOf(NoticeTone.INFO) }
    var showClearConfirm by remember { mutableStateOf(false) }

    LaunchedEffect(Unit) {
        val creds = storage.loadCredentials()
        clientId = creds.clientId
        clientSecret = creds.clientSecret
        adminToken = creds.adminToken
    }

    fun verifyAndSave() {
        if (busy) return
        val cleanUrl = baseUrl.trim()
        if (!cleanUrl.startsWith("http://") && !cleanUrl.startsWith("https://")) {
            statusTone = NoticeTone.ERROR
            statusMessage = "服务地址须以 https:// 或 http:// 开头"
            return
        }
        val creds = AuthCredentials(
            clientId = clientId.trim(),
            clientSecret = clientSecret.trim(),
            adminToken = adminToken.trim()
        )
        if (authMode == AuthMode.SERVICE_TOKEN && (creds.clientId.isEmpty() || creds.clientSecret.isEmpty())) {
            statusTone = NoticeTone.WARN
            statusMessage = "请填写完整的 CF-Access-Client-Id 与 Secret"
            return
        }
        if (authMode == AuthMode.ADMIN_TOKEN && creds.adminToken.isEmpty()) {
            statusTone = NoticeTone.WARN
            statusMessage = "请填写 ADMIN_TOKEN"
            return
        }

        scope.launch {
            busy = true
            statusTone = NoticeTone.INFO
            statusMessage = "正在验证站点连通性与鉴权..."
            apiClient.configure(cleanUrl, authMode, creds)
            val res = apiClient.getAdminSettings()
            if (res.ok && res.data != null) {
                try {
                    storage.saveCredentials(creds)
                } catch (err: Exception) {
                    busy = false
                    statusTone = NoticeTone.ERROR
                    statusMessage = err.message ?: "保存凭据至 Android Keystore 失败"
                    return@launch
                }
                val nextSettings = settings.copy(baseUrl = cleanUrl, authMode = authMode)
                storage.saveSettings(nextSettings)
                busy = false
                statusTone = NoticeTone.OK
                statusMessage = "连接并验证成功"
                onConnected(nextSettings, res.data.settings.maintenance_enabled == "true")
            } else {
                busy = false
                statusTone = NoticeTone.ERROR
                statusMessage = res.message ?: "验证失败，请核对地址与凭据"
            }
        }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(colors.canvas)
            .imePadding()
    ) {
        MyonTopBar(
            title = "连接站点",
            subtitle = "AUTH",
            scrolled = scrolled,
            showBack = true,
            onBack = onBack
        )

        Column(
            modifier = Modifier
                .fillMaxSize()
                .verticalScroll(scrollState)
                .padding(horizontal = margin)
                .padding(top = Spacing.x2, bottom = 36.dp)
                .navigationBarsPadding(),
            verticalArrangement = Arrangement.spacedBy(Spacing.x4)
        ) {
            Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                Text(
                    text = "连接 Myon 后台",
                    fontSize = FontScale.heading,
                    fontWeight = FontWeight.Bold,
                    color = colors.text
                )
                Text(
                    text = "凭据经 Tink AES-256-GCM 结合本机 Android Keystore 加密存储，不会随应用打包或上传至第三方。",
                    fontSize = FontScale.bodySm,
                    lineHeight = 20.sp,
                    color = colors.text3
                )
            }

            MyonCard {
                Column(verticalArrangement = Arrangement.spacedBy(Spacing.x3)) {
                    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Text("服务基址（直连 Cloudflare）", fontSize = FontScale.caption, color = colors.text2)
                        MyonTextField(
                            value = baseUrl,
                            onValueChange = { baseUrl = it },
                            placeholder = "https://myon.top"
                        )
                    }

                    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Text("鉴权模式", fontSize = FontScale.caption, color = colors.text2)
                        MyonSegmentedToggle(
                            options = listOf("Service Token", "ADMIN_TOKEN"),
                            selectedIndex = if (authMode == AuthMode.ADMIN_TOKEN) 1 else 0,
                            onSelect = { idx ->
                                authMode = if (idx == 1) AuthMode.ADMIN_TOKEN else AuthMode.SERVICE_TOKEN
                            },
                            modifier = Modifier.fillMaxWidth()
                        )
                    }

                    if (authMode == AuthMode.SERVICE_TOKEN) {
                        Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                            Text("CF-Access-Client-Id", fontSize = FontScale.caption, color = colors.text2)
                            MyonTextField(
                                value = clientId,
                                onValueChange = { clientId = it },
                                placeholder = "xxxxxxxx.access"
                            )
                        }
                        Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                            Text("CF-Access-Client-Secret", fontSize = FontScale.caption, color = colors.text2)
                            MyonTextField(
                                value = clientSecret,
                                onValueChange = { clientSecret = it },
                                placeholder = "输入 Service Token Secret",
                                isPassword = true
                            )
                        }
                    } else {
                        Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                            Text("ADMIN_TOKEN", fontSize = FontScale.caption, color = colors.text2)
                            MyonTextField(
                                value = adminToken,
                                onValueChange = { adminToken = it },
                                placeholder = "输入本地/回退管理令牌",
                                isPassword = true
                            )
                        }
                    }
                }
            }

            if (statusMessage.isNotEmpty()) {
                StateNotice(message = statusMessage, tone = statusTone)
            }

            Column(verticalArrangement = Arrangement.spacedBy(Spacing.x2)) {
                MyonPrimaryButton(
                    label = if (busy) "验证中..." else "验证并保存",
                    enabled = !busy,
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(LayoutMetrics.touchTarget),
                    onClick = { verifyAndSave() }
                )
                MyonTextButton(
                    label = "清除已保存凭据",
                    danger = true,
                    modifier = Modifier.fillMaxWidth(),
                    onClick = { showClearConfirm = true }
                )
            }
        }
    }

    if (showClearConfirm) {
        MyonConfirmDialog(
            title = "清除已保存凭据",
            message = "将从本机安全存储移除已保存的 Service Token 与 ADMIN_TOKEN。",
            confirmLabel = "清除",
            danger = true,
            onDismiss = { showClearConfirm = false },
            onConfirm = {
                scope.launch {
                    storage.clearCredentials()
                    clientId = ""
                    clientSecret = ""
                    adminToken = ""
                    apiClient.configure(baseUrl, authMode, AuthCredentials())
                    statusTone = NoticeTone.INFO
                    statusMessage = "已清除本机保存的凭据"
                    onCleared()
                }
            }
        )
    }
}
