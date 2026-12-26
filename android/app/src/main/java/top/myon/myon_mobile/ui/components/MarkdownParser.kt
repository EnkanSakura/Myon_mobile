package top.myon.myon_mobile.ui.components

enum class MdBlockKind {
    HEADING, QUOTE, ALERT, UL, OL, TASK, CODE, MATH, IMAGE, GRID, TABLE, GITHUB, LINK, HR, PARAGRAPH
}

data class MdImageItem(
    val alt: String,
    val src: String
)

data class MdBlock(
    val kind: MdBlockKind,
    val text: String = "",
    val level: Int = 0,
    val meta: String = "",
    val checked: Boolean = false,
    val images: List<MdImageItem> = emptyList(),
    val headers: List<String> = emptyList(),
    val rows: List<List<String>> = emptyList()
)

data class InlineRun(
    val text: String,
    val bold: Boolean = false,
    val italic: Boolean = false,
    val strike: Boolean = false,
    val code: Boolean = false,
    val link: Boolean = false,
    val spoiler: Boolean = false,
    val math: Boolean = false
)

/**
 * 纯 Kotlin Markdown 解析器（1:1 移植自鸿蒙 MarkdownPreview.ets，含 Myon 站点扩展语法）
 */
object MarkdownParser {
    private val SINGLE_IMAGE_RE = Regex("""^!\[([^\]]*)\]\(([^)\s]+)(?:\s+"[^"]*")?\)$""")
    private val TABLE_SEP_RE = Regex("""^:?-{3,}:?$""")
    private val FENCE_OPEN_RE = Regex("""^ {0,3}(`{3,}|~{3,})(.*)$""")
    private val FENCE_CLOSE_RE = Regex("""^ {0,3}(`{3,}|~{3,})[ \t]*$""")
    private val GITHUB_RE = Regex("""^ {0,3}::github\{repo="([^"]+)"\}[ \t]*$""")
    private val LINK_CARD_RE = Regex("""^ {0,3}::link\{url="([^"]+)"\}[ \t]*$""")
    private val MATH_OPEN_RE = Regex("""^ {0,3}\$\$""")
    private val HR_RE = Regex("""^(-{3,}|\*{3,}|_{3,})$""")
    private val HEADING_RE = Regex("""^(#{1,6})\s+(.+?)\s*#*$""")
    private val ALERT_RE = Regex("""^ {0,3}> ?\[!(NOTE|TIP|IMPORTANT|WARNING|CAUTION)\][ \t]*$""")
    private val QUOTE_LINE_RE = Regex("""^ {0,3}> ?(.*)$""")
    private val QUOTE_PREFIX_RE = Regex("""^ {0,3}>""")
    private val TASK_RE = Regex("""^[-*+]\s+\[([ xX])\]\s+(.*)$""")
    private val UL_RE = Regex("""^[-*+]\s+(.*)$""")
    private val OL_RE = Regex("""^(\d+)\.\s+(.*)$""")
    private val PARA_STOP_IMAGE_RE = Regex("""^!\[([^\]]*)\]\([^)]+\)$""")
    private val PARA_STOP_CARD_RE = Regex("""^ {0,3}::(github|link)\{""")
    private val ALNUM_RE = Regex("""[a-zA-Z0-9]""")

    fun resolveImageUrl(
        rawSrc: String,
        baseUrl: String,
        mediaUrlBuilder: (key: String, size: Int, quality: Int) -> String
    ): String {
        val src = rawSrc.trim()
        val cleanBase = baseUrl.trimEnd('/')
        if (src.startsWith("http://") || src.startsWith("https://")) {
            return src
        }
        if (src.startsWith("/media/")) {
            val clean = src.removePrefix("/media/")
            return if (clean.contains('?')) "$cleanBase$src" else mediaUrlBuilder(clean, 720, 80)
        }
        if (src.startsWith("/assets/")) {
            val clean = src.removePrefix("/assets/")
            return "$cleanBase/assets/$clean"
        }
        if (src.startsWith("/")) {
            return "$cleanBase$src"
        }
        return mediaUrlBuilder(src, 720, 80)
    }

    fun alertLabelFor(type: String): String = when (type) {
        "TIP" -> "提示"
        "IMPORTANT" -> "重要"
        "WARNING" -> "注意"
        "CAUTION" -> "警告"
        else -> "备注"
    }

    private fun parseSingleImageLine(
        line: String,
        baseUrl: String,
        mediaUrlBuilder: (key: String, size: Int, quality: Int) -> String
    ): MdImageItem? {
        val match = SINGLE_IMAGE_RE.matchEntire(line.trim()) ?: return null
        return MdImageItem(
            alt = match.groupValues[1].trim(),
            src = resolveImageUrl(match.groupValues[2], baseUrl, mediaUrlBuilder)
        )
    }

