import { SegmentButton, SegmentButtonItemTuple, SegmentButtonOptions } from '@kit.ArkUI';
import { FontScale, LayoutMetrics, Spacing } from '../theme/LayoutTokens';
import { buildCapsuleSegmentOptions, buildHeaderBlurStops, headerBlurRadiusFor, ThemeColors } from '../theme/ThemeTokens';
import { apiClient } from '../services/ApiClient';
import { formatShortDate } from '../utils/FormatUtils';
import { LoadingBlock, StateNotice, TopBlurScrim } from '../components/CommonUi';
import { MarkdownPreview } from '../components/MarkdownPreview';

const MD_SNIPPETS: string[] = ['# ', '## ', '### ', '- ', '> ', '**加粗**', '`代码`', '```'];

@Component
export struct AboutView {
  @Prop @Watch('onThemeChanged') theme: ThemeColors;
  @Prop safeTopVp: number = 38;
  @Prop safeBottomVp: number = 16;
  @Prop windowHeightVp: number = 809;
  @Prop glassIntensity: number = 75;
  @Prop keyboardVp: number = 0;
  @Prop currentBp: string = 'sm';
  @Prop hasAuth: boolean = false;

  onBindAction: (label: string, enabled: boolean, fn: () => void) => void = () => {};
  onOpenAuth: () => void = () => {};
  onToast: (msg: string) => void = () => {};

  @State markdown: string = '';
  @State updatedAt: string | null = null;
  @State loading: boolean = false;
  @State saving: boolean = false;
  @State previewMode: boolean = false;
  @State errorText: string = '';
  @State headerScrolled: boolean = false;

  private scroller: Scroller = new Scroller();

  @State modeOptions: SegmentButtonOptions = SegmentButtonOptions.capsule({
    buttons: [
      { text: '编辑' },
      { text: '预览' }
    ] as SegmentButtonItemTuple,
    multiply: false,
    fontSize: FontScale.bodySm
  });
  @State @Watch('onModeIdxChange') modeIndexes: number[] = [0];

  aboutToAppear(): void {
    this.refreshSegmentOptions();
    this.syncMenu();
    this.loadAbout();
  }

  onThemeChanged(): void {
    this.refreshSegmentOptions();
  }

  private refreshSegmentOptions(): void {
    this.modeOptions = buildCapsuleSegmentOptions(
      [{ text: '编辑' }, { text: '预览' }] as SegmentButtonItemTuple,
      this.theme,
      FontScale.bodySm
    );
  }

  private syncMenu(): void {
    this.onBindAction(
      this.saving ? '保存中' : '保存',
      this.hasAuth && !this.saving && !this.loading,
      () => {
        this.saveAbout();
      }
    );
  }

  onModeIdxChange(): void {
    if (this.modeIndexes.length > 0) {
      this.previewMode = this.modeIndexes[0] === 1;
    }
  }

  private async loadAbout(): Promise<void> {
    this.loading = true;
    this.errorText = '';
    this.syncMenu();
    const res = await apiClient.getAbout();
    if (res.ok && res.data) {
      this.markdown = res.data.markdown ?? '';
      this.updatedAt = res.data.updatedAt ?? null;
    } else {
      this.errorText = res.message ?? '加载关于页失败';
    }
    this.loading = false;
    this.syncMenu();
  }

  private async saveAbout(): Promise<void> {
    if (this.saving || !this.hasAuth) {
      return;
    }
    this.saving = true;
    this.errorText = '';
    this.syncMenu();
    const res = await apiClient.updateAbout(this.markdown);
    this.saving = false;
    this.syncMenu();
    if (res.ok && res.data) {
      this.updatedAt = res.data.item.updatedAt ?? null;
      this.onToast('关于页已保存');
    } else {
      this.errorText = res.message ?? '保存关于页失败';
    }
  }

