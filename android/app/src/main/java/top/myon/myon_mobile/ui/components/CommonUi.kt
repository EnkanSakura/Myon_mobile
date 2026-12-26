package top.myon.myon_mobile.ui.components

import androidx.annotation.DrawableRes
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.nestedscroll.NestedScrollConnection
import androidx.compose.ui.input.nestedscroll.NestedScrollSource
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import top.myon.myon_mobile.R
import top.myon.myon_mobile.model.TopTabKey
import top.myon.myon_mobile.ui.theme.FontScale
import top.myon.myon_mobile.ui.theme.LayoutMetrics
import top.myon.myon_mobile.ui.theme.MyonColors
import top.myon.myon_mobile.ui.theme.MyonThemeTokens
import top.myon.myon_mobile.ui.theme.Spacing

enum class NoticeTone {
    INFO, OK, WARN, ERROR
}

/**
 * 顶部标题栏（Material 3 轻量版，无模糊，滚动时平滑过渡至 surface1 + 分隔线）
 */
@Composable
fun MyonTopBar(
    title: String,
    subtitle: String = "",
    scrolled: Boolean = false,
    showBack: Boolean = false,
    onBack: () -> Unit = {},
    trailing: @Composable RowScope.() -> Unit = {}
) {
    val colors = MyonThemeTokens.colors
    val containerColor by animateColorAsState(
        targetValue = if (scrolled) colors.surface1 else colors.canvas,
        animationSpec = tween(durationMillis = 180),
        label = "topBarBg"
    )
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .background(containerColor)
            .statusBarsPadding()
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .height(LayoutMetrics.topBarHeight)
                .padding(horizontal = Spacing.x4),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(Spacing.x3)
        ) {
            if (showBack) {
                Surface(
                    onClick = onBack,
                    shape = CircleShape,
                    color = colors.surface2,
                    border = BorderStroke(1.dp, colors.hairline),
                    modifier = Modifier.size(38.dp)
                ) {
                    Box(contentAlignment = Alignment.Center) {
                        Icon(
                            painter = painterResource(R.drawable.ic_back),
                            contentDescription = "返回",
                            tint = colors.text,
                            modifier = Modifier.size(18.dp)
                        )
                    }
                }
            }

            Column(
                modifier = Modifier.weight(1f),
                verticalArrangement = Arrangement.spacedBy(1.dp)
            ) {
                Text(
                    text = title,
                    fontSize = 20.spCompat,
                    fontWeight = FontWeight.Bold,
                    color = colors.text,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
                if (subtitle.isNotEmpty()) {
                    Text(
                        text = subtitle,
                        fontSize = FontScale.micro,
                        color = colors.text3,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                }
            }

            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(Spacing.x2),
                content = trailing
            )
        }
        if (scrolled) {
            HorizontalDivider(thickness = 1.dp, color = colors.hairline)
        }
    }
}

private val Int.spCompat
    get() = androidx.compose.ui.unit.TextUnit(this.toFloat(), androidx.compose.ui.unit.TextUnitType.Sp)

private data class TabNavMeta(
    val key: TopTabKey,
    @DrawableRes val fillIcon: Int,
    @DrawableRes val lineIcon: Int
)

private val TAB_NAV_ITEMS = listOf(
    TabNavMeta(TopTabKey.OVERVIEW, R.drawable.ic_tab_overview_fill, R.drawable.ic_tab_overview_line),
    TabNavMeta(TopTabKey.MOMENTS, R.drawable.ic_tab_moments_fill, R.drawable.ic_tab_moments_line),
    TabNavMeta(TopTabKey.ARTICLES, R.drawable.ic_tab_articles_fill, R.drawable.ic_tab_articles_line),
    TabNavMeta(TopTabKey.BANGUMI, R.drawable.ic_tab_bangumi_fill, R.drawable.ic_tab_bangumi_line),
    TabNavMeta(TopTabKey.MORE, R.drawable.ic_tab_more_fill, R.drawable.ic_tab_more_line),
    TabNavMeta(TopTabKey.SETTINGS, R.drawable.ic_tab_settings_fill, R.drawable.ic_tab_settings_line)
)

