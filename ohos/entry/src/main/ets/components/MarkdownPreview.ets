import { FontScale, LayoutMetrics, Spacing } from '../theme/LayoutTokens';
import { ThemeColors } from '../theme/ThemeTokens';
import { apiClient } from '../services/ApiClient';

type MdBlockKind = 'h' | 'quote' | 'alert' | 'ul' | 'ol' | 'task' | 'code' | 'math' | 'image' | 'grid' | 'table' | 'github' | 'link' | 'hr' | 'p';

interface MdBlock {
  kind: MdBlockKind;
  text: string;
  level: number;
  meta: string;
  checked: boolean;
  images: MdImageItem[];
  headers: string[];
  rows: string[][];
}

interface MdImageItem {
  alt: string;
  src: string;
}

interface InlineRun {
  text: string;
  bold: boolean;
  italic: boolean;
  strike: boolean;
  code: boolean;
  link: boolean;
  spoiler: boolean;
  math: boolean;
}

function makeBlock(kind: MdBlockKind, text: string): MdBlock {
  const block: MdBlock = {
    kind: kind,
    text: text,
    level: 0,
    meta: '',
    checked: false,
    images: [],
    headers: [],
    rows: []
  };
  return block;
}

function resolveMdImageUrl(rawSrc: string): string {
  const src = rawSrc.trim();
  if (src.startsWith('http://') || src.startsWith('https://')) {
    return src;
  }
  if (src.startsWith('/media/')) {
    const clean = src.slice('/media/'.length);
    const qIdx = clean.indexOf('?');
    if (qIdx >= 0) {
      return `${apiClient.getBaseUrl()}${src}`;
    }
    return apiClient.mediaUrl(clean, 720, 80);
  }
  if (src.startsWith('/assets/')) {
    const clean = src.slice('/assets/'.length);
    return `${apiClient.getBaseUrl()}/assets/${clean}`;
  }
  if (src.startsWith('/')) {
    return `${apiClient.getBaseUrl()}${src}`;
  }
  return apiClient.mediaUrl(src, 720, 80);
}

function parseSingleImageLine(line: string): MdImageItem | null {
  const match = /^!\[([^\]]*)\]\(([^)\s]+)(?:\s+"[^"]*")?\)$/.exec(line.trim());
  if (!match) {
    return null;
  }
  return {
    alt: (match[1] ?? '').trim(),
    src: resolveMdImageUrl(match[2] ?? '')
  };
}

function splitTableRow(line: string): string[] {
  let clean = line.trim();
  if (clean.startsWith('|')) {
    clean = clean.slice(1);
  }
  if (clean.endsWith('|')) {
    clean = clean.slice(0, clean.length - 1);
  }
  return clean.split('|').map((cell: string) => cell.trim());
}

function isTableSeparator(line: string): boolean {
  const cells = splitTableRow(line);
  if (cells.length === 0) {
    return false;
  }
  for (let i = 0; i < cells.length; i++) {
    if (!/^:?-{3,}:?$/.test(cells[i])) {
      return false;
    }
  }
  return true;
}

function alertLabelFor(type: string): string {
  if (type === 'TIP') {
    return '提示';
  }
  if (type === 'IMPORTANT') {
    return '重要';
  }
  if (type === 'WARNING') {
    return '注意';
  }
  if (type === 'CAUTION') {
    return '警告';
  }
  return '备注';
}

