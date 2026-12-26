package top.myon.myon_mobile.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import top.myon.myon_mobile.data.ApiClient
import top.myon.myon_mobile.model.*
import top.myon.myon_mobile.ui.components.*
import top.myon.myon_mobile.ui.theme.FontScale
import top.myon.myon_mobile.ui.theme.LayoutMetrics
import top.myon.myon_mobile.ui.theme.MyonThemeTokens
import top.myon.myon_mobile.ui.theme.Spacing
import top.myon.myon_mobile.util.formatNowTime
import kotlin.math.ceil

private val BANGUMI_ALL_TYPES = listOf("anime", "book", "music", "game", "real")
private val BANGUMI_ALL_SCOPES = listOf("overview", "anime", "book", "music", "game", "real")
private val BANGUMI_SUB_TABS = listOf("同步", "推荐", "排行", "类别")

private fun bangumiTypeLabel(t: String): String = when (t) {
    "overview" -> "总览"
    "anime" -> "动画"
    "book" -> "书籍"
    "music" -> "音乐"
    "game" -> "游戏"
    else -> "三次元"
}

@Composable
fun BangumiScreen(
    apiClient: ApiClient,
    stats: SiteStats?,
    hasAuth: Boolean,
    autoHideNav: Boolean,
    onNavHiddenChange: (Boolean) -> Unit,
    onRefreshStats: () -> Unit,
    onOpenAuth: () -> Unit,
    onToast: (String) -> Unit
) {
    val colors = MyonThemeTokens.colors
    val scope = rememberCoroutineScope()
    val pagerState = rememberPagerState(initialPage = 0, pageCount = { BANGUMI_SUB_TABS.size })
    val nestedScroll = rememberNavAutoHideConnection(autoHideNav, onNavHiddenChange)
    val margin = LayoutMetrics.horizontalMargin(LocalConfiguration.current.screenWidthDp)

    // 同步态
    var syncing by remember { mutableStateOf(false) }
    var cancelRequested by remember { mutableStateOf(false) }
    var phaseLabel by remember { mutableStateOf("空闲") }
    var collectionsDone by remember { mutableStateOf(false) }
    var metadataTotal by remember { mutableIntStateOf(0) }
    var metadataProcessed by remember { mutableIntStateOf(0) }
    var rateLimited by remember { mutableStateOf(false) }
    var errorText by remember { mutableStateOf("") }
    var logs by remember { mutableStateOf<List<SyncLogEntry>>(emptyList()) }

    // 策展公共数据
    var curationLoading by remember { mutableStateOf(false) }
    var curationSaving by remember { mutableStateOf(false) }
    var shows by remember { mutableStateOf<List<BangumiShow>>(emptyList()) }
    var curationLoaded by remember { mutableStateOf(false) }

    // 推荐态
    var featuredScope by remember { mutableStateOf("overview") }
    var featuredOverview by remember { mutableStateOf<List<BangumiShow>>(emptyList()) }
    var featAnime by remember { mutableStateOf<List<BangumiShow>>(emptyList()) }
    var featBook by remember { mutableStateOf<List<BangumiShow>>(emptyList()) }
    var featMusic by remember { mutableStateOf<List<BangumiShow>>(emptyList()) }
    var featGame by remember { mutableStateOf<List<BangumiShow>>(emptyList()) }
    var featReal by remember { mutableStateOf<List<BangumiShow>>(emptyList()) }
    var featuredPickerOpen by remember { mutableStateOf(false) }
    var featuredSearch by remember { mutableStateOf("") }

    // 排行态
    var rankType by remember { mutableStateOf("book") }
    var rankTiers by remember { mutableStateOf<List<BangumiRankTier>>(emptyList()) }
    var rankResp by remember { mutableStateOf<BangumiRankingResponse?>(null) }
    var newTierName by remember { mutableStateOf("") }
    var rankPickerTierId by remember { mutableStateOf("") }
    var rankPickerBoundary by remember { mutableStateOf(false) }
    var rankSearch by remember { mutableStateOf("") }

    // 类别态
    var categories by remember {
        mutableStateOf(
            BANGUMI_ALL_TYPES.map { BangumiCategoryConfigItem(type = it, visible = true) }
        )
    }

    fun pushLog(title: String, detail: String, isError: Boolean = false) {
        val entry = SyncLogEntry(
            id = "${System.currentTimeMillis()}_${logs.size}",
            title = title,
            detail = detail,
            timeText = formatNowTime(),
            isError = isError
        )
        logs = (listOf(entry) + logs).take(24)
    }

    fun ensureCurationLoaded(force: Boolean = false) {
        if (curationLoaded && !force) return
        scope.launch {
            curationLoading = true
            errorText = ""
            val catRes = apiClient.getBangumiCategories()
            if (catRes.ok && catRes.data != null) {
                categories = catRes.data.categories
                val firstVisible = categories.firstOrNull { it.visible }
                if (firstVisible != null) rankType = firstVisible.type
            }
            val featRes = apiClient.getBangumiFeatured()
            if (featRes.ok && featRes.data != null) {
                featuredOverview = featRes.data.overview
                featAnime = featRes.data.byType.anime
                featBook = featRes.data.byType.book
                featMusic = featRes.data.byType.music
                featGame = featRes.data.byType.game
                featReal = featRes.data.byType.real
            }
            val rankRes = apiClient.getBangumiRanking()
            if (rankRes.ok && rankRes.data != null) {
                rankResp = rankRes.data
                rankTiers = rankRes.data.tiers
            }
            val list1 = apiClient.listBangumi(null, 100, 0)
            if (list1.ok && list1.data != null) {
                var all = list1.data.items
                if (list1.data.total > 100) {
                    val list2 = apiClient.listBangumi(null, 100, 100)
                    if (list2.ok && list2.data != null) {
                        all = all + list2.data.items
                    }
                }
                shows = all
            } else if (!list1.ok) {
                errorText = list1.message ?: "读取追番列表失败"
            }
            curationLoaded = true
            curationLoading = false
        }
    }

    LaunchedEffect(pagerState.currentPage) {
        errorText = ""
        if (pagerState.currentPage != 0) {
            ensureCurationLoaded(false)
        }
    }

    fun runCollectionsOnly() {
        if (syncing || !hasAuth) return
        scope.launch {
            syncing = true
            errorText = ""
            rateLimited = false
            phaseLabel = "拉取收藏中"
            val res = apiClient.syncBangumi(BangumiSyncPhase.COLLECTIONS)
            if (res.ok && res.data != null && res.data.ok) {
                collectionsDone = true
                metadataTotal = res.data.metadataTotal ?: 0
                metadataProcessed = 0
                if (res.data.reason == "not_configured") {
                    phaseLabel = "未配置凭据"
                    pushLog("已跳过同步", "Worker 未配置 BANGUMI_ACCESS_TOKEN / BANGUMI_USERNAME", true)
                } else {
                    phaseLabel = "收藏同步完成"
                    pushLog("collections 同步完成", "共处理 ${res.data.synced} 条，待补全详情 $metadataTotal 条")
                }
                onRefreshStats()
                curationLoaded = false
            } else {
                val msg = res.message ?: res.reason?.let { "上游错误（$it）" } ?: "收藏同步失败"
                errorText = msg
                phaseLabel = res.reason ?: "同步失败"
                pushLog("collections 失败（HTTP ${res.status}）", msg, true)
            }
            syncing = false
        }
    }

    fun runFullPhasedSync() {
        if (syncing || !hasAuth) return
        scope.launch {
            syncing = true
            cancelRequested = false
            errorText = ""
            rateLimited = false
            collectionsDone = false
            metadataProcessed = 0
            phaseLabel = "阶段 1：收藏同步"

            val colRes = apiClient.syncBangumi(BangumiSyncPhase.COLLECTIONS)
            if (!colRes.ok || colRes.data == null || !colRes.data.ok) {
                val msg = colRes.message ?: colRes.reason?.let { "上游错误（$it）" } ?: "收藏同步失败"
                errorText = msg
                phaseLabel = colRes.reason ?: "同步失败"
                pushLog("collections 失败（HTTP ${colRes.status}）", msg, true)
                syncing = false
                return@launch
            }

            if (colRes.data.reason == "not_configured") {
                errorText = "Worker 未配置 BANGUMI_ACCESS_TOKEN 或 BANGUMI_USERNAME"
                phaseLabel = "未配置"
                pushLog("已跳过同步", errorText, true)
                syncing = false
                return@launch
            }

            collectionsDone = true
            metadataTotal = colRes.data.metadataTotal ?: 0
            pushLog("collections 全量拉取成功", "共 ${colRes.data.synced} 条 · 待补全 $metadataTotal 条")
            onRefreshStats()

            var cursor: String? = null
            var batch = 0
            var retries = 0
            phaseLabel = "阶段 2：详情补全"
            val maxBatches = maxOf(20, ceil(metadataTotal / 8.0).toInt() + 10)
            while (!cancelRequested && batch < maxBatches) {
                batch += 1
                val metaRes = apiClient.syncBangumi(BangumiSyncPhase.METADATA, cursor, 15)
                if (!metaRes.ok || metaRes.data == null || !metaRes.data.ok) {
                    val msg = metaRes.message ?: "第 $batch 批详情补全失败"
                    errorText = msg
                    pushLog("metadata #$batch 失败（HTTP ${metaRes.status}）", msg, true)
                    break
                }
                val d = metaRes.data
                metadataProcessed += d.metadataProcessed ?: 0
                rateLimited = d.rateLimited == true
                pushLog(
                    "metadata #$batch 完成",
                    "补全 ${d.metadataEnriched ?: 0} 条 · 剩余 ${d.metadataRemaining ?: 0} 条${if (d.rateLimited == true) "（限流）" else ""}"
                )
                if (d.rateLimited == true) {
                    if (retries < 2 && (d.metadataRemaining ?: 0) > 0) {
                        retries += 1
                        cursor = d.nextCursor ?: cursor
                        phaseLabel = "限流退避 ($retries/2)"
                        delay(1500)
                        continue
                    }
                    phaseLabel = "触发限流，已暂停"
                    break
                }
                retries = 0
                if (d.nextCursor.isNullOrBlank() || (d.metadataRemaining ?: 0) == 0 || d.nextCursor == cursor) {
                    phaseLabel = "全部完成"
                    break
                }
                cursor = d.nextCursor
            }
            if (cancelRequested) phaseLabel = "已手动停止"
            onRefreshStats()
            curationLoaded = false
            syncing = false
        }
    }

    fun currentFeatured(): List<BangumiShow> = when (featuredScope) {
        "overview" -> featuredOverview
        "anime" -> featAnime
        "book" -> featBook
        "music" -> featMusic
        "game" -> featGame
        else -> featReal
    }

    fun setCurrentFeatured(list: List<BangumiShow>) {
        when (featuredScope) {
            "overview" -> featuredOverview = list
            "anime" -> featAnime = list
            "book" -> featBook = list
            "music" -> featMusic = list
            "game" -> featGame = list
            else -> featReal = list
        }
    }

    fun groupsForType(t: String): List<BangumiRankTierGroup> {
        val resp = rankResp ?: return emptyList()
        return when (t) {
            "anime" -> resp.byType.anime
            "book" -> resp.byType.book
            "music" -> resp.byType.music
            "game" -> resp.byType.game
            else -> resp.byType.real
        }
    }

    fun setGroupsForType(t: String, groups: List<BangumiRankTierGroup>) {
        val resp = rankResp ?: return
        rankResp = resp.copy(
            tiers = rankTiers,
            byType = resp.byType.copy(
                anime = if (t == "anime") groups else resp.byType.anime,
                book = if (t == "book") groups else resp.byType.book,
                music = if (t == "music") groups else resp.byType.music,
                game = if (t == "game") groups else resp.byType.game,
                real = if (t == "real") groups else resp.byType.real
            )
        )
    }

    fun rebuildRankWithTiers(newTiers: List<BangumiRankTier>) {
        val normalized = newTiers.mapIndexed { idx, tier -> tier.copy(position = idx) }
        fun mapFor(t: String): List<BangumiRankTierGroup> {
            val oldGroups = groupsForType(t)
            return normalized.mapIndexed { idx, tier ->
                val hit = oldGroups.firstOrNull { it.tier.id == tier.id }
                BangumiRankTierGroup(
                    tier = tier,
                    items = hit?.items.orEmpty(),
                    boundaryItems = if (hit != null && idx < normalized.size - 1) hit.boundaryItems else emptyList()
                )
            }
        }
        rankTiers = normalized
        rankResp = BangumiRankingResponse(
            tiers = normalized,
            byType = BangumiRankingByType(
                anime = mapFor("anime"),
                book = mapFor("book"),
                music = mapFor("music"),
                game = mapFor("game"),
                real = mapFor("real")
            )
        )
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(colors.canvas)
    ) {
        MyonTopBar(
            title = "追番",
            subtitle = "BANGUMI",
            scrolled = false,
            trailing = {
                Text("BGM", fontSize = FontScale.micro, color = colors.text3)
            }
        )

        PrimaryTabRow(
            selectedTabIndex = pagerState.currentPage,
            containerColor = colors.canvas,
            contentColor = colors.pinkText,
            divider = { HorizontalDivider(thickness = 1.dp, color = colors.hairline) }
        ) {
            BANGUMI_SUB_TABS.forEachIndexed { idx, title ->
                val active = pagerState.currentPage == idx
                Tab(
                    selected = active,
                    onClick = { scope.launch { pagerState.animateScrollToPage(idx) } },
                    text = {
                        Text(
                            text = title,
                            fontSize = FontScale.body,
                            fontWeight = if (active) FontWeight.Bold else FontWeight.Normal,
                            color = if (active) colors.pinkText else colors.text2
                        )
                    }
                )
            }
        }

        HorizontalPager(
            state = pagerState,
            modifier = Modifier
                .fillMaxSize()
                .nestedScroll(nestedScroll)
        ) { page ->
            val pageScroll = rememberScrollState()
            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .verticalScroll(pageScroll)
                    .padding(horizontal = margin)
                    .padding(top = Spacing.x3, bottom = bottomNavContentPadding()),
                verticalArrangement = Arrangement.spacedBy(Spacing.x3)
            ) {
                if (!hasAuth) {
                    StateNotice(
                        message = "配置凭据后可触发同步与保存策展",
                        tone = NoticeTone.WARN,
                        actionLabel = "去连接",
                        onAction = onOpenAuth
                    )
                }
                if (errorText.isNotEmpty()) {
                    StateNotice(message = errorText, tone = NoticeTone.ERROR)
                }

                when (page) {
                    0 -> {
                        // 五类统计
                        val bt = stats?.bangumi?.byType
                        val cells = listOf(
                            "动画" to (bt?.anime?.total ?: 0),
                            "书籍" to (bt?.book?.total ?: 0),
                            "音乐" to (bt?.music?.total ?: 0),
                            "游戏" to (bt?.game?.total ?: 0),
                            "三次元" to (bt?.real?.total ?: 0)
                        )
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            cells.forEach { (label, count) ->
                                Column(
                                    modifier = Modifier
                                        .weight(1f)
                                        .clip(RoundedCornerShape(LayoutMetrics.controlRadius))
                                        .background(colors.surface1)
                                        .padding(vertical = Spacing.x3, horizontal = 4.dp),
                                    horizontalAlignment = Alignment.CenterHorizontally,
                                    verticalArrangement = Arrangement.spacedBy(4.dp)
                                ) {
                                    Text(
                                        text = "$count",
                                        style = TextStyle(
                                            fontSize = FontScale.title,
                                            fontWeight = FontWeight.Medium,
                                            color = colors.text,
                                            fontFeatureSettings = "tnum"
                                        )
                                    )
                                    Text(label, fontSize = FontScale.micro, color = colors.text3)
                                }
                            }
                        }

                        // 分阶段同步卡片
                        MyonCard {
                            Column(verticalArrangement = Arrangement.spacedBy(Spacing.x3)) {
                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    horizontalArrangement = Arrangement.spacedBy(Spacing.x2),
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    Row(
                                        modifier = Modifier
                                            .weight(1f)
                                            .clip(RoundedCornerShape(LayoutMetrics.controlRadius))
                                            .background(colors.surface2)
                                            .padding(horizontal = Spacing.x3, vertical = Spacing.x2),
                                        verticalAlignment = Alignment.CenterVertically
                                    ) {
                                        Text("1. 收藏同步", fontSize = FontScale.caption, color = colors.text)
                                        Spacer(modifier = Modifier.weight(1f))
                                        Text(
                                            text = if (collectionsDone) "完成" else "待执行",
                                            fontSize = FontScale.micro,
                                            color = if (collectionsDone) colors.ok else colors.text3
                                        )
                                    }
                                    Text("›", fontSize = FontScale.caption, color = colors.text3)
                                    Row(
                                        modifier = Modifier
                                            .weight(1f)
                                            .clip(RoundedCornerShape(LayoutMetrics.controlRadius))
                                            .background(colors.surface2)
                                            .padding(horizontal = Spacing.x3, vertical = Spacing.x2),
                                        verticalAlignment = Alignment.CenterVertically
                                    ) {
                                        Text("2. 详情补全", fontSize = FontScale.caption, color = colors.text)
                                        Spacer(modifier = Modifier.weight(1f))
                                        Text(
                                            text = phaseLabel,
                                            fontSize = FontScale.micro,
                                            color = if (rateLimited) colors.warn else colors.text3,
                                            maxLines = 1,
                                            overflow = TextOverflow.Ellipsis
                                        )
                                    }
                                }

                                val progress = if (metadataTotal <= 0) {
                                    if (collectionsDone) 1f else 0f
                                } else {
                                    (metadataProcessed.toFloat() / metadataTotal.toFloat()).coerceIn(0f, 1f)
                                }
                                Row(modifier = Modifier.fillMaxWidth()) {
                                    Text("游标分批刷新 infobox / 制作人员", fontSize = FontScale.caption, color = colors.text3)
                                    Spacer(modifier = Modifier.weight(1f))
                                    Text("$metadataProcessed / $metadataTotal", fontSize = FontScale.micro, color = colors.text3)
                                }
                                LinearProgressIndicator(
                                    progress = { progress },
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .height(6.dp)
                                        .clip(RoundedCornerShape(3.dp)),
                                    color = colors.pink,
                                    trackColor = colors.barMuted
                                )
                                Text(
                                    text = if (rateLimited) "上游触发 429 限流，自动退避重试最多 2 次" else "单批上限 15 条 · 遇到 502 会直接展示真实 reason 原因",
                                    fontSize = FontScale.micro,
                                    color = if (rateLimited) colors.warn else colors.text3
                                )

                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    horizontalArrangement = Arrangement.spacedBy(Spacing.x2)
                                ) {
                                    if (syncing) {
                                        MyonTonalButton(
                                            label = "停止同步",
                                            modifier = Modifier.weight(1f),
                                            enabled = hasAuth,
                                            onClick = { cancelRequested = true }
                                        )
                                    } else {
                                        MyonPrimaryButton(
                                            label = "开始分阶段同步",
                                            modifier = Modifier.weight(1f),
                                            enabled = hasAuth,
                                            onClick = { runFullPhasedSync() }
                                        )
                                    }
                                    MyonTonalButton(
                                        label = "仅拉收藏",
                                        modifier = Modifier.weight(1f),
                                        enabled = hasAuth && !syncing,
                                        onClick = { runCollectionsOnly() }
                                    )
                                }
                            }
                        }

                        // 同步日志
                        SectionHeading(title = "本次同步记录", tag = "LOG")
                        if (logs.isEmpty()) {
                            Text(
                                text = "触发同步后，批次日志会显示在此处。",
                                fontSize = FontScale.caption,
                                color = colors.text3,
                                modifier = Modifier.padding(vertical = Spacing.x3)
                            )
                        } else {
                            MyonCard(padding = 0.dp) {
                                logs.forEachIndexed { idx, entry ->
                                    Row(
                                        modifier = Modifier
                                            .fillMaxWidth()
                                            .padding(horizontal = Spacing.x4, vertical = Spacing.x3),
                                        verticalAlignment = Alignment.CenterVertically
                                    ) {
                                        Column(
                                            modifier = Modifier.weight(1f),
                                            verticalArrangement = Arrangement.spacedBy(2.dp)
                                        ) {
                                            Text(
                                                text = entry.title,
                                                fontSize = FontScale.body,
                                                color = if (entry.isError) colors.danger else colors.text
                                            )
                                            Text(entry.detail, fontSize = FontScale.caption, color = colors.text3)
                                        }
                                        Text(entry.timeText, fontSize = FontScale.micro, color = colors.text3)
                                    }
                                    if (idx < logs.lastIndex) {
                                        HorizontalDivider(thickness = 1.dp, color = colors.hairline)
                                    }
                                }
                            }
                        }
                    }

                    1 -> {
                        if (curationLoading) {
                            LoadingBlock("正在加载追番策展数据...")
                        } else {
                            val currentList = currentFeatured()
                            MyonChipRow(
                                items = BANGUMI_ALL_SCOPES.map { bangumiTypeLabel(it) },
                                selectedIndex = BANGUMI_ALL_SCOPES.indexOf(featuredScope).coerceAtLeast(0),
                                onSelect = { idx ->
                                    featuredScope = BANGUMI_ALL_SCOPES.getOrElse(idx) { "overview" }
                                    featuredPickerOpen = false
                                }
                            )

                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Text(
                                    text = "当前已选 ${currentList.size} / $BANGUMI_FEATURED_MAX",
                                    fontSize = FontScale.caption,
                                    color = colors.text3
                                )
                                Spacer(modifier = Modifier.weight(1f))
                                MyonTonalButton(
                                    label = if (featuredPickerOpen) "收起选择" else "+ 添加作品",
                                    compact = true,
                                    onClick = { featuredPickerOpen = !featuredPickerOpen }
                                )
                            }

                            if (featuredScope == "overview") {
                                Text(
                                    text = "总览推荐只能从各分类已推荐的作品中选取。",
                                    fontSize = FontScale.micro,
                                    color = colors.text3
                                )
                            }

                            if (featuredPickerOpen) {
                                val currentIds = currentList.map { it.id }.toSet()
                                val q = featuredSearch.trim().lowercase()
                                val pool = if (featuredScope == "overview") {
                                    featAnime + featBook + featMusic + featGame + featReal
                                } else {
                                    shows.filter { it.subjectType == featuredScope }
                                }
                                val candidates = pool.filter { s ->
                                    !currentIds.contains(s.id) &&
                                        (q.isEmpty() || s.title.lowercase().contains(q) || (s.originalTitle?.lowercase()?.contains(q) == true))
                                }.take(30)

                                MyonCard(padding = Spacing.x3) {
                                    Column(verticalArrangement = Arrangement.spacedBy(Spacing.x2)) {
                                        MyonSearchField(
                                            value = featuredSearch,
                                            onValueChange = { featuredSearch = it },
                                            placeholder = "搜索候选作品"
                                        )
                                        if (candidates.isEmpty()) {
                                            Text(
                                                text = if (featuredScope == "overview") "暂无可选，请先在其他分类添加推荐" else "没有匹配的候选作品",
                                                fontSize = FontScale.caption,
                                                color = colors.text3,
                                                modifier = Modifier.padding(vertical = Spacing.x2)
                                            )
                                        } else {
                                            candidates.forEach { show ->
                                                Row(
                                                    modifier = Modifier.fillMaxWidth(),
                                                    verticalAlignment = Alignment.CenterVertically
                                                ) {
                                                    Text(
                                                        text = show.title,
                                                        fontSize = FontScale.bodySm,
                                                        color = colors.text,
                                                        maxLines = 1,
                                                        overflow = TextOverflow.Ellipsis,
                                                        modifier = Modifier.weight(1f)
                                                    )
                                                    MyonTextButton(
                                                        label = "+ 加入",
                                                        onClick = {
                                                            val cur = currentFeatured()
                                                            if (cur.size >= BANGUMI_FEATURED_MAX) {
                                                                onToast("每栏最多推荐 $BANGUMI_FEATURED_MAX 部")
                                                            } else if (cur.none { it.id == show.id }) {
                                                                setCurrentFeatured(cur + show)
                                                            }
                                                        }
                                                    )
                                                }
                                                HorizontalDivider(thickness = 1.dp, color = colors.hairline)
                                            }
                                        }
                                    }
                                }
                            }

                            currentList.forEachIndexed { idx, show ->
                                MyonCard(padding = Spacing.x3) {
                                    Row(
                                        modifier = Modifier.fillMaxWidth(),
                                        verticalAlignment = Alignment.CenterVertically,
                                        horizontalArrangement = Arrangement.spacedBy(4.dp)
                                    ) {
                                        Text(
                                            text = "${idx + 1}",
                                            fontSize = FontScale.caption,
                                            color = colors.pinkText,
                                            modifier = Modifier.width(20.dp)
                                        )
                                        Column(modifier = Modifier.weight(1f)) {
                                            Text(
                                                text = show.title,
                                                fontSize = FontScale.body,
                                                color = colors.text,
                                                maxLines = 1,
                                                overflow = TextOverflow.Ellipsis
                                            )
                                            Text(bangumiTypeLabel(show.subjectType), fontSize = FontScale.micro, color = colors.text3)
                                        }
                                        MyonTextButton(
                                            label = "↑",
                                            enabled = idx > 0,
                                            onClick = {
                                                val arr = currentFeatured().toMutableList()
                                                val tmp = arr[idx]
                                                arr[idx] = arr[idx - 1]
                                                arr[idx - 1] = tmp
                                                setCurrentFeatured(arr)
                                            }
                                        )
                                        MyonTextButton(
                                            label = "↓",
                                            enabled = idx < currentList.lastIndex,
                                            onClick = {
                                                val arr = currentFeatured().toMutableList()
                                                val tmp = arr[idx]
                                                arr[idx] = arr[idx + 1]
                                                arr[idx + 1] = tmp
                                                setCurrentFeatured(arr)
                                            }
                                        )
                                        MyonTextButton(
                                            label = "移除",
                                            danger = true,
                                            onClick = {
                                                setCurrentFeatured(currentFeatured().filterNot { it.id == show.id })
                                                if (featuredScope != "overview") {
                                                    featuredOverview = featuredOverview.filterNot { it.id == show.id }
                                                }
                                            }
                                        )
                                    }
                                }
                            }

                            MyonPrimaryButton(
                                label = if (curationSaving) "保存中..." else "保存推荐配置",
                                modifier = Modifier.fillMaxWidth(),
                                enabled = hasAuth && !curationSaving,
                                onClick = {
                                    scope.launch {
                                        curationSaving = true
                                        errorText = ""
                                        val payload = BangumiFeaturedPutPayload(
                                            overview = featuredOverview.map { it.id },
                                            byType = BangumiFeaturedIdsByType(
                                                anime = featAnime.map { it.id },
                                                book = featBook.map { it.id },
                                                music = featMusic.map { it.id },
                                                game = featGame.map { it.id },
                                                real = featReal.map { it.id }
                                            )
                                        )
                                        val res = apiClient.saveBangumiFeatured(payload)
                                        curationSaving = false
                                        if (res.ok && res.data != null) {
                                            featuredOverview = res.data.overview
                                            featAnime = res.data.byType.anime
                                            featBook = res.data.byType.book
                                            featMusic = res.data.byType.music
                                            featGame = res.data.byType.game
                                            featReal = res.data.byType.real
                                            onToast("推荐条目已保存")
                                        } else {
                                            errorText = res.message ?: "保存推荐失败"
                                        }
                                    }
                                }
                            )
                        }
                    }

                    2 -> {
                        if (curationLoading) {
                            LoadingBlock("正在加载追番策展数据...")
                        } else {
                            MyonChipRow(
                                items = BANGUMI_ALL_TYPES.map { bangumiTypeLabel(it) },
                                selectedIndex = BANGUMI_ALL_TYPES.indexOf(rankType).coerceAtLeast(0),
                                onSelect = { idx ->
                                    rankType = BANGUMI_ALL_TYPES.getOrElse(idx) { "book" }
                                    rankPickerTierId = ""
                                }
                            )

                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.spacedBy(Spacing.x2),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                MyonTextField(
                                    value = newTierName,
                                    onValueChange = { newTierName = it },
                                    placeholder = "新增全局档位（如：夯）",
                                    maxLength = 16,
                                    modifier = Modifier.weight(1f)
                                )
                                MyonTonalButton(
                                    label = "+ 档位",
                                    onClick = {
                                        val name = newTierName.trim()
                                        if (name.isEmpty()) {
                                            onToast("请输入档位名称")
                                        } else if (rankTiers.size >= 10) {
                                            onToast("最多设置 10 个档位")
                                        } else {
                                            val id = "tier_${System.currentTimeMillis().toString(36)}"
                                            newTierName = ""
                                            rebuildRankWithTiers(rankTiers + BangumiRankTier(id, name.take(16), rankTiers.size))
                                        }
                                    }
                                )
                            }

                            val groups = groupsForType(rankType)
                            groups.forEachIndexed { idx, grp ->
                                MyonCard(padding = Spacing.x3) {
                                    Column(verticalArrangement = Arrangement.spacedBy(Spacing.x2)) {
                                        Row(
                                            modifier = Modifier.fillMaxWidth(),
                                            verticalAlignment = Alignment.CenterVertically
                                        ) {
                                            Text(
                                                text = grp.tier.name,
                                                fontSize = FontScale.body,
                                                fontWeight = FontWeight.Bold,
                                                color = colors.pinkText,
                                                modifier = Modifier.weight(1f)
                                            )
                                            MyonTextButton(
                                                label = "+ 作品",
                                                onClick = {
                                                    rankPickerTierId = if (rankPickerTierId == grp.tier.id && !rankPickerBoundary) "" else grp.tier.id
                                                    rankPickerBoundary = false
                                                }
                                            )
                                            if (idx < rankTiers.lastIndex) {
                                                MyonTextButton(
                                                    label = "+ 骑线",
                                                    onClick = {
                                                        rankPickerTierId = if (rankPickerTierId == grp.tier.id && rankPickerBoundary) "" else grp.tier.id
                                                        rankPickerBoundary = true
                                                    }
                                                )
                                            }
                                            MyonTextButton(
                                                label = "删档",
                                                danger = true,
                                                onClick = {
                                                    if (rankTiers.size <= 1) {
                                                        onToast("至少保留 1 个档位")
                                                    } else {
                                                        val hasShows = BANGUMI_ALL_TYPES.any { t ->
                                                            val hit = groupsForType(t).firstOrNull { it.tier.id == grp.tier.id }
                                                            hit != null && (hit.items.isNotEmpty() || hit.boundaryItems.isNotEmpty())
                                                        }
                                                        if (hasShows) {
                                                            onToast("请先移出该档位内作品")
                                                        } else {
                                                            rebuildRankWithTiers(rankTiers.filterNot { it.id == grp.tier.id })
                                                        }
                                                    }
                                                }
                                            )
                                        }

                                        if (grp.items.isEmpty()) {
                                            Text("该档位暂无作品", fontSize = FontScale.micro, color = colors.text3)
                                        } else {
                                            grp.items.forEach { s ->
                                                Row(
                                                    modifier = Modifier.fillMaxWidth(),
                                                    verticalAlignment = Alignment.CenterVertically
                                                ) {
                                                    Text(
                                                        text = s.title,
                                                        fontSize = FontScale.bodySm,
                                                        color = colors.text,
                                                        maxLines = 1,
                                                        overflow = TextOverflow.Ellipsis,
                                                        modifier = Modifier.weight(1f)
                                                    )
                                                    MyonTextButton(
                                                        label = "移除",
                                                        danger = true,
                                                        onClick = {
                                                            val nextGroups = groupsForType(rankType).map { g ->
                                                                if (g.tier.id == grp.tier.id) g.copy(items = g.items.filterNot { it.id == s.id }) else g
                                                            }
                                                            setGroupsForType(rankType, nextGroups)
                                                        }
                                                    )
                                                }
                                            }
                                        }

                                        if (grp.boundaryItems.isNotEmpty()) {
                                            HorizontalDivider(thickness = 1.dp, color = colors.hairline)
                                            Text("↓ 与下一档骑线跨档", fontSize = FontScale.micro, color = colors.text3)
                                            grp.boundaryItems.forEach { s ->
                                                Row(
                                                    modifier = Modifier.fillMaxWidth(),
                                                    verticalAlignment = Alignment.CenterVertically
                                                ) {
                                                    Text(
                                                        text = s.title,
                                                        fontSize = FontScale.caption,
                                                        color = colors.text2,
                                                        maxLines = 1,
                                                        overflow = TextOverflow.Ellipsis,
                                                        modifier = Modifier.weight(1f)
                                                    )
                                                    MyonTextButton(
                                                        label = "移除",
                                                        danger = true,
                                                        onClick = {
                                                            val nextGroups = groupsForType(rankType).map { g ->
                                                                if (g.tier.id == grp.tier.id) g.copy(boundaryItems = g.boundaryItems.filterNot { it.id == s.id }) else g
                                                            }
                                                            setGroupsForType(rankType, nextGroups)
                                                        }
                                                    )
                                                }
                                            }
                                        }

                                        if (rankPickerTierId == grp.tier.id) {
                                            val usedIds = HashSet<String>().apply {
                                                groupsForType(rankType).forEach { g ->
                                                    g.items.forEach { add(it.id) }
                                                    g.boundaryItems.forEach { add(it.id) }
                                                }
                                            }
                                            val q = rankSearch.trim().lowercase()
                                            val cands = shows.filter { s ->
                                                s.subjectType == rankType &&
                                                    !usedIds.contains(s.id) &&
                                                    (q.isEmpty() || s.title.lowercase().contains(q) || (s.originalTitle?.lowercase()?.contains(q) == true))
                                            }.take(30)

                                            Column(
                                                modifier = Modifier
                                                    .fillMaxWidth()
                                                    .clip(RoundedCornerShape(LayoutMetrics.controlRadius))
                                                    .background(colors.canvas)
                                                    .padding(Spacing.x2),
                                                verticalArrangement = Arrangement.spacedBy(6.dp)
                                            ) {
                                                MyonSearchField(
                                                    value = rankSearch,
                                                    onValueChange = { rankSearch = it },
                                                    placeholder = "搜索未入榜${bangumiTypeLabel(rankType)}"
                                                )
                                                cands.forEach { s ->
                                                    Row(
                                                        modifier = Modifier.fillMaxWidth(),
                                                        verticalAlignment = Alignment.CenterVertically
                                                    ) {
                                                        Text(
                                                            text = s.title,
                                                            fontSize = FontScale.caption,
                                                            color = colors.text,
                                                            maxLines = 1,
                                                            overflow = TextOverflow.Ellipsis,
                                                            modifier = Modifier.weight(1f)
                                                        )
                                                        MyonTextButton(
                                                            label = if (rankPickerBoundary) "+ 骑线" else "+ 入档",
                                                            onClick = {
                                                                val nextGroups = groupsForType(rankType).map { g ->
                                                                    if (g.tier.id != grp.tier.id) g
                                                                    else if (rankPickerBoundary) g.copy(boundaryItems = g.boundaryItems + s)
                                                                    else g.copy(items = g.items + s)
                                                                }
                                                                setGroupsForType(rankType, nextGroups)
                                                            }
                                                        )
                                                    }
                                                    HorizontalDivider(thickness = 1.dp, color = colors.hairline)
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            MyonPrimaryButton(
                                label = if (curationSaving) "保存中..." else "保存作品排行",
                                modifier = Modifier.fillMaxWidth(),
                                enabled = hasAuth && !curationSaving && rankResp != null,
                                onClick = {
                                    scope.launch {
                                        curationSaving = true
                                        errorText = ""
                                        fun encodeType(t: String): List<BangumiRankCategoryEntry> =
                                            groupsForType(t).mapIndexed { i, g ->
                                                BangumiRankCategoryEntry(
                                                    tierId = g.tier.id,
                                                    showIds = g.items.map { it.id },
                                                    boundaryShowIds = if (i < rankTiers.lastIndex) g.boundaryItems.map { it.id } else emptyList()
                                                )
                                            }
                                        val payload = BangumiRankingPutPayload(
                                            tiers = rankTiers.map { BangumiRankTierInput(it.id, it.name) },
                                            byType = BangumiRankingInputByType(
                                                anime = encodeType("anime"),
                                                book = encodeType("book"),
                                                music = encodeType("music"),
                                                game = encodeType("game"),
                                                real = encodeType("real")
                                            )
                                        )
                                        val res = apiClient.saveBangumiRanking(payload)
                                        curationSaving = false
                                        if (res.ok && res.data != null) {
                                            rankResp = res.data
                                            rankTiers = res.data.tiers
                                            onToast("作品排行已保存")
                                        } else {
                                            errorText = res.message ?: "保存排行失败"
                                        }
                                    }
                                }
                            )
                        }
                    }

                    3 -> {
                        if (curationLoading) {
                            LoadingBlock("正在加载追番策展数据...")
                        } else {
                            Text(
                                text = "调整前台追番页类别的显示顺序与可见性（至少保留 1 个可见）。",
                                fontSize = FontScale.caption,
                                color = colors.text3
                            )
                            categories.forEachIndexed { idx, item ->
                                MyonCard(padding = Spacing.x3) {
                                    Row(
                                        modifier = Modifier.fillMaxWidth(),
                                        verticalAlignment = Alignment.CenterVertically,
                                        horizontalArrangement = Arrangement.spacedBy(4.dp)
                                    ) {
                                        Text(
                                            text = "${idx + 1}",
                                            fontSize = FontScale.caption,
                                            color = colors.pinkText,
                                            modifier = Modifier.width(20.dp)
                                        )
                                        Text(
                                            text = bangumiTypeLabel(item.type),
                                            fontSize = FontScale.body,
                                            color = colors.text,
                                            modifier = Modifier.weight(1f)
                                        )
                                        MyonTextButton(
                                            label = "↑",
                                            enabled = idx > 0,
                                            onClick = {
                                                val arr = categories.toMutableList()
                                                val tmp = arr[idx]
                                                arr[idx] = arr[idx - 1]
                                                arr[idx - 1] = tmp
                                                categories = arr
                                            }
                                        )
                                        MyonTextButton(
                                            label = "↓",
                                            enabled = idx < categories.lastIndex,
                                            onClick = {
                                                val arr = categories.toMutableList()
                                                val tmp = arr[idx]
                                                arr[idx] = arr[idx + 1]
                                                arr[idx + 1] = tmp
                                                categories = arr
                                            }
                                        )
                                        MyonSwitch(
                                            checked = item.visible,
                                            enabled = hasAuth,
                                            onCheckedChange = { next ->
                                                val visibleCount = categories.count { it.visible }
                                                if (!next && visibleCount <= 1) {
                                                    onToast("至少保留一个可见类别")
                                                } else {
                                                    categories = categories.map { c ->
                                                        if (c.type == item.type) c.copy(visible = next) else c
                                                    }
                                                }
                                            }
                                        )
                                    }
                                }
                            }
                            MyonPrimaryButton(
                                label = if (curationSaving) "保存中..." else "保存类别配置",
                                modifier = Modifier.fillMaxWidth(),
                                enabled = hasAuth && !curationSaving,
                                onClick = {
                                    scope.launch {
                                        curationSaving = true
                                        errorText = ""
                                        val res = apiClient.saveBangumiCategories(categories)
                                        curationSaving = false
                                        if (res.ok && res.data != null) {
                                            categories = res.data.categories
                                            onToast("类别排序与显隐已保存")
                                        } else {
                                            errorText = res.message ?: "保存类别失败"
                                        }
                                    }
                                }
                            )
                        }
                    }
                }
            }
        }
    }
}
