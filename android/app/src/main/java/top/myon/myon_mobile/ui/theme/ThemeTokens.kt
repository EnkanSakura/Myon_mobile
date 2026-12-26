package top.myon.myon_mobile.ui.theme

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color
import top.myon.myon_mobile.model.DEFAULT_THEME_COLOR
import top.myon.myon_mobile.model.ThemeMode
import kotlin.math.roundToInt

@Immutable
data class MyonColors(
    val isDark: Boolean,
    val canvas: Color,
    val surface1: Color,
    val surface2: Color,
    val desk: Color,
    val text: Color,
    val text2: Color,
    val text3: Color,
    val hairline: Color,
    val barMuted: Color,
    val pink: Color,
    val pinkSoft: Color,
    val pinkDeep: Color,
    val pinkText: Color,
    val pinkWash: Color,
    val pinkHair: Color,
    val onPink: Color,
    val ok: Color,
    val warn: Color,
    val danger: Color,
    val navSurface: Color,
    val navBorder: Color,
    val navTextInactive: Color
)

private data class RgbColor(val r: Int, val g: Int, val b: Int)

private val HEX_REGEX = Regex("^#[0-9A-F]{6}$")

fun normalizeHexColor(raw: String): String {
    val trimmed = raw.trim().uppercase()
    return if (HEX_REGEX.matches(trimmed)) trimmed else DEFAULT_THEME_COLOR
}

fun resolveIsDark(mode: ThemeMode, systemIsDark: Boolean): Boolean = when (mode) {
    ThemeMode.DARK -> true
    ThemeMode.LIGHT -> false
    ThemeMode.SYSTEM -> systemIsDark
}

private fun parseHex(hex: String): RgbColor {
    val clean = normalizeHexColor(hex).substring(1)
    val value = clean.toInt(16)
    return RgbColor(
        r = (value shr 16) and 0xFF,
        g = (value shr 8) and 0xFF,
        b = value and 0xFF
    )
}

private fun mixRgb(from: RgbColor, to: RgbColor, amount: Float): RgbColor = RgbColor(
    r = (from.r + (to.r - from.r) * amount).roundToInt().coerceIn(0, 255),
    g = (from.g + (to.g - from.g) * amount).roundToInt().coerceIn(0, 255),
    b = (from.b + (to.b - from.b) * amount).roundToInt().coerceIn(0, 255)
)

private fun RgbColor.toColor(alpha: Float = 1f): Color =
    Color(red = r / 255f, green = g / 255f, blue = b / 255f, alpha = alpha.coerceIn(0f, 1f))

fun buildMyonColors(isDark: Boolean, accentHex: String): MyonColors {
    val safeAccent = normalizeHexColor(accentHex)
    val rgb = parseHex(safeAccent)
    val isDefault = safeAccent == DEFAULT_THEME_COLOR

    val white = RgbColor(255, 255, 255)
    val black = RgbColor(0, 0, 0)

    val pink = rgb.toColor()
    val pinkSoft = if (isDefault) Color(0xFFF6BEDC) else mixRgb(rgb, white, 0.55f).toColor()
    val pinkDeep = if (isDefault) Color(0xFFA93B75) else mixRgb(rgb, black, 0.34f).toColor()
    val lum = 0.2126 * rgb.r + 0.7152 * rgb.g + 0.0722 * rgb.b
    val onPink = if (lum > 150.0) Color(0xFF17131A) else Color(0xFFF7F3EF)

    return if (isDark) {
        MyonColors(
            isDark = true,
            canvas = Color(0xFF17131A),
            surface1 = Color(0xFF1E1924),
            surface2 = Color(0xFF261F2E),
            desk = Color(0xFF100D14),
            text = Color(0xFFF7F3EF),
            text2 = Color(0xC2F7F3EF),
            text3 = Color(0x94F7F3EF),
            hairline = Color(0x1FF7F3EF),
            barMuted = Color(0xFF3A3240),
            pink = pink,
            pinkSoft = pinkSoft,
            pinkDeep = pinkDeep,
            pinkText = pink,
            pinkWash = rgb.toColor(0.18f),
            pinkHair = rgb.toColor(0.45f),
            onPink = onPink,
            ok = Color(0xFF3AD189),
            warn = Color(0xFFF0B45A),
            danger = Color(0xFFF0737C),
            navSurface = Color(0xFF231D2B),
            navBorder = Color(0x24F7F3EF),
            navTextInactive = Color(0xB8F7F3EF)
        )
    } else {
        MyonColors(
            isDark = false,
            canvas = Color(0xFFF7F3EF),
            surface1 = Color(0xFFEFE9E4),
            surface2 = Color(0xFFFFFFFF),
            desk = Color(0xFFE6DFD9),
            text = Color(0xFF17131A),
            text2 = Color(0xC717131A),
            text3 = Color(0x9E17131A),
            hairline = Color(0x1A17131A),
            barMuted = Color(0xFFD8D0CA),
            pink = pink,
            pinkSoft = pinkSoft,
            pinkDeep = pinkDeep,
            pinkText = pinkDeep,
            pinkWash = rgb.toColor(0.16f),
            pinkHair = rgb.toColor(0.48f),
            onPink = onPink,
            ok = Color(0xFF0C6B40),
            warn = Color(0xFF9E630D),
            danger = Color(0xFFB8323E),
            navSurface = Color(0xFFFFFFFF),
            navBorder = Color(0x1C17131A),
            navTextInactive = Color(0xA617131A)
        )
    }
}

val LocalMyonColors = staticCompositionLocalOf {
    buildMyonColors(isDark = false, accentHex = DEFAULT_THEME_COLOR)
}

object MyonThemeTokens {
    val colors: MyonColors
        @Composable get() = LocalMyonColors.current
}

@Composable
fun MyonTheme(
    isDark: Boolean,
    accentHex: String,
    content: @Composable () -> Unit
) {
    val colors = buildMyonColors(isDark = isDark, accentHex = accentHex)
    val materialScheme = if (isDark) {
        darkColorScheme(
            primary = colors.pink,
            onPrimary = colors.onPink,
            primaryContainer = colors.pinkWash,
            onPrimaryContainer = colors.pinkText,
            secondary = colors.pinkSoft,
            onSecondary = colors.onPink,
            background = colors.canvas,
            onBackground = colors.text,
            surface = colors.surface1,
            onSurface = colors.text,
            surfaceVariant = colors.surface2,
            onSurfaceVariant = colors.text2,
            outline = colors.hairline,
            error = colors.danger,
            onError = Color(0xFFFFFFFF)
        )
    } else {
        lightColorScheme(
            primary = colors.pink,
            onPrimary = colors.onPink,
            primaryContainer = colors.pinkWash,
            onPrimaryContainer = colors.pinkText,
            secondary = colors.pinkDeep,
            onSecondary = Color(0xFFFFFFFF),
            background = colors.canvas,
            onBackground = colors.text,
            surface = colors.surface1,
            onSurface = colors.text,
            surfaceVariant = colors.surface2,
            onSurfaceVariant = colors.text2,
            outline = colors.hairline,
            error = colors.danger,
            onError = Color(0xFFFFFFFF)
        )
    }

    CompositionLocalProvider(LocalMyonColors provides colors) {
        MaterialTheme(
            colorScheme = materialScheme,
            content = content
        )
    }
}
