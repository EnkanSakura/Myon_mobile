import { SiteStats } from '../model/Types';
import { FontScale, LayoutMetrics, Spacing } from '../theme/LayoutTokens';
import { buildHeaderBlurStops, headerBlurRadiusFor, ThemeColors } from '../theme/ThemeTokens';
import { formatNumber } from '../utils/FormatUtils';
import { ImmersiveHeaderBar, TopBlurScrim } from '../components/CommonUi';

interface MoreCardItem {
  id: string;
  title: string;
  subtitle: string;
  badge: string;
}

@Component
export struct MoreView {
  @Prop theme: ThemeColors;
  @Prop safeTopVp: number = 38;
  @Prop safeBottomVp: number = 16;
  @Prop windowHeightVp: number = 809;
  @Prop currentBp: string = 'sm';
  @Prop glassIntensity: number = 75;
  @Prop stats: SiteStats | null = null;
  @Prop baseUrl: string = 'https://myon.top';
  @Prop hasAuth: boolean = false;

  onOpenMedia: () => void = () => {};
  onOpenGallery: () => void = () => {};
  onOpenTools: () => void = () => {};
  onOpenWebSettings: () => void = () => {};
  onOpenAbout: () => void = () => {};
  onScrollDelta: (deltaY: number, offsetY: number) => void = () => {};

  @State headerScrolled: boolean = false;

  private scroller: Scroller = new Scroller();
  private lastOffsetY: number = 0;

  private cards(): MoreCardItem[] {
    const items: MoreCardItem[] = [
      {
        id: 'gallery',
        title: '展柜',
        subtitle: `陈列 ${this.stats?.gallery.displayed ?? 0} 件藏品`,
        badge: formatNumber(this.stats?.gallery.total ?? 0)
      },
      {
        id: 'tools',
        title: '工具',
        subtitle: '内置工具与外链',
        badge: formatNumber(this.stats?.tools.total ?? 0)
      },
      {
        id: 'web-settings',
        title: '网页设置',
        subtitle: '网站主题色 · 页脚 · 维护',
        badge: 'KV'
      },
      {
        id: 'media',
        title: '媒体库',
        subtitle: 'R2 原图与分类别名',
        badge: formatNumber(this.stats?.media.total ?? 0)
      },
      {
        id: 'about',
        title: '关于页',
        subtitle: 'README 与个人简介',
        badge: 'MD'
      }
    ];
    return items;
  }

  private handleCardClick(id: string): void {
    if (id === 'media') {
      this.onOpenMedia();
      return;
    }
    if (id === 'gallery') {
      this.onOpenGallery();
      return;
    }
    if (id === 'tools') {
      this.onOpenTools();
      return;
    }
    if (id === 'web-settings') {
      this.onOpenWebSettings();
      return;
    }
    this.onOpenAbout();
  }

  @Builder
  TopMenu() {
    Row({ space: 6 }) {
      Circle()
        .width(6)
        .height(6)
        .fill(this.hasAuth ? this.theme.ok : this.theme.warn)
      Text(this.baseUrl.replace('https://', '').replace('http://', ''))
        .fontSize(FontScale.caption)
        .fontColor(this.theme.text2)
    }
    .alignItems(VerticalAlign.Center)
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Scroll(this.scroller) {
          Column() {
            GridRow({
              columns: { xs: 2, sm: 4, md: 6, lg: 12 },
              gutter: { x: Spacing.x2, y: Spacing.x2 }
            }) {
              ForEach(this.cards(), (card: MoreCardItem) => {
                GridCol({ span: { xs: 2, sm: 2, md: 2, lg: 4 } }) {
                  Column({ space: Spacing.x3 }) {
                    Row() {
                      Text(card.badge)
                        .fontSize(FontScale.micro)
                        .fontColor(this.theme.text3)
                        .fontFeature('"tnum" 1')
                      Blank()
                      Text('›')
                        .fontSize(FontScale.bodyLg)
                        .fontColor(this.theme.text3)
                    }
                    .width('100%')

                    Column({ space: 2 }) {
                      Text(card.title)
                        .fontSize(FontScale.bodyLg)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(this.theme.text)
                      Text(card.subtitle)
                        .fontSize(FontScale.micro)
                        .fontColor(this.theme.text3)
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                    }
                    .alignItems(HorizontalAlign.Start)
                    .width('100%')
                  }
                  .width('100%')
                  .height(104)
                  .padding(Spacing.x4)
                  .backgroundColor(this.theme.surface1)
                  .borderRadius(LayoutMetrics.cardRadius)
                  .justifyContent(FlexAlign.SpaceBetween)
                  .onClick(() => {
                    this.handleCardClick(card.id);
                  })
                }
              }, (card: MoreCardItem) => `${card.id}_${card.badge}_${card.subtitle}`)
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
        title: '更多',
        subtitle: 'MORE',
        trailing: () => { this.TopMenu(); }
      })
    }
    .width('100%')
    .height('100%')
  }
}