/**
 * 悬浮胶囊底栏（6 页签，纯 Material 3 表面 + 轻阴影，无毛玻璃，支持滚动自动收起）
 */
@Composable
fun FloatingCapsuleNavBar(
    currentTab: TopTabKey,
    hidden: Boolean,
    onSelectTab: (TopTabKey) -> Unit,
    modifier: Modifier = Modifier
) {
    val colors = MyonThemeTokens.colors
    val navBottomInset = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()
    val bottomGap = maxOf(14.dp, navBottomInset + 8.dp)
    val hiddenOffset = LayoutMetrics.floatingTabHeight + bottomGap + 40.dp
    val translateY by animateDpAsState(
        targetValue = if (hidden) hiddenOffset else 0.dp,
        animationSpec = tween(durationMillis = 240, easing = FastOutSlowInEasing),
        label = "floatingNavY"
    )

    Box(
        modifier = modifier
            .fillMaxWidth()
            .padding(horizontal = Spacing.x3)
            .padding(bottom = bottomGap)
            .offset(y = translateY),
        contentAlignment = Alignment.BottomCenter
    ) {
        Surface(
            shape = RoundedCornerShape(LayoutMetrics.capsuleRadius),
            color = colors.navSurface,
            border = BorderStroke(1.dp, colors.navBorder),
            shadowElevation = if (colors.isDark) 10.dp else 6.dp,
            modifier = Modifier
                .widthIn(max = LayoutMetrics.floatingTabMaxWidth)
                .fillMaxWidth()
                .height(LayoutMetrics.floatingTabHeight)
        ) {
            Row(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(horizontal = 6.dp, vertical = 4.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                TAB_NAV_ITEMS.forEach { item ->
                    val selected = currentTab == item.key
                    val pillBg by animateColorAsState(
                        targetValue = if (selected) colors.pinkWash else Color.Transparent,
                        animationSpec = tween(durationMillis = 160),
                        label = "tabPillBg"
                    )
                    Column(
                        modifier = Modifier
                            .weight(1f)
                            .fillMaxHeight()
                            .clip(RoundedCornerShape(LayoutMetrics.capsuleRadius))
                            .background(pillBg)
                            .clickable(
                                interactionSource = remember { MutableInteractionSource() },
                                indication = null
                            ) { onSelectTab(item.key) },
                        horizontalAlignment = Alignment.CenterHorizontally,
                        verticalArrangement = Arrangement.Center
                    ) {
                        Icon(
                            painter = painterResource(if (selected) item.fillIcon else item.lineIcon),
                            contentDescription = item.key.label,
                            tint = if (selected) colors.pink else colors.navTextInactive,
                            modifier = Modifier.size(20.dp)
                        )
                        Spacer(modifier = Modifier.height(2.dp))
                        Text(
                            text = item.key.label,
                            fontSize = FontScale.micro,
                            fontWeight = if (selected) FontWeight.SemiBold else FontWeight.Normal,
                            color = if (selected) colors.pinkText else colors.navTextInactive,
                            maxLines = 1,
                            softWrap = false,
                            overflow = TextOverflow.Clip
                        )
                    }
                }
            }
        }
    }
}

/**
 * 监听列表纵向滚动，驱动悬浮胶囊底栏自动隐藏/展开（与鸿蒙版 28dp/20dp 阈值一致）
 */
@Composable
fun rememberNavAutoHideConnection(
    enabled: Boolean,
    onNavHiddenChange: (Boolean) -> Unit
): NestedScrollConnection {
    val density = LocalDensity.current
    val enabledState by rememberUpdatedState(enabled)
    val callbackState by rememberUpdatedState(onNavHiddenChange)

    return remember(density) {
        object : NestedScrollConnection {
            private var accumDp = 0f

            override fun onPreScroll(available: Offset, source: NestedScrollSource): Offset {
                if (!enabledState) {
                    accumDp = 0f
                    callbackState(false)
                    return Offset.Zero
                }
                // available.y < 0 表示手指上滑（内容向下滚），应隐藏底栏
                val deltaDp = with(density) { (-available.y).toDp().value }
                if (kotlin.math.abs(deltaDp) < 0.5f) return Offset.Zero
                if ((deltaDp > 0f && accumDp < 0f) || (deltaDp < 0f && accumDp > 0f)) {
                    accumDp = 0f
                }
                accumDp += deltaDp
                if (accumDp >= 28f) {
                    callbackState(true)
                    accumDp = 0f
                } else if (accumDp <= -20f) {
                    callbackState(false)
                    accumDp = 0f
                }
                return Offset.Zero
            }
        }
    }
}

@Composable
fun StateNotice(
    message: String,
    tone: NoticeTone = NoticeTone.INFO,
    actionLabel: String = "",
    onAction: () -> Unit = {}
) {
    val colors = MyonThemeTokens.colors
    val accent = when (tone) {
        NoticeTone.OK -> colors.ok
        NoticeTone.WARN -> colors.warn
        NoticeTone.ERROR -> colors.danger
        NoticeTone.INFO -> colors.pink
    }
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(LayoutMetrics.controlRadius))
            .background(colors.surface1)
            .border(1.dp, colors.hairline, RoundedCornerShape(LayoutMetrics.controlRadius))
            .padding(horizontal = Spacing.x3, vertical = Spacing.x3),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(Spacing.x3)
    ) {
        Box(
            modifier = Modifier
                .width(3.dp)
                .height(28.dp)
                .clip(RoundedCornerShape(2.dp))
                .background(accent)
        )
        Text(
            text = message,
            fontSize = FontScale.bodySm,
            color = colors.text,
            modifier = Modifier.weight(1f),
            maxLines = 4,
            overflow = TextOverflow.Ellipsis
        )
        if (actionLabel.isNotEmpty()) {
            MyonTextButton(
                label = actionLabel,
                onClick = onAction
            )
        }
    }
}

