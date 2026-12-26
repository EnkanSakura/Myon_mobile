package top.myon.myon_mobile.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Text
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import coil3.compose.AsyncImage
import kotlinx.coroutines.launch
import top.myon.myon_mobile.data.ApiClient
import top.myon.myon_mobile.model.MomentItem
import top.myon.myon_mobile.ui.components.*
import top.myon.myon_mobile.ui.theme.FontScale
import top.myon.myon_mobile.ui.theme.LayoutMetrics
import top.myon.myon_mobile.ui.theme.MyonThemeTokens
import top.myon.myon_mobile.ui.theme.Spacing
import top.myon.myon_mobile.util.formatShortDate

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun MomentsScreen(
    apiClient: ApiClient,
    hasAuth: Boolean,
    refreshSignal: Int,
    autoHideNav: Boolean,
    onNavHiddenChange: (Boolean) -> Unit,
    onOpenCompose: () -> Unit,
    onEditMoment: (MomentItem) -> Unit,
    onOpenAuth: () -> Unit,
    onToast: (String) -> Unit,
    onStatsChanged: () -> Unit
) {
    val colors = MyonThemeTokens.colors
    val scope = rememberCoroutineScope()
    val scrollState = rememberScrollState()
    val scrolled by remember { derivedStateOf { scrollState.value > 8 } }
    val nestedScroll = rememberNavAutoHideConnection(autoHideNav, onNavHiddenChange)
    val margin = LayoutMetrics.horizontalMargin(LocalConfiguration.current.screenWidthDp)

    var items by remember { mutableStateOf<List<MomentItem>>(emptyList()) }
    var total by remember { mutableIntStateOf(0) }
    var loading by remember { mutableStateOf(false) }
    var loadingMore by remember { mutableStateOf(false) }
    var errorText by remember { mutableStateOf("") }
    var selectedCategory by remember { mutableStateOf("全部") }
    var deletingId by remember { mutableStateOf("") }
    var pendingDelete by remember { mutableStateOf<MomentItem?>(null) }

    var previewKeys by remember { mutableStateOf<List<String>>(emptyList()) }
    var previewInitialIndex by remember { mutableIntStateOf(0) }

    fun loadMoments(reset: Boolean) {
        if (!hasAuth) return
        if (!reset && (loadingMore || items.size >= total)) return
        scope.launch {
            if (reset) {
                loading = true
                errorText = ""
            } else {
                loadingMore = true
            }
            val offset = if (reset) 0 else items.size
            val res = apiClient.listMoments(20, offset)
            if (res.ok && res.data != null) {
                total = res.data.total
                items = if (reset) res.data.items else items + res.data.items
            } else {
                errorText = res.message ?: "加载动态失败"
            }
            loading = false
            loadingMore = false
        }
    }

    LaunchedEffect(hasAuth, refreshSignal) {
        if (hasAuth) {
            loadMoments(true)
        } else {
            items = emptyList()
            total = 0
        }
    }

    val categories = remember(items) {
        val out = LinkedHashSet<String>()
        out.add("全部")
        items.forEach { m ->
            val cat = m.category.trim()
            if (cat.isNotEmpty()) out.add(cat)
        }
        out.toList()
    }

    val filteredItems = remember(items, selectedCategory) {
        if (selectedCategory == "全部") items else items.filter { it.category == selectedCategory }
    }

    fun mediaKeysOf(item: MomentItem): List<String> {
        if (item.media.isNotEmpty()) return item.media.map { it.key }
        val mk = item.mediaKey?.trim().orEmpty()
        return if (mk.isNotEmpty()) listOf(mk) else emptyList()
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(colors.canvas)
    ) {
        MyonTopBar(
            title = "动态",
            subtitle = "MOMENTS $total",
            scrolled = scrolled,
            trailing = {
                MyonPrimaryButton(
                    label = "+ 发动态",
                    compact = true,
                    enabled = hasAuth,
                    onClick = onOpenCompose
                )
            }
        )

        PullToRefreshBox(
            isRefreshing = loading && items.isNotEmpty(),
            onRefresh = { loadMoments(true) },
            modifier = Modifier
                .fillMaxSize()
                .nestedScroll(nestedScroll)
        ) {
            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .verticalScroll(scrollState)
                    .padding(horizontal = margin)
                    .padding(top = Spacing.x2, bottom = bottomNavContentPadding()),
                verticalArrangement = Arrangement.spacedBy(Spacing.x3)
            ) {
                if (!hasAuth) {
                    StateNotice(
                        message = "请先连接站点凭据以查看和发布动态。",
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
                        onAction = { loadMoments(true) }
                    )
                }

                if (hasAuth && items.isNotEmpty()) {
                    MyonChipRow(
                        items = categories,
                        selectedIndex = categories.indexOf(selectedCategory).coerceAtLeast(0),
                        onSelect = { idx -> selectedCategory = categories.getOrElse(idx) { "全部" } }
                    )
                }

                if (loading && items.isEmpty()) {
                    LoadingBlock("正在加载动态...")
                } else if (hasAuth && !loading && filteredItems.isEmpty()) {
                    EmptyBlock(
                        title = "暂无动态",
                        description = if (selectedCategory == "全部") "点击右上角发布你的第一条动态。" else "当前已加载的动态中没有该分类。",
                        actionLabel = if (selectedCategory == "全部") "发动态" else "查看全部",
                        onAction = {
                            if (selectedCategory == "全部") onOpenCompose() else selectedCategory = "全部"
                        }
                    )
                } else {
                    filteredItems.forEach { item ->
                        val keys = mediaKeysOf(item)
                        MyonCard {
                            Column(verticalArrangement = Arrangement.spacedBy(Spacing.x3)) {
                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    verticalAlignment = Alignment.CenterVertically,
                                    horizontalArrangement = Arrangement.spacedBy(Spacing.x2)
                                ) {
                                    if (item.pinned) {
                                        Text(
                                            text = "置顶",
                                            fontSize = FontScale.micro,
                                            color = colors.pinkText,
                                            modifier = Modifier
                                                .clip(RoundedCornerShape(LayoutMetrics.badgeRadius))
                                                .background(colors.pinkWash)
                                                .padding(horizontal = 6.dp, vertical = 2.dp)
                                        )
                                    }
                                    Text(item.category, fontSize = FontScale.caption, color = colors.text3)
                                    Text(formatShortDate(item.createdAt), fontSize = FontScale.caption, color = colors.text3)
                                    Text(
                                        text = if (item.visibility == "private") "私密" else "公开",
                                        fontSize = FontScale.caption,
                                        color = if (item.visibility == "private") colors.warn else colors.text3
                                    )
                                    Spacer(modifier = Modifier.weight(1f))
                                    MyonTextButton(label = "编辑", onClick = { onEditMoment(item) })
                                    MyonTextButton(
                                        label = if (deletingId == item.id) "删除中" else "删除",
                                        danger = true,
                                        enabled = deletingId.isEmpty(),
                                        onClick = { pendingDelete = item }
                                    )
                                }

                                Text(
                                    text = item.body,
                                    fontSize = FontScale.body,
                                    lineHeight = 22.sp,
                                    color = colors.text
                                )

                                if (keys.isNotEmpty()) {
                                    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                        keys.chunked(3).forEachIndexed { rowIndex, rowKeys ->
                                            Row(
                                                modifier = Modifier.fillMaxWidth(),
                                                horizontalArrangement = Arrangement.spacedBy(4.dp)
                                            ) {
                                                rowKeys.forEachIndexed { colIndex, key ->
                                                    val absoluteIndex = rowIndex * 3 + colIndex
                                                    AsyncImage(
                                                        model = apiClient.mediaUrl(key, 360, 70),
                                                        contentDescription = null,
                                                        contentScale = ContentScale.Crop,
                                                        modifier = Modifier
                                                            .weight(1f)
                                                            .aspectRatio(1f)
                                                            .clip(RoundedCornerShape(LayoutMetrics.mediaRadius))
                                                            .background(colors.surface2)
                                                            .clickable {
                                                                previewKeys = keys
                                                                previewInitialIndex = absoluteIndex
                                                            }
                                                    )
                                                }
                                                repeat(3 - rowKeys.size) {
                                                    Spacer(modifier = Modifier.weight(1f))
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    if (items.size < total) {
                        MyonTonalButton(
                            label = if (loadingMore) "加载中..." else "加载更多（${items.size}/$total）",
                            enabled = !loadingMore,
                            modifier = Modifier.fillMaxWidth(),
                            onClick = { loadMoments(false) }
                        )
                    }
                }
            }
        }
    }

    pendingDelete?.let { target ->
        MyonConfirmDialog(
            title = "删除动态",
            message = "确认删除这条动态？删除后无法恢复。",
            confirmLabel = "删除",
            danger = true,
            onDismiss = { pendingDelete = null },
            onConfirm = {
                scope.launch {
                    deletingId = target.id
                    val res = apiClient.deleteMoment(target.id)
                    if (res.ok) {
                        items = items.filterNot { it.id == target.id }
                        total = (total - 1).coerceAtLeast(0)
                        onToast("已删除动态")
                        onStatsChanged()
                    } else {
                        onToast(res.message ?: "删除失败")
                    }
                    deletingId = ""
                }
            }
        )
    }

    if (previewKeys.isNotEmpty()) {
        ImageViewerDialog(
            keys = previewKeys,
            initialIndex = previewInitialIndex,
            apiClient = apiClient,
            onDismiss = { previewKeys = emptyList() }
        )
    }
}

@Composable
private fun ImageViewerDialog(
    keys: List<String>,
    initialIndex: Int,
    apiClient: ApiClient,
    onDismiss: () -> Unit
) {
    val pagerState = rememberPagerState(
        initialPage = initialIndex.coerceIn(0, (keys.size - 1).coerceAtLeast(0)),
        pageCount = { keys.size }
    )
    Dialog(
        onDismissRequest = onDismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false)
    ) {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(Color(0xF2100D14))
        ) {
            HorizontalPager(
                state = pagerState,
                modifier = Modifier.fillMaxSize()
            ) { page ->
                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .clickable(onClick = onDismiss),
                    contentAlignment = Alignment.Center
                ) {
                    AsyncImage(
                        model = apiClient.mediaUrl(keys[page], 1600, 85),
                        contentDescription = null,
                        contentScale = ContentScale.Fit,
                        modifier = Modifier.fillMaxSize()
                    )
                }
            }

            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .statusBarsPadding()
                    .padding(horizontal = Spacing.x4, vertical = Spacing.x3),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(
                    text = "${pagerState.currentPage + 1} / ${keys.size}",
                    fontSize = FontScale.bodySm,
                    color = Color(0xFFF7F3EF),
                    modifier = Modifier
                        .clip(RoundedCornerShape(LayoutMetrics.capsuleRadius))
                        .background(Color(0x991E1924))
                        .padding(horizontal = 12.dp, vertical = 6.dp)
                )
                Spacer(modifier = Modifier.weight(1f))
                MyonTonalButton(
                    label = "关闭",
                    compact = true,
                    onClick = onDismiss
                )
            }
        }
    }
}
