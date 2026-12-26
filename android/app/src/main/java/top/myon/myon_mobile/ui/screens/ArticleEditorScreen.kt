package top.myon.myon_mobile.ui.screens

import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.horizontalScroll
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

private val POST_STATUSES = listOf(PostStatus.DRAFT, PostStatus.PUBLISHED, PostStatus.ARCHIVED)
private val ARTICLE_SNIPPETS = listOf("# ", "## ", "### ", "- ", "> ", "**加粗**", "`代码`", "```", "---")
private val SLUG_RE = Regex("^[a-z0-9-]+$")

@Composable
fun ArticleEditorScreen(
    apiClient: ApiClient,
    hasAuth: Boolean,
    editingPost: PostItem?,
    onBack: () -> Unit,
    onSaved: () -> Unit,
    onDeleted: () -> Unit,
    onOpenAuth: () -> Unit,
    onToast: (String) -> Unit
) {
    val colors = MyonThemeTokens.colors
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val scrollState = rememberScrollState()
    val scrolled by remember { derivedStateOf { scrollState.value > 8 } }
    val margin = LayoutMetrics.horizontalMargin(LocalConfiguration.current.screenWidthDp)

    var title by remember(editingPost?.id) { mutableStateOf(editingPost?.title.orEmpty()) }
    var slug by remember(editingPost?.id) { mutableStateOf(editingPost?.slug.orEmpty()) }
    var category by remember(editingPost?.id) { mutableStateOf(editingPost?.category?.ifBlank { "随笔" } ?: "随笔") }
    var status by remember(editingPost?.id) { mutableStateOf(PostStatus.fromWire(editingPost?.status)) }
    var excerpt by remember(editingPost?.id) { mutableStateOf(editingPost?.excerpt.orEmpty()) }
    var coverKey by remember(editingPost?.id) { mutableStateOf(editingPost?.coverKey.orEmpty()) }
    var bodyMd by remember(editingPost?.id) { mutableStateOf(editingPost?.bodyMd.orEmpty()) }
    var previewMode by remember { mutableStateOf(false) }
    var showMeta by remember { mutableStateOf(true) }
    var saving by remember { mutableStateOf(false) }
    var uploading by remember { mutableStateOf(false) }
    var errorText by remember { mutableStateOf("") }
    var showDeleteConfirm by remember { mutableStateOf(false) }

    val coverPicker = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.PickVisualMedia()
    ) { uri ->
        if (uri == null || !hasAuth) return@rememberLauncherForActivityResult
        scope.launch {
            uploading = true
            errorText = ""
            try {
                val prepared = MediaPipeline.prepareForUpload(context, uri, apiClient)
                val res = apiClient.uploadMedia(prepared.bytes, prepared.filename, prepared.mime, "cat_posts")
                if (res.ok && res.data != null) {
                    coverKey = res.data.item.key
                    onToast("封面已上传")
                } else {
                    errorText = res.message ?: "封面上传失败"
                }
            } catch (err: Exception) {
                errorText = err.message ?: "选择或转码封面失败"
            } finally {
                uploading = false
            }
        }
    }

    fun appendSnippet(token: String) {
        if (token == "```") {
            bodyMd += "\n```\n\n```\n"
            return
        }
        bodyMd = if (bodyMd.isNotEmpty() && !bodyMd.endsWith("\n")) "$bodyMd\n$token" else "$bodyMd$token"
    }

    fun savePost() {
        if (saving || uploading || !hasAuth) return
        val cleanTitle = title.trim()
        val cleanSlug = slug.trim().lowercase()
        val cleanCategory = category.trim()
        if (cleanTitle.isEmpty()) {
            errorText = "请填写文章标题"
            return
        }
        if (!SLUG_RE.matches(cleanSlug)) {
            errorText = "slug 仅支持小写字母、数字和连字符"
            return
        }
        if (cleanCategory.isEmpty()) {
            errorText = "请填写文章分类"
            return
        }

        scope.launch {
            saving = true
            errorText = ""
            val cleanCover = coverKey.trim().ifEmpty { null }
            if (editingPost == null) {
                val res = apiClient.createPost(
                    PostCreatePayload(
                        slug = cleanSlug,
                        title = cleanTitle,
                        excerpt = excerpt,
                        bodyMd = bodyMd,
                        status = status.wire,
                        category = cleanCategory,
                        coverKey = cleanCover
                    )
                )
                saving = false
                if (res.ok) {
                    onToast("文章已创建")
                    onSaved()
                } else {
                    errorText = res.message ?: "创建文章失败"
                }
            } else {
                val res = apiClient.patchPost(
                    editingPost.id,
                    PostPatchPayload(
                        slug = cleanSlug,
                        title = cleanTitle,
                        excerpt = excerpt,
                        bodyMd = bodyMd,
                        status = status.wire,
                        category = cleanCategory,
                        coverKey = cleanCover
                    )
                )
                saving = false
                if (res.ok) {
                    onToast("文章已保存")
                    onSaved()
                } else {
                    errorText = res.message ?: "保存文章失败"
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
            title = if (editingPost != null) "编辑文章" else "写文章",
            subtitle = "MARKDOWN",
            scrolled = scrolled,
            showBack = true,
            onBack = onBack,
            trailing = {
                MyonPrimaryButton(
                    label = if (saving) "保存中" else "保存",
                    compact = true,
                    enabled = hasAuth && !saving && !uploading,
                    onClick = { savePost() }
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
                    message = "配置凭据后可保存文章",
                    tone = NoticeTone.WARN,
                    actionLabel = "去连接",
                    onAction = onOpenAuth
                )
            }
            if (errorText.isNotEmpty()) {
                StateNotice(message = errorText, tone = NoticeTone.ERROR)
            }

            // 基础元数据（可折叠）
            MyonCard {
                Column(verticalArrangement = Arrangement.spacedBy(Spacing.x3)) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text("文章信息", fontSize = FontScale.bodySm, fontWeight = FontWeight.Medium, color = colors.text)
                        Spacer(modifier = Modifier.weight(1f))
                        MyonTextButton(
                            label = if (showMeta) "收起" else "展开",
                            onClick = { showMeta = !showMeta }
                        )
                    }

                    if (showMeta) {
                        MyonTextField(
                            value = title,
                            onValueChange = { title = it },
                            placeholder = "文章标题",
                            maxLength = 200
                        )
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.spacedBy(Spacing.x2)
                        ) {
                            MyonTextField(
                                value = slug,
                                onValueChange = { slug = it },
                                placeholder = "slug（英文/数字/-）",
                                maxLength = 120,
                                modifier = Modifier.weight(1f)
                            )
                            MyonTextField(
                                value = category,
                                onValueChange = { category = it },
                                placeholder = "分类",
                                maxLength = 40,
                                modifier = Modifier.width(108.dp)
                            )
                        }

                        MyonSegmentedToggle(
                            options = POST_STATUSES.map { it.label },
                            selectedIndex = POST_STATUSES.indexOf(status).coerceAtLeast(0),
                            onSelect = { idx -> status = POST_STATUSES.getOrElse(idx) { PostStatus.DRAFT } },
                            modifier = Modifier.fillMaxWidth()
                        )

                        MyonTextField(
                            value = excerpt,
                            onValueChange = { excerpt = it },
                            placeholder = "摘要（可选，上限 400 字）",
                            singleLine = false,
                            minLines = 2,
                            maxLength = 400
                        )

                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.spacedBy(Spacing.x2),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            if (coverKey.trim().isNotEmpty()) {
                                AsyncImage(
                                    model = apiClient.mediaUrl(coverKey.trim(), 240, 70),
                                    contentDescription = "封面",
                                    contentScale = ContentScale.Crop,
                                    modifier = Modifier
                                        .size(44.dp)
                                        .clip(RoundedCornerShape(LayoutMetrics.mediaRadius))
                                        .background(colors.surface2)
                                )
                            }
                            MyonTextField(
                                value = coverKey,
                                onValueChange = { coverKey = it },
                                placeholder = "封面图 R2 Key（可选）",
                                modifier = Modifier.weight(1f)
                            )
                            MyonTonalButton(
                                label = if (uploading) "上传中" else "选封面",
                                compact = true,
                                enabled = !uploading && hasAuth,
                                onClick = {
                                    coverPicker.launch(
                                        PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)
                                    )
                                }
                            )
                        }
                    }
                }
            }

            // 编辑 / 预览切换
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
                Text("${bodyMd.length} 字", fontSize = FontScale.micro, color = colors.text3)
            }

            if (!previewMode) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    ARTICLE_SNIPPETS.forEach { token ->
                        MyonTonalButton(
                            label = token.trim(),
                            compact = true,
                            onClick = { appendSnippet(token) }
                        )
                    }
                }
                MyonTextField(
                    value = bodyMd,
                    onValueChange = { bodyMd = it },
                    placeholder = "输入 Markdown 正文...",
                    singleLine = false,
                    minLines = 14
                )
            } else {
                MarkdownPreview(source = bodyMd, apiClient = apiClient)
            }

            if (editingPost != null) {
                MyonTonalButton(
                    label = "删除文章",
                    danger = true,
                    enabled = !saving && hasAuth,
                    modifier = Modifier.fillMaxWidth(),
                    onClick = { showDeleteConfirm = true }
                )
            }
        }
    }

    if (showDeleteConfirm && editingPost != null) {
        MyonConfirmDialog(
            title = "删除文章",
            message = "确认删除「${editingPost.title}」？删除后无法恢复。",
            confirmLabel = "删除",
            danger = true,
            onDismiss = { showDeleteConfirm = false },
            onConfirm = {
                scope.launch {
                    saving = true
                    val res = apiClient.deletePost(editingPost.id)
                    saving = false
                    if (res.ok) {
                        onToast("已删除文章")
                        onDeleted()
                    } else {
                        errorText = res.message ?: "删除文章失败"
                    }
                }
            }
        )
    }
}