@Composable
fun EmptyBlock(
    title: String = "暂无内容",
    description: String = "",
    actionLabel: String = "",
    onAction: () -> Unit = {}
) {
    val colors = MyonThemeTokens.colors
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(LayoutMetrics.cardRadius))
            .background(colors.surface1)
            .padding(horizontal = Spacing.x4, vertical = Spacing.x8),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(Spacing.x2)
    ) {
        Text(
            text = title,
            fontSize = FontScale.body,
            fontWeight = FontWeight.Medium,
            color = colors.text
        )
        if (description.isNotEmpty()) {
            Text(
                text = description,
                fontSize = FontScale.caption,
                color = colors.text3,
                textAlign = TextAlign.Center
            )
        }
        if (actionLabel.isNotEmpty()) {
            Spacer(modifier = Modifier.height(Spacing.x1))
            MyonTonalButton(label = actionLabel, onClick = onAction)
        }
    }
}

@Composable
fun LoadingBlock(label: String = "加载中...") {
    val colors = MyonThemeTokens.colors
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(vertical = Spacing.x6),
        horizontalArrangement = Arrangement.spacedBy(Spacing.x3, Alignment.CenterHorizontally),
        verticalAlignment = Alignment.CenterVertically
    ) {
        CircularProgressIndicator(
            modifier = Modifier.size(18.dp),
            strokeWidth = 2.dp,
            color = colors.pink
        )
        Text(
            text = label,
            fontSize = FontScale.bodySm,
            color = colors.text3
        )
    }
}

@Composable
fun MyonCard(
    modifier: Modifier = Modifier,
    padding: Dp = Spacing.x4,
    content: @Composable ColumnScope.() -> Unit
) {
    val colors = MyonThemeTokens.colors
    Column(
        modifier = modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(LayoutMetrics.cardRadius))
            .background(colors.surface1)
            .padding(padding),
        content = content
    )
}

