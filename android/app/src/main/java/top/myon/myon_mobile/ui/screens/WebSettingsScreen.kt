package top.myon.myon_mobile.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.launch
import org.json.JSONArray
import top.myon.myon_mobile.data.ApiClient
import top.myon.myon_mobile.model.*
import top.myon.myon_mobile.ui.components.*
import top.myon.myon_mobile.ui.theme.*

private val COLOR_HEX_RE = Regex("^#[0-9A-F]{6}$")
private val URL_PREFIX_RE = Regex("^(/|https?://)")

@Composable
fun WebSettingsScreen(
    apiClient: ApiClient,
    hasAuth: Boolean,
    onBack: () -> Unit,
    onOpenAuth: () -> Unit,
    onToast: (String) -> Unit,
    onSettingsSaved: (SiteSettingsMap) -> Unit
) {
    val colors = MyonThemeTokens.colors
    val scope = rememberCoroutineScope()
    val scrollState = rememberScrollState()
    val scrolled by remember { derivedStateOf { scrollState.value > 8 } }
    val margin = LayoutMetrics.horizontalMargin(LocalConfiguration.current.screenWidthDp)

    var loading by remember { mutableStateOf(false) }
    var saving by remember { mutableStateOf(false) }
    var errorText by remember { mutableStateOf("") }

    var siteName by remember { mutableStateOf("") }
    var siteSubtitle by remember { mutableStateOf("") }
    var siteAuthor by remember { mutableStateOf("") }
    var siteDescription by remember { mutableStateOf("") }
    var themeColor by remember { mutableStateOf(DEFAULT_THEME_COLOR) }
    var maintenanceEnabled by remember { mutableStateOf(false) }

    var footerTech by remember { mutableStateOf("") }
    var footerIcp by remember { mutableStateOf("") }
    var footerRss by remember { mutableStateOf("") }
    var footerEmail by remember { mutableStateOf("") }

    var homeCoverImage by remember { mutableStateOf("") }
    var homeP2FigureA by remember { mutableStateOf("") }
    var homeP2FigureB by remember { mutableStateOf("") }
    var homeAfterwordBody by remember { mutableStateOf("") }
    var homeAfterwordSign by remember { mutableStateOf("") }
    var homeAfterwordNext by remember { mutableStateOf("") }
    var homeLinks by remember { mutableStateOf("[]") }

    fun loadSettings() {
        if (!hasAuth) return
        scope.launch {
            loading = true
            errorText = ""
            val res = apiClient.getAdminSettings()
            if (res.ok && res.data != null) {
                val s = res.data.settings
                siteName = s.site_name
                siteSubtitle = s.site_subtitle
                siteAuthor = s.site_author
                siteDescription = s.site_description
                themeColor = s.theme_color.ifBlank { DEFAULT_THEME_COLOR }
                maintenanceEnabled = s.maintenance_enabled == "true"
                footerTech = s.footer_tech
                footerIcp = s.footer_icp
                footerRss = s.footer_rss
                footerEmail = s.footer_email
                homeCoverImage = s.home_cover_image
                homeP2FigureA = s.home_p2_figure_a
                homeP2FigureB = s.home_p2_figure_b
                homeAfterwordBody = s.home_afterword_body
                homeAfterwordSign = s.home_afterword_sign
                homeAfterwordNext = s.home_afterword_next
                homeLinks = s.home_links
            } else {
                errorText = res.message ?: "加载网页设置失败"
            }
            loading = false
        }
    }

    LaunchedEffect(hasAuth) {
        if (hasAuth) loadSettings()
    }

    fun saveAll() {
        if (saving || !hasAuth) return
        val color = themeColor.trim().uppercase()
        if (!COLOR_HEX_RE.matches(color)) {
            errorText = "主题色须为 #RRGGBB 六位十六进制格式"
            return
        }
        val rss = footerRss.trim()
        if (rss.isNotEmpty() && !URL_PREFIX_RE.containsMatchIn(rss)) {
            errorText = "RSS 地址须以 / 或 http(s):// 开头"
            return
        }
        val cover = homeCoverImage.trim()
        if (cover.isEmpty() || !URL_PREFIX_RE.containsMatchIn(cover)) {
            errorText = "封面图须以 / 或 http(s):// 开头"
            return
        }
        val figA = homeP2FigureA.trim()
        val figB = homeP2FigureB.trim()
        if ((figA.isNotEmpty() && !URL_PREFIX_RE.containsMatchIn(figA)) ||
            (figB.isNotEmpty() && !URL_PREFIX_RE.containsMatchIn(figB))
        ) {
            errorText = "装饰图须以 / 或 http(s):// 开头，或留空沿用封面"
            return
        }
        val validJsonArray = runCatching { JSONArray(homeLinks); true }.getOrDefault(false)
        if (!validJsonArray) {
            errorText = "首页链接须为合法 JSON 数组"
            return
        }

        scope.launch {
            saving = true
            errorText = ""
            val res = apiClient.updateAdminSettings(
                SiteSettingsPatchPayload(
                    site_name = siteName,
                    site_subtitle = siteSubtitle,
                    site_author = siteAuthor,
                    site_description = siteDescription,
                    theme_color = color,
                    maintenance_enabled = if (maintenanceEnabled) "true" else "false",
                    footer_tech = footerTech,
                    footer_icp = footerIcp,
                    footer_rss = rss,
                    footer_email = footerEmail,
                    home_cover_image = cover,
                    home_p2_figure_a = figA,
                    home_p2_figure_b = figB,
                    home_afterword_body = homeAfterwordBody,
                    home_afterword_sign = homeAfterwordSign,
                    home_afterword_next = homeAfterwordNext,
                    home_links = homeLinks
                )
            )
            saving = false
            if (res.ok && res.data != null) {
                themeColor = res.data.settings.theme_color
                maintenanceEnabled = res.data.settings.maintenance_enabled == "true"
                onSettingsSaved(res.data.settings)
                onToast("网页设置已保存至 KV")
            } else {
                errorText = res.message ?: "保存网页设置失败"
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
            title = "网页设置",
            subtitle = "SITE SETTINGS",
            scrolled = scrolled,
            showBack = true,
            onBack = onBack,
            trailing = {
                MyonPrimaryButton(
                    label = if (saving) "保存中" else "保存",
                    compact = true,
                    enabled = hasAuth && !saving && !loading,
                    onClick = { saveAll() }
                )
            }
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
            StateNotice(
                message = "此处编辑网站 KV site-settings:v1，仅影响线上网页；APP 主题色请到「设置」页独立调整。",
                tone = NoticeTone.INFO
            )

            if (!hasAuth) {
                StateNotice(
                    message = "配置凭据后可编辑网页设置",
                    tone = NoticeTone.WARN,
                    actionLabel = "去连接",
                    onAction = onOpenAuth
                )
            }

            if (errorText.isNotEmpty()) {
                StateNotice(
                    message = errorText,
                    tone = NoticeTone.ERROR,
                    actionLabel = if (hasAuth) "重试" else "",
                    onAction = { loadSettings() }
                )
            }

            if (loading) {
                LoadingBlock("正在读取 KV 设置...")
            } else {
                // 维护模式
                Column(verticalArrangement = Arrangement.spacedBy(Spacing.x2)) {
                    SectionHeading("站点状态")
                    MyonCard {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                Text("维护模式", fontSize = FontScale.body, color = colors.text)
                                Text("开启后前台页面返回维护提示页", fontSize = FontScale.caption, color = colors.text3)
                            }
                            MyonSwitch(
                                checked = maintenanceEnabled,
                                enabled = hasAuth,
                                onCheckedChange = { maintenanceEnabled = it }
                            )
                        }
                    }
                }

                // 站点身份与主题色
                Column(verticalArrangement = Arrangement.spacedBy(Spacing.x2)) {
                    SectionHeading("站点身份与网站主题色")
                    MyonCard {
                        Column(verticalArrangement = Arrangement.spacedBy(Spacing.x3)) {
                            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                FieldLabel("站点名称")
                                MyonTextField(siteName, { siteName = it }, "Myon", maxLength = 60)
                            }
                            Row(horizontalArrangement = Arrangement.spacedBy(Spacing.x2)) {
                                Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                    FieldLabel("副标题")
                                    MyonTextField(siteSubtitle, { siteSubtitle = it }, "同人志", maxLength = 60)
                                }
                                Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                    FieldLabel("作者")
                                    MyonTextField(siteAuthor, { siteAuthor = it }, "Myon", maxLength = 60)
                                }
                            }
                            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                FieldLabel("站点描述（SEO）")
                                MyonTextField(siteDescription, { siteDescription = it }, "一句话介绍站点", singleLine = false, minLines = 2, maxLength = 200)
                            }
                            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                FieldLabel("网站主题色（#RRGGBB，不影响本机 App）")
                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    horizontalArrangement = Arrangement.spacedBy(Spacing.x2),
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    val swatch = Color(android.graphics.Color.parseColor(normalizeHexColor(themeColor)))
                                    Box(
                                        modifier = Modifier
                                            .size(34.dp)
                                            .clip(CircleShape)
                                            .background(swatch)
                                            .border(1.dp, colors.hairline, CircleShape)
                                    )
                                    MyonTextField(themeColor, { themeColor = it }, "#EC88C2", maxLength = 7, modifier = Modifier.weight(1f))
                                    MyonTonalButton(label = "默认粉", compact = true, onClick = { themeColor = DEFAULT_THEME_COLOR })
                                }
                            }
                        }
                    }
                }

                // 页脚信息
                Column(verticalArrangement = Arrangement.spacedBy(Spacing.x2)) {
                    SectionHeading("页脚信息")
                    MyonCard {
                        Column(verticalArrangement = Arrangement.spacedBy(Spacing.x3)) {
                            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                FieldLabel("技术支持（支持 <a> 白名单）")
                                MyonTextField(footerTech, { footerTech = it }, "", maxLength = 500)
                            }
                            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                FieldLabel("备案号")
                                MyonTextField(footerIcp, { footerIcp = it }, "", maxLength = 300)
                            }
                            Row(horizontalArrangement = Arrangement.spacedBy(Spacing.x2)) {
                                Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                    FieldLabel("RSS 地址")
                                    MyonTextField(footerRss, { footerRss = it }, "/rss.xml", maxLength = 300)
                                }
                                Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                    FieldLabel("联系邮箱")
                                    MyonTextField(footerEmail, { footerEmail = it }, "hi@myon.top", maxLength = 120)
                                }
                            }
                        }
                    }
                }

                // 首页图片与后记
                Column(verticalArrangement = Arrangement.spacedBy(Spacing.x2)) {
                    SectionHeading("首页图片与后记")
                    MyonCard {
                        Column(verticalArrangement = Arrangement.spacedBy(Spacing.x3)) {
                            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                FieldLabel("封面图路径")
                                MyonTextField(homeCoverImage, { homeCoverImage = it }, "/media/cabinet.jpg", maxLength = 300)
                            }
                            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                FieldLabel("第 2 页装饰图 A（留空沿用封面）")
                                MyonTextField(homeP2FigureA, { homeP2FigureA = it }, "", maxLength = 300)
                            }
                            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                FieldLabel("第 2 页装饰图 B（留空沿用封面）")
                                MyonTextField(homeP2FigureB, { homeP2FigureB = it }, "", maxLength = 300)
                            }
                            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                FieldLabel("后记正文")
                                MyonTextField(homeAfterwordBody, { homeAfterwordBody = it }, "", singleLine = false, minLines = 3, maxLength = 600)
                            }
                            Row(horizontalArrangement = Arrangement.spacedBy(Spacing.x2)) {
                                Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                    FieldLabel("后记落款")
                                    MyonTextField(homeAfterwordSign, { homeAfterwordSign = it }, "", maxLength = 120)
                                }
                                Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                    FieldLabel("下期预告")
                                    MyonTextField(homeAfterwordNext, { homeAfterwordNext = it }, "", maxLength = 80)
                                }
                            }
                        }
                    }
                }

                // 首页链接 JSON
                Column(verticalArrangement = Arrangement.spacedBy(Spacing.x2)) {
                    SectionHeading("首页链接（JSON 数组）")
                    MyonCard {
                        Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                            Text("格式：[{\"label\":\"名称\",\"href\":\"链接\"}]（最多 6 项）", fontSize = FontScale.micro, color = colors.text3)
                            MyonTextField(homeLinks, { homeLinks = it }, "[]", singleLine = false, minLines = 4, maxLength = 3000)
                        }
                    }
                }
            }
        }
    }
}
