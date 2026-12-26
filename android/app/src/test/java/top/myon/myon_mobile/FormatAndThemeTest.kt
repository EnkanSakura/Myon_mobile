package top.myon.myon_mobile

import androidx.compose.ui.graphics.Color
import org.junit.Assert.*
import org.junit.Test
import top.myon.myon_mobile.data.MediaPipeline
import top.myon.myon_mobile.model.DEFAULT_THEME_COLOR
import top.myon.myon_mobile.model.ThemeMode
import top.myon.myon_mobile.ui.theme.buildMyonColors
import top.myon.myon_mobile.ui.theme.normalizeHexColor
import top.myon.myon_mobile.ui.theme.resolveIsDark
import top.myon.myon_mobile.util.computeDeltaPercent
import top.myon.myon_mobile.util.formatMonthDay
import top.myon.myon_mobile.util.formatNumber
import top.myon.myon_mobile.util.formatShortDate
import top.myon.myon_mobile.util.splitAliases

class FormatAndThemeTest {

    @Test
    fun formatShortDate_shiftsUtcToShanghai() {
        assertEquals("2026.12.26 18:30", formatShortDate("2026-12-26T10:30:00Z"))
        assertEquals("—", formatShortDate(null))
        assertEquals("—", formatShortDate("   "))
        assertEquals("2026-01-02", formatShortDate("2026-01-02 invalid"))
    }

    @Test
    fun formatMonthDay_and_formatNumber() {
        assertEquals("12.26", formatMonthDay("2026-12-26"))
        assertEquals("short", formatMonthDay("short"))
        assertEquals("0", formatNumber(0))
        assertEquals("1,234,567", formatNumber(1234567))
    }

    @Test
    fun splitAliases_deduplicatesAcrossSeparators() {
        val result = splitAliases(" 樱花, 粉红，樱花\n  myon , ")
        assertEquals(listOf("樱花", "粉红", "myon"), result)
    }

    @Test
    fun computeDeltaPercent_handlesZeroAndSigns() {
        assertEquals("新增", computeDeltaPercent(10, 0))
        assertEquals("持平", computeDeltaPercent(0, 0))
        assertEquals("较昨日 +50.0%", computeDeltaPercent(150, 100))
        assertEquals("较昨日 -25.0%", computeDeltaPercent(75, 100))
    }

    @Test
    fun themeTokens_normalizeAndBuildColors() {
        assertEquals("#EC88C2", normalizeHexColor("#ec88c2"))
        assertEquals(DEFAULT_THEME_COLOR, normalizeHexColor("bad-hex"))
        assertTrue(resolveIsDark(ThemeMode.DARK, systemIsDark = false))
        assertFalse(resolveIsDark(ThemeMode.LIGHT, systemIsDark = true))
        assertTrue(resolveIsDark(ThemeMode.SYSTEM, systemIsDark = true))

        val darkDefault = buildMyonColors(isDark = true, accentHex = DEFAULT_THEME_COLOR)
        assertEquals(Color(0xFF17131A), darkDefault.canvas)
        assertEquals(Color(0xFF17131A), darkDefault.onPink)

        val lightDeepBlue = buildMyonColors(isDark = false, accentHex = "#1E2A78")
        assertEquals(Color(0xFFF7F3EF), lightDeepBlue.canvas)
        assertEquals(Color(0xFFF7F3EF), lightDeepBlue.onPink)
    }

    @Test
    fun mediaPipeline_headerAndNameHelpers() {
        assertEquals("photo.webp", MediaPipeline.webpFileName("photo.jpg"))
        assertEquals("raw.webp", MediaPipeline.webpFileName("raw"))
        assertTrue(MediaPipeline.isGifHeader("GIF89a...".toByteArray()))
        assertFalse(MediaPipeline.isGifHeader("PNG12345".toByteArray()))
        assertTrue(MediaPipeline.isWebpHeader("RIFF1234WEBP".toByteArray()))
        assertFalse(MediaPipeline.isWebpHeader("RIFF1234WAVE".toByteArray()))
        assertEquals("512 B", MediaPipeline.formatBytes(512))
        assertEquals("2.0 KB", MediaPipeline.formatBytes(2048))
        assertEquals("1.5 MB", MediaPipeline.formatBytes((1.5 * 1024 * 1024).toLong()))
    }
}