@Composable
fun MyonPrimaryButton(
    label: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    compact: Boolean = false
) {
    val colors = MyonThemeTokens.colors
    Button(
        onClick = onClick,
        enabled = enabled,
        modifier = if (compact) modifier.height(34.dp) else modifier.heightIn(min = 44.dp),
        shape = RoundedCornerShape(LayoutMetrics.capsuleRadius),
        contentPadding = if (compact) {
            PaddingValues(horizontal = 14.dp, vertical = 0.dp)
        } else {
            PaddingValues(horizontal = 18.dp, vertical = 10.dp)
        },
        colors = ButtonDefaults.buttonColors(
            containerColor = colors.pink,
            contentColor = colors.onPink,
            disabledContainerColor = colors.surface2,
            disabledContentColor = colors.text3
        )
    ) {
        Text(
            text = label,
            fontSize = if (compact) FontScale.caption else FontScale.body,
            fontWeight = FontWeight.Medium,
            maxLines = 1
        )
    }
}

@Composable
fun MyonTonalButton(
    label: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    danger: Boolean = false,
    compact: Boolean = false
) {
    val colors = MyonThemeTokens.colors
    val fg = if (danger) colors.danger else colors.pinkText
    Button(
        onClick = onClick,
        enabled = enabled,
        modifier = if (compact) modifier.height(34.dp) else modifier.heightIn(min = 44.dp),
        shape = RoundedCornerShape(LayoutMetrics.capsuleRadius),
        contentPadding = if (compact) {
            PaddingValues(horizontal = 12.dp, vertical = 0.dp)
        } else {
            PaddingValues(horizontal = 16.dp, vertical = 10.dp)
        },
        colors = ButtonDefaults.buttonColors(
            containerColor = colors.surface2,
            contentColor = fg,
            disabledContainerColor = colors.surface2.copy(alpha = 0.5f),
            disabledContentColor = fg.copy(alpha = 0.45f)
        ),
        border = BorderStroke(1.dp, colors.hairline)
    ) {
        Text(
            text = label,
            fontSize = if (compact) FontScale.caption else FontScale.body,
            fontWeight = FontWeight.Medium,
            maxLines = 1
        )
    }
}

@Composable
fun MyonTextButton(
    label: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    danger: Boolean = false
) {
    val colors = MyonThemeTokens.colors
    val fg = if (danger) colors.danger else colors.pinkText
    TextButton(
        onClick = onClick,
        enabled = enabled,
        modifier = modifier.heightIn(min = 34.dp),
        contentPadding = PaddingValues(horizontal = 10.dp, vertical = 4.dp),
        colors = ButtonDefaults.textButtonColors(
            contentColor = fg,
            disabledContentColor = fg.copy(alpha = 0.4f)
        )
    ) {
        Text(
            text = label,
            fontSize = FontScale.bodySm,
            fontWeight = FontWeight.Medium,
            maxLines = 1
        )
    }
}

@Composable
fun MyonSegmentedToggle(
    options: List<String>,
    selectedIndex: Int,
    onSelect: (Int) -> Unit,
    modifier: Modifier = Modifier
) {
    val colors = MyonThemeTokens.colors
    Row(
        modifier = modifier
            .clip(RoundedCornerShape(LayoutMetrics.capsuleRadius))
            .background(colors.surface2)
            .border(1.dp, colors.hairline, RoundedCornerShape(LayoutMetrics.capsuleRadius))
            .padding(3.dp),
        horizontalArrangement = Arrangement.spacedBy(2.dp)
    ) {
        options.forEachIndexed { idx, label ->
            val selected = idx == selectedIndex
            Box(
                modifier = Modifier
                    .weight(1f)
                    .height(34.dp)
                    .clip(RoundedCornerShape(LayoutMetrics.capsuleRadius))
                    .background(if (selected) colors.pink else Color.Transparent)
                    .clickable { onSelect(idx) },
                contentAlignment = Alignment.Center
            ) {
                Text(
                    text = label,
                    fontSize = FontScale.bodySm,
                    fontWeight = if (selected) FontWeight.Medium else FontWeight.Normal,
                    color = if (selected) colors.onPink else colors.text2,
                    maxLines = 1
                )
            }
        }
    }
}

