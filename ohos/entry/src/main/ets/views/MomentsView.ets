import { ChipGroup, ChipGroupItemOptions } from '@kit.ArkUI';
import { MomentItem, MomentMediaEntry } from '../model/Types';
import { FontScale, LayoutMetrics, Spacing } from '../theme/LayoutTokens';
import { buildChipItemStyle, buildHeaderBlurStops, headerBlurRadiusFor, ThemeColors } from '../theme/ThemeTokens';
import { apiClient } from '../services/ApiClient';
import { formatShortDate } from '../utils/FormatUtils';
import { EmptyBlock, ImmersiveHeaderBar, LoadingBlock, StateNotice, TopBlurScrim } from '../components/CommonUi';

@Component
export struct MomentsView {
  @Prop theme: ThemeColors;
  @Prop safeTopVp: number = 38;
  @Prop safeBottomVp: number = 16;
  @Prop windowHeightVp: number = 809;
  @Prop currentBp: string = 'sm';
  @Prop glassIntensity: number = 75;
  @Prop hasAuth: boolean = false;
  @Prop @Watch('onRefreshSignal') refreshSignal: number = 0;

  onOpenCompose: () => void = () => {};
  onEditMoment: (item: MomentItem) => void = () => {};
  onOpenAuth: () => void = () => {};
  onToast: (msg: string) => void = () => {};
  onStatsChanged: () => void = () => {};
  onScrollDelta: (deltaY: number, offsetY: number) => void = () => {};

  @State items: MomentItem[] = [];
  @State total: number = 0;
  @State loading: boolean = false;
  @State loadingMore: boolean = false;
  @State errorText: string = '';
  @State selectedCategory: string = '全部';
  @State deletingId: string = '';
  @State previewVisible: boolean = false;
  @State previewKeys: string[] = [];
  @State previewIndex: number = 0;
  @State headerScrolled: boolean = false;

  private scroller: Scroller = new Scroller();
  private lastOffsetY: number = 0;

  aboutToAppear(): void {
    if (this.hasAuth) {
      this.loadMoments(true);
    }
  }

  onRefreshSignal(): void {
    if (this.hasAuth) {
      this.loadMoments(true);
    } else {
      this.items = [];
      this.total = 0;
    }
  }

  private categories(): string[] {
    const seen = new Set<string>();
    const out: string[] = ['全部'];
    for (let i = 0; i < this.items.length; i++) {
      const cat = this.items[i].category.trim();
      if (cat.length > 0 && !seen.has(cat)) {
        seen.add(cat);
        out.push(cat);
      }
    }
    return out;
  }

  private categoryChipItems(): ChipGroupItemOptions[] {
    return this.categories().map((cat: string): ChipGroupItemOptions => {
      return { label: { text: cat } };
    });
  }

  private selectedCategoryIndex(): number[] {
    const idx = this.categories().indexOf(this.selectedCategory);
    return [idx >= 0 ? idx : 0];
  }

  private filteredItems(): MomentItem[] {
    if (this.selectedCategory === '全部') {
      return this.items;
    }
    return this.items.filter((m: MomentItem) => m.category === this.selectedCategory);
  }

  private mediaKeysOf(item: MomentItem): string[] {
    if (item.media && item.media.length > 0) {
      return item.media.map((entry: MomentMediaEntry) => entry.key);
    }
    if (item.mediaKey && item.mediaKey.trim().length > 0) {
      return [item.mediaKey.trim()];
    }
    return [];
  }

  private openImagePreview(keys: string[], index: number): void {
    if (keys.length === 0) {
      return;
    }
    this.previewKeys = keys;
    this.previewIndex = Math.max(0, Math.min(keys.length - 1, index));
    this.previewVisible = true;
  }

  async loadMoments(reset: boolean): Promise<void> {
    if (!this.hasAuth) {
      return;
    }
    if (reset) {
      this.loading = true;
      this.errorText = '';
    } else {
      if (this.loadingMore || this.items.length >= this.total) {
        return;
      }
      this.loadingMore = true;
    }
    const offset = reset ? 0 : this.items.length;
    const res = await apiClient.listMoments(20, offset);
    if (res.ok && res.data) {
      this.total = res.data.total;
      this.items = reset ? res.data.items : [...this.items, ...res.data.items];
    } else {
      this.errorText = res.message ?? '加载动态失败';
    }
    this.loading = false;
    this.loadingMore = false;
  }

