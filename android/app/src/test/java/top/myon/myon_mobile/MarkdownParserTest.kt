package top.myon.myon_mobile

import org.junit.Assert.*
import org.junit.Test
import top.myon.myon_mobile.ui.components.MarkdownParser
import top.myon.myon_mobile.ui.components.MdBlockKind

class MarkdownParserTest {

    @Test
    fun parseBlocks_coversAllMyonExtensionsAndGfm() {
        val md = """
            # 主标题

            > [!TIP]
            > 这是一条提示内容

            ```kotlin
            val x = 42
            ```

            [grid]
            ![图1](/media/a.webp)
            ![图2](https://cdn.example.com/b.webp)
            [/grid]

            ::github{repo="EnkanSakura/Myon"}
            ::link{url="https://myon.top"}

            ${"$$"}
            E = mc^2
            ${"$$"}

            | 名称 | 状态 |
            | --- | --- |
            | Android | 就绪 |

            - [x] 已完成任务
            - [ ] 待办任务
            - 无序项
            1. 有序项

            ---

            普通段落第一行
            第二行
        """.trimIndent()

        val blocks = MarkdownParser.parseBlocks(md, baseUrl = "https://myon.top")
        val kinds = blocks.map { it.kind }
        assertEquals(
            listOf(
                MdBlockKind.HEADING,
                MdBlockKind.ALERT,
                MdBlockKind.CODE,
                MdBlockKind.GRID,
                MdBlockKind.GITHUB,
                MdBlockKind.LINK,
                MdBlockKind.MATH,
                MdBlockKind.TABLE,
                MdBlockKind.TASK,
                MdBlockKind.TASK,
                MdBlockKind.UL,
                MdBlockKind.OL,
                MdBlockKind.HR,
                MdBlockKind.PARAGRAPH
            ),
            kinds
        )

        assertEquals(1, blocks[0].level)
        assertEquals("主标题", blocks[0].text)
        assertEquals("TIP", blocks[1].meta)
        assertEquals("kotlin", blocks[2].meta)
        assertEquals(2, blocks[3].images.size)
        assertEquals("https://myon.top/media/a.webp?size=720&q=80", blocks[3].images[0].src)
        assertEquals("EnkanSakura/Myon", blocks[4].text)
        assertEquals("https://myon.top", blocks[5].text)
        assertEquals("E = mc^2", blocks[6].text)
        assertEquals(listOf("名称", "状态"), blocks[7].headers)
        assertEquals(listOf(listOf("Android", "就绪")), blocks[7].rows)
        assertTrue(blocks[8].checked)
        assertFalse(blocks[9].checked)
        assertEquals("1.", blocks[11].meta)
        assertEquals("普通段落第一行\n第二行", blocks[13].text)
    }

    @Test
    fun parseInlineRuns_handlesFormattingAndMyonSpoiler() {
        val runs = MarkdownParser.parseInlineRuns(
            "普通 **加粗** *斜体* ~~删除~~ ~~[东方STG](https://example.com)~~ `code` \$a+b\$ :spoiler[剧透内容] [官网](https://myon.top) \\*转义"
        )
        assertTrue(runs.any { it.bold && it.text == "加粗" })
        assertTrue(runs.any { it.italic && it.text == "斜体" })
        assertTrue(runs.any { it.strike && it.text == "删除" })
        assertTrue(runs.any { it.strike && it.link && it.text == "东方STG" })
        assertTrue(runs.any { it.code && it.text == "code" })
        assertTrue(runs.any { it.math && it.text == "a+b" })
        assertTrue(runs.any { it.spoiler && it.text == "剧透内容" })
        assertTrue(runs.any { it.link && it.text == "官网" })
        assertTrue(runs.last().text.contains("*转义"))
    }
}