@Composable
fun MyonChipRow(
    items: List<String>,
    selectedIndex: Int,
    onSelect: (Int) -> Unit,
    modifier: Modifier = Modifier
) {
    val colors = MyonThemeTokens.colors
    Row(
        modifier = modifier
            .fillMaxWidth()
            .horizontalScroll(rememberScrollState()),
        horizontalArrangement = Arrangement.spacedBy(8.dp)
    ) {
        items.forEachIndexed { idx, label ->
            val selected = idx == selectedIndex
            Surface(
                onClick = { onSelect(idx) },
                shape = RoundedCornerShape(LayoutMetrics.capsuleRadius),
                color = if (selected) colors.pink else colors.surface2,
                border = if (selected) null else BorderStroke(1.dp, colors.hairline)
            ) {
                Text(
                    text = label,
                    fontSize = FontScale.bodySm,
                    fontWeight = if (selected) FontWeight.Medium else FontWeight.Normal,
                    color = if (selected) colors.onPink else colors.text2,
                    modifier = Modifier.padding(horizontal = 14.dp, vertical = 7.dp),
                    maxLines = 1
                )
            }
        }
    }
}

@Composable
fun MyonSwitch(
    checked: Boolean,
    onCheckedChange: (Boolean) -> Unit,
    enabled: Boolean = true
) {
    val colors = MyonThemeTokens.colors
    Switch(
        checked = checked,
        onCheckedChange = onCheckedChange,
        enabled = enabled,
        colors = SwitchDefaults.colors(
            checkedThumbColor = Color.White,
            checkedTrackColor = colors.pink,
            uncheckedThumbColor = colors.text3,
            uncheckedTrackColor = colors.surface2,
            uncheckedBorderColor = colors.hairline
        )
    )
}

@Composable
fun MyonTextField(
    value: String,
    onValueChange: (String) -> Unit,
    placeholder: String,
    modifier: Modifier = Modifier,
    singleLine: Boolean = true,
    minLines: Int = 1,
    maxLength: Int? = null,
    isPassword: Boolean = false,
    keyboardType: KeyboardType = KeyboardType.Text,
    imeAction: ImeAction = if (singleLine) ImeAction.Done else ImeAction.Default,
    onImeAction: () -> Unit = {}
) {
    val colors = MyonThemeTokens.colors
    OutlinedTextField(
        value = value,
        onValueChange = { next ->
            if (maxLength == null || next.length <= maxLength) {
                onValueChange(next)
            } else {
                onValueChange(next.take(maxLength))
            }
        },
        modifier = modifier.fillMaxWidth(),
        placeholder = {
            Text(
                text = placeholder,
                fontSize = FontScale.body,
                color = colors.text3,
                maxLines = if (singleLine) 1 else 3,
                overflow = TextOverflow.Ellipsis
            )
        },
        textStyle = LocalTextStyle.current.copy(
            fontSize = FontScale.body,
            color = colors.text
        ),
        singleLine = singleLine,
        minLines = minLines,
        shape = RoundedCornerShape(LayoutMetrics.controlRadius),
        visualTransformation = if (isPassword) PasswordVisualTransformation() else VisualTransformation.None,
        keyboardOptions = KeyboardOptions(
            keyboardType = if (isPassword) KeyboardType.Password else keyboardType,
            imeAction = imeAction
        ),
        keyboardActions = KeyboardActions(
            onDone = { onImeAction() },
            onSearch = { onImeAction() }
        ),
        colors = OutlinedTextFieldDefaults.colors(
            focusedTextColor = colors.text,
            unfocusedTextColor = colors.text,
            focusedContainerColor = colors.surface2,
            unfocusedContainerColor = colors.surface2,
            focusedBorderColor = colors.pink,
            unfocusedBorderColor = colors.hairline,
            cursorColor = colors.pink
        )
    )
}

