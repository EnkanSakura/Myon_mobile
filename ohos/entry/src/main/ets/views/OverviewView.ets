import { SiteStats, TopTabKey, TrafficDay, TrafficSummary } from '../model/Types';
import { FontScale, LayoutMetrics, Spacing } from '../theme/LayoutTokens';
import { buildHeaderBlurStops, headerBlurRadiusFor, ThemeColors } from '../theme/ThemeTokens';
import { computeDeltaPercent, formatMonthDay, formatNumber, formatShortDate } from '../utils/FormatUtils';
import { ImmersiveHeaderBar, LoadingBlock, StateNotice, TopBlurScrim } from '../components/CommonUi';

@Component
export struct OverviewView {
  @Prop theme: ThemeColors;
  @Prop safeTopVp: number = 38;
  @Prop safeBottomVp: number = 16;
  @Prop windowHeightVp: number = 809;
  @Prop currentBp: string = 'sm';
  @Prop glassIntensity: number = 75;
  @Prop stats: SiteStats | null = null;
  @Prop traffic: TrafficSummary | null = null;
  @Prop maintenanceEnabled: boolean = false;
  @Prop loading: boolean = false;
  @Prop maintBusy: boolean = false;
  @Prop errorText: string = '';
  @Prop hasAuth: boolean = false;

  onRefresh: () => void = () => {};
  onToggleMaintenance: (next: boolean) => void = () => {};
  onOpenCompose: () => void = () => {};
  onNavigateTab: (tab: TopTabKey) => void = () => {};
  onOpenMedia: () => void = () => {};
  onOpenAuth: () => void = () => {};
  onOpenGallery: () => void = () => {};
  onOpenTools: () => void = () => {};
  onScrollDelta: (deltaY: number, offsetY: number) => void = () => {};

  @State headerScrolled: boolean = false;

  private scroller: Scroller = new Scroller();
  private lastOffsetY: number = 0;

  private peakValue(): number {
    const days = this.traffic?.days ?? [];
    let peak = 1;
    for (let i = 0; i < days.length; i++) {
      if (days[i].pv > peak) {
        peak = days[i].pv;
      }
    }
    return peak;
  }

  private peakDay(): TrafficDay | null {
    const days = this.traffic?.days ?? [];
    if (days.length === 0) {
      return null;
    }
    let best = days[0];
    for (let i = 1; i < days.length; i++) {
      if (days[i].pv > best.pv) {
        best = days[i];
      }
    }
    return best;
  }

  private todayPv(): number {
    const days = this.traffic?.days ?? [];
    if (this.traffic?.today) {
      return this.traffic.today.pv;
    }
    return days.length > 0 ? days[days.length - 1].pv : 0;
  }

  private todayUv(): number {
    const days = this.traffic?.days ?? [];
    if (this.traffic?.today) {
      return this.traffic.today.uv;
    }
    return days.length > 0 ? days[days.length - 1].uv : 0;
  }

  private prevPv(): number {
    const days = this.traffic?.days ?? [];
    return days.length >= 2 ? days[days.length - 2].pv : 0;
  }

  private prevUv(): number {
    const days = this.traffic?.days ?? [];
    return days.length >= 2 ? days[days.length - 2].uv : 0;
  }

  @Builder
  TopMenu() {
    Row({ space: Spacing.x2 }) {
      Row({ space: 6 }) {
        Circle()
          .width(6)
          .height(6)
          .fill(this.maintenanceEnabled ? this.theme.warn : this.theme.ok)
        Text(this.maintenanceEnabled ? '维护中' : '营业中')
          .fontSize(FontScale.caption)
          .fontColor(this.theme.text2)
      }
      Toggle({ type: ToggleType.Switch, isOn: !this.maintenanceEnabled })
        .selectedColor(this.theme.pink)
        .enabled(!this.maintBusy && this.hasAuth)
        .onChange((open: boolean) => {
          if (open === this.maintenanceEnabled) {
            this.onToggleMaintenance(!open);
          }
        })
    }
    .alignItems(VerticalAlign.Center)
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Scroll(this.scroller) {
        Column({ space: Spacing.x4 }) {
          if (!this.hasAuth) {
            StateNotice({
              message: '未配置凭据，仅展示公开统计',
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
                this.onRefresh();
              }
            })
          }

          if (this.loading && !this.stats) {
            LoadingBlock({ label: '正在读取站点概况...', theme: this.theme })
          }

          // PV/UV + 30天趋势柱图
          Column({ space: Spacing.x3 }) {
            Row() {
              Column({ space: 4 }) {
                Text('今日 PV')
                  .fontSize(FontScale.caption)
                  .fontColor(this.theme.text3)
                Text(formatNumber(this.todayPv()))
                  .fontSize(FontScale.kpi)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.theme.text)
                  .fontFeature('"tnum" 1')
                Text(computeDeltaPercent(this.todayPv(), this.prevPv()))
                  .fontSize(FontScale.caption)
                  .fontColor(this.theme.ok)
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)

              Column()
                .width(1)
                .height(60)
                .backgroundColor(this.theme.hairline)
                .margin({ left: Spacing.x3, right: Spacing.x3 })

              Column({ space: 4 }) {
                Text('今日 UV')
                  .fontSize(FontScale.caption)
                  .fontColor(this.theme.text3)
                Text(formatNumber(this.todayUv()))
                  .fontSize(FontScale.kpi)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.theme.text)
                  .fontFeature('"tnum" 1')
                Text(computeDeltaPercent(this.todayUv(), this.prevUv()))
                  .fontSize(FontScale.caption)
                  .fontColor(this.theme.ok)
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)
            }
            .width('100%')
            .padding({ bottom: Spacing.x3 })
            .border({ width: { bottom: 1 }, color: this.theme.hairline })

            Row() {
              Text('30 天访问趋势')
                .fontSize(FontScale.bodySm)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.theme.text)
              Blank()
              if (this.peakDay()) {
                Text(`峰值 ${formatMonthDay(this.peakDay()!.date)} · ${formatNumber(this.peakDay()!.pv)}`)
                  .fontSize(FontScale.micro)
                  .fontColor(this.theme.text3)
              }
            }
            .width('100%')

