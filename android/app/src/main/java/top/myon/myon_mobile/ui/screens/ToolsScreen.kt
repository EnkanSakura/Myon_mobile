package top.myon.myon_mobile.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.launch
import top.myon.myon_mobile.data.ApiClient
import top.myon.myon_mobile.model.*
import top.myon.myon_mobile.ui.components.*
import top.myon.myon_mobile.ui.theme.FontScale
import top.myon.myon_mobile.ui.theme.LayoutMetrics
import top.myon.myon_mobile.ui.theme.MyonThemeTokens
import top.myon.myon_mobile.ui.theme.Spacing

private val TOOL_SLUG_RE = Regex("^[a-z0-9]+(?:-[a-z0-9]+)*$")
private val HREF_RE = Regex("^(/|https?://)")

@Composable
fun ToolsScreen(
    apiClient: ApiClient,
    hasAuth: Boolean,
    onBack: () -> Unit,
    onOpenAuth: () -> Unit,
    onToast: (String) -> Unit,
    onStatsChanged: () -> Unit
) {
    val colors = MyonThemeTokens.colors
    val scope = rememberCoroutineScope()
    val scrollState = rememberScrollState()
    val scrolled by remember { derivedStateOf { scrollState.value > 8 } }
    val margin = LayoutMetrics.horizontalMargin(LocalConfiguration.current.screenWidthDp)

    var items by remember { mutableStateOf<List<ToolItem>>(emptyList()) }
    var loading by remember { mutableStateOf(false) }
    var saving by remember { mutableStateOf(false) }
    var busyId by remember { mutableStateOf("") }
    var errorText by remember { mutableStateOf("") }
    var pendingDelete by remember { mutableStateOf<ToolItem?>(null) }

    var editorOpen by remember { mutableStateOf(false) }
    var editingId by remember { mutableStateOf("") }
    var editingToolKey by remember { mutableStateOf<String?>(null) }
    var editName by remember { mutableStateOf("") }
    var editSlug by remember { mutableStateOf("") }
    var editDescription by remember { mutableStateOf("") }
    var editKind by remember { mutableStateOf("") }
    var editKeywords by remember { mutableStateOf("") }
    var editHref by remember { mutableStateOf("") }
    var editPosition by remember { mutableStateOf("0") }
    var editEnabled by remember { mutableStateOf(true) }

    fun loadTools() {
        if (!hasAuth) return
        scope.launch {
            loading = true
            errorText = ""
            val res = apiClient.listTools()
            if (res.ok && res.data != null) {
                items = res.data.items
            } else {
                errorText = res.message ?: "加载工具列表失败"
            }
            loading = false
        }
    }

    LaunchedEffect(hasAuth) {
        if (hasAuth) loadTools()
    }

    fun openCreate() {
        editingId = ""
        editingToolKey = null
        editName = ""
        editSlug = ""
        editDescription = ""
        editKind = "外链工具"
        editKeywords = ""
        editHref = ""
        editPosition = items.size.toString()
        editEnabled = true
        errorText = ""
        editorOpen = true
    }

    fun openEdit(item: ToolItem) {
        if (editorOpen && editingId == item.id) {
            editorOpen = false
            return
        }
        editingId = item.id
        editingToolKey = item.toolKey
        editName = item.name
        editSlug = item.slug
        editDescription = item.description
        editKind = item.kind
        editKeywords = item.keywords
        editHref = item.href.orEmpty()
        editPosition = item.position.toString()
        editEnabled = item.enabled
        errorText = ""
        editorOpen = true
    }

    fun saveEditor() {
        if (saving || !hasAuth) return
        val nameVal = editName.trim()
        val slugVal = editSlug.trim().lowercase()
        val hrefVal = editHref.trim()
        if (nameVal.isEmpty()) {
            errorText = "请填写工具名称"
            return
        }
        if (!TOOL_SLUG_RE.matches(slugVal) || slugVal.length < 2) {
            errorText = "slug 仅支持小写字母、数字与连字符（至少 2 位）"
            return
        }
        if (hrefVal.isNotEmpty() && !HREF_RE.containsMatchIn(hrefVal)) {
            errorText = "链接须以 / 或 http(s):// 开头，或留空"
            return
        }
        val pos = editPosition.trim().toIntOrNull()?.coerceIn(0, 9999) ?: 0

        scope.launch {
            saving = true
            errorText = ""
            if (editingId.isEmpty()) {
                val res = apiClient.createTool(
                    ToolCreatePayload(
                        slug = slugVal,
                        name = nameVal,
                        description = editDescription.trim(),
                        kind = editKind.trim(),
                        keywords = editKeywords.trim(),
                        toolKey = null,
                        href = hrefVal.ifEmpty { null },
                        enabled = editEnabled,
                        position = pos
                    )
                )
                saving = false
                if (res.ok) {
                    editorOpen = false
                    onToast("已创建工具")
                    onStatsChanged()
                    loadTools()
                } else {
                    errorText = res.message ?: "创建工具失败"
                }
            } else {
                val res = apiClient.patchTool(
                    editingId,
                    ToolPatchPayload(
                        slug = slugVal,
                        name = nameVal,
                        description = editDescription.trim(),
                        kind = editKind.trim(),
                        keywords = editKeywords.trim(),
                        href = hrefVal.ifEmpty { null },
                        enabled = editEnabled,
                        position = pos
                    )
                )
                saving = false
                if (res.ok) {
                    editorOpen = false
                    onToast("工具已保存")
                    onStatsChanged()
                    loadTools()
                } else {
                    errorText = res.message ?: "更新工具失败"
                }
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
            title = "工具管理",
            subtitle = "TOOLS",
            scrolled = scrolled,
            showBack = true,
            onBack = onBack,
            trailing = {
                MyonPrimaryButton(
                    label = if (editorOpen) "收起" else "+ 新增",
                    compact = true,
                    enabled = hasAuth,
                    onClick = { if (editorOpen) editorOpen = false else openCreate() }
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
                    message = "配置凭据后可管理站内工具",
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
                    onAction = { loadTools() }
                )
            }

            if (editorOpen) {
                MyonCard {
                    Column(verticalArrangement = Arrangement.spacedBy(Spacing.x3)) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Text(
                                text = if (editingId.isEmpty()) "新增外链工具" else "编辑工具${if (editingToolKey != null) "（内置）" else ""}",
                                fontSize = FontScale.bodyLg,
                                fontWeight = FontWeight.Medium,
                                color = colors.text
                            )
                            Spacer(modifier = Modifier.weight(1f))
                            MyonTextButton(label = "取消", onClick = { editorOpen = false })
                        }

                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.spacedBy(Spacing.x2)
                        ) {
                            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                FieldLabel("名称")
                                MyonTextField(editName, { editName = it }, "工具名称", maxLength = 60)
                            }
                            Column(modifier = Modifier.width(88.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                FieldLabel("排序")
                                MyonTextField(editPosition, { editPosition = it }, "0", keyboardType = KeyboardType.Number)
                            }
                        }

                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.spacedBy(Spacing.x2)
                        ) {
                            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                FieldLabel("Slug（路由）")
                                MyonTextField(editSlug, { editSlug = it }, "my-tool", maxLength = 40)
                            }
                            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                FieldLabel("类型标签")
                                MyonTextField(editKind, { editKind = it }, "外链 / 换算", maxLength = 80)
                            }
                        }

                        Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                            FieldLabel("简介")
                            MyonTextField(editDescription, { editDescription = it }, "一句话说明用途", singleLine = false, minLines = 2, maxLength = 200)
                        }

                        Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                            FieldLabel("关键词（空格分隔）")
                            MyonTextField(editKeywords, { editKeywords = it }, "如 twitter media download", maxLength = 200)
                        }

                        if (editingToolKey == null) {
                            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                FieldLabel("目标链接（可选）")
                                MyonTextField(editHref, { editHref = it }, "https://... 或 /path", maxLength = 300)
                            }
                        }

                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .heightIn(min = LayoutMetrics.touchTarget),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Text("启用状态", fontSize = FontScale.body, color = colors.text)
                            Spacer(modifier = Modifier.weight(1f))
                            MyonSwitch(checked = editEnabled, onCheckedChange = { editEnabled = it })
                        }

                        MyonPrimaryButton(
                            label = if (saving) "保存中..." else if (editingId.isEmpty()) "创建工具" else "保存修改",
                            enabled = !saving,
                            modifier = Modifier
                                .fillMaxWidth()
                                .height(LayoutMetrics.touchTarget),
                            onClick = { saveEditor() }
                        )
                    }
                }
            }

            if (loading) {
                LoadingBlock("正在加载工具...")
            } else if (hasAuth && items.isEmpty()) {
                EmptyBlock(
                    title = "暂无工具记录",
                    description = "点击右上角添加外链工具。",
                    actionLabel = "新增工具",
                    onAction = { openCreate() }
                )
            } else {
                items.forEach { item ->
                    MyonCard(
                        modifier = Modifier.clickable { openEdit(item) }
                    ) {
                        Column(verticalArrangement = Arrangement.spacedBy(Spacing.x2)) {
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.spacedBy(Spacing.x3),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Column(
                                    modifier = Modifier.weight(1f),
                                    verticalArrangement = Arrangement.spacedBy(4.dp)
                                ) {
                                    Row(
                                        horizontalArrangement = Arrangement.spacedBy(6.dp),
                                        verticalAlignment = Alignment.CenterVertically
                                    ) {
                                        Text(
                                            text = item.name,
                                            fontSize = FontScale.body,
                                            fontWeight = FontWeight.Medium,
                                            color = colors.text,
                                            maxLines = 1,
                                            overflow = TextOverflow.Ellipsis
                                        )
                                        Text(
                                            text = if (item.toolKey != null) "内置" else "外链",
                                            fontSize = FontScale.micro,
                                            color = if (item.toolKey != null) colors.pinkText else colors.text3,
                                            modifier = Modifier
                                                .clip(RoundedCornerShape(LayoutMetrics.badgeRadius))
                                                .background(if (item.toolKey != null) colors.pinkWash else colors.surface2)
                                                .padding(horizontal = 6.dp, vertical = 2.dp)
                                        )
                                    }
                                    Text("/tools/${item.slug} · #${item.position}", fontSize = FontScale.micro, color = colors.text3)
                                    if (item.description.isNotEmpty()) {
                                        Text(
                                            text = item.description,
                                            fontSize = FontScale.caption,
                                            color = colors.text2,
                                            maxLines = 2,
                                            overflow = TextOverflow.Ellipsis
                                        )
                                    }
                                }

                                Column(
                                    horizontalAlignment = Alignment.End,
                                    verticalArrangement = Arrangement.spacedBy(4.dp)
                                ) {
                                    MyonSwitch(
                                        checked = item.enabled,
                                        enabled = busyId != item.id && hasAuth,
                                        onCheckedChange = { next ->
                                            if (next == item.enabled || busyId.isNotEmpty()) return@MyonSwitch
                                            scope.launch {
                                                busyId = item.id
                                                val res = apiClient.patchTool(item.id, ToolPatchPayload(enabled = next))
                                                busyId = ""
                                                if (res.ok && res.data != null) {
                                                    items = items.map { t -> if (t.id == item.id) res.data.item else t }
                                                    onToast(if (next) "已启用「${item.name}」" else "已停用「${item.name}」")
                                                    onStatsChanged()
                                                } else {
                                                    onToast(res.message ?: "切换启停失败")
                                                }
                                            }
                                        }
                                    )
                                    Text(
                                        text = if (item.enabled) "启用" else "停用",
                                        fontSize = FontScale.micro,
                                        color = if (item.enabled) colors.ok else colors.text3
                                    )
                                }
                            }

                            HorizontalDivider(thickness = 1.dp, color = colors.hairline)

                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Text(
                                    text = item.kind,
                                    fontSize = FontScale.micro,
                                    color = colors.text3,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                    modifier = Modifier.weight(1f)
                                )
                                MyonTextButton(label = "编辑", onClick = { openEdit(item) })
                                MyonTextButton(
                                    label = if (busyId == item.id) "处理中" else "删除",
                                    danger = true,
                                    enabled = busyId.isEmpty(),
                                    onClick = { pendingDelete = item }
                                )
                            }
                        }
                    }
                }
            }
        }
    }

    pendingDelete?.let { target ->
        val warn = if (target.toolKey != null) "（注意：这是内置工作台工具，建议优先停用而非删除。）" else ""
        MyonConfirmDialog(
            title = "删除工具",
            message = "确认删除「${target.name}」？$warn",
            confirmLabel = "删除",
            danger = true,
            onDismiss = { pendingDelete = null },
            onConfirm = {
                scope.launch {
                    busyId = target.id
                    val res = apiClient.deleteTool(target.id)
                    busyId = ""
                    if (res.ok) {
                        if (editingId == target.id) editorOpen = false
                        items = items.filterNot { it.id == target.id }
                        onToast("已删除工具")
                        onStatsChanged()
                    } else {
                        onToast(res.message ?: "删除失败")
                    }
                }
            }
        )
    }
}