  private appendSnippet(token: string): void {
    if (this.markdown.length > 0 && !this.markdown.endsWith('\n')) {
      this.markdown = `${this.markdown}\n${token}`;
    } else {
      this.markdown = `${this.markdown}${token}`;
    }
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Scroll(this.scroller) {
        Column({ space: Spacing.x3 }) {
          if (!this.hasAuth) {
            StateNotice({
              message: '当前为只读预览，配置凭据后可保存修改',
              tone: 'warn',
              actionLabel: '去连接',
              theme: this.theme,
              onAction: () => {
                this.onOpenAuth();
              }
            })
          }

          if (this.errorText.length > 0) {
            StateNotice({
              message: this.errorText,
              tone: 'error',
              actionLabel: '重试',
              theme: this.theme,
              onAction: () => {
                this.loadAbout();
              }
            })
          }

          Row({ space: Spacing.x3 }) {
            Row() {
              SegmentButton({
                options: this.modeOptions,
                selectedIndexes: $modeIndexes
              })
            }
            .width(156)

            Blank()

            Text(`${this.markdown.length} 字`)
              .fontSize(FontScale.micro)
              .fontColor(this.theme.text3)
              .fontFeature('"tnum" 1')
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)

          if (this.updatedAt) {
            Text(`上次更新：${formatShortDate(this.updatedAt)}`)
              .fontSize(FontScale.micro)
              .fontColor(this.theme.text3)
              .fontFeature('"tnum" 1')
              .width('100%')
          }

          if (this.loading) {
            LoadingBlock({ label: '正在读取关于页...', theme: this.theme })
          } else if (!this.previewMode) {
            Column({ space: Spacing.x2 }) {
              Scroll() {
                Row({ space: 8 }) {
                  ForEach(MD_SNIPPETS, (token: string) => {
                    Button(token.trim(), { type: ButtonType.Capsule })
                      .buttonStyle(ButtonStyleMode.NORMAL)
                      .controlSize(ControlSize.SMALL)
                      .fontColor(this.theme.pinkText)
                      .onClick(() => {
                        this.appendSnippet(token);
                      })
                  }, (token: string) => token)
                }
              }
              .width('100%')
              .scrollable(ScrollDirection.Horizontal)
              .scrollBar(BarState.Off)
              .align(Alignment.Start)

              TextArea({ text: this.markdown, placeholder: '输入 Markdown 个人简介（README）...' })
                .width('100%')
                .constraintSize({ minHeight: 360 })
                .fontSize(FontScale.body)
                .lineHeight(22)
                .onChange((val: string) => {
                  this.markdown = val;
                })
            }
            .width('100%')
          } else {
            MarkdownPreview({
              source: this.markdown,
              theme: this.theme
            })
          }
        }
        .width('100%')
        .padding({
          left: LayoutMetrics.marginFor(this.currentBp),
          right: LayoutMetrics.marginFor(this.currentBp),
          top: this.safeTopVp + LayoutMetrics.topBarHeight + Spacing.x2,
          bottom: Math.max(36, this.safeBottomVp + this.keyboardVp + 24)
        })
      }
      .width('100%')
      .height('100%')
      .align(Alignment.Top)
      .scrollBar(BarState.Off)
      .linearGradientBlur(headerBlurRadiusFor(this.glassIntensity), {
        fractionStops: buildHeaderBlurStops(this.safeTopVp + LayoutMetrics.topBarHeight, this.windowHeightVp),
        direction: GradientDirection.Bottom
      })
      .onDidScroll(() => {
        const y = this.scroller.currentOffset().yOffset;
        const scrolled = y > 4;
        if (scrolled !== this.headerScrolled) {
          this.headerScrolled = scrolled;
        }
      })

      TopBlurScrim({
        theme: this.theme,
        headerHeight: this.safeTopVp + LayoutMetrics.topBarHeight,
        active: this.headerScrolled
      })
    }
    .width('100%')
    .height('100%')
    .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
  }
}
