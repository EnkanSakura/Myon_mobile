package top.myon.myon_mobile.ui.screens

import android.net.Uri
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
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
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

private val MOMENT_PRESET_CATEGORIES = listOf("日常", "摄影", "碎碎念", "折腾")
private val MOMENT_VIS_LABELS = listOf("公开", "私密")

@Composable
fun ComposeMomentScreen(
    apiClient: ApiClient,
    editingMoment: MomentItem?,
    onBack: () -> Unit,
    onPublished: () -> Unit,
    onToast: (String) -> Unit
) {
    val colors = MyonThemeTokens.colors
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val scrollState = rememberScrollState()
    val scrolled by remember { derivedStateOf { scrollState.value > 8 } }
    val margin = LayoutMetrics.horizontalMargin(LocalConfiguration.current.screenWidthDp)

    var bodyText by remember(editingMoment?.id) { mutableStateOf(editingMoment?.body.orEmpty()) }
    var category by remember(editingMoment?.id) { mutableStateOf(editingMoment?.category?.ifBlank { "日常" } ?: "日常") }
    var visibility by remember(editingMoment?.id) {
        mutableStateOf(MomentVisibility.fromWire(editingMoment?.visibility))
    }
    var pinned by remember(editingMoment?.id) { mutableStateOf(editingMoment?.pinned ?: false) }
    var drafts by remember(editingMoment?.id) {
        val existingKeys = when {
            editingMoment == null -> emptyList()
            editingMoment.media.isNotEmpty() -> editingMoment.media.map { it.key }
            !editingMoment.mediaKey.isNullOrBlank() -> listOf(editingMoment.mediaKey.trim())
            else -> emptyList()
        }
        mutableStateOf(
            existingKeys.mapIndexed { idx, key ->
                MediaPickerDraft(
                    id = "existing_${idx}_$key",
                    uriString = apiClient.mediaUrl(key, 360, 70),
                    displayName = key,
                    uploadedKey = key,
                    status = DraftStatus.DONE,
                    progressText = "已上传"
                )
            }
        )
    }
    var uploading by remember { mutableStateOf(false) }
    var publishing by remember { mutableStateOf(false) }
    var errorText by remember { mutableStateOf("") }

    fun updateDraft(id: String, transform: (MediaPickerDraft) -> MediaPickerDraft) {
        drafts = drafts.map { if (it.id == id) transform(it) else it }
    }

    fun uploadPendingDrafts() {
        scope.launch {
            uploading = true
            errorText = ""
            val snapshot = drafts.toList()
            for (item in snapshot) {
                if (item.status == DraftStatus.DONE) continue
                updateDraft(item.id) { it.copy(status = DraftStatus.UPLOADING, progressText = "转码 WebP 中...", errorText = "") }
                try {
                    val prepared = MediaPipeline.prepareForUpload(context, Uri.parse(item.uriString), apiClient)
                    updateDraft(item.id) {
                        it.copy(
                            status = DraftStatus.UPLOADING,
                            progressText = "上传中（${MediaPipeline.formatBytes(prepared.sizeBytes.toLong())}）"
                        )
                    }
                    val res = apiClient.uploadMedia(prepared.bytes, prepared.filename, prepared.mime, "cat_moments")
                    if (res.ok && res.data != null) {
                        updateDraft(item.id) {
                            it.copy(
                                uploadedKey = res.data.item.key,
                                status = DraftStatus.DONE,
                                progressText = "已上传",
                                errorText = ""
                            )
                        }
                    } else {
                        updateDraft(item.id) {
                            it.copy(
                                status = DraftStatus.ERROR,
                                progressText = "上传失败",
                                errorText = res.message ?: "上传失败"
                            )
                        }
                    }
                } catch (err: Exception) {
                    val msg = err.message ?: "转码失败"
                    updateDraft(item.id) {
                        it.copy(status = DraftStatus.ERROR, progressText = "失败", errorText = msg)
                    }
                }
            }
            uploading = false
        }
    }

    val photoPicker = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.PickMultipleVisualMedia(MOMENT_MEDIA_MAX)
    ) { uris ->
        if (uris.isEmpty()) return@rememberLauncherForActivityResult
        val remain = (MOMENT_MEDIA_MAX - drafts.size).coerceAtLeast(0)
        if (remain <= 0) return@rememberLauncherForActivityResult
        val now = System.currentTimeMillis()
        val added = uris.take(remain).mapIndexed { idx, uri ->
            MediaPickerDraft(
                id = "${now}_$idx",
                uriString = uri.toString(),
                displayName = "image_${idx + 1}.webp",
                status = DraftStatus.PENDING,
                progressText = "待转码"
            )
        }
        drafts = drafts + added
        uploadPendingDrafts()
    }

    val hasFailedDraft = drafts.any { it.status == DraftStatus.ERROR }

    fun publish() {
        if (publishing || uploading) return
        val text = bodyText.trim()
        if (text.isEmpty()) {
            errorText = "请输入动态正文"
            return
        }
        if (category.trim().isEmpty()) {
            errorText = "请填写动态分类"
            return
        }
        if (hasFailedDraft) {
            errorText = "有配图上传失败，请重试或移除失败图片后再发布"
            return
        }
        scope.launch {
            publishing = true
            errorText = ""
            val mediaEntries = drafts.filter { it.uploadedKey.isNotEmpty() }.map { MomentMediaEntry(key = it.uploadedKey) }
            if (editingMoment != null) {
                val res = apiClient.patchMoment(
                    editingMoment.id,
                    MomentPatchPayload(
                        body = text,
                        category = category.trim(),
                        visibility = visibility.wire,
                        pinned = pinned,
                        media = mediaEntries
                    )
                )
                publishing = false
                if (res.ok) {
                    onToast("动态已更新")
                    onPublished()
                } else {
                    errorText = res.message ?: "保存失败，请重试"
                }
            } else {
                val res = apiClient.createMoment(
                    MomentCreatePayload(
                        body = text,
                        category = category.trim(),
                        visibility = visibility.wire,
                        pinned = pinned,
                        media = mediaEntries.ifEmpty { null }
                    )
                )
                publishing = false
                if (res.ok) {
                    onToast("动态已发布")
                    onPublished()
                } else {
                    errorText = res.message ?: "发布失败，草稿已保留"
                }
            }
        }
    }

    val actionLabel = if (editingMoment != null) {
        if (publishing) "保存中" else "保存"
    } else {
        if (publishing) "发布中" else "发布"
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(colors.canvas)
            .imePadding()
    ) {
        MyonTopBar(
            title = if (editingMoment != null) "编辑动态" else "发布动态",
            subtitle = "MOMENT",
            scrolled = scrolled,
            showBack = true,
            onBack = onBack,
            trailing = {
                MyonPrimaryButton(
                    label = actionLabel,
                    compact = true,
                    enabled = !publishing && !uploading,
                    onClick = { publish() }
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
            if (errorText.isNotEmpty()) {
                StateNotice(
                    message = errorText,
                    tone = NoticeTone.ERROR,
                    actionLabel = if (hasFailedDraft) "重试上传" else "",
                    onAction = { uploadPendingDrafts() }
                )
            }

            MyonTextField(
                value = bodyText,
                onValueChange = { bodyText = it },
                placeholder = "写点什么…（上限 2000 字）",
                singleLine = false,
                minLines = 6,
                maxLength = 2000
            )

            // 配图网格
            Column(verticalArrangement = Arrangement.spacedBy(Spacing.x2)) {
                SectionHeading(
                    title = "配图",
                    tag = "已选 ${drafts.size} / $MOMENT_MEDIA_MAX · 自动转 WebP"
                )

                val tiles: List<MediaPickerDraft?> = buildList {
                    addAll(drafts)
                    if (drafts.size < MOMENT_MEDIA_MAX) add(null)
                }
                Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    tiles.chunked(3).forEach { row ->
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            row.forEach { tile ->
                                if (tile != null) {
                                    Box(
                                        modifier = Modifier
                                            .weight(1f)
                                            .aspectRatio(1f)
                                            .clip(RoundedCornerShape(LayoutMetrics.mediaRadius))
                                            .background(colors.surface2)
                                    ) {
                                        AsyncImage(
                                            model = tile.uriString,
                                            contentDescription = tile.displayName,
                                            contentScale = ContentScale.Crop,
                                            modifier = Modifier
                                                .fillMaxSize()
                                                .alpha(if (tile.status == DraftStatus.DONE) 1f else 0.65f)
                                        )
                                        Surface(
                                            onClick = { drafts = drafts.filterNot { it.id == tile.id } },
                                            shape = CircleShape,
                                            color = Color(0xB817131A),
                                            modifier = Modifier
                                                .align(Alignment.TopEnd)
                                                .padding(4.dp)
                                                .size(24.dp)
                                        ) {
                                            Box(contentAlignment = Alignment.Center) {
                                                Text("×", fontSize = 14.sp, color = Color(0xFFF7F3EF))
                                            }
                                        }
                                        if (tile.status != DraftStatus.DONE) {
                                            Text(
                                                text = if (tile.status == DraftStatus.ERROR) "失败" else tile.progressText,
                                                fontSize = FontScale.micro,
                                                color = if (tile.status == DraftStatus.ERROR) colors.danger else Color(0xFFF7F3EF),
                                                textAlign = TextAlign.Center,
                                                modifier = Modifier
                                                    .align(Alignment.BottomCenter)
                                                    .fillMaxWidth()
                                                    .background(Color(0xC217131A))
                                                    .padding(vertical = 3.dp)
                                            )
                                        }
                                    }
                                } else {
                                    Column(
                                        modifier = Modifier
                                            .weight(1f)
                                            .aspectRatio(1f)
                                            .clip(RoundedCornerShape(LayoutMetrics.mediaRadius))
                                            .background(colors.surface1)
                                            .border(BorderStroke(1.dp, colors.hairline), RoundedCornerShape(LayoutMetrics.mediaRadius))
                                            .clickable(enabled = !uploading) {
                                                photoPicker.launch(
                                                    PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)
                                                )
                                            },
                                        horizontalAlignment = Alignment.CenterHorizontally,
                                        verticalArrangement = Arrangement.Center
                                    ) {
                                        Text("+", fontSize = 24.sp, color = colors.text3)
                                        Text("添加图片", fontSize = FontScale.micro, color = colors.text3)
                                    }
                                }
                            }
                            repeat(3 - row.size) {
                                Spacer(modifier = Modifier.weight(1f))
                            }
                        }
                    }
                }
            }

            // 分类与属性
            MyonCard {
                Column(verticalArrangement = Arrangement.spacedBy(Spacing.x3)) {
                    Text("分类", fontSize = FontScale.caption, color = colors.text2)
                    MyonChipRow(
                        items = MOMENT_PRESET_CATEGORIES,
                        selectedIndex = MOMENT_PRESET_CATEGORIES.indexOf(category),
                        onSelect = { idx ->
                            if (idx in MOMENT_PRESET_CATEGORIES.indices) {
                                category = MOMENT_PRESET_CATEGORIES[idx]
                            }
                        }
                    )
                    MyonTextField(
                        value = category,
                        onValueChange = { category = it },
                        placeholder = "自定义分类"
                    )
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .heightIn(min = LayoutMetrics.touchTarget),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text("可见性", fontSize = FontScale.body, color = colors.text)
                        Spacer(modifier = Modifier.weight(1f))
                        MyonSegmentedToggle(
                            options = MOMENT_VIS_LABELS,
                            selectedIndex = if (visibility == MomentVisibility.PRIVATE) 1 else 0,
                            onSelect = { idx ->
                                visibility = if (idx == 1) MomentVisibility.PRIVATE else MomentVisibility.PUBLIC
                            },
                            modifier = Modifier.width(152.dp)
                        )
                    }
                    HorizontalDivider(thickness = 1.dp, color = colors.hairline)
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .heightIn(min = LayoutMetrics.touchTarget),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text("置顶展示", fontSize = FontScale.body, color = colors.text)
                        Spacer(modifier = Modifier.weight(1f))
                        MyonSwitch(checked = pinned, onCheckedChange = { pinned = it })
                    }
                }
            }
        }
    }
}
