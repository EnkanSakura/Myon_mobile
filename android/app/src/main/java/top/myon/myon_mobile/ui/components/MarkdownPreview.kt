package top.myon.myon_mobile.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil3.compose.AsyncImage
import top.myon.myon_mobile.data.ApiClient
import top.myon.myon_mobile.ui.theme.FontScale
import top.myon.myon_mobile.ui.theme.LayoutMetrics
import top.myon.myon_mobile.ui.theme.MyonColors
import top.myon.myon_mobile.ui.theme.MyonThemeTokens
import top.myon.myon_mobile.ui.theme.Spacing

private fun Modifier.leftAccentBorder(color: Color, widthDp: Float = 2f): Modifier = this.drawBehind {
    val strokePx = widthDp * density
    drawLine(
        color = color,
        start = Offset(strokePx / 2f, 0f),
        end = Offset(strokePx / 2f, size.height),
        strokeWidth = strokePx
    )
}

@Composable
private fun MdInlineText(
    text: String,
    fontSize: TextUnit,
    textColor: Color,
    lineHeight: TextUnit,
    boldDefault: Boolean = false,
    colors: MyonColors = MyonThemeTokens.colors
) {
    val runs = remember(text) { MarkdownParser.parseInlineRuns(text) }
    val annotated = remember(runs, textColor, boldDefault, colors) {
        buildAnnotatedString {
            runs.forEach { run ->
                val color = when {
                    run.strike || run.spoiler -> colors.text3
                    run.code || run.link || run.math -> colors.pinkText
                    else -> textColor
                }
                val decoration = when {
                    run.strike -> TextDecoration.LineThrough
                    run.link -> TextDecoration.Underline
                    else -> TextDecoration.None
                }
                withStyle(
                    SpanStyle(
                        color = color,
                        fontWeight = if (boldDefault || run.bold) FontWeight.Bold else FontWeight.Normal,
                        fontStyle = if (run.italic || run.math) FontStyle.Italic else FontStyle.Normal,
                        fontFamily = if (run.code || run.math) FontFamily.Monospace else FontFamily.Default,
                        textDecoration = decoration,
                        background = if (run.spoiler) colors.barMuted else Color.Unspecified
                    )
                ) {
                    append(run.text)
                }
            }
        }
    }
    Text(
        text = annotated,
        fontSize = fontSize,
        lineHeight = lineHeight,
        modifier = Modifier.fillMaxWidth()
    )
}