function parseMdBlocks(source: string): MdBlock[] {
  const blocks: MdBlock[] = [];
  const rawLines = source.replace(/\r\n/g, '\n').replace(/\r/g, '\n').split('\n');
  let i = 0;

  while (i < rawLines.length) {
    const line = rawLines[i];
    const trimmed = line.trim();

    if (trimmed.length === 0) {
      i += 1;
      continue;
    }

    // 围栏代码块（支持 ``` 与 ~~~，保留语言标签）
    const fenceMatch = /^ {0,3}(`{3,}|~{3,})(.*)$/.exec(line);
    if (fenceMatch) {
      const marker = fenceMatch[1] ?? '```';
      const fenceChar = marker[0];
      const fenceLen = marker.length;
      const lang = (fenceMatch[2] ?? '').trim();
      const codeLines: string[] = [];
      i += 1;
      while (i < rawLines.length) {
        const current = rawLines[i];
        const closeMatch = /^ {0,3}(`{3,}|~{3,})[ \t]*$/.exec(current);
        if (closeMatch && (closeMatch[1] ?? '')[0] === fenceChar && (closeMatch[1] ?? '').length >= fenceLen) {
          i += 1;
          break;
        }
        codeLines.push(current);
        i += 1;
      }
      const codeBlock = makeBlock('code', codeLines.join('\n'));
      codeBlock.meta = lang;
      blocks.push(codeBlock);
      continue;
    }

    // Myon 扩展：[grid]...[/grid]
    if (trimmed === '[grid]') {
      const imgs: MdImageItem[] = [];
      const fallbackLines: string[] = [];
      i += 1;
      while (i < rawLines.length && rawLines[i].trim() !== '[/grid]') {
        const cell = rawLines[i].trim();
        if (cell.length > 0) {
          const img = parseSingleImageLine(cell);
          if (img) {
            imgs.push(img);
          } else {
            fallbackLines.push(cell);
          }
        }
        i += 1;
      }
      if (i < rawLines.length) {
        i += 1;
      }
      if (imgs.length > 0) {
        const gridBlock = makeBlock('grid', '');
        gridBlock.images = imgs;
        blocks.push(gridBlock);
      } else if (fallbackLines.length > 0) {
        blocks.push(makeBlock('p', fallbackLines.join('\n')));
      }
      continue;
    }

    // Myon 扩展：::github{repo="owner/repo"}
    const ghMatch = /^ {0,3}::github\{repo="([^"]+)"\}[ \t]*$/.exec(line);
    if (ghMatch) {
      blocks.push(makeBlock('github', (ghMatch[1] ?? '').trim()));
      i += 1;
      continue;
    }

    // Myon 扩展：::link{url="https://..."}
    const linkMatch = /^ {0,3}::link\{url="([^"]+)"\}[ \t]*$/.exec(line);
    if (linkMatch) {
      blocks.push(makeBlock('link', (linkMatch[1] ?? '').trim()));
      i += 1;
      continue;
    }

    // 块级公式 $$...$$
    if (/^ {0,3}\$\$/.test(line)) {
      const start = line.indexOf('$$') + 2;
      let collected = line.slice(start);
      let found = collected.indexOf('$$');
      let cursor = i;
      while (found === -1 && cursor + 1 < rawLines.length) {
        cursor += 1;
        collected += `\n${rawLines[cursor]}`;
        found = collected.indexOf('$$');
      }
      if (found >= 0) {
        blocks.push(makeBlock('math', collected.slice(0, found).trim()));
        i = cursor + 1;
        continue;
      }
    }

    // 分隔线
    if (/^(-{3,}|\*{3,}|_{3,})$/.test(trimmed)) {
      blocks.push(makeBlock('hr', ''));
      i += 1;
      continue;
    }

    // 标题 h1–h6
    const headingMatch = /^(#{1,6})\s+(.+?)\s*#*$/.exec(trimmed);
    if (headingMatch) {
      const hBlock = makeBlock('h', headingMatch[2] ?? '');
      hBlock.level = (headingMatch[1] ?? '#').length;
      blocks.push(hBlock);
      i += 1;
      continue;
    }

    // Alert 提醒框：> [!NOTE|TIP|IMPORTANT|WARNING|CAUTION]
    const alertMatch = /^ {0,3}> ?\[!(NOTE|TIP|IMPORTANT|WARNING|CAUTION)\][ \t]*$/.exec(line);
    if (alertMatch) {
      const qLines: string[] = [];
      i += 1;
      while (i < rawLines.length) {
        const quoted = /^ {0,3}> ?(.*)$/.exec(rawLines[i]);
        if (!quoted) {
          break;
        }
        qLines.push((quoted[1] ?? '').trimEnd());
        i += 1;
      }
      const alertBlock = makeBlock('alert', qLines.join('\n').trim());
      alertBlock.meta = (alertMatch[1] ?? 'NOTE').toUpperCase();
      blocks.push(alertBlock);
      continue;
    }

    // 引用块（合并连续 > 行）
    if (/^ {0,3}>/.test(line)) {
      const qLines: string[] = [];
      while (i < rawLines.length) {
        const quoted = /^ {0,3}> ?(.*)$/.exec(rawLines[i]);
        if (!quoted) {
          break;
        }
        qLines.push((quoted[1] ?? '').trimEnd());
        i += 1;
      }
      blocks.push(makeBlock('quote', qLines.join('\n').trim()));
      continue;
    }

    // 独立图片 ![alt](url)
    const singleImg = parseSingleImageLine(trimmed);
    if (singleImg) {
      const imgBlock = makeBlock('image', singleImg.alt);
      imgBlock.images = [singleImg];
      blocks.push(imgBlock);
      i += 1;
      continue;
    }

    // GFM 表格（表头行 + 分隔行）
    if (trimmed.includes('|') && i + 1 < rawLines.length && isTableSeparator(rawLines[i + 1])) {
      const headers = splitTableRow(trimmed);
      const rows: string[][] = [];
      i += 2;
      while (i < rawLines.length) {
        const rowLine = rawLines[i].trim();
        if (rowLine.length === 0 || !rowLine.includes('|')) {
          break;
        }
        rows.push(splitTableRow(rowLine));
        i += 1;
      }
      const tableBlock = makeBlock('table', '');
      tableBlock.headers = headers;
      tableBlock.rows = rows;
      blocks.push(tableBlock);
      continue;
    }

    // GFM 任务列表
    const taskMatch = /^[-*+]\s+\[([ xX])\]\s+(.*)$/.exec(trimmed);
    if (taskMatch) {
      const tBlock = makeBlock('task', taskMatch[2] ?? '');
      tBlock.checked = (taskMatch[1] ?? ' ').toLowerCase() === 'x';
      blocks.push(tBlock);
      i += 1;
      continue;
    }

    // 无序列表
    const ulMatch = /^[-*+]\s+(.*)$/.exec(trimmed);
    if (ulMatch) {
      blocks.push(makeBlock('ul', ulMatch[1] ?? ''));
      i += 1;
      continue;
    }

    // 有序列表
    const olMatch = /^(\d+)\.\s+(.*)$/.exec(trimmed);
    if (olMatch) {
      const oBlock = makeBlock('ol', olMatch[2] ?? '');
      oBlock.meta = `${olMatch[1]}.`;
      blocks.push(oBlock);
      i += 1;
      continue;
    }

    // 普通段落（合并连续普通行，保留软换行便于阅读）
    const pLines: string[] = [trimmed];
    i += 1;
    while (i < rawLines.length) {
      const nextLine = rawLines[i];
      const nextTrim = nextLine.trim();
      if (
        nextTrim.length === 0 ||
        /^ {0,3}(`{3,}|~{3,})/.test(nextLine) ||
        /^ {0,3}>/.test(nextLine) ||
        /^#{1,6}\s+/.test(nextTrim) ||
        /^(-{3,}|\*{3,}|_{3,})$/.test(nextTrim) ||
        /^[-*+]\s+/.test(nextTrim) ||
        /^\d+\.\s+/.test(nextTrim) ||
        /^!\[([^\]]*)\]\([^)]+\)$/.test(nextTrim) ||
        nextTrim === '[grid]' ||
        /^ {0,3}::(github|link)\{/.test(nextLine) ||
        /^ {0,3}\$\$/.test(nextLine) ||
        (nextTrim.includes('|') && i + 1 < rawLines.length && isTableSeparator(rawLines[i + 1]))
      ) {
        break;
      }
      pLines.push(nextTrim);
      i += 1;
    }
    blocks.push(makeBlock('p', pLines.join('\n')));
  }

  return blocks;
}