@Composable
fun MyonSearchField(
    value: String,
    onValueChange: (String) -> Unit,
    placeholder: String,
    modifier: Modifier = Modifier
) {
    val colors = MyonThemeTokens.colors
    OutlinedTextField(
        value = value,
        onValueChange = onValueChange,
        modifier = modifier.fillMaxWidth(),
        singleLine = true,
        shape = RoundedCornerShape(LayoutMetrics.capsuleRadius),
        leadingIcon = {
            Icon(
                painter = painterResource(R.drawable.ic_search),
                contentDescription = "搜索",
                tint = colors.text3,
                modifier = Modifier.size(18.dp)
            )
        },
        trailingIcon = if (value.isNotEmpty()) {
            {
                TextButton(
                    onClick = { onValueChange("") },
                    contentPadding = PaddingValues(horizontal = 8.dp)
                ) {
                    Text("清空", fontSize = FontScale.caption, color = colors.pinkText)
                }
            }
        } else {
            null
        },
        placeholder = {
            Text(
                text = placeholder,
                fontSize = FontScale.body,
                color = colors.text3,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
        },
        textStyle = LocalTextStyle.current.copy(
            fontSize = FontScale.body,
            color = colors.text
        ),
        keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search),
        colors = OutlinedTextFieldDefaults.colors(
            focusedTextColor = colors.text,
            unfocusedTextColor = colors.text,
            focusedContainerColor = colors.surface1,
            unfocusedContainerColor = colors.surface1,
            focusedBorderColor = colors.pink,
            unfocusedBorderColor = colors.hairline,
            cursorColor = colors.pink
        )
    )
}

@Composable
fun MyonConfirmDialog(
    title: String,
    message: String,
    confirmLabel: String = "确认",
    danger: Boolean = true,
    onDismiss: () -> Unit,
    onConfirm: () -> Unit
) {
    val colors = MyonThemeTokens.colors
    AlertDialog(
        onDismissRequest = onDismiss,
        containerColor = colors.surface2,
        titleContentColor = colors.text,
        textContentColor = colors.text2,
        title = {
            Text(text = title, fontSize = FontScale.title, fontWeight = FontWeight.Bold)
        },
        text = {
            Text(text = message, fontSize = FontScale.body)
        },
        dismissButton = {
            MyonTextButton(label = "取消", onClick = onDismiss)
        },
        confirmButton = {
            MyonTextButton(
                label = confirmLabel,
                danger = danger,
                onClick = {
                    onDismiss()
                    onConfirm()
                }
            )
        }
    )
}

@Composable
fun SectionHeading(
    title: String,
    tag: String = "",
    trailing: (@Composable RowScope.() -> Unit)? = null
) {
    val colors = MyonThemeTokens.colors
    Row(
        modifier = Modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Text(
            text = title,
            fontSize = FontScale.bodySm,
            fontWeight = FontWeight.Medium,
            color = colors.text
        )
        Spacer(modifier = Modifier.weight(1f))
        if (trailing != null) {
            trailing()
        } else if (tag.isNotEmpty()) {
            Text(
                text = tag,
                fontSize = FontScale.micro,
                color = colors.text3
            )
        }
    }
}

@Composable
fun FieldLabel(label: String) {
    val colors = MyonThemeTokens.colors
    Text(
        text = label,
        fontSize = FontScale.caption,
        color = colors.text3
    )
}

fun bottomNavContentPadding(colors: MyonColors? = null): Dp =
    LayoutMetrics.floatingTabHeight + 56.dp
