import { ChipGroup, ChipGroupItemOptions } from '@kit.ArkUI';
import { PostItem, PostStatus } from '../model/Types';
import { FontScale, LayoutMetrics, Spacing } from '../theme/LayoutTokens';
import { buildChipItemStyle, buildHeaderBlurStops, headerBlurRadiusFor, ThemeColors } from '../theme/ThemeTokens';
import { apiClient } from '../services/ApiClient';
import { formatShortDate } from '../utils/FormatUtils';
import { EmptyBlock, ImmersiveHeaderBar, LoadingBlock, StateNotice, TopBlurScrim } from '../components/CommonUi';

const STATUS_KEYS: string[] = ['all', 'published', 'draft', 'archived'];
const STATUS_ITEMS: ChipGroupItemOptions[] = [
  { label: { text: '全部' } },
  { label: { text: '已发布' } },
  { label: { text: '草稿' } },
  { label: { text: '归档' } }
];

@Component
export struct ArticlesView {
  @Prop theme: ThemeColors;
  @Prop safeTopVp: number = 38;
  @Prop safeBottomVp: number = 16;
  @Prop windowHeightVp: number = 809;
  @Prop currentBp: string = 'sm';
  @Prop glassIntensity: number = 75;
  @Prop hasAuth: boolean = false;
  @Prop @Watch('onRefreshSignal') refreshSignal: number = 0;

  onOpenAuth: () => void = () => {};
  onOpenEditor: (post: PostItem | null) => void = () => {};
  onToast: (msg: string) => void = () => {};
  onStatsChanged: () => void = () => {};
  onScrollDelta: (deltaY: number, offsetY: number) => void = () => {};

  @State items: PostItem[] = [];
  @State total: number = 0;
  @State loading: boolean = false;
  @State errorText: string = '';
  @State statusFilter: string = 'all';
  @State keyword: string = '';
  @State headerScrolled: boolean = false;

  private scroller: Scroller = new Scroller();
  private lastOffsetY: number = 0;

  aboutToAppear(): void {
    if (this.hasAuth) {
      this.loadPosts(true);
    }
  }

  onRefreshSignal(): void {
    if (this.hasAuth) {
      this.loadPosts(true);
    } else {
      this.items = [];
      this.total = 0;
    }
  }

  async loadPosts(reset: boolean): Promise<void> {
    if (!this.hasAuth) {
      return;
    }
    this.loading = true;
    this.errorText = '';
    const offset = reset ? 0 : this.items.length;
    const res = await apiClient.listPosts(50, offset);
    if (res.ok && res.data) {
      this.total = res.data.total;
      this.items = reset ? res.data.items : [...this.items, ...res.data.items];
    } else {
      this.errorText = res.message ?? '加载文章失败';
    }
    this.loading = false;
  }

  private filtered(): PostItem[] {
    const q = this.keyword.trim().toLowerCase();
    return this.items.filter((post: PostItem) => {
      if (this.statusFilter !== 'all' && post.status !== this.statusFilter) {
        return false;
      }
      if (q.length > 0) {
        return post.title.toLowerCase().includes(q) || post.category.toLowerCase().includes(q);
      }
      return true;
    });
  }

  private statusText(status: PostStatus): string {
    if (status === 'published') {
      return '已发布';
    }
    if (status === 'archived') {
      return '已归档';
    }
    return '草稿';
  }

  private statusColor(status: PostStatus): string {
    if (status === 'published') {
      return this.theme.ok;
    }
    if (status === 'archived') {
      return this.theme.warn;
    }
    return this.theme.text3;
  }