function makeRun(
  text: string,
  bold: boolean = false,
  italic: boolean = false,
  strike: boolean = false,
  code: boolean = false,
  link: boolean = false,
  spoiler: boolean = false,
  math: boolean = false
): InlineRun {
  const run: InlineRun = {
    text: text,
    bold: bold,
    italic: italic,
    strike: strike,
    code: code,
    link: link,
    spoiler: spoiler,
    math: math
  };
  return run;
}

function parseInlineRuns(text: string): InlineRun[] {
  const runs: InlineRun[] = [];
  let i = 0;
  let buf = '';
  const flush = (): void => {
    if (buf.length > 0) {
      runs.push(makeRun(buf));
      buf = '';
    }
  };

  while (i < text.length) {
    const ch = text[i];

    // 反斜杠转义
    if (ch === '\\' && i + 1 < text.length) {
      buf += text[i + 1];
      i += 2;
      continue;
    }

    // :spoiler[...]
    if (text.startsWith(':spoiler[', i)) {
      let depth = 1;
      let cursor = i + ':spoiler['.length;
      while (cursor < text.length && depth > 0) {
        if (text[cursor] === '[') {
          depth += 1;
        } else if (text[cursor] === ']') {
          depth -= 1;
          if (depth === 0) {
            break;
          }
        }
        cursor += 1;
      }
      if (depth === 0) {
        flush();
        runs.push(makeRun(text.slice(i + ':spoiler['.length, cursor), false, false, false, false, false, true, false));
        i = cursor + 1;
        continue;
      }
    }

    // 行内代码（支持单反引号与双反引号）
    if (ch === '`') {
      const tickCount = text.startsWith('``', i) ? 2 : 1;
      const delim = tickCount === 2 ? '``' : '`';
      const end = text.indexOf(delim, i + tickCount);
      if (end > i + tickCount) {
        flush();
        runs.push(makeRun(text.slice(i + tickCount, end), false, false, false, true));
        i = end + tickCount;
        continue;
      }
    }

    // 粗斜体 ***...***
    if (text.startsWith('***', i)) {
      const end = text.indexOf('***', i + 3);
      if (end > i + 3) {
        flush();
        runs.push(makeRun(text.slice(i + 3, end), true, true));
        i = end + 3;
        continue;
      }
    }

    // 粗体 **...** / __...__
    if (text.startsWith('**', i) || text.startsWith('__', i)) {
      const delim = text.slice(i, i + 2);
      const end = text.indexOf(delim, i + 2);
      if (end > i + 2) {
        flush();
        runs.push(makeRun(text.slice(i + 2, end), true));
        i = end + 2;
        continue;
      }
    }

    // 删除线 ~~...~~
    if (text.startsWith('~~', i)) {
      const end = text.indexOf('~~', i + 2);
      if (end > i + 2) {
        flush();
        runs.push(makeRun(text.slice(i + 2, end), false, false, true));
        i = end + 2;
        continue;
      }
    }

    // 斜体 *...* 或 _..._（避免误伤 snake_case）
    if (ch === '*' || (ch === '_' && (i === 0 || !/[a-zA-Z0-9]/.test(text[i - 1])))) {
      const end = text.indexOf(ch, i + 1);
      if (end > i + 1 && text[i + 1] !== ' ' && text[end - 1] !== ' ') {
        flush();
        runs.push(makeRun(text.slice(i + 1, end), false, true));
        i = end + 1;
        continue;
      }
    }

    // 行内公式 $...$
    if (ch === '$' && i + 1 < text.length && text[i + 1] !== ' ' && text[i + 1] !== '$') {
      const end = text.indexOf('$', i + 1);
      if (end > i + 1 && text[end - 1] !== ' ') {
        flush();
        runs.push(makeRun(text.slice(i + 1, end), false, false, false, false, false, false, true));
        i = end + 1;
        continue;
      }
    }

    // 行内图片 ![alt](url) -> [图：alt]
    if (text.startsWith('![', i)) {
      const closeAlt = text.indexOf(']', i + 2);
      if (closeAlt >= i + 2 && closeAlt + 1 < text.length && text[closeAlt + 1] === '(') {
        const closeUrl = text.indexOf(')', closeAlt + 2);
        if (closeUrl > closeAlt + 2) {
          flush();
          const alt = text.slice(i + 2, closeAlt).trim();
          runs.push(makeRun(alt.length > 0 ? `[图片：${alt}]` : '[图片]', false, false, false, false, true));
          i = closeUrl + 1;
          continue;
        }
      }
    }

    // 链接 [label](url)
    if (ch === '[') {
      const closeLabel = text.indexOf(']', i + 1);
      if (closeLabel > i + 1 && closeLabel + 1 < text.length && text[closeLabel + 1] === '(') {
        const closeUrl = text.indexOf(')', closeLabel + 2);
        if (closeUrl > closeLabel + 2) {
          flush();
          runs.push(makeRun(text.slice(i + 1, closeLabel), false, false, false, false, true));
          i = closeUrl + 1;
          continue;
        }
      }
    }

    buf += ch;
    i += 1;
  }
  flush();
  return runs;
}