    private fun splitTableRow(line: String): List<String> {
        var clean = line.trim()
        if (clean.startsWith("|")) clean = clean.substring(1)
        if (clean.endsWith("|")) clean = clean.dropLast(1)
        return clean.split('|').map { it.trim() }
    }

    private fun isTableSeparator(line: String): Boolean {
        val cells = splitTableRow(line)
        if (cells.isEmpty()) return false
        return cells.all { TABLE_SEP_RE.matches(it) }
    }

    fun parseBlocks(
        source: String,
        baseUrl: String = "https://myon.top",
        mediaUrlBuilder: (key: String, size: Int, quality: Int) -> String = { key, size, q ->
            val cleanKey = key.trimStart('/')
            "${baseUrl.trimEnd('/')}/media/$cleanKey?size=$size&q=$q"
        }
    ): List<MdBlock> {
        val blocks = ArrayList<MdBlock>()
        val rawLines = source.replace("\r\n", "\n").replace("\r", "\n").split('\n')
        var i = 0

        while (i < rawLines.size) {
            val line = rawLines[i]
            val trimmed = line.trim()

            if (trimmed.isEmpty()) {
                i += 1
                continue
            }

            // 围栏代码块
            val fenceMatch = FENCE_OPEN_RE.matchEntire(line)
            if (fenceMatch != null) {
                val marker = fenceMatch.groupValues[1]
                val fenceChar = marker[0]
                val fenceLen = marker.length
                val lang = fenceMatch.groupValues[2].trim()
                val codeLines = ArrayList<String>()
                i += 1
                while (i < rawLines.size) {
                    val current = rawLines[i]
                    val closeMatch = FENCE_CLOSE_RE.matchEntire(current)
                    if (closeMatch != null && closeMatch.groupValues[1][0] == fenceChar && closeMatch.groupValues[1].length >= fenceLen) {
                        i += 1
                        break
                    }
                    codeLines.add(current)
                    i += 1
                }
                blocks.add(MdBlock(kind = MdBlockKind.CODE, text = codeLines.joinToString("\n"), meta = lang))
                continue
            }

            // Myon 扩展：[grid]...[/grid]
            if (trimmed == "[grid]") {
                val imgs = ArrayList<MdImageItem>()
                val fallbackLines = ArrayList<String>()
                i += 1
                while (i < rawLines.size && rawLines[i].trim() != "[/grid]") {
                    val cell = rawLines[i].trim()
                    if (cell.isNotEmpty()) {
                        val img = parseSingleImageLine(cell, baseUrl, mediaUrlBuilder)
                        if (img != null) imgs.add(img) else fallbackLines.add(cell)
                    }
                    i += 1
                }
                if (i < rawLines.size) i += 1
                if (imgs.isNotEmpty()) {
                    blocks.add(MdBlock(kind = MdBlockKind.GRID, images = imgs))
                } else if (fallbackLines.isNotEmpty()) {
                    blocks.add(MdBlock(kind = MdBlockKind.PARAGRAPH, text = fallbackLines.joinToString("\n")))
                }
                continue
            }

            // Myon 扩展：::github{repo="owner/repo"}
            val ghMatch = GITHUB_RE.matchEntire(line)
            if (ghMatch != null) {
                blocks.add(MdBlock(kind = MdBlockKind.GITHUB, text = ghMatch.groupValues[1].trim()))
                i += 1
                continue
            }

            // Myon 扩展：::link{url="https://..."}
            val linkMatch = LINK_CARD_RE.matchEntire(line)
            if (linkMatch != null) {
                blocks.add(MdBlock(kind = MdBlockKind.LINK, text = linkMatch.groupValues[1].trim()))
                i += 1
                continue
            }

            // 块级公式 $$...$$
            if (MATH_OPEN_RE.containsMatchIn(line)) {
                val start = line.indexOf("$$") + 2
                var collected = line.substring(start)
                var found = collected.indexOf("$$")
                var cursor = i
                while (found == -1 && cursor + 1 < rawLines.size) {
                    cursor += 1
                    collected += "\n${rawLines[cursor]}"
                    found = collected.indexOf("$$")
                }
                if (found >= 0) {
                    blocks.add(MdBlock(kind = MdBlockKind.MATH, text = collected.substring(0, found).trim()))
                    i = cursor + 1
                    continue
                }
            }

            // 分隔线
            if (HR_RE.matches(trimmed)) {
                blocks.add(MdBlock(kind = MdBlockKind.HR))
                i += 1
                continue
            }

            // 标题 h1-h6
            val headingMatch = HEADING_RE.matchEntire(trimmed)
            if (headingMatch != null) {
                blocks.add(
                    MdBlock(
                        kind = MdBlockKind.HEADING,
                        text = headingMatch.groupValues[2],
                        level = headingMatch.groupValues[1].length
                    )
                )
                i += 1
                continue
            }

            // Alert 提醒框
            val alertMatch = ALERT_RE.matchEntire(line)
            if (alertMatch != null) {
                val qLines = ArrayList<String>()
                i += 1
                while (i < rawLines.size) {
                    val quoted = QUOTE_LINE_RE.matchEntire(rawLines[i]) ?: break
                    qLines.add(quoted.groupValues[1].trimEnd())
                    i += 1
                }
                blocks.add(
                    MdBlock(
                        kind = MdBlockKind.ALERT,
                        text = qLines.joinToString("\n").trim(),
                        meta = alertMatch.groupValues[1].uppercase()
                    )
                )
                continue
            }

            // 引用块
            if (QUOTE_PREFIX_RE.containsMatchIn(line)) {
                val qLines = ArrayList<String>()
                while (i < rawLines.size) {
                    val quoted = QUOTE_LINE_RE.matchEntire(rawLines[i]) ?: break
                    qLines.add(quoted.groupValues[1].trimEnd())
                    i += 1
                }
                blocks.add(MdBlock(kind = MdBlockKind.QUOTE, text = qLines.joinToString("\n").trim()))
                continue
            }

            // 独立图片
            val singleImg = parseSingleImageLine(trimmed, baseUrl, mediaUrlBuilder)
            if (singleImg != null) {
                blocks.add(MdBlock(kind = MdBlockKind.IMAGE, text = singleImg.alt, images = listOf(singleImg)))
                i += 1
                continue
            }

            // GFM 表格
            if (trimmed.contains('|') && i + 1 < rawLines.size && isTableSeparator(rawLines[i + 1])) {
                val headers = splitTableRow(trimmed)
                val rows = ArrayList<List<String>>()
                i += 2
                while (i < rawLines.size) {
                    val rowLine = rawLines[i].trim()
                    if (rowLine.isEmpty() || !rowLine.contains('|')) break
                    rows.add(splitTableRow(rowLine))
                    i += 1
                }
                blocks.add(MdBlock(kind = MdBlockKind.TABLE, headers = headers, rows = rows))
                continue
            }

            // 任务列表
            val taskMatch = TASK_RE.matchEntire(trimmed)
            if (taskMatch != null) {
                blocks.add(
                    MdBlock(
                        kind = MdBlockKind.TASK,
                        text = taskMatch.groupValues[2],
                        checked = taskMatch.groupValues[1].lowercase() == "x"
                    )
                )
                i += 1
                continue
            }

            // 无序列表
            val ulMatch = UL_RE.matchEntire(trimmed)
            if (ulMatch != null) {
                blocks.add(MdBlock(kind = MdBlockKind.UL, text = ulMatch.groupValues[1]))
                i += 1
                continue
            }

            // 有序列表
            val olMatch = OL_RE.matchEntire(trimmed)
            if (olMatch != null) {
                blocks.add(MdBlock(kind = MdBlockKind.OL, text = olMatch.groupValues[2], meta = "${olMatch.groupValues[1]}."))
                i += 1
                continue
            }

            // 普通段落
            val pLines = ArrayList<String>()
            pLines.add(trimmed)
            i += 1
            while (i < rawLines.size) {
                val nextLine = rawLines[i]
                val nextTrim = nextLine.trim()
                if (
                    nextTrim.isEmpty() ||
                    FENCE_OPEN_RE.containsMatchIn(nextLine) ||
                    QUOTE_PREFIX_RE.containsMatchIn(nextLine) ||
                    HEADING_RE.containsMatchIn(nextTrim) ||
                    HR_RE.matches(nextTrim) ||
                    UL_RE.containsMatchIn(nextTrim) ||
                    OL_RE.containsMatchIn(nextTrim) ||
                    PARA_STOP_IMAGE_RE.matches(nextTrim) ||
                    nextTrim == "[grid]" ||
                    PARA_STOP_CARD_RE.containsMatchIn(nextLine) ||
                    MATH_OPEN_RE.containsMatchIn(nextLine) ||
                    (nextTrim.contains('|') && i + 1 < rawLines.size && isTableSeparator(rawLines[i + 1]))
                ) {
                    break
                }
                pLines.add(nextTrim)
                i += 1
            }
            blocks.add(MdBlock(kind = MdBlockKind.PARAGRAPH, text = pLines.joinToString("\n")))
        }
        return blocks
    }