  @Builder
  TopMenu() {
    Row() {
      Button('+ 写文章')
        .buttonStyle(ButtonStyleMode.EMPHASIZED)
        .controlSize(ControlSize.SMALL)
        .enabled(this.hasAuth)
        .onClick(() => {
          this.onOpenEditor(null);
        })
    }
    .alignItems(VerticalAlign.Center)
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Scroll(this.scroller) {
        Column({ space: Spacing.x3 }) {
          if (!this.hasAuth) {
            StateNotice({
              message: '请先连接站点凭据以管理文章。',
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
                this.loadPosts(true);
              }
            })
          }

          Search({ value: this.keyword, placeholder: '搜索已加载文章标题或分类' })
            .searchButton('搜索', { fontColor: this.theme.pinkText })
            .onChange((val: string) => {
              this.keyword = val;
            })
            .onSubmit((val: string) => {
              this.keyword = val;
            })

          ChipGroup({
            items: STATUS_ITEMS,
            itemStyle: buildChipItemStyle(this.theme),
            selectedIndexes: [Math.max(0, STATUS_KEYS.indexOf(this.statusFilter))],
            multiple: false,
            chipGroupSpace: { itemSpace: 8, startSpace: 0, endSpace: 0 },
            chipGroupPadding: { top: 0, bottom: 0 },
            onChange: (indexes: Array<number>) => {
              const idx = indexes.length > 0 ? indexes[0] : 0;
              this.statusFilter = STATUS_KEYS[idx] ?? 'all';
            }
          })

          if (this.loading && this.items.length === 0) {
            LoadingBlock({ label: '正在加载文章...', theme: this.theme })
          } else if (this.hasAuth && !this.loading && this.filtered().length === 0) {
            EmptyBlock({
              title: '没有匹配的文章',
              description: '可尝试切换状态筛选或清空搜索关键词。',
              theme: this.theme
            })
          } else {
            Column({ space: Spacing.x2 }) {
              ForEach(this.filtered(), (post: PostItem) => {
                Row({ space: Spacing.x3 }) {
                  Column({ space: 4 }) {
                    Text(post.title)
                      .fontSize(FontScale.body)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.theme.text)
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                    Text(`${post.category} · ${post.readingMinutes} 分钟 · ${formatShortDate(post.updatedAt)}`)
                      .fontSize(FontScale.caption)
                      .fontColor(this.theme.text3)
                      .fontFeature('"tnum" 1')
                  }
                  .layoutWeight(1)
                  .alignItems(HorizontalAlign.Start)

                  Row({ space: 6 }) {
                    Circle()
                      .width(6)
                      .height(6)
                      .fill(this.statusColor(post.status))
                    Text(this.statusText(post.status))
                      .fontSize(FontScale.caption)
                      .fontColor(this.theme.text2)
                  }
                }
                .width('100%')
                .constraintSize({ minHeight: 60 })
                .padding({ left: Spacing.x4, right: Spacing.x4, top: Spacing.x2, bottom: Spacing.x2 })
                .backgroundColor(this.theme.surface1)
                .borderRadius(LayoutMetrics.cardRadius)
                .onClick(() => {
                  this.onOpenEditor(post);
                })
              }, (post: PostItem) => `${post.id}_${post.title}_${post.status}_${post.updatedAt}`)
            }
            .width('100%')
          }
        }
        .width('100%')
        .padding({
          left: LayoutMetrics.marginFor(this.currentBp),
          right: LayoutMetrics.marginFor(this.currentBp),
          top: this.safeTopVp + LayoutMetrics.topBarHeight + Spacing.x2,
          bottom: LayoutMetrics.floatingTabHeight + this.safeBottomVp + 48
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
        this.onScrollDelta(y - this.lastOffsetY, y);
        this.lastOffsetY = y;
      })

      TopBlurScrim({
        theme: this.theme,
        headerHeight: this.safeTopVp + LayoutMetrics.topBarHeight,
        active: this.headerScrolled
      })

      ImmersiveHeaderBar({
        theme: this.theme,
        safeTopVp: this.safeTopVp,
        glassIntensity: this.glassIntensity,
        title: '内容',
        subtitle: `POSTS ${this.total}`,
        trailing: () => { this.TopMenu(); }
      })
    }
    .width('100%')
    .height('100%')
  }
}