/**
 * 独立行内富文本组件：避免在 Text() 内嵌套 if/else 或跨参数 @Builder，
 * 每段 InlineRun 对应单个 Span，保证 API 26 ArkUI 实时渲染无丢字与残留。
 */
@Component
struct MdInlineText {
  @Prop text: string = '';
  @Prop fontSizeVal: number = FontScale.body;
  @Prop textColor: string = '#F7F3EF';
  @Prop lineHeightVal: number = 22;
  @Prop boldDefault: boolean = false;
  @Prop theme: ThemeColors;

  private runColor(run: InlineRun): string {
    if (run.code || run.link || run.math) {
      return this.theme.pinkText;
    }
    if (run.strike || run.spoiler) {
      return this.theme.text3;
    }
    return this.textColor;
  }

  private runDecoration(run: InlineRun): DecorationStyleInterface {
    if (run.strike) {
      return { type: TextDecorationType.LineThrough, color: this.theme.text3 };
    }
    if (run.link) {
      return { type: TextDecorationType.Underline, color: this.theme.pinkHair };
    }
    return { type: TextDecorationType.None };
  }

  build() {
    Text() {
      ForEach(parseInlineRuns(this.text), (run: InlineRun, idx: number) => {
        Span(run.text)
          .fontWeight((this.boldDefault || run.bold) ? FontWeight.Bold : FontWeight.Regular)
          .fontStyle((run.italic || run.math) ? FontStyle.Italic : FontStyle.Normal)
          .fontColor(this.runColor(run))
          .fontFamily((run.code || run.math) ? 'monospace' : 'HarmonyOS Sans')
          .decoration(this.runDecoration(run))
      }, (run: InlineRun, idx: number) => `${idx}_${run.bold}_${run.italic}_${run.strike}_${run.code}_${run.link}_${run.spoiler}_${run.math}_${run.text}`)
    }
    .fontSize(this.fontSizeVal)
    .lineHeight(this.lineHeightVal)
    .width('100%')
  }
}

