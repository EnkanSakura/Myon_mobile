package top.myon.myon_mobile.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import top.myon.myon_mobile.model.SiteStats
import top.myon.myon_mobile.ui.components.MyonTopBar
import top.myon.myon_mobile.ui.components.bottomNavContentPadding
import top.myon.myon_mobile.ui.components.rememberNavAutoHideConnection
import top.myon.myon_mobile.ui.theme.FontScale
import top.myon.myon_mobile.ui.theme.LayoutMetrics
import top.myon.myon_mobile.ui.theme.MyonThemeTokens
import top.myon.myon_mobile.ui.theme.Spacing
import top.myon.myon_mobile.util.formatNumber

private data class MoreCardItem(
    val id: String,
    val title: String,
    val subtitle: String,
    val badge: String
)

@Composable
fun MoreScreen(
    stats: SiteStats?,
    baseUrl: String,
    hasAuth: Boolean,
    autoHideNav: Boolean,
    onNavHiddenChange: (Boolean) -> Unit,
    onOpenMedia: () -> Unit,
    onOpenGallery: () -> Unit,
    onOpenTools: () -> Unit,
    onOpenWebSettings: () -> Unit,
    onOpenAbout: () -> Unit
) {
    val colors = MyonThemeTokens.colors
    val scrollState = rememberScrollState()
    val scrolled by remember { derivedStateOf { scrollState.value > 8 } }
    val nestedScroll = rememberNavAutoHideConnection(autoHideNav, onNavHiddenChange)
    val screenWidth = LocalConfiguration.current.screenWidthDp
    val margin = LayoutMetrics.horizontalMargin(screenWidth)
    val cols = LayoutMetrics.moreColumns(screenWidth)

    val cards = remember(stats) {
        listOf(
            MoreCardItem("gallery", "展柜", "陈列 ${stats?.gallery?.displayed ?: 0} 件藏品", formatNumber(stats?.gallery?.total ?: 0)),
            MoreCardItem("tools", "工具", "内置工具与外链", formatNumber(stats?.tools?.total ?: 0)),
            MoreCardItem("web-settings", "网页设置", "网站主题色 · 页脚 · 维护", "KV"),
            MoreCardItem("media", "媒体库", "R2 原图与分类别名", formatNumber(stats?.media?.total ?: 0)),
            MoreCardItem("about", "关于页", "README 与个人简介", "MD")
        )
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(colors.canvas)
    ) {
        MyonTopBar(
            title = "更多",
            subtitle = "MORE",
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
                            .background(if (hasAuth) colors.ok else colors.warn)
                    )
                    Text(
                        text = baseUrl.removePrefix("https://").removePrefix("http://"),
                        fontSize = FontScale.caption,
                        color = colors.text2,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                }
            }
        )

        Column(
            modifier = Modifier
                .fillMaxSize()
                .nestedScroll(nestedScroll)
                .verticalScroll(scrollState)
                .padding(horizontal = margin)
                .padding(top = Spacing.x2, bottom = bottomNavContentPadding()),
            verticalArrangement = Arrangement.spacedBy(Spacing.x2)
        ) {
            cards.chunked(cols).forEach { rowCards ->
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(Spacing.x2)
                ) {
                    rowCards.forEach { card ->
                        Column(
                            modifier = Modifier
                                .weight(1f)
                                .height(106.dp)
                                .clip(RoundedCornerShape(LayoutMetrics.cardRadius))
                                .background(colors.surface1)
                                .clickable {
                                    when (card.id) {
                                        "gallery" -> onOpenGallery()
                                        "tools" -> onOpenTools()
                                        "web-settings" -> onOpenWebSettings()
                                        "media" -> onOpenMedia()
                                        else -> onOpenAbout()
                                    }
                                }
                                .padding(Spacing.x4),
                            verticalArrangement = Arrangement.SpaceBetween
                        ) {
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Text(card.badge, fontSize = FontScale.micro, color = colors.text3)
                                Spacer(modifier = Modifier.weight(1f))
                                Text("›", fontSize = FontScale.bodyLg, color = colors.text3)
                            }
                            Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                Text(
                                    text = card.title,
                                    fontSize = FontScale.bodyLg,
                                    fontWeight = FontWeight.Medium,
                                    color = colors.text
                                )
                                Text(
                                    text = card.subtitle,
                                    fontSize = FontScale.micro,
                                    color = colors.text3,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                            }
                        }
                    }
                    repeat(cols - rowCards.size) {
                        Spacer(modifier = Modifier.weight(1f))
                    }
                }
            }
        }
    }
}
