package top.myon.myon_mobile.util

import java.time.Instant
import java.time.OffsetDateTime
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.Locale
import kotlin.math.roundToLong

private val SHANGHAI_ZONE: ZoneId = ZoneId.of("Asia/Shanghai")
private val SHORT_DATE_FMT: DateTimeFormatter = DateTimeFormatter.ofPattern("yyyy.MM.dd HH:mm", Locale.US)
private val TIME_FMT: DateTimeFormatter = DateTimeFormatter.ofPattern("HH:mm:ss", Locale.US)

fun formatShortDate(iso: String?): String {
    if (iso.isNullOrBlank()) return "—"
    val trimmed = iso.trim()
    val instant = runCatching { Instant.parse(trimmed) }
        .recoverCatching { OffsetDateTime.parse(trimmed).toInstant() }
        .getOrNull()
        ?: return trimmed.take(10)
    return SHORT_DATE_FMT.format(instant.atZone(SHANGHAI_ZONE))
}

fun formatMonthDay(dayStr: String): String {
    return if (dayStr.length >= 10) {
        "${dayStr.substring(5, 7)}.${dayStr.substring(8, 10)}"
    } else {
        dayStr
    }
}

fun formatNumber(n: Number): String {
    val value = n.toDouble().roundToLong()
    val negative = value < 0
    val digits = kotlin.math.abs(value).toString()
    val parts = ArrayList<String>()
    var i = digits.length
    while (i > 3) {
        parts.add(0, digits.substring(i - 3, i))
        i -= 3
    }
    parts.add(0, digits.substring(0, i))
    val joined = parts.joinToString(",")
    return if (negative) "-$joined" else joined
}

fun formatNowTime(): String {
    return TIME_FMT.format(Instant.now().atZone(SHANGHAI_ZONE))
}

fun splitAliases(raw: String): List<String> {
    val seen = LinkedHashSet<String>()
    for (item in raw.split(Regex("[,，\\n]"))) {
        val t = item.trim()
        if (t.isNotEmpty()) {
            seen.add(t)
        }
    }
    return seen.toList()
}

fun computeDeltaPercent(current: Int, prev: Int): String {
    if (prev <= 0) {
        return if (current > 0) "新增" else "持平"
    }
    val pct = ((current - prev).toDouble() / prev.toDouble()) * 100.0
    val sign = if (pct > 0) "+" else ""
    return String.format(Locale.US, "较昨日 %s%.1f%%", sign, pct)
}