/**
 * 原生轻量 Markdown 预览组件（共享给「文章编辑器」与「关于页」）
 */
@Component
export struct MarkdownPreview {
  @Prop source: string = '';
  @Prop theme: ThemeColors;

  private headingSize(level: number): number {
    if (level === 1) {
      return FontScale.heading;
    }
    if (level === 2) {
      return FontScale.title;
    }
    if (level === 3) {
      return FontScale.bodyLg;
    }
    return FontScale.body;
  }

  private alertAccent(meta: string): string {
    if (meta === 'TIP') {
      return this.theme.ok;
    }
    if (meta === 'WARNING') {
      return this.theme.warn;
    }
    if (meta === 'CAUTION') {
      return this.theme.danger;
    }
    return this.theme.pink;
  }

  build() {
    Column({ space: Spacing.x3 }) {
      if (this.source.trim().length === 0) {
        Text('暂无内容可预览')
          .fontSize(FontScale.caption)
          .fontColor(this.theme.text3)
          .padding({ top: Spacing.x6, bottom: Spacing.x6 })
          .width('100%')
          .textAlign(TextAlign.Center)
      } else {
        ForEach(parseMdBlocks(this.source), (block: MdBlock, index: number) => {
          if (block.kind === 'h') {
            MdInlineText({
              text: block.text,
              fontSizeVal: this.headingSize(block.level),
              textColor: this.theme.text,
              lineHeightVal: block.level <= 2 ? 28 : 22,
              boldDefault: true,
              theme: this.theme
            })
              .padding({ top: block.level <= 2 ? Spacing.x2 : Spacing.x1 })
          } else if (block.kind === 'alert') {
            Column({ space: 4 }) {
              Text(alertLabelFor(block.meta))
                .fontSize(FontScale.micro)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.alertAccent(block.meta))
              if (block.text.length > 0) {
                MdInlineText({
                  text: block.text,
                  fontSizeVal: FontScale.bodySm,
                  textColor: this.theme.text2,
                  lineHeightVal: 20,
                  theme: this.theme
                })
              }
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
            .padding({ left: Spacing.x3, right: Spacing.x3, top: Spacing.x2, bottom: Spacing.x2 })
            .backgroundColor(this.theme.surface2)
            .border({ width: { left: 2 }, color: this.alertAccent(block.meta) })
          } else if (block.kind === 'quote') {
            Column() {
              MdInlineText({
                text: block.text,
                fontSizeVal: FontScale.bodySm,
                textColor: this.theme.text2,
                lineHeightVal: 20,
                theme: this.theme
              })
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
            .padding({ left: Spacing.x3, top: 4, bottom: 4 })
            .border({ width: { left: 2 }, color: this.theme.pink })
          } else if (block.kind === 'code') {
            Column({ space: 4 }) {
              if (block.meta.length > 0) {
                Text(block.meta.toUpperCase())
                  .fontSize(FontScale.micro)
                  .fontColor(this.theme.text3)
                  .fontFamily('monospace')
              }
              Scroll() {
                Text(block.text)
                  .fontSize(FontScale.caption)
                  .lineHeight(19)
                  .fontColor(this.theme.text)
                  .fontFamily('monospace')
              }
              .scrollable(ScrollDirection.Horizontal)
              .align(Alignment.Start)
              .scrollBar(BarState.Off)
              .width('100%')
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
            .backgroundColor(this.theme.surface2)
            .padding(Spacing.x3)
          } else if (block.kind === 'math') {
            Column({ space: 4 }) {
              Text('FORMULA')
                .fontSize(FontScale.micro)
                .fontColor(this.theme.text3)
              Scroll() {
                Text(block.text)
                  .fontSize(FontScale.bodySm)
                  .lineHeight(20)
                  .fontColor(this.theme.pinkText)
                  .fontFamily('monospace')
              }
              .scrollable(ScrollDirection.Horizontal)
              .align(Alignment.Start)
              .scrollBar(BarState.Off)
              .width('100%')
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
            .backgroundColor(this.theme.surface2)
            .padding(Spacing.x3)
          } else if (block.kind === 'image' && block.images.length > 0) {
            Column({ space: 4 }) {
              Image(block.images[0].src)
                .width('100%')
                .constraintSize({ maxHeight: 280 })
                .objectFit(ImageFit.Cover)
                .backgroundColor(this.theme.surface2)
                .borderRadius(LayoutMetrics.mediaRadius)
              if (block.images[0].alt.length > 0) {
                Text(block.images[0].alt)
                  .fontSize(FontScale.micro)
                  .fontColor(this.theme.text3)
                  .width('100%')
                  .textAlign(TextAlign.Center)
              }
            }
            .width('100%')
          } else if (block.kind === 'grid' && block.images.length > 0) {
            GridRow({ columns: block.images.length === 1 ? 1 : 2, gutter: { x: 4, y: 4 } }) {
              ForEach(block.images, (img: MdImageItem, imgIdx: number) => {
                GridCol({ span: 1 }) {
                  Image(img.src)
                    .width('100%')
                    .aspectRatio(1)
                    .objectFit(ImageFit.Cover)
                    .backgroundColor(this.theme.surface2)
                    .borderRadius(LayoutMetrics.mediaRadius)
                }
              }, (img: MdImageItem, imgIdx: number) => `${imgIdx}_${img.src}`)
            }
            .width('100%')
          } else if (block.kind === 'table') {
            Scroll() {
              Column() {
                Row() {
                  ForEach(block.headers, (head: string, cIdx: number) => {
                    Text(head)
                      .width(116)
                      .fontSize(FontScale.caption)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.theme.text)
                      .padding({ left: 8, right: 8, top: 6, bottom: 6 })
                      .backgroundColor(this.theme.surface2)
                      .border({ width: { right: 1, bottom: 1 }, color: this.theme.hairline })
                  }, (head: string, cIdx: number) => `h_${cIdx}_${head}`)
                }
                ForEach(block.rows, (row: string[], rIdx: number) => {
                  Row() {
                    ForEach(row, (cell: string, cIdx: number) => {
                      Text(cell)
                        .width(116)
                        .fontSize(FontScale.caption)
                        .fontColor(this.theme.text2)
                        .padding({ left: 8, right: 8, top: 6, bottom: 6 })
                        .border({ width: { right: 1, bottom: 1 }, color: this.theme.hairline })
                    }, (cell: string, cIdx: number) => `c_${rIdx}_${cIdx}_${cell}`)
                  }
                }, (_row: string[], rIdx: number) => `r_${rIdx}`)
              }
              .border({ width: { left: 1, top: 1 }, color: this.theme.hairline })
            }
            .scrollable(ScrollDirection.Horizontal)
            .align(Alignment.Start)
            .scrollBar(BarState.Off)
            .width('100%')
          } else if (block.kind === 'github') {
            Column({ space: 2 }) {
              Text('GITHUB')
                .fontSize(FontScale.micro)
                .fontColor(this.theme.text3)
              Text(block.text)
                .fontSize(FontScale.bodySm)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.theme.pinkText)
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
            .backgroundColor(this.theme.surface2)
            .padding(Spacing.x3)
            .border({ width: { left: 2 }, color: this.theme.pink })
          } else if (block.kind === 'link') {
            Column({ space: 2 }) {
              Text('LINK')
                .fontSize(FontScale.micro)
                .fontColor(this.theme.text3)
              Text(block.text)
                .fontSize(FontScale.caption)
                .fontColor(this.theme.pinkText)
                .maxLines(2)
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
            .backgroundColor(this.theme.surface2)
            .padding(Spacing.x3)
            .border({ width: { left: 2 }, color: this.theme.hairline })
          } else if (block.kind === 'task') {
            Row({ space: Spacing.x2 }) {
              Text(block.checked ? '✓' : '')
                .width(14)
                .height(14)
                .fontSize(10)
                .textAlign(TextAlign.Center)
                .fontColor(this.theme.onPink)
                .backgroundColor(block.checked ? this.theme.pink : Color.Transparent)
                .border({ width: 1, color: block.checked ? this.theme.pink : this.theme.text3 })
                .margin({ top: 4 })
              Column() {
                MdInlineText({
                  text: block.text,
                  fontSizeVal: FontScale.body,
                  textColor: block.checked ? this.theme.text3 : this.theme.text,
                  lineHeightVal: 22,
                  theme: this.theme
                })
              }
              .layoutWeight(1)
            }
            .width('100%')
            .alignItems(VerticalAlign.Top)
          } else if (block.kind === 'ul') {
            Row({ space: Spacing.x2 }) {
              Text('·')
                .fontSize(FontScale.body)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.theme.pinkText)
                .width(12)
              Column() {
                MdInlineText({
                  text: block.text,
                  fontSizeVal: FontScale.body,
                  textColor: this.theme.text,
                  lineHeightVal: 22,
                  theme: this.theme
                })
              }
              .layoutWeight(1)
            }
            .width('100%')
            .alignItems(VerticalAlign.Top)
          } else if (block.kind === 'ol') {
            Row({ space: Spacing.x2 }) {
              Text(block.meta)
                .fontSize(FontScale.bodySm)
                .fontColor(this.theme.pinkText)
                .fontFeature('"tnum" 1')
                .width(20)
                .margin({ top: 2 })
              Column() {
                MdInlineText({
                  text: block.text,
                  fontSizeVal: FontScale.body,
                  textColor: this.theme.text,
                  lineHeightVal: 22,
                  theme: this.theme
                })
              }
              .layoutWeight(1)
            }
            .width('100%')
            .alignItems(VerticalAlign.Top)
          } else if (block.kind === 'hr') {
            Row()
              .width('100%')
              .height(1)
              .backgroundColor(this.theme.hairline)
              .margin({ top: Spacing.x1, bottom: Spacing.x1 })
          } else {
            MdInlineText({
              text: block.text,
              fontSizeVal: FontScale.body,
              textColor: this.theme.text,
              lineHeightVal: 22,
              theme: this.theme
            })
          }
        }, (block: MdBlock, index: number) => `${index}_${block.kind}_${block.meta}_${block.checked}_${block.text.length}_${block.text.slice(0, 24)}_${block.rows.length}`)
      }
    }
    .width('100%')
    .padding(Spacing.x4)
    .backgroundColor(this.theme.surface1)
    .borderRadius(LayoutMetrics.cardRadius)
    .alignItems(HorizontalAlign.Start)
  }
}
