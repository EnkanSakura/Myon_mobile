package top.myon.myon_mobile.ui.theme

import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

object Spacing {
    val x1: Dp = 4.dp
    val x2: Dp = 8.dp
    val x3: Dp = 12.dp
    val x4: Dp = 16.dp
    val x6: Dp = 24.dp
    val x8: Dp = 32.dp
}

object LayoutMetrics {
    val floatingTabHeight: Dp = 60.dp
    val floatingTabMaxWidth: Dp = 380.dp
    val topBarHeight: Dp = 56.dp
    val subTabHeight: Dp = 44.dp
    val touchTarget: Dp = 48.dp
    val cardRadius: Dp = 16.dp
    val controlRadius: Dp = 12.dp
    val mediaRadius: Dp = 8.dp
    val badgeRadius: Dp = 6.dp
    val capsuleRadius: Dp = 999.dp

    fun horizontalMargin(screenWidthDp: Int): Dp = when {
        screenWidthDp < 360 -> 12.dp
        screenWidthDp < 600 -> 16.dp
        screenWidthDp < 840 -> 24.dp
        else -> 32.dp
    }

    fun mediaColumns(screenWidthDp: Int): Int = when {
        screenWidthDp >= 840 -> 6
        screenWidthDp >= 600 -> 4
        else -> 3
    }

    fun moreColumns(screenWidthDp: Int): Int = if (screenWidthDp >= 600) 3 else 2
}

object FontScale {
    val micro = 11.sp
    val caption = 12.sp
    val bodySm = 13.sp
    val body = 14.sp
    val bodyLg = 15.sp
    val title = 17.sp
    val heading = 22.sp
    val kpi = 28.sp
    val kpiSm = 24.sp
}
