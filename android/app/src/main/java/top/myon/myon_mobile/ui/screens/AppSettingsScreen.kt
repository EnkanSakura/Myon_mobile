package top.myon.myon_mobile.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import top.myon.myon_mobile.BuildConfig
import top.myon.myon_mobile.data.MediaPipeline
import top.myon.myon_mobile.model.*
import top.myon.myon_mobile.ui.components.*
import top.myon.myon_mobile.ui.theme.*

private val THEME_MODE_LABELS = listOf("跟随系统", "浅色", "深色")

@Composable
fun AppSettingsScreen(
    settings: AppSettings,
    hasAuth: Boolean,
    onNavHiddenChange: (Boolean) -> Unit,
    onUpdateSettings: (AppSettings) -> Unit,
    onOpenAuth: () -> Unit,
    onToast: (String) -> Unit
) {
    val colors = MyonThemeTokens.colors
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val scrollState = rememberScrollState()
    val scrolled by remember { derivedStateOf { scrollState.value > 8 } }
    val nestedScroll = rememberNavAutoHideConnection(settings.autoHideNav, onNavHiddenChange)
    val margin = LayoutMetrics.horizontalMargin(LocalConfiguration.current.screenWidthDp)

    var customHexInput by remember(settings.accentHex) { mutableStateOf(settings.accentHex) }
    var cacheSizeText by remember { mutableStateOf("0 B") }

    fun refreshCacheSize() {
        scope.launch {
            val bytes = withContext(Dispatchers.IO) { MediaPipeline.getCacheSizeBytes(context) }
            cacheSizeText = MediaPipeline.formatBytes(bytes)
        }
    }

    LaunchedEffect(Unit) {
        refreshCacheSize()
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(colors.canvas)
    ) {
        MyonTopBar(
            title = "APP 设置",
            subtitle = "SETTINGS",
            scrolled = scrolled,
            trailing = {
                Text("v${BuildConfig.VERSION_NAME}", fontSize = FontScale.micro, color = colors.text3)
            }
        )

        Column(
            modifier = Modifier
                .fillMaxSize()
                .nestedScroll(nestedScroll)
                .verticalScroll(scrollState)
                .padding(horizontal = margin)
                .padding(top = Spacing.x2, bottom = bottomNavContentPadding()),
            verticalArrangement = Arrangement.spacedBy(Spacing.x4)
        ) {
            // 外观与主题色
            Column(verticalArrangement = Arrangement.spacedBy(Spacing.x2)) {
                SectionHeading(title = "外观与交互", tag = "仅影响本机 App")
                MyonCard {
                    Column(verticalArrangement = Arrangement.spacedBy(Spacing.x4)) {
                        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            Text("主题模式", fontSize = FontScale.caption, color = colors.text2)
                            val modeIndex = when (settings.themeMode) {
                                ThemeMode.LIGHT -> 1
                                ThemeMode.DARK -> 2
                                ThemeMode.SYSTEM -> 0
                            }
                            MyonSegmentedToggle(
                                options = THEME_MODE_LABELS,
                                selectedIndex = modeIndex,
                                onSelect = { idx ->
                                    val mode = when (idx) {
                                        1 -> ThemeMode.LIGHT
                                        2 -> ThemeMode.DARK
                                        else -> ThemeMode.SYSTEM
                                    }
                                    if (mode != settings.themeMode) {
                                        onUpdateSettings(settings.copy(themeMode = mode))
                                    }
                                },
                                modifier = Modifier.fillMaxWidth()
                            )
                        }

                        Column(verticalArrangement = Arrangement.spacedBy(Spacing.x2)) {
                            Row(modifier = Modifier.fillMaxWidth()) {
                                Text("APP 主题色", fontSize = FontScale.caption, color = colors.text2)
                                Spacer(modifier = Modifier.weight(1f))
                                Text(normalizeHexColor(settings.accentHex), fontSize = FontScale.caption, color = colors.pinkText)
                            }

                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.SpaceBetween
                            ) {
                                val activeHex = normalizeHexColor(settings.accentHex)
                                APP_ACCENT_PRESETS.forEach { preset ->
                                    val selected = activeHex == preset.hex
                                    val swatchColor = Color(android.graphics.Color.parseColor(preset.hex))
                                    Column(
                                        modifier = Modifier
                                            .weight(1f)
                                            .clickable {
                                                onUpdateSettings(settings.copy(accentHex = preset.hex))
                                            },
                                        horizontalAlignment = Alignment.CenterHorizontally,
                                        verticalArrangement = Arrangement.spacedBy(4.dp)
                                    ) {
                                        Box(
                                            modifier = Modifier
                                                .size(34.dp)
                                                .clip(CircleShape)
                                                .background(swatchColor)
                                                .border(
                                                    width = if (selected) 2.dp else 0.dp,
                                                    color = if (selected) colors.text else Color.Transparent,
                                                    shape = CircleShape
                                                ),
                                            contentAlignment = Alignment.Center
                                        ) {
                                            if (selected) {
                                                Text(
                                                    text = "✓",
                                                    fontSize = FontScale.caption,
                                                    fontWeight = FontWeight.Bold,
                                                    color = Color.White
                                                )
                                            }
                                        }
                                        Text(
                                            text = preset.name,
                                            fontSize = FontScale.micro,
                                            color = if (selected) colors.text else colors.text3
                                        )
                                    }
                                }
                            }

                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.spacedBy(Spacing.x2),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                MyonTextField(
                                    value = customHexInput,
                                    onValueChange = { customHexInput = it },
                                    placeholder = "#EC88C2",
                                    maxLength = 7,
                                    modifier = Modifier.weight(1f)
                                )
                                MyonTonalButton(
                                    label = "应用",
                                    compact = true,
                                    onClick = {
                                        val cleaned = customHexInput.trim().uppercase()
                                        if (!Regex("^#[0-9A-F]{6}$").matches(cleaned)) {
                                            onToast("请输入合法的 #RRGGBB 颜色值")
                                        } else {
                                            onUpdateSettings(settings.copy(accentHex = cleaned))
                                            onToast("已应用主题色 $cleaned")
                                        }
                                    }
                                )
                                MyonTextButton(
                                    label = "默认",
                                    onClick = {
                                        onUpdateSettings(settings.copy(accentHex = DEFAULT_THEME_COLOR))
                                    }
                                )
                            }
                        }

                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .heightIn(min = LayoutMetrics.touchTarget),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Column(
                                modifier = Modifier.weight(1f),
                                verticalArrangement = Arrangement.spacedBy(2.dp)
                            ) {
                                Text("底栏上滑自动隐藏", fontSize = FontScale.body, color = colors.text)
                                Text("向下浏览内容时收起悬浮胶囊底栏", fontSize = FontScale.caption, color = colors.text3)
                            }
                            MyonSwitch(
                                checked = settings.autoHideNav,
                                onCheckedChange = { next ->
                                    onUpdateSettings(settings.copy(autoHideNav = next))
                                }
                            )
                        }
                    }
                }
            }

            // 连接与安全
            Column(verticalArrangement = Arrangement.spacedBy(Spacing.x2)) {
                SectionHeading(title = "连接与安全", tag = "KEYSTORE")
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .heightIn(min = 60.dp)
                        .clip(RoundedCornerShape(LayoutMetrics.cardRadius))
                        .background(colors.surface1)
                        .clickable(onClick = onOpenAuth)
                        .padding(horizontal = Spacing.x4, vertical = Spacing.x3),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Column(
                        modifier = Modifier.weight(1f),
                        verticalArrangement = Arrangement.spacedBy(2.dp)
                    ) {
                        Text("服务地址与鉴权凭据", fontSize = FontScale.body, color = colors.text)
                        Text(
                            text = "${settings.baseUrl} · ${if (settings.authMode == AuthMode.SERVICE_TOKEN) "Service Token" else "ADMIN_TOKEN"}",
                            fontSize = FontScale.caption,
                            color = colors.text3
                        )
                    }
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(6.dp)
                    ) {
                        Box(
                            modifier = Modifier
                                .size(6.dp)
                                .clip(CircleShape)
                                .background(if (hasAuth) colors.ok else colors.warn)
                        )
                        Text(
                            text = if (hasAuth) "已配置 ›" else "未配置 ›",
                            fontSize = FontScale.caption,
                            color = colors.text2
                        )
                    }
                }
            }

            // 媒体与缓存
            Column(verticalArrangement = Arrangement.spacedBy(Spacing.x2)) {
                SectionHeading(title = "媒体与缓存", tag = "CACHE")
                MyonCard(padding = 0.dp) {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = Spacing.x4)
                    ) {
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .heightIn(min = 56.dp)
                                .padding(vertical = Spacing.x3),
                            verticalArrangement = Arrangement.spacedBy(2.dp)
                        ) {
                            Text("上传前转码参数", fontSize = FontScale.body, color = colors.text)
                            Text("WebP · q85 · 长边 2560px · 上限 8MB", fontSize = FontScale.caption, color = colors.text3)
                        }
                        HorizontalDivider(thickness = 1.dp, color = colors.hairline)
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .heightIn(min = 56.dp)
                                .padding(vertical = Spacing.x2),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Column(
                                modifier = Modifier.weight(1f),
                                verticalArrangement = Arrangement.spacedBy(2.dp)
                            ) {
                                Text("本地缓存", fontSize = FontScale.body, color = colors.text)
                                Text("当前占用 $cacheSizeText", fontSize = FontScale.caption, color = colors.text3)
                            }
                            MyonTextButton(
                                label = "清理",
                                onClick = {
                                    scope.launch {
                                        withContext(Dispatchers.IO) { MediaPipeline.clearCache(context) }
                                        refreshCacheSize()
                                        onToast("已清理本地缓存")
                                    }
                                }
                            )
                        }
                    }
                }
            }

            // 关于应用
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .heightIn(min = 56.dp)
                    .clip(RoundedCornerShape(LayoutMetrics.cardRadius))
                    .background(colors.surface1)
                    .padding(horizontal = Spacing.x4, vertical = Spacing.x3),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Column(
                    modifier = Modifier.weight(1f),
                    verticalArrangement = Arrangement.spacedBy(2.dp)
                ) {
                    Text("Myon 移动控制台", fontSize = FontScale.body, color = colors.text)
                    Text("top.myon.myon_mobile · Android API 31+", fontSize = FontScale.caption, color = colors.text3)
                }
                Text(BuildConfig.VERSION_NAME, fontSize = FontScale.caption, color = colors.text3)
            }
        }
    }
}