    fun parseInlineRuns(text: String): List<InlineRun> {
        val runs = ArrayList<InlineRun>()
        var i = 0
        val buf = StringBuilder()

        fun flush() {
            if (buf.isNotEmpty()) {
                runs.add(InlineRun(text = buf.toString()))
                buf.setLength(0)
            }
        }

        while (i < text.length) {
            val ch = text[i]

            if (ch == '\\' && i + 1 < text.length) {
                buf.append(text[i + 1])
                i += 2
                continue
            }

            if (text.startsWith(":spoiler[", i)) {
                var depth = 1
                var cursor = i + ":spoiler[".length
                while (cursor < text.length && depth > 0) {
                    if (text[cursor] == '[') {
                        depth += 1
                    } else if (text[cursor] == ']') {
                        depth -= 1
                        if (depth == 0) break
                    }
                    cursor += 1
                }
                if (depth == 0) {
                    flush()
                    runs.add(InlineRun(text = text.substring(i + ":spoiler[".length, cursor), spoiler = true))
                    i = cursor + 1
                    continue
                }
            }

            if (ch == '`') {
                val tickCount = if (text.startsWith("``", i)) 2 else 1
                val delim = if (tickCount == 2) "``" else "`"
                val end = text.indexOf(delim, i + tickCount)
                if (end > i + tickCount) {
                    flush()
                    runs.add(InlineRun(text = text.substring(i + tickCount, end), code = true))
                    i = end + tickCount
                    continue
                }
            }

            if (text.startsWith("***", i)) {
                val end = text.indexOf("***", i + 3)
                if (end > i + 3) {
                    flush()
                    runs.add(InlineRun(text = text.substring(i + 3, end), bold = true, italic = true))
                    i = end + 3
                    continue
                }
            }

            if (text.startsWith("**", i) || text.startsWith("__", i)) {
                val delim = text.substring(i, i + 2)
                val end = text.indexOf(delim, i + 2)
                if (end > i + 2) {
                    flush()
                    runs.add(InlineRun(text = text.substring(i + 2, end), bold = true))
                    i = end + 2
                    continue
                }
            }

            if (text.startsWith("~~", i)) {
                val end = text.indexOf("~~", i + 2)
                if (end > i + 2) {
                    flush()
                    val inner = text.substring(i + 2, end)
                    parseInlineRuns(inner).forEach { child ->
                        runs.add(child.copy(strike = true))
                    }
                    i = end + 2
                    continue
                }
            }

            if (ch == '*' || (ch == '_' && (i == 0 || !ALNUM_RE.matches(text[i - 1].toString())))) {
                val end = text.indexOf(ch, i + 1)
                if (end > i + 1 && text[i + 1] != ' ' && text[end - 1] != ' ') {
                    flush()
                    runs.add(InlineRun(text = text.substring(i + 1, end), italic = true))
                    i = end + 1
                    continue
                }
            }

            if (ch == '$' && i + 1 < text.length && text[i + 1] != ' ' && text[i + 1] != '$') {
                val end = text.indexOf('$', i + 1)
                if (end > i + 1 && text[end - 1] != ' ') {
                    flush()
                    runs.add(InlineRun(text = text.substring(i + 1, end), math = true))
                    i = end + 1
                    continue
                }
            }

            if (text.startsWith("![", i)) {
                val closeAlt = text.indexOf(']', i + 2)
                if (closeAlt >= i + 2 && closeAlt + 1 < text.length && text[closeAlt + 1] == '(') {
                    val closeUrl = text.indexOf(')', closeAlt + 2)
                    if (closeUrl > closeAlt + 2) {
                        flush()
                        val alt = text.substring(i + 2, closeAlt).trim()
                        runs.add(InlineRun(text = if (alt.isNotEmpty()) "[图片：$alt]" else "[图片]", link = true))
                        i = closeUrl + 1
                        continue
                    }
                }
            }

            if (ch == '[') {
                val closeLabel = text.indexOf(']', i + 1)
                if (closeLabel > i + 1 && closeLabel + 1 < text.length && text[closeLabel + 1] == '(') {
                    val closeUrl = text.indexOf(')', closeLabel + 2)
                    if (closeUrl > closeLabel + 2) {
                        flush()
                        runs.add(InlineRun(text = text.substring(i + 1, closeLabel), link = true))
                        i = closeUrl + 1
                        continue
                    }
                }
            }

            buf.append(ch)
            i += 1
        }

        flush()
        return runs
    }
}
