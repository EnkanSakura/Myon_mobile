package top.myon.myon_mobile.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Text
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.launch
import top.myon.myon_mobile.data.ApiClient
import top.myon.myon_mobile.model.PostItem
import top.myon.myon_mobile.ui.components.*
import top.myon.myon_mobile.ui.theme.FontScale
import top.myon.myon_mobile.ui.theme.LayoutMetrics
import top.myon.myon_mobile.ui.theme.MyonThemeTokens
import top.myon.myon_mobile.ui.theme.Spacing
import top.myon.myon_mobile.util.formatShortDate

private val ARTICLE_STATUS_KEYS = listOf("all", "published", "draft", "archived")
private val ARTICLE_STATUS_LABELS = listOf("全部", "已发布", "草稿", "归档")

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ArticlesScreen(
    apiClient: ApiClient,
    hasAuth: Boolean,
    refreshSignal: Int,
    autoHideNav: Boolean,
    onNavHiddenChange: (Boolean) -> Unit,
    onOpenAuth: () -> Unit,
    onOpenEditor: (PostItem?) -> Unit
) {
    val colors = MyonThemeTokens.colors
    val scope = rememberCoroutineScope()
    val scrollState = rememberScrollState()
    val scrolled by remember { derivedStateOf { scrollState.value > 8 } }
    val nestedScroll = rememberNavAutoHideConnection(autoHideNav, onNavHiddenChange)
    val margin = LayoutMetrics.horizontalMargin(LocalConfiguration.current.screenWidthDp)

    var items by remember { mutableStateOf<List<PostItem>>(emptyList()) }
    var total by remember { mutableIntStateOf(0) }
    var loading by remember { mutableStateOf(false) }
    var errorText by remember { mutableStateOf("") }
    var statusFilter by remember { mutableStateOf("all") }
    var keyword by remember { mutableStateOf("") }

    fun loadPosts() {
        if (!hasAuth) return
        scope.launch {
            loading = true
            errorText = ""
            val res = apiClient.listPosts(50, 0)
            if (res.ok && res.data != null) {
                total = res.data.total
                items = res.data.items
            } else {
                errorText = res.message ?: "加载文章失败"
            }
            loading = false
        }
    }

    LaunchedEffect(hasAuth, refreshSignal) {
        if (hasAuth) {
            loadPosts()
        } else {
            items = emptyList()
            total = 0
        }
    }

    val filtered = remember(items, statusFilter, keyword) {
        val q = keyword.trim().lowercase()
        items.filter { post ->
            (statusFilter == "all" || post.status == statusFilter) &&
                (q.isEmpty() || post.title.lowercase().contains(q) || post.category.lowercase().contains(q))
        }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(colors.canvas)
    ) {
        MyonTopBar(
            title = "内容",
            subtitle = "POSTS $total",
            scrolled = scrolled,
            trailing = {
                MyonPrimaryButton(
                    label = "+ 写文章",
                    compact = true,
                    enabled = hasAuth,
                    onClick = { onOpenEditor(null) }
                )
            }
        )

        PullToRefreshBox(
            isRefreshing = loading && items.isNotEmpty(),
            onRefresh = { loadPosts() },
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
                        message = "请先连接站点凭据以管理文章。",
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
                        onAction = { loadPosts() }
                    )
                }

                MyonSearchField(
                    value = keyword,
                    onValueChange = { keyword = it },
                    placeholder = "搜索已加载文章标题或分类"
                )

                MyonChipRow(
                    items = ARTICLE_STATUS_LABELS,
                    selectedIndex = ARTICLE_STATUS_KEYS.indexOf(statusFilter).coerceAtLeast(0),
                    onSelect = { idx -> statusFilter = ARTICLE_STATUS_KEYS.getOrElse(idx) { "all" } }
                )

                if (loading && items.isEmpty()) {
                    LoadingBlock("正在加载文章...")
                } else if (hasAuth && !loading && filtered.isEmpty()) {
                    EmptyBlock(
                        title = "没有匹配的文章",
                        description = "可尝试切换状态筛选或清空搜索关键词。"
                    )
                } else {
                    Column(verticalArrangement = Arrangement.spacedBy(Spacing.x2)) {
                        filtered.forEach { post ->
                            val statusColor = when (post.status) {
                                "published" -> colors.ok
                                "archived" -> colors.warn
                                else -> colors.text3
                            }
                            val statusLabel = when (post.status) {
                                "published" -> "已发布"
                                "archived" -> "已归档"
                                else -> "草稿"
                            }
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .heightIn(min = 60.dp)
                                    .clip(RoundedCornerShape(LayoutMetrics.cardRadius))
                                    .background(colors.surface1)
                                    .clickable { onOpenEditor(post) }
                                    .padding(horizontal = Spacing.x4, vertical = Spacing.x3),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(Spacing.x3)
                            ) {
                                Column(
                                    modifier = Modifier.weight(1f),
                                    verticalArrangement = Arrangement.spacedBy(4.dp)
                                ) {
                                    Text(
                                        text = post.title,
                                        fontSize = FontScale.body,
                                        fontWeight = FontWeight.Medium,
                                        color = colors.text,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis
                                    )
                                    Text(
                                        text = "${post.category} · ${post.readingMinutes} 分钟 · ${formatShortDate(post.updatedAt)}",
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
                                            .background(statusColor)
                                    )
                                    Text(
                                        text = statusLabel,
                                        fontSize = FontScale.caption,
                                        color = colors.text2
                                    )
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
