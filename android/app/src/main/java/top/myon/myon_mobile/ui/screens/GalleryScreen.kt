package top.myon.myon_mobile.ui.screens

import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import coil3.compose.AsyncImage
import kotlinx.coroutines.launch
import top.myon.myon_mobile.data.ApiClient
import top.myon.myon_mobile.data.MediaPipeline
import top.myon.myon_mobile.model.*
import top.myon.myon_mobile.ui.components.*
import top.myon.myon_mobile.ui.theme.FontScale
import top.myon.myon_mobile.ui.theme.LayoutMetrics
import top.myon.myon_mobile.ui.theme.MyonThemeTokens
import top.myon.myon_mobile.ui.theme.Spacing

@Composable
fun GalleryScreen(
    apiClient: ApiClient,
    hasAuth: Boolean,
    onBack: () -> Unit,
    onOpenAuth: () -> Unit,
    onToast: (String) -> Unit,
    onStatsChanged: () -> Unit
) {
    val colors = MyonThemeTokens.colors
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val scrollState = rememberScrollState()
    val scrolled by remember { derivedStateOf { scrollState.value > 8 } }
    val margin = LayoutMetrics.horizontalMargin(LocalConfiguration.current.screenWidthDp)

    var items by remember { mutableStateOf<List<GalleryItem>>(emptyList()) }
    var loading by remember { mutableStateOf(false) }
    var saving by remember { mutableStateOf(false) }
    var uploading by remember { mutableStateOf(false) }
    var errorText by remember { mutableStateOf("") }
    var selectedCategory by remember { mutableStateOf("全部") }
    var busyId by remember { mutableStateOf("") }
    var pendingDelete by remember { mutableStateOf<GalleryItem?>(null) }

    var editorOpen by remember { mutableStateOf(false) }
    var editingId by remember { mutableStateOf("") }
    var editNo by remember { mutableStateOf("") }
    var editName by remember { mutableStateOf("") }
    var editCategory by remember { mutableStateOf("手办") }
    var editEra by remember { mutableStateOf("") }
    var editNote by remember { mutableStateOf("") }
    var editMediaKey by remember { mutableStateOf("") }
    var editPosition by remember { mutableStateOf("0") }
    var editDisplayed by remember { mutableStateOf(true) }

    fun loadGallery() {
        if (!hasAuth) return
        scope.launch {
            loading = true
            errorText = ""
            val res = apiClient.listGallery(100, 0)
            if (res.ok && res.data != null) {
                items = res.data.items
            } else {
                errorText = res.message ?: "加载展柜失败"
            }
            loading = false
        }
    }

    LaunchedEffect(hasAuth) {
        if (hasAuth) loadGallery()
    }

    val imagePicker = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.PickVisualMedia()
    ) { uri ->
        if (uri == null || !hasAuth || uploading) return@rememberLauncherForActivityResult
        scope.launch {
            uploading = true
            errorText = ""
            try {
                val prepared = MediaPipeline.prepareForUpload(context, uri, apiClient)
                val res = apiClient.uploadMedia(prepared.bytes, prepared.filename, prepared.mime, "cat_gallery")
                if (res.ok && res.data != null) {
                    editMediaKey = res.data.item.key
                    onToast("藏品图片已上传")
                } else {
                    errorText = res.message ?: "上传图片失败"
                }
            } catch (err: Exception) {
                errorText = err.message ?: "选择或转码图片失败"
            } finally {
                uploading = false
            }
        }
    }

    fun openCreate() {
        editingId = ""
        editNo = ""
        editName = ""
        editCategory = if (selectedCategory == "全部") "手办" else selectedCategory
        editEra = ""
        editNote = ""
        editMediaKey = ""
        editPosition = items.size.toString()
        editDisplayed = true
        errorText = ""
        editorOpen = true
    }

    fun openEdit(item: GalleryItem) {
        if (editorOpen && editingId == item.id) {
            editorOpen = false
            return
        }
        editingId = item.id
        editNo = item.no
        editName = item.name
        editCategory = item.category
        editEra = item.era.orEmpty()
        editNote = item.note.orEmpty()
        editMediaKey = item.mediaKey.orEmpty()
        editPosition = item.position.toString()
        editDisplayed = item.displayed
        errorText = ""
        editorOpen = true
    }

    fun saveEditor() {
        if (saving || uploading || !hasAuth) return
        val noVal = editNo.trim()
        val nameVal = editName.trim()
        val catVal = editCategory.trim()
        if (noVal.isEmpty() || nameVal.isEmpty() || catVal.isEmpty()) {
            errorText = "请填写编号、名称与分类"
            return
        }
        val pos = editPosition.trim().toIntOrNull()?.coerceIn(0, 9999) ?: 0
        val eraVal = editEra.trim().ifEmpty { null }
        val noteVal = editNote.trim().ifEmpty { null }
        val keyVal = editMediaKey.trim().ifEmpty { null }

        scope.launch {
            saving = true
            errorText = ""
            if (editingId.isEmpty()) {
                val res = apiClient.createGallery(
                    GalleryCreatePayload(noVal, nameVal, catVal, eraVal, noteVal, keyVal, editDisplayed, pos)
                )
                saving = false
                if (res.ok) {
                    editorOpen = false
                    onToast("已添加藏品")
                    onStatsChanged()
                    loadGallery()
                } else {
                    errorText = res.message ?: "创建藏品失败"
                }
            } else {
                val res = apiClient.patchGallery(
                    editingId,
                    GalleryPatchPayload(noVal, nameVal, catVal, eraVal, noteVal, keyVal, editDisplayed, pos)
                )
                saving = false
                if (res.ok) {
                    editorOpen = false
                    onToast("藏品已保存")
                    onStatsChanged()
                    loadGallery()
                } else {
                    errorText = res.message ?: "更新藏品失败"
                }
            }
        }
    }

    val categories = remember(items) {
        val out = LinkedHashSet<String>()
        out.add("全部")
        items.forEach { g -> if (g.category.isNotBlank()) out.add(g.category.trim()) }
        out.toList()
    }

    val filtered = remember(items, selectedCategory) {
        if (selectedCategory == "全部") items else items.filter { it.category == selectedCategory }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(colors.canvas)
            .imePadding()
    ) {
        MyonTopBar(
            title = "展柜管理",
            subtitle = "GALLERY",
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
                    message = "配置凭据后可管理展柜藏品",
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
                    onAction = { loadGallery() }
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
                                text = if (editingId.isEmpty()) "新增藏品" else "编辑藏品",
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
                                FieldLabel("编号")
                                MyonTextField(editNo, { editNo = it }, "如 K-01", maxLength = 20)
                            }
                            Column(modifier = Modifier.width(96.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                FieldLabel("排序")
                                MyonTextField(editPosition, { editPosition = it }, "0", keyboardType = KeyboardType.Number)
                            }
                        }

                        Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                            FieldLabel("名称")
                            MyonTextField(editName, { editName = it }, "藏品名称", maxLength = 120)
                        }

                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.spacedBy(Spacing.x2)
                        ) {
                            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                FieldLabel("分类")
                                MyonTextField(editCategory, { editCategory = it }, "手办 / 小物", maxLength = 40)
                            }
                            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                FieldLabel("年代 / 来源")
                                MyonTextField(editEra, { editEra = it }, "可选", maxLength = 40)
                            }
                        }

                        Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                            FieldLabel("说明")
                            MyonTextField(editNote, { editNote = it }, "展签说明（可选，上限 400 字）", singleLine = false, minLines = 2, maxLength = 400)
                        }

                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.spacedBy(Spacing.x2),
                            verticalAlignment = Alignment.Bottom
                        ) {
                            if (editMediaKey.trim().isNotEmpty()) {
                                AsyncImage(
                                    model = apiClient.mediaUrl(editMediaKey.trim(), 240, 70),
                                    contentDescription = null,
                                    contentScale = ContentScale.Crop,
                                    modifier = Modifier
                                        .size(48.dp)
                                        .clip(RoundedCornerShape(LayoutMetrics.mediaRadius))
                                        .background(colors.surface2)
                                )
                            }
                            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                FieldLabel("图片 Key（R2）")
                                MyonTextField(editMediaKey, { editMediaKey = it }, "gallery/xxx.webp")
                            }
                            MyonTonalButton(
                                label = if (uploading) "上传中" else "选图",
                                compact = true,
                                enabled = !uploading,
                                onClick = {
                                    imagePicker.launch(
                                        PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)
                                    )
                                }
                            )
                        }

                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .heightIn(min = LayoutMetrics.touchTarget),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Text("陈列展示", fontSize = FontScale.body, color = colors.text)
                            Spacer(modifier = Modifier.weight(1f))
                            MyonSwitch(checked = editDisplayed, onCheckedChange = { editDisplayed = it })
                        }

                        MyonPrimaryButton(
                            label = if (saving) "保存中..." else if (editingId.isEmpty()) "创建藏品" else "保存修改",
                            enabled = !saving && !uploading,
                            modifier = Modifier
                                .fillMaxWidth()
                                .height(LayoutMetrics.touchTarget),
                            onClick = { saveEditor() }
                        )
                    }
                }
            }

            if (hasAuth && items.isNotEmpty()) {
                MyonChipRow(
                    items = categories,
                    selectedIndex = categories.indexOf(selectedCategory).coerceAtLeast(0),
                    onSelect = { idx -> selectedCategory = categories.getOrElse(idx) { "全部" } }
                )
            }

            if (loading) {
                LoadingBlock("正在加载展柜...")
            } else if (hasAuth && filtered.isEmpty()) {
                EmptyBlock(
                    title = "展柜暂无藏品",
                    description = "点击右上角「+ 新增」登记第一件展品。",
                    actionLabel = "新增藏品",
                    onAction = { openCreate() }
                )
            } else {
                filtered.forEach { item ->
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(LayoutMetrics.cardRadius))
                            .background(colors.surface1)
                            .clickable { openEdit(item) }
                            .padding(Spacing.x3),
                        horizontalArrangement = Arrangement.spacedBy(Spacing.x3),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        if (!item.mediaKey.isNullOrBlank()) {
                            AsyncImage(
                                model = apiClient.mediaUrl(item.mediaKey.trim(), 240, 70),
                                contentDescription = item.name,
                                contentScale = ContentScale.Crop,
                                modifier = Modifier
                                    .size(64.dp)
                                    .clip(RoundedCornerShape(LayoutMetrics.mediaRadius))
                                    .background(colors.surface2)
                            )
                        } else {
                            Box(
                                modifier = Modifier
                                    .size(64.dp)
                                    .clip(RoundedCornerShape(LayoutMetrics.mediaRadius))
                                    .background(colors.surface2),
                                contentAlignment = Alignment.Center
                            ) {
                                Text(item.no, fontSize = FontScale.micro, color = colors.text3)
                            }
                        }

                        Column(
                            modifier = Modifier.weight(1f),
                            verticalArrangement = Arrangement.spacedBy(4.dp)
                        ) {
                            Row(
                                horizontalArrangement = Arrangement.spacedBy(6.dp),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Text(item.no, fontSize = FontScale.micro, color = colors.pinkText)
                                Text(
                                    text = item.name,
                                    fontSize = FontScale.body,
                                    fontWeight = FontWeight.Medium,
                                    color = colors.text,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                    modifier = Modifier.weight(1f)
                                )
                            }
                            Text(
                                text = "${item.category}${if (!item.era.isNullOrBlank()) " · ${item.era}" else ""} · #${item.position}",
                                fontSize = FontScale.caption,
                                color = colors.text3,
                                maxLines = 1
                            )
                            Row(horizontalArrangement = Arrangement.spacedBy(Spacing.x1)) {
                                MyonTextButton(label = "编辑", onClick = { openEdit(item) })
                                MyonTextButton(
                                    label = if (busyId == item.id) "处理中" else "删除",
                                    danger = true,
                                    enabled = busyId.isEmpty(),
                                    onClick = { pendingDelete = item }
                                )
                            }
                        }

                        Column(
                            horizontalAlignment = Alignment.End,
                            verticalArrangement = Arrangement.spacedBy(4.dp)
                        ) {
                            MyonSwitch(
                                checked = item.displayed,
                                enabled = busyId != item.id && hasAuth,
                                onCheckedChange = { next ->
                                    if (next == item.displayed || busyId.isNotEmpty()) return@MyonSwitch
                                    scope.launch {
                                        busyId = item.id
                                        val res = apiClient.patchGallery(item.id, GalleryPatchPayload(displayed = next))
                                        busyId = ""
                                        if (res.ok && res.data != null) {
                                            items = items.map { g -> if (g.id == item.id) res.data.item else g }
                                            onToast(if (next) "已设为陈列展示" else "已设为暂不展示")
                                            onStatsChanged()
                                        } else {
                                            onToast(res.message ?: "切换状态失败")
                                        }
                                    }
                                }
                            )
                            Text(
                                text = if (item.displayed) "陈列" else "隐藏",
                                fontSize = FontScale.micro,
                                color = if (item.displayed) colors.ok else colors.text3
                            )
                        }
                    }
                }
            }
        }
    }

    pendingDelete?.let { target ->
        MyonConfirmDialog(
            title = "删除藏品",
            message = "确认从展柜删除「${target.name}」（#${target.no}）？",
            confirmLabel = "删除",
            danger = true,
            onDismiss = { pendingDelete = null },
            onConfirm = {
                scope.launch {
                    busyId = target.id
                    val res = apiClient.deleteGallery(target.id)
                    busyId = ""
                    if (res.ok) {
                        if (editingId == target.id) editorOpen = false
                        items = items.filterNot { it.id == target.id }
                        onToast("已删除藏品")
                        onStatsChanged()
                    } else {
                        onToast(res.message ?: "删除失败")
                    }
                }
            }
        )
    }
}