  private confirmDelete(item: MomentItem): void {
    this.getUIContext().showAlertDialog({
      title: '删除动态',
      message: '确认删除这条动态？删除后无法恢复。',
      primaryButton: {
        value: '取消',
        action: () => {}
      },
      secondaryButton: {
        value: '删除',
        fontColor: this.theme.danger,
        action: () => {
          this.deleteItem(item.id);
        }
      }
    });
  }

  private async deleteItem(id: string): Promise<void> {
    this.deletingId = id;
    const res = await apiClient.deleteMoment(id);
    if (res.ok) {
      this.items = this.items.filter((m: MomentItem) => m.id !== id);
      this.total = Math.max(0, this.total - 1);
      this.onToast('已删除动态');
      this.onStatsChanged();
    } else {
      this.onToast(res.message ?? '删除失败');
    }
    this.deletingId = '';
  }

  @Builder
  ImageViewerBuilder() {
    Stack({ alignContent: Alignment.Top }) {
      Swiper() {
        ForEach(this.previewKeys, (key: string, idx: number) => {
          Stack({ alignContent: Alignment.Center }) {
            Image(apiClient.mediaUrl(key, 1600, 85))
              .width('100%')
              .height('100%')
              .objectFit(ImageFit.Contain)
          }
          .width('100%')
          .height('100%')
          .onClick(() => {
            this.previewVisible = false;
          })
        }, (key: string, idx: number) => `${idx}_${key}`)
      }
      .index(this.previewIndex)
      .indicator(false)
      .loop(false)
      .width('100%')
      .height('100%')
      .onChange((idx: number) => {
        this.previewIndex = idx;
      })

      Row() {
        Text(`${this.previewIndex + 1} / ${this.previewKeys.length}`)
          .fontSize(FontScale.bodySm)
          .fontColor('#F7F3EF')
          .fontFeature('"tnum" 1')
          .padding({ left: Spacing.x3, right: Spacing.x3, top: 6, bottom: 6 })
          .borderRadius(LayoutMetrics.capsuleRadius)
          .backgroundBlurStyle(BlurStyle.Thin, { colorMode: ThemeColorMode.DARK, scale: 0.9 })
          .border({ width: 1, color: '#33FFFFFF' })

        Blank()

        Button('关闭')
          .buttonStyle(ButtonStyleMode.NORMAL)
          .controlSize(ControlSize.SMALL)
          .fontColor('#F7F3EF')
          .onClick(() => {
            this.previewVisible = false;
          })
      }
      .width('100%')
      .padding({
        left: Spacing.x4,
        right: Spacing.x4,
        top: Math.max(24, this.safeTopVp + 8)
      })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F0100D14')
  }

  @Builder
  TopMenu() {
    Row() {
      Button('+ 发动态')
        .buttonStyle(ButtonStyleMode.EMPHASIZED)
        .controlSize(ControlSize.SMALL)
        .enabled(this.hasAuth)
        .onClick(() => {
          this.onOpenCompose();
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
              message: '请先连接站点凭据以查看和发布动态。',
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
                this.loadMoments(true);
              }
            })
          }

          if (this.hasAuth && this.items.length > 0) {
            ChipGroup({
              items: this.categoryChipItems(),
              itemStyle: buildChipItemStyle(this.theme),
              selectedIndexes: this.selectedCategoryIndex(),
              multiple: false,
              chipGroupSpace: { itemSpace: 8, startSpace: 0, endSpace: 0 },
              chipGroupPadding: { top: 0, bottom: 0 },
              onChange: (indexes: Array<number>) => {
                const cats = this.categories();
                const idx = indexes.length > 0 ? indexes[0] : 0;
                this.selectedCategory = cats[idx] ?? '全部';
              }
            })
          }

          if (this.loading && this.items.length === 0) {
            LoadingBlock({ label: '正在加载动态...', theme: this.theme })
          } else if (this.hasAuth && !this.loading && this.filteredItems().length === 0) {
            EmptyBlock({
              title: '暂无动态',
              description: this.selectedCategory === '全部' ? '点击右上角发布你的第一条动态。' : '当前已加载的动态中没有该分类。',
              actionLabel: this.selectedCategory === '全部' ? '发动态' : '查看全部',
              theme: this.theme,
              onAction: () => {
                if (this.selectedCategory === '全部') {
                  this.onOpenCompose();
                } else {
                  this.selectedCategory = '全部';
                }
              }
            })
          } else {
            ForEach(this.filteredItems(), (item: MomentItem) => {
              Column({ space: Spacing.x3 }) {
                Row({ space: Spacing.x2 }) {
                  if (item.pinned) {
                    Text('置顶')
                      .fontSize(FontScale.micro)
                      .fontColor(this.theme.pinkText)
                      .backgroundColor(this.theme.pinkWash)
                      .borderRadius(LayoutMetrics.badgeRadius)
                      .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                  }
                  Text(item.category)
                    .fontSize(FontScale.caption)
                    .fontColor(this.theme.text3)
                  Text(formatShortDate(item.createdAt))
                    .fontSize(FontScale.caption)
                    .fontColor(this.theme.text3)
                    .fontFeature('"tnum" 1')
                  Text(item.visibility === 'private' ? '私密' : '公开')
                    .fontSize(FontScale.caption)
                    .fontColor(item.visibility === 'private' ? this.theme.warn : this.theme.text3)
                  Blank()
                  Row({ space: Spacing.x1 }) {
                    Button('编辑')
                      .buttonStyle(ButtonStyleMode.TEXTUAL)
                      .controlSize(ControlSize.SMALL)
                      .fontColor(this.theme.pinkText)
                      .onClick(() => {
                        this.onEditMoment(item);
                      })
                    Button(this.deletingId === item.id ? '删除中' : '删除')
                      .buttonStyle(ButtonStyleMode.TEXTUAL)
                      .controlSize(ControlSize.SMALL)
                      .role(ButtonRole.ERROR)
                      .enabled(this.deletingId.length === 0)
                      .onClick(() => {
                        this.confirmDelete(item);
                      })
                  }
                }
                .width('100%')
                .alignItems(VerticalAlign.Center)

                Text(item.body)
                  .fontSize(FontScale.body)
                  .lineHeight(22)
                  .fontColor(this.theme.text)
                  .width('100%')

                if (this.mediaKeysOf(item).length > 0) {
                  GridRow({ columns: 3, gutter: { x: 4, y: 4 } }) {
                    ForEach(this.mediaKeysOf(item), (key: string, imgIdx: number) => {
                      GridCol({ span: 1 }) {
                        Image(apiClient.mediaUrl(key, 360, 70))
                          .width('100%')
                          .aspectRatio(1)
                          .objectFit(ImageFit.Cover)
                          .backgroundColor(this.theme.surface2)
                          .borderRadius(LayoutMetrics.mediaRadius)
                          .onClick(() => {
                            this.openImagePreview(this.mediaKeysOf(item), imgIdx);
                          })
                      }
                    }, (key: string, imgIdx: number) => `${imgIdx}_${key}`)
                  }
                  .width('100%')
                }
              }
              .width('100%')
              .padding(Spacing.x4)
              .backgroundColor(this.theme.surface1)
              .borderRadius(LayoutMetrics.cardRadius)
            }, (item: MomentItem) => `${item.id}_${item.pinned}_${item.visibility}_${item.category}_${item.body.length}_${item.body.slice(0, 16)}_${this.mediaKeysOf(item).join(',')}`)

            if (this.items.length < this.total) {
              Button(this.loadingMore ? '加载中...' : `加载更多（${this.items.length}/${this.total}）`)
                .buttonStyle(ButtonStyleMode.NORMAL)
                .fontColor(this.theme.pinkText)
                .width('100%')
                .onClick(() => {
                  this.loadMoments(false);
                })
            }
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
        title: '动态',
        subtitle: `MOMENTS ${this.total}`,
        trailing: () => { this.TopMenu(); }
      })
    }
    .width('100%')
    .height('100%')
    .bindContentCover(this.previewVisible, this.ImageViewerBuilder(), {
      modalTransition: ModalTransition.ALPHA,
      backgroundColor: '#F0100D14',
      onDisappear: () => {
        this.previewVisible = false;
      }
    })
  }
}
