package top.myon.myon_mobile.ui.screens

import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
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
import top.myon.myon_mobile.util.splitAliases

@Composable
fun MediaLibraryScreen(
    apiClient: ApiClient,
    onBack: () -> Unit,
    onToast: (String) -> Unit,
    onStatsChanged: () -> Unit
) {
    val colors = MyonThemeTokens.colors
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val scrollState = rememberScrollState()
    val scrolled by remember { derivedStateOf { scrollState.value > 8 } }
    val screenWidth = LocalConfiguration.current.screenWidthDp
    val margin = LayoutMetrics.horizontalMargin(screenWidth)
    val cols = LayoutMetrics.mediaColumns(screenWidth)

    var items by remember { mutableStateOf<List<MediaItem>>(emptyList()) }
    var categories by remember { mutableStateOf<List<MediaCategory>>(emptyList()) }
    var uncategorizedCount by remember { mutableIntStateOf(0) }
    var activeCategory by remember { mutableStateOf(MEDIA_UNCATEGORIZED_ID) }
    var selectedId by remember { mutableStateOf("") }
    var loading by remember { mutableStateOf(false) }
    var uploading by remember { mutableStateOf(false) }
    var errorText by remember { mutableStateOf("") }

    var showMetaEditor by remember { mutableStateOf(false) }
    var editCategoryId by remember { mutableStateOf("") }
    var editAliasesText by remember { mutableStateOf("") }
    var savingMeta by remember { mutableStateOf(false) }
    var showDeleteConfirm by remember { mutableStateOf(false) }

    fun loadMedia(category: String) {
        scope.launch {
            loading = true
            errorText = ""
            activeCategory = category
            val res = apiClient.listMedia(category = category, q = "", sort = "added", limit = 60, offset = 0)
            if (res.ok && res.data != null) {
                items = res.data.items
                categories = res.data.categories
                uncategorizedCount = res.data.uncategorizedCount
                if (selectedId.isNotEmpty() && items.none { it.id == selectedId }) {
                    selectedId = ""
                }
            } else {
                errorText = res.message ?: "加载媒体库失败"
            }
            loading = false
        }
    }

    LaunchedEffect(Unit) {
        loadMedia(MEDIA_UNCATEGORIZED_ID)
    }

    val photoPicker = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.PickMultipleVisualMedia(5)
    ) { uris ->
        if (uris.isEmpty() || uploading) return@rememberLauncherForActivityResult
        scope.launch {
            uploading = true
            var okCount = 0
            val catId = if (activeCategory == MEDIA_UNCATEGORIZED_ID) null else activeCategory
            for (uri in uris) {
                try {
                    val prepared = MediaPipeline.prepareForUpload(context, uri, apiClient)
                    val res = apiClient.uploadMedia(prepared.bytes, prepared.filename, prepared.mime, catId)
                    if (res.ok) {
                        okCount += 1
                    } else {
                        errorText = res.message ?: "部分图片上传失败"
                    }
                } catch (err: Exception) {
                    errorText = err.message ?: "图片转码失败"
                }
            }
            uploading = false
            if (okCount > 0) {
                onToast("已上传 $okCount 张图片")
                onStatsChanged()
                loadMedia(activeCategory)
            }
        }
    }

    val selectedItem = items.firstOrNull { it.id == selectedId }
    val filterChipLabels = remember(uncategorizedCount, categories) {
        listOf("未分类 $uncategorizedCount") + categories.map { "${it.name} ${it.count ?: 0}" }
    }
    val filterSelectedIdx = remember(activeCategory, categories) {
        if (activeCategory == MEDIA_UNCATEGORIZED_ID) 0
        else (categories.indexOfFirst { it.id == activeCategory }.let { if (it >= 0) it + 1 else 0 })
    }

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(colors.canvas)
            .imePadding()
    ) {
        Column(modifier = Modifier.fillMaxSize()) {
            MyonTopBar(
                title = "媒体库",
                subtitle = "MEDIA",
                scrolled = scrolled,
                showBack = true,
                onBack = onBack,
                trailing = {
                    MyonPrimaryButton(
                        label = if (uploading) "上传中" else "+ 上传",
                        compact = true,
                        enabled = !uploading,
                        onClick = {
                            photoPicker.launch(
                                PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)
                            )
                        }
                    )
                }
            )

            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .verticalScroll(scrollState)
                    .padding(horizontal = margin)
                    .padding(top = Spacing.x2, bottom = 112.dp)
                    .navigationBarsPadding(),
                verticalArrangement = Arrangement.spacedBy(Spacing.x3)
            ) {
                if (errorText.isNotEmpty()) {
                    StateNotice(
                        message = errorText,
                        tone = NoticeTone.ERROR,
                        actionLabel = "重试",
                        onAction = { loadMedia(activeCategory) }
                    )
                }

                MyonChipRow(
                    items = filterChipLabels,
                    selectedIndex = filterSelectedIdx,
                    onSelect = { idx ->
                        if (idx == 0) {
                            loadMedia(MEDIA_UNCATEGORIZED_ID)
                        } else if (idx - 1 in categories.indices) {
                            loadMedia(categories[idx - 1].id)
                        }
                    }
                )

                if (loading) {
                    LoadingBlock("正在读取媒体列表...")
                } else if (items.isEmpty()) {
                    EmptyBlock(
                        title = "该分类下暂无媒体",
                        description = "点击右上角上传图片，系统会自动转为 WebP。",
                        actionLabel = "上传图片",
                        onAction = {
                            photoPicker.launch(
                                PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)
                            )
                        }
                    )
                } else {
                    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        items.chunked(cols).forEach { row ->
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.spacedBy(6.dp)
                            ) {
                                row.forEach { item ->
                                    val isSelected = selectedId == item.id
                                    Box(
                                        modifier = Modifier
                                            .weight(1f)
                                            .aspectRatio(1f)
                                            .clip(RoundedCornerShape(LayoutMetrics.mediaRadius))
                                            .background(colors.surface2)
                                            .then(
                                                if (isSelected) Modifier.border(
                                                    2.dp,
                                                    colors.pink,
                                                    RoundedCornerShape(LayoutMetrics.mediaRadius)
                                                ) else Modifier
                                            )
                                            .clickable {
                                                selectedId = if (isSelected) "" else item.id
                                            }
                                    ) {
                                        AsyncImage(
                                            model = apiClient.mediaUrl(item.key, 360, 70),
                                            contentDescription = item.filename,
                                            contentScale = ContentScale.Crop,
                                            modifier = Modifier.fillMaxSize()
                                        )
                                        if (isSelected) {
                                            Box(
                                                modifier = Modifier
                                                    .align(Alignment.TopEnd)
                                                    .padding(6.dp)
                                                    .size(22.dp)
                                                    .clip(CircleShape)
                                                    .background(colors.pink),
                                                contentAlignment = Alignment.Center
                                            ) {
                                                Text(
                                                    text = "✓",
                                                    fontSize = FontScale.caption,
                                                    fontWeight = FontWeight.Bold,
                                                    color = colors.onPink
                                                )
                                            }
                                        }
                                    }
                                }
                                repeat(cols - row.size) {
                                    Spacer(modifier = Modifier.weight(1f))
                                }
                            }
                        }
                    }
                }
            }
        }

        // 选中项浮动胶囊操作条（纯 Material 3 表面，无毛玻璃）
        if (selectedItem != null && !showMetaEditor) {
            Box(
                modifier = Modifier
                    .align(Alignment.BottomCenter)
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .padding(horizontal = Spacing.x3, vertical = Spacing.x3),
                contentAlignment = Alignment.Center
            ) {
                Surface(
                    shape = RoundedCornerShape(LayoutMetrics.capsuleRadius),
                    color = colors.navSurface,
                    border = BorderStroke(1.dp, colors.navBorder),
                    shadowElevation = 6.dp,
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(52.dp)
                ) {
                    Row(
                        modifier = Modifier
                            .fillMaxSize()
                            .padding(start = Spacing.x4, end = Spacing.x2),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text("已选 1 项", fontSize = FontScale.bodySm, color = colors.text)
                        Spacer(modifier = Modifier.weight(1f))
                        MyonTextButton(
                            label = "改分类 / 别名",
                            onClick = {
                                editCategoryId = selectedItem.categoryId.orEmpty()
                                editAliasesText = selectedItem.aliases.joinToString(", ")
                                showMetaEditor = true
                            }
                        )
                        MyonTextButton(
                            label = "删除",
                            danger = true,
                            onClick = { showDeleteConfirm = true }
                        )
                    }
                }
            }
        }

        // 元数据编辑底板
        if (showMetaEditor && selectedItem != null) {
            Surface(
                shape = RoundedCornerShape(topStart = LayoutMetrics.cardRadius, topEnd = LayoutMetrics.cardRadius),
                color = colors.surface1,
                border = BorderStroke(1.dp, colors.hairline),
                shadowElevation = 10.dp,
                modifier = Modifier
                    .align(Alignment.BottomCenter)
                    .fillMaxWidth()
            ) {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .navigationBarsPadding()
                        .padding(Spacing.x4),
                    verticalArrangement = Arrangement.spacedBy(Spacing.x3)
                ) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text("编辑分类与别名", fontSize = FontScale.bodyLg, fontWeight = FontWeight.Medium, color = colors.text)
                        Spacer(modifier = Modifier.weight(1f))
                        MyonTextButton(label = "关闭", onClick = { showMetaEditor = false })
                    }

                    val editLabels = listOf("未分类") + categories.map { it.name }
                    val editIdx = if (editCategoryId.isEmpty()) 0 else {
                        categories.indexOfFirst { it.id == editCategoryId }.let { if (it >= 0) it + 1 else 0 }
                    }
                    MyonChipRow(
                        items = editLabels,
                        selectedIndex = editIdx,
                        onSelect = { idx ->
                            editCategoryId = if (idx == 0) "" else categories.getOrNull(idx - 1)?.id.orEmpty()
                        }
                    )

                    MyonTextField(
                        value = editAliasesText,
                        onValueChange = { editAliasesText = it },
                        placeholder = "别名用逗号分隔（最多 8 个）"
                    )

                    MyonPrimaryButton(
                        label = if (savingMeta) "保存中..." else "保存",
                        enabled = !savingMeta,
                        modifier = Modifier.fillMaxWidth(),
                        onClick = {
                            val aliases = splitAliases(editAliasesText)
                            if (aliases.size > MEDIA_ALIAS_MAX_COUNT) {
                                onToast("别名最多 $MEDIA_ALIAS_MAX_COUNT 个")
                                return@MyonPrimaryButton
                            }
                            scope.launch {
                                savingMeta = true
                                val res = apiClient.updateMediaMeta(
                                    selectedItem.id,
                                    MediaPatchPayload(
                                        categoryId = editCategoryId.ifEmpty { null },
                                        aliases = aliases
                                    )
                                )
                                savingMeta = false
                                if (res.ok) {
                                    showMetaEditor = false
                                    onToast("已更新媒体信息")
                                    loadMedia(activeCategory)
                                } else {
                                    onToast(res.message ?: "更新失败")
                                }
                            }
                        }
                    )
                }
            }
        }
    }

    if (showDeleteConfirm && selectedItem != null) {
        MyonConfirmDialog(
            title = "删除媒体文件",
            message = "将从 R2 与 D1 中永久移除「${selectedItem.filename}」，确认继续？",
            confirmLabel = "删除",
            danger = true,
            onDismiss = { showDeleteConfirm = false },
            onConfirm = {
                scope.launch {
                    val res = apiClient.deleteMedia(selectedItem.id)
                    if (res.ok) {
                        selectedId = ""
                        onToast("已删除媒体")
                        onStatsChanged()
                        loadMedia(activeCategory)
                    } else {
                        onToast(res.message ?: "删除失败")
                    }
                }
            }
        )
    }
}
