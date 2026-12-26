package top.myon.myon_mobile.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.launch
import top.myon.myon_mobile.data.ApiClient
import top.myon.myon_mobile.ui.components.*
import top.myon.myon_mobile.ui.theme.FontScale
import top.myon.myon_mobile.ui.theme.LayoutMetrics
import top.myon.myon_mobile.ui.theme.MyonThemeTokens
import top.myon.myon_mobile.ui.theme.Spacing
import top.myon.myon_mobile.util.formatShortDate

private val ABOUT_MD_SNIPPETS = listOf("# ", "## ", "### ", "- ", "> ", "**加粗**", "`代码`", "```")

@Composable
fun AboutScreen(
    apiClient: ApiClient,
    hasAuth: Boolean,
    onBack: () -> Unit,
    onOpenAuth: () -> Unit,
    onToast: (String) -> Unit
) {
    val colors = MyonThemeTokens.colors
    val scope = rememberCoroutineScope()
    val scrollState = rememberScrollState()
    val scrolled by remember { derivedStateOf { scrollState.value > 8 } }
    val margin = LayoutMetrics.horizontalMargin(LocalConfiguration.current.screenWidthDp)

    var markdown by remember { mutableStateOf("") }
    var updatedAt by remember { mutableStateOf<String?>(null) }
    var loading by remember { mutableStateOf(false) }
    var saving by remember { mutableStateOf(false) }
    var previewMode by remember { mutableStateOf(false) }
    var errorText by remember { mutableStateOf("") }

    fun loadAbout() {
        scope.launch {
            loading = true
            errorText = ""
            val res = apiClient.getAbout()
            if (res.ok && res.data != null) {
                markdown = res.data.markdown
                updatedAt = res.data.updatedAt
            } else {
                errorText = res.message ?: "加载关于页失败"
            }
            loading = false
        }
    }

    LaunchedEffect(Unit) {
        loadAbout()
    }

    fun saveAbout() {
        if (saving || !hasAuth) return
        scope.launch {
            saving = true
            errorText = ""
            val res = apiClient.updateAbout(markdown)
            saving = false
            if (res.ok && res.data != null) {
                updatedAt = res.data.item.updatedAt
                onToast("关于页已保存")
            } else {
                errorText = res.message ?: "保存关于页失败"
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
            title = "关于页",
            subtitle = "README",
            scrolled = scrolled,
            showBack = true,
            onBack = onBack,
            trailing = {
                MyonPrimaryButton(
                    label = if (saving) "保存中" else "保存",
                    compact = true,
                    enabled = hasAuth && !saving && !loading,
                    onClick = { saveAbout() }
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
            verticalArrangement = Arrangement.spacedBy(Spacing.x3)
        ) {
            if (!hasAuth) {
                StateNotice(
                    message = "当前为只读预览，配置凭据后可保存修改",
                    tone = NoticeTone.WARN,
                    actionLabel = "去连接",
                    onAction = onOpenAuth
                )
            }
            if (errorText.isNotEmpty()) {
                StateNotice(
                    message = errorText,
                    tone = NoticeTone.ERROR,
                    actionLabel = "重试",
                    onAction = { loadAbout() }
                )
            }

            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically
            ) {
                MyonSegmentedToggle(
                    options = listOf("编辑", "预览"),
                    selectedIndex = if (previewMode) 1 else 0,
                    onSelect = { idx -> previewMode = idx == 1 },
                    modifier = Modifier.width(156.dp)
                )
                Spacer(modifier = Modifier.weight(1f))
                Text("${markdown.length} 字", fontSize = FontScale.micro, color = colors.text3)
            }

            updatedAt?.let { ts ->
                Text("上次更新：${formatShortDate(ts)}", fontSize = FontScale.micro, color = colors.text3)
            }

            if (loading) {
                LoadingBlock("正在读取关于页...")
            } else if (!previewMode) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    ABOUT_MD_SNIPPETS.forEach { token ->
                        MyonTonalButton(
                            label = token.trim(),
                            compact = true,
                            onClick = {
                                markdown = if (markdown.isNotEmpty() && !markdown.endsWith("\n")) {
                                    "$markdown\n$token"
                                } else {
                                    "$markdown$token"
                                }
                            }
                        )
                    }
                }
                MyonTextField(
                    value = markdown,
                    onValueChange = { markdown = it },
                    placeholder = "输入 Markdown 个人简介（README）...",
                    singleLine = false,
                    minLines = 14
                )
            } else {
                MarkdownPreview(source = markdown, apiClient = apiClient)
            }
        }
    }
}
