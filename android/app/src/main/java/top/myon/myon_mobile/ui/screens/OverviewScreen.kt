package top.myon.myon_mobile.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Text
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.runtime.Composable
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import top.myon.myon_mobile.model.SiteStats
import top.myon.myon_mobile.model.TopTabKey
import top.myon.myon_mobile.model.TrafficDay
import top.myon.myon_mobile.model.TrafficSummary
import top.myon.myon_mobile.ui.components.*
import top.myon.myon_mobile.ui.theme.FontScale
import top.myon.myon_mobile.ui.theme.LayoutMetrics
import top.myon.myon_mobile.ui.theme.MyonThemeTokens
import top.myon.myon_mobile.ui.theme.Spacing
import top.myon.myon_mobile.util.computeDeltaPercent
import top.myon.myon_mobile.util.formatMonthDay
import top.myon.myon_mobile.util.formatNumber
import top.myon.myon_mobile.util.formatShortDate

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun OverviewScreen(
    stats: SiteStats?,
    traffic: TrafficSummary?,
    maintenanceEnabled: Boolean,
    loading: Boolean,
    maintBusy: Boolean,
    errorText: String,
    hasAuth: Boolean,
    autoHideNav: Boolean,
    onNavHiddenChange: (Boolean) -> Unit,
    onRefresh: () -> Unit,
    onToggleMaintenance: (Boolean) -> Unit,
    onOpenCompose: () -> Unit,
    onNavigateTab: (TopTabKey) -> Unit,
    onOpenMedia: () -> Unit,
    onOpenAuth: () -> Unit,
    onOpenGallery: () -> Unit,
    onOpenTools: () -> Unit
) {
    val colors = MyonThemeTokens.colors
    val scrollState = rememberScrollState()
    val scrolled by remember { derivedStateOf { scrollState.value > 8 } }
    val nestedScroll = rememberNavAutoHideConnection(autoHideNav, onNavHiddenChange)
    val margin = LayoutMetrics.horizontalMargin(LocalConfiguration.current.screenWidthDp)

    val days = traffic?.days.orEmpty()
    val peakValue = remember(days) { (days.maxOfOrNull { it.pv } ?: 1).coerceAtLeast(1) }
    val peakDay: TrafficDay? = remember(days) { days.maxByOrNull { it.pv } }
    val todayPv = traffic?.today?.pv ?: days.lastOrNull()?.pv ?: 0
    val todayUv = traffic?.today?.uv ?: days.lastOrNull()?.uv ?: 0
    val prevPv = if (days.size >= 2) days[days.size - 2].pv else 0
    val prevUv = if (days.size >= 2) days[days.size - 2].uv else 0

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(colors.canvas)
    ) {
        MyonTopBar(
            title = "MYON",
            subtitle = "CONSOLE",
            scrolled = scrolled,
            trailing = {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    Box(
                        modifier = Modifier
                            .size(6.dp)
                            .clip(CircleShape)
                            .background(if (maintenanceEnabled) colors.warn else colors.ok)
                    )
                    Text(
                        text = if (maintenanceEnabled) "维护中" else "营业中",
                        fontSize = FontScale.caption,
                        color = colors.text2
                    )
                }
                MyonSwitch(
                    checked = !maintenanceEnabled,
                    enabled = !maintBusy && hasAuth,
                    onCheckedChange = { open ->
                        if (open == maintenanceEnabled) {
                            onToggleMaintenance(!open)
                        }
                    }
                )
            }
        )

        PullToRefreshBox(
            isRefreshing = loading && stats != null,
            onRefresh = onRefresh,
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
                verticalArrangement = Arrangement.spacedBy(Spacing.x4)
            ) {
                if (!hasAuth) {
                    StateNotice(
                        message = "未配置凭据，仅展示公开统计",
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
                        onAction = onRefresh
                    )
                }

                if (loading && stats == null) {
                    LoadingBlock("正在读取站点概况...")
                }

                // PV / UV + 30天趋势柱图
                MyonCard {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(bottom = Spacing.x3),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Column(
                            modifier = Modifier.weight(1f),
                            verticalArrangement = Arrangement.spacedBy(4.dp)
                        ) {
                            Text("今日 PV", fontSize = FontScale.caption, color = colors.text3)
                            Text(
                                text = formatNumber(todayPv),
                                style = TextStyle(
                                    fontSize = FontScale.kpi,
                                    fontWeight = FontWeight.Medium,
                                    color = colors.text,
                                    fontFeatureSettings = "tnum"
                                )
                            )
                            Text(
                                text = computeDeltaPercent(todayPv, prevPv),
                                fontSize = FontScale.caption,
                                color = colors.ok
                            )
                        }
                        Box(
                            modifier = Modifier
                                .padding(horizontal = Spacing.x3)
                                .width(1.dp)
                                .height(60.dp)
                                .background(colors.hairline)
                        )
                        Column(
                            modifier = Modifier.weight(1f),
                            verticalArrangement = Arrangement.spacedBy(4.dp)
                        ) {
                            Text("今日 UV", fontSize = FontScale.caption, color = colors.text3)
                            Text(
                                text = formatNumber(todayUv),
                                style = TextStyle(
                                    fontSize = FontScale.kpi,
                                    fontWeight = FontWeight.Medium,
                                    color = colors.text,
                                    fontFeatureSettings = "tnum"
                                )
                            )
                            Text(
                                text = computeDeltaPercent(todayUv, prevUv),
                                fontSize = FontScale.caption,
                                color = colors.ok
                            )
                        }
                    }

                    HorizontalDivider(thickness = 1.dp, color = colors.hairline)
                    Spacer(modifier = Modifier.height(Spacing.x3))

                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text(
                            text = "30 天访问趋势",
                            fontSize = FontScale.bodySm,
                            fontWeight = FontWeight.Medium,
                            color = colors.text
                        )
                        Spacer(modifier = Modifier.weight(1f))
                        if (peakDay != null) {
                            Text(
                                text = "峰值 ${formatMonthDay(peakDay.date)} · ${formatNumber(peakDay.pv)}",
                                fontSize = FontScale.micro,
                                color = colors.text3
                            )
                        }
                    }

                    Spacer(modifier = Modifier.height(Spacing.x3))

                    if (days.isNotEmpty()) {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .height(92.dp),
                            horizontalArrangement = Arrangement.spacedBy(3.dp),
                            verticalAlignment = Alignment.Bottom
                        ) {
                            days.forEach { d ->
                                val h = ((d.pv.toFloat() / peakValue.toFloat()) * 88f).toInt().coerceAtLeast(4)
                                Box(
                                    modifier = Modifier
                                        .weight(1f)
                                        .height(h.dp)
                                        .clip(RoundedCornerShape(3.dp))
                                        .background(if (d.pv == peakValue && d.pv > 0) colors.pink else colors.barMuted)
                                )
                            }
                        }
                        HorizontalDivider(thickness = 1.dp, color = colors.hairline)
                        Spacer(modifier = Modifier.height(Spacing.x2))
                        Row(modifier = Modifier.fillMaxWidth()) {
                            Text(formatMonthDay(days.first().date), fontSize = FontScale.micro, color = colors.text3)
                            Spacer(modifier = Modifier.weight(1f))
                            Text(formatMonthDay(days[days.size / 2].date), fontSize = FontScale.micro, color = colors.text3)
                            Spacer(modifier = Modifier.weight(1f))
                            Text("今日", fontSize = FontScale.micro, color = colors.text3)
                        }
                    } else {
                        Text(
                            text = if (hasAuth) "暂无访问明细" else "连接凭据后查看 30 天访问曲线",
                            fontSize = FontScale.caption,
                            color = colors.text3,
                            textAlign = TextAlign.Center,
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(vertical = Spacing.x6)
                        )
                    }
                }

                // 2x2 内容资产
                Column(verticalArrangement = Arrangement.spacedBy(Spacing.x2)) {
                    SectionHeading(title = "内容资产", tag = "STATS")
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(Spacing.x2)
                    ) {
                        StatAssetCard(
                            label = "文章",
                            value = formatNumber(stats?.posts?.published ?: 0),
                            sub = "草稿 ${stats?.posts?.draft ?: 0} 篇",
                            onClick = { onNavigateTab(TopTabKey.ARTICLES) },
                            modifier = Modifier.weight(1f)
                        )
                        StatAssetCard(
                            label = "动态",
                            value = formatNumber(stats?.moments?.total ?: 0),
                            sub = "已公开",
                            onClick = { onNavigateTab(TopTabKey.MOMENTS) },
                            modifier = Modifier.weight(1f)
                        )
                    }
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(Spacing.x2)
                    ) {
                        StatAssetCard(
                            label = "展柜",
                            value = formatNumber(stats?.gallery?.total ?: 0),
                            sub = "陈列 ${stats?.gallery?.displayed ?: 0} 件",
                            onClick = onOpenGallery,
                            modifier = Modifier.weight(1f)
                        )
                        StatAssetCard(
                            label = "媒体",
                            value = formatNumber(stats?.media?.total ?: 0),
                            sub = "R2 存储",
                            onClick = onOpenMedia,
                            modifier = Modifier.weight(1f)
                        )
                    }
                }

                // 站点状态与快捷发动态
                Column(verticalArrangement = Arrangement.spacedBy(Spacing.x2)) {
                    SectionHeading(
                        title = "站点状态",
                        trailing = {
                            MyonPrimaryButton(
                                label = "+ 新建动态",
                                compact = true,
                                onClick = onOpenCompose
                            )
                        }
                    )

                    MyonCard(padding = 0.dp) {
                        StatusRow(
                            title = "内容最近更新",
                            subtitle = "来源于 /api/v1/stats",
                            trailingText = formatShortDate(stats?.lastUpdated),
                            showDivider = true,
                            onClick = null
                        )
                        StatusRow(
                            title = "追番收藏 · ${stats?.bangumi?.total ?: 0} 条",
                            subtitle = "在追 ${stats?.bangumi?.watching ?: 0} 条 · 点击进入同步页",
                            trailingText = "›",
                            showDivider = true,
                            onClick = { onNavigateTab(TopTabKey.BANGUMI) }
                        )
                        StatusRow(
                            title = "站内工具 · ${stats?.tools?.total ?: 0} 项",
                            subtitle = "启用中 ${stats?.tools?.enabled ?: 0} 项",
                            trailingText = "›",
                            showDivider = false,
                            onClick = onOpenTools
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun StatAssetCard(
    label: String,
    value: String,
    sub: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    val colors = MyonThemeTokens.colors
    Column(
        modifier = modifier
            .clip(RoundedCornerShape(LayoutMetrics.cardRadius))
            .background(colors.surface1)
            .clickable(onClick = onClick)
            .padding(Spacing.x4),
        verticalArrangement = Arrangement.spacedBy(Spacing.x2)
    ) {
        Text(label, fontSize = FontScale.caption, color = colors.text3)
        Text(
            text = value,
            style = TextStyle(
                fontSize = FontScale.kpiSm,
                fontWeight = FontWeight.Medium,
                color = colors.text,
                fontFeatureSettings = "tnum"
            )
        )
        Text(sub, fontSize = FontScale.micro, color = colors.text3)
    }
}

@Composable
private fun StatusRow(
    title: String,
    subtitle: String,
    trailingText: String,
    showDivider: Boolean,
    onClick: (() -> Unit)?
) {
    val colors = MyonThemeTokens.colors
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .then(if (onClick != null) Modifier.clickable(onClick = onClick) else Modifier)
            .padding(horizontal = Spacing.x4)
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .heightIn(min = 56.dp)
                .padding(vertical = Spacing.x2),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column(
                modifier = Modifier.weight(1f),
                verticalArrangement = Arrangement.spacedBy(2.dp)
            ) {
                Text(title, fontSize = FontScale.body, color = colors.text)
                Text(subtitle, fontSize = FontScale.caption, color = colors.text3)
            }
            Text(
                text = trailingText,
                style = TextStyle(
                    fontSize = if (trailingText == "›") FontScale.title else FontScale.caption,
                    color = colors.text3,
                    fontFeatureSettings = "tnum"
                )
            )
        }
        if (showDivider) {
            HorizontalDivider(thickness = 1.dp, color = colors.hairline)
        }
    }
}