@Composable
fun MarkdownPreview(
    source: String,
    apiClient: ApiClient,
    modifier: Modifier = Modifier
) {
    val colors = MyonThemeTokens.colors
    val blocks = remember(source, apiClient.getBaseUrl()) {
        MarkdownParser.parseBlocks(
            source = source,
            baseUrl = apiClient.getBaseUrl(),
            mediaUrlBuilder = { key, size, q -> apiClient.mediaUrl(key, size, q) }
        )
    }

    Column(
        modifier = modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(LayoutMetrics.cardRadius))
            .background(colors.surface1)
            .padding(Spacing.x4),
        verticalArrangement = Arrangement.spacedBy(Spacing.x3)
    ) {
        if (source.trim().isEmpty()) {
            Text(
                text = "暂无内容可预览",
                fontSize = FontScale.caption,
                color = colors.text3,
                textAlign = TextAlign.Center,
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(vertical = Spacing.x6)
            )
            return@Column
        }

        blocks.forEach { block ->
            when (block.kind) {
                MdBlockKind.HEADING -> {
                    val size = when (block.level) {
                        1 -> FontScale.heading
                        2 -> FontScale.title
                        3 -> FontScale.bodyLg
                        else -> FontScale.body
                    }
                    Box(modifier = Modifier.padding(top = if (block.level <= 2) Spacing.x2 else Spacing.x1)) {
                        MdInlineText(
                            text = block.text,
                            fontSize = size,
                            textColor = colors.text,
                            lineHeight = if (block.level <= 2) 28.sp else 22.sp,
                            boldDefault = true,
                            colors = colors
                        )
                    }
                }

                MdBlockKind.ALERT -> {
                    val accent = when (block.meta) {
                        "TIP" -> colors.ok
                        "WARNING" -> colors.warn
                        "CAUTION" -> colors.danger
                        else -> colors.pink
                    }
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .background(colors.surface2)
                            .leftAccentBorder(accent, 2.5f)
                            .padding(horizontal = Spacing.x3, vertical = Spacing.x2),
                        verticalArrangement = Arrangement.spacedBy(4.dp)
                    ) {
                        Text(
                            text = MarkdownParser.alertLabelFor(block.meta),
                            fontSize = FontScale.micro,
                            fontWeight = FontWeight.Medium,
                            color = accent
                        )
                        if (block.text.isNotEmpty()) {
                            MdInlineText(
                                text = block.text,
                                fontSize = FontScale.bodySm,
                                textColor = colors.text2,
                                lineHeight = 20.sp,
                                colors = colors
                            )
                        }
                    }
                }

                MdBlockKind.QUOTE -> {
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .leftAccentBorder(colors.pink, 2f)
                            .padding(start = Spacing.x3, top = 4.dp, bottom = 4.dp)
                    ) {
                        MdInlineText(
                            text = block.text,
                            fontSize = FontScale.bodySm,
                            textColor = colors.text2,
                            lineHeight = 20.sp,
                            colors = colors
                        )
                    }
                }

                MdBlockKind.CODE -> {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(LayoutMetrics.mediaRadius))
                            .background(colors.surface2)
                            .padding(Spacing.x3),
                        verticalArrangement = Arrangement.spacedBy(4.dp)
                    ) {
                        if (block.meta.isNotEmpty()) {
                            Text(
                                text = block.meta.uppercase(),
                                fontSize = FontScale.micro,
                                color = colors.text3,
                                fontFamily = FontFamily.Monospace
                            )
                        }
                        Box(
                            modifier = Modifier
                                .fillMaxWidth()
                                .horizontalScroll(rememberScrollState())
                        ) {
                            Text(
                                text = block.text,
                                fontSize = FontScale.caption,
                                lineHeight = 19.sp,
                                color = colors.text,
                                fontFamily = FontFamily.Monospace
                            )
                        }
                    }
                }

                MdBlockKind.MATH -> {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(LayoutMetrics.mediaRadius))
                            .background(colors.surface2)
                            .padding(Spacing.x3),
                        verticalArrangement = Arrangement.spacedBy(4.dp)
                    ) {
                        Text(text = "FORMULA", fontSize = FontScale.micro, color = colors.text3)
                        Box(
                            modifier = Modifier
                                .fillMaxWidth()
                                .horizontalScroll(rememberScrollState())
                        ) {
                            Text(
                                text = block.text,
                                fontSize = FontScale.bodySm,
                                lineHeight = 20.sp,
                                color = colors.pinkText,
                                fontFamily = FontFamily.Monospace
                            )
                        }
                    }
                }

                MdBlockKind.IMAGE -> {
                    val img = block.images.firstOrNull()
                    if (img != null) {
                        Column(
                            modifier = Modifier.fillMaxWidth(),
                            verticalArrangement = Arrangement.spacedBy(4.dp)
                        ) {
                            AsyncImage(
                                model = img.src,
                                contentDescription = img.alt,
                                contentScale = ContentScale.Crop,
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .heightIn(max = 280.dp)
                                    .clip(RoundedCornerShape(LayoutMetrics.mediaRadius))
                                    .background(colors.surface2)
                            )
                            if (img.alt.isNotEmpty()) {
                                Text(
                                    text = img.alt,
                                    fontSize = FontScale.micro,
                                    color = colors.text3,
                                    textAlign = TextAlign.Center,
                                    modifier = Modifier.fillMaxWidth()
                                )
                            }
                        }
                    }
                }

                MdBlockKind.GRID -> {
                    val cols = if (block.images.size <= 1) 1 else 2
                    Column(
                        modifier = Modifier.fillMaxWidth(),
                        verticalArrangement = Arrangement.spacedBy(4.dp)
                    ) {
                        block.images.chunked(cols).forEach { rowImgs ->
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.spacedBy(4.dp)
                            ) {
                                rowImgs.forEach { img ->
                                    AsyncImage(
                                        model = img.src,
                                        contentDescription = img.alt,
                                        contentScale = ContentScale.Crop,
                                        modifier = Modifier
                                            .weight(1f)
                                            .aspectRatio(1f)
                                            .clip(RoundedCornerShape(LayoutMetrics.mediaRadius))
                                            .background(colors.surface2)
                                    )
                                }
                                repeat(cols - rowImgs.size) {
                                    Spacer(modifier = Modifier.weight(1f))
                                }
                            }
                        }
                    }
                }

                MdBlockKind.TABLE -> {
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .horizontalScroll(rememberScrollState())
                    ) {
                        Column(
                            modifier = Modifier.border(1.dp, colors.hairline)
                        ) {
                            Row(modifier = Modifier.background(colors.surface2)) {
                                block.headers.forEach { head ->
                                    Text(
                                        text = head,
                                        fontSize = FontScale.caption,
                                        fontWeight = FontWeight.Medium,
                                        color = colors.text,
                                        modifier = Modifier
                                            .width(116.dp)
                                            .border(0.5.dp, colors.hairline)
                                            .padding(horizontal = 8.dp, vertical = 6.dp)
                                    )
                                }
                            }
                            block.rows.forEach { row ->
                                Row {
                                    row.forEach { cell ->
                                        Text(
                                            text = cell,
                                            fontSize = FontScale.caption,
                                            color = colors.text2,
                                            modifier = Modifier
                                                .width(116.dp)
                                                .border(0.5.dp, colors.hairline)
                                                .padding(horizontal = 8.dp, vertical = 6.dp)
                                        )
                                    }
                                }
                            }
                        }
                    }
                }

                MdBlockKind.GITHUB -> {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .background(colors.surface2)
                            .leftAccentBorder(colors.pink, 2f)
                            .padding(Spacing.x3),
                        verticalArrangement = Arrangement.spacedBy(2.dp)
                    ) {
                        Text(text = "GITHUB", fontSize = FontScale.micro, color = colors.text3)
                        Text(
                            text = block.text,
                            fontSize = FontScale.bodySm,
                            fontWeight = FontWeight.Medium,
                            color = colors.pinkText
                        )
                    }
                }

                MdBlockKind.LINK -> {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .background(colors.surface2)
                            .leftAccentBorder(colors.hairline, 2f)
                            .padding(Spacing.x3),
                        verticalArrangement = Arrangement.spacedBy(2.dp)
                    ) {
                        Text(text = "LINK", fontSize = FontScale.micro, color = colors.text3)
                        Text(
                            text = block.text,
                            fontSize = FontScale.caption,
                            color = colors.pinkText,
                            maxLines = 2
                        )
                    }
                }

                MdBlockKind.TASK -> {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(Spacing.x2),
                        verticalAlignment = Alignment.Top
                    ) {
                        Box(
                            modifier = Modifier
                                .padding(top = 4.dp)
                                .size(15.dp)
                                .background(if (block.checked) colors.pink else Color.Transparent)
                                .border(1.dp, if (block.checked) colors.pink else colors.text3),
                            contentAlignment = Alignment.Center
                        ) {
                            if (block.checked) {
                                Text(text = "✓", fontSize = 10.sp, color = colors.onPink)
                            }
                        }
                        Box(modifier = Modifier.weight(1f)) {
                            MdInlineText(
                                text = block.text,
                                fontSize = FontScale.body,
                                textColor = if (block.checked) colors.text3 else colors.text,
                                lineHeight = 22.sp,
                                colors = colors
                            )
                        }
                    }
                }

                MdBlockKind.UL -> {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(Spacing.x2),
                        verticalAlignment = Alignment.Top
                    ) {
                        Text(
                            text = "·",
                            fontSize = FontScale.body,
                            fontWeight = FontWeight.Bold,
                            color = colors.pinkText,
                            modifier = Modifier.width(12.dp)
                        )
                        Box(modifier = Modifier.weight(1f)) {
                            MdInlineText(
                                text = block.text,
                                fontSize = FontScale.body,
                                textColor = colors.text,
                                lineHeight = 22.sp,
                                colors = colors
                            )
                        }
                    }
                }

                MdBlockKind.OL -> {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(Spacing.x2),
                        verticalAlignment = Alignment.Top
                    ) {
                        Text(
                            text = block.meta,
                            fontSize = FontScale.bodySm,
                            color = colors.pinkText,
                            modifier = Modifier
                                .width(22.dp)
                                .padding(top = 2.dp)
                        )
                        Box(modifier = Modifier.weight(1f)) {
                            MdInlineText(
                                text = block.text,
                                fontSize = FontScale.body,
                                textColor = colors.text,
                                lineHeight = 22.sp,
                                colors = colors
                            )
                        }
                    }
                }

                MdBlockKind.HR -> {
                    HorizontalDivider(
                        thickness = 1.dp,
                        color = colors.hairline,
                        modifier = Modifier.padding(vertical = Spacing.x1)
                    )
                }

                MdBlockKind.PARAGRAPH -> {
                    MdInlineText(
                        text = block.text,
                        fontSize = FontScale.body,
                        textColor = colors.text,
                        lineHeight = 22.sp,
                        colors = colors
                    )
                }
            }
        }
    }
}