            if ((this.traffic?.days ?? []).length > 0) {
              Column({ space: Spacing.x2 }) {
                Row({ space: 3 }) {
                  ForEach(this.traffic!.days, (d: TrafficDay) => {
                    Column()
                      .layoutWeight(1)
                      .height(Math.max(4, Math.round((d.pv / this.peakValue()) * 88)))
                      .backgroundColor(d.pv === this.peakValue() && d.pv > 0 ? this.theme.pink : this.theme.barMuted)
                      .borderRadius(3)
                  }, (d: TrafficDay) => `${d.date}_${d.pv}`)
                }
                .width('100%')
                .height(92)
                .alignItems(VerticalAlign.Bottom)
                .border({ width: { bottom: 1 }, color: this.theme.hairline })

                Row() {
                  Text(formatMonthDay(this.traffic!.days[0].date))
                    .fontSize(FontScale.micro)
                    .fontColor(this.theme.text3)
                  Blank()
                  Text(formatMonthDay(this.traffic!.days[Math.floor(this.traffic!.days.length / 2)].date))
                    .fontSize(FontScale.micro)
                    .fontColor(this.theme.text3)
                  Blank()
                  Text('今日')
                    .fontSize(FontScale.micro)
                    .fontColor(this.theme.text3)
                }
                .width('100%')
              }
            } else {
              Text(this.hasAuth ? '暂无访问明细' : '连接凭据后查看 30 天访问曲线')
                .fontSize(FontScale.caption)
                .fontColor(this.theme.text3)
                .width('100%')
                .textAlign(TextAlign.Center)
                .padding({ top: Spacing.x6, bottom: Spacing.x6 })
            }
          }
          .width('100%')
          .padding(Spacing.x4)
          .backgroundColor(this.theme.surface1)
          .borderRadius(LayoutMetrics.cardRadius)

          // 2×2 内容资产
          Column({ space: Spacing.x2 }) {
            Row() {
              Text('内容资产')
                .fontSize(FontScale.bodySm)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.theme.text)
              Blank()
              Text('STATS')
                .fontSize(FontScale.micro)
                .fontColor(this.theme.text3)
            }
            .width('100%')

            GridRow({
              columns: { xs: 2, sm: 4, md: 8, lg: 12 },
              gutter: { x: Spacing.x2, y: Spacing.x2 }
            }) {
              GridCol({ span: { xs: 1, sm: 2, md: 2, lg: 3 } }) {
                Column({ space: Spacing.x2 }) {
                  Text('文章').fontSize(FontScale.caption).fontColor(this.theme.text3)
                  Text(formatNumber(this.stats?.posts.published ?? 0))
                    .fontSize(FontScale.kpiSm)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.theme.text)
                    .fontFeature('"tnum" 1')
                  Text(`草稿 ${this.stats?.posts.draft ?? 0} 篇`)
                    .fontSize(FontScale.micro)
                    .fontColor(this.theme.text3)
                }
                .width('100%')
                .padding(Spacing.x4)
                .backgroundColor(this.theme.surface1)
                .borderRadius(LayoutMetrics.cardRadius)
                .alignItems(HorizontalAlign.Start)
                .onClick(() => {
                  this.onNavigateTab('articles');
                })
              }

              GridCol({ span: { xs: 1, sm: 2, md: 2, lg: 3 } }) {
                Column({ space: Spacing.x2 }) {
                  Text('动态').fontSize(FontScale.caption).fontColor(this.theme.text3)
                  Text(formatNumber(this.stats?.moments.total ?? 0))
                    .fontSize(FontScale.kpiSm)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.theme.text)
                    .fontFeature('"tnum" 1')
                  Text('已公开')
                    .fontSize(FontScale.micro)
                    .fontColor(this.theme.text3)
                }
                .width('100%')
                .padding(Spacing.x4)
                .backgroundColor(this.theme.surface1)
                .borderRadius(LayoutMetrics.cardRadius)
                .alignItems(HorizontalAlign.Start)
                .onClick(() => {
                  this.onNavigateTab('moments');
                })
              }

              GridCol({ span: { xs: 1, sm: 2, md: 2, lg: 3 } }) {
                Column({ space: Spacing.x2 }) {
                  Text('展柜').fontSize(FontScale.caption).fontColor(this.theme.text3)
                  Text(formatNumber(this.stats?.gallery.total ?? 0))
                    .fontSize(FontScale.kpiSm)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.theme.text)
                    .fontFeature('"tnum" 1')
                  Text(`陈列 ${this.stats?.gallery.displayed ?? 0} 件`)
                    .fontSize(FontScale.micro)
                    .fontColor(this.theme.text3)
                }
                .width('100%')
                .padding(Spacing.x4)
                .backgroundColor(this.theme.surface1)
                .borderRadius(LayoutMetrics.cardRadius)
                .alignItems(HorizontalAlign.Start)
                .onClick(() => {
                  this.onOpenGallery();
                })
              }

              GridCol({ span: { xs: 1, sm: 2, md: 2, lg: 3 } }) {
                Column({ space: Spacing.x2 }) {
                  Text('媒体').fontSize(FontScale.caption).fontColor(this.theme.text3)
                  Text(formatNumber(this.stats?.media.total ?? 0))
                    .fontSize(FontScale.kpiSm)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.theme.text)
                    .fontFeature('"tnum" 1')
                  Text('R2 存储')
                    .fontSize(FontScale.micro)
                    .fontColor(this.theme.text3)
                }
                .width('100%')
                .padding(Spacing.x4)
                .backgroundColor(this.theme.surface1)
                .borderRadius(LayoutMetrics.cardRadius)
                .alignItems(HorizontalAlign.Start)
                .onClick(() => {
                  this.onOpenMedia();
                })
              }
            }
          }
          .width('100%')

          // 站点状态与快捷发动态
          Column({ space: Spacing.x2 }) {
            Row() {
              Text('站点状态')
                .fontSize(FontScale.bodySm)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.theme.text)
              Blank()
              Button('+ 新建动态')
                .buttonStyle(ButtonStyleMode.EMPHASIZED)
                .controlSize(ControlSize.SMALL)
                .onClick(() => {
                  this.onOpenCompose();
                })
            }
            .width('100%')

            Column() {
              Row() {
                Column({ space: 2 }) {
                  Text('内容最近更新')
                    .fontSize(FontScale.body)
                    .fontColor(this.theme.text)
                  Text('来源于 /api/v1/stats')
                    .fontSize(FontScale.caption)
                    .fontColor(this.theme.text3)
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
                Text(formatShortDate(this.stats?.lastUpdated))
                  .fontSize(FontScale.caption)
                  .fontColor(this.theme.text3)
                  .fontFeature('"tnum" 1')
              }
              .width('100%')
              .height(56)
              .border({ width: { bottom: 1 }, color: this.theme.hairline })

              Row() {
                Column({ space: 2 }) {
                  Text(`追番收藏 · ${this.stats?.bangumi.total ?? 0} 条`)
                    .fontSize(FontScale.body)
                    .fontColor(this.theme.text)
                  Text(`在追 ${this.stats?.bangumi.watching ?? 0} 条 · 点击进入同步页`)
                    .fontSize(FontScale.caption)
                    .fontColor(this.theme.text3)
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
                Text('›')
                  .fontSize(FontScale.title)
                  .fontColor(this.theme.text3)
              }
              .width('100%')
              .height(56)
              .border({ width: { bottom: 1 }, color: this.theme.hairline })
              .onClick(() => {
                this.onNavigateTab('bangumi');
              })

              Row() {
                Column({ space: 2 }) {
                  Text(`站内工具 · ${this.stats?.tools.total ?? 0} 项`)
                    .fontSize(FontScale.body)
                    .fontColor(this.theme.text)
                  Text(`启用中 ${this.stats?.tools.enabled ?? 0} 项`)
                    .fontSize(FontScale.caption)
                    .fontColor(this.theme.text3)
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
                Text('›')
                  .fontSize(FontScale.title)
                  .fontColor(this.theme.text3)
              }
              .width('100%')
              .height(56)
              .onClick(() => {
                this.onOpenTools();
              })
            }
            .width('100%')
            .padding({ left: Spacing.x4, right: Spacing.x4 })
            .backgroundColor(this.theme.surface1)
            .borderRadius(LayoutMetrics.cardRadius)
          }
          .width('100%')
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
        title: 'MYON',
        subtitle: 'CONSOLE',
        trailing: () => { this.TopMenu(); }
      })
    }
    .width('100%')
    .height('100%')
  }
}
