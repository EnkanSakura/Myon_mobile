import { FontScale, LayoutMetrics, Spacing } from '../theme/LayoutTokens';
import { buildTabImmersiveMaterial, ThemeColors } from '../theme/ThemeTokens';

/**
 * 沉浸光感背景层：顶部与左下柔和主题色氛围光晕（铺满安全区）
 */
@Component
export struct AmbientBackdrop {
  @Prop theme: ThemeColors;

  build() {
    Stack() {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor(this.theme.canvas)

      Column()
        .width('100%')
        .height(340)
        .position({ x: 0, y: 0 })
        .radialGradient({
          center: ['50%', '-10%'],
          radius: '90%',
          colors: [
            [this.theme.ambientTop, 0.0],
            ['#00000000', 1.0]
          ]
        })

      Column()
        .width('100%')
        .height(260)
        .alignSelf(ItemAlign.End)
        .position({ x: 0, y: '72%' })
        .radialGradient({
          center: ['20%', '96%'],
          radius: '80%',
          colors: [
            [this.theme.ambientBottom, 0.0],
            ['#00000000', 1.0]
          ]
        })
    }
    .width('100%')
    .height('100%')
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .hitTestBehavior(HitTestMode.None)
  }
}

/**
 * 顶部渐变遮罩层：与 Scroll 的 linearGradientBlur 配合，保障状态栏/标题栏/子页签下方滚动内容平滑过渡且前景文字清晰可读。
 */
@Component
export struct TopBlurScrim {
  @Prop theme: ThemeColors;
  @Prop headerHeight: number = 95;
  @Prop active: boolean = false;

  build() {
    Column()
      .width('100%')
      .height(this.headerHeight + 24)
      .linearGradient({
        direction: GradientDirection.Bottom,
        colors: [
          [this.theme.isDark ? '#2E17131A' : '#38F7F3EF', 0.0],
          [this.theme.isDark ? '#1417131A' : '#1AF7F3EF', 0.78],
          [this.theme.isDark ? '#0017131A' : '#00F7F3EF', 1.0]
        ]
      })
      .opacity(this.active ? 1 : 0)
      .animation({ duration: 200, curve: Curve.FastOutSlowIn })
      .hitTestBehavior(HitTestMode.None)
  }
}

@Builder
function emptyHeaderTrailing() {}

/**
 * 沉浸式顶部标题栏：位于全屏内容之上并通过 safeTopVp 避让状态栏，底色完全透明不裁切底层滚动内容。
 */
@Component
export struct ImmersiveHeaderBar {
  @Prop theme: ThemeColors;
  @Prop safeTopVp: number = 38;
  @Prop glassIntensity: number = 75;
  @Prop title: string = '';
  @Prop subtitle: string = '';
  @Prop showBack: boolean = false;
  onBack: () => void = () => {};
  @BuilderParam trailing: () => void = emptyHeaderTrailing;

  build() {
    Column() {
      Row({ space: Spacing.x3 }) {
        if (this.showBack) {
          Button({ type: ButtonType.Circle }) {
            SymbolGlyph($r('sys.symbol.chevron_backward'))
              .fontSize(20)
              .fontColor([this.theme.text])
          }
          .width(40)
          .height(40)
          .padding(0)
          .backgroundColor(Color.Transparent)
          .systemMaterial(buildTabImmersiveMaterial(this.theme.isDark, this.glassIntensity))
          .onClick(() => {
            this.onBack();
          })
        }

        Column({ space: 1 }) {
          Text(this.title)
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.theme.text)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          if (this.subtitle.length > 0) {
            Text(this.subtitle)
              .fontSize(FontScale.micro)
              .fontColor(this.theme.text3)
              .maxLines(1)
          }
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        this.trailing()
      }
      .width('100%')
      .height(LayoutMetrics.topBarHeight)
      .padding({ left: Spacing.x4, right: Spacing.x4 })
      .alignItems(VerticalAlign.Center)
    }
    .width('100%')
    .padding({ top: this.safeTopVp })
    .hitTestBehavior(HitTestMode.Transparent)
  }
}

/**
 * 状态提示条（原生圆角卡片 + 语义色指示 + 原生文字按钮）
 */
@Component
export struct StateNotice {
  @Prop message: string = '';
  @Prop tone: 'info' | 'ok' | 'warn' | 'error' = 'info';
  @Prop actionLabel: string = '';
  @Prop theme: ThemeColors;
  onAction: () => void = () => {};

  private accentColor(): string {
    if (this.tone === 'ok') {
      return this.theme.ok;
    }
    if (this.tone === 'warn') {
      return this.theme.warn;
    }
    if (this.tone === 'error') {
      return this.theme.danger;
    }
    return this.theme.pink;
  }

  build() {
    Row({ space: Spacing.x3 }) {
      Column()
        .width(3)
        .height(28)
        .borderRadius(2)
        .backgroundColor(this.accentColor())

      Text(this.message)
        .fontSize(FontScale.bodySm)
        .fontColor(this.theme.text)
        .layoutWeight(1)
        .maxLines(3)

      if (this.actionLabel.length > 0) {
        Button(this.actionLabel)
          .buttonStyle(ButtonStyleMode.TEXTUAL)
          .controlSize(ControlSize.SMALL)
          .fontColor(this.theme.pinkText)
          .onClick(() => {
            this.onAction();
          })
      }
    }
    .width('100%')
    .padding({ left: Spacing.x3, right: Spacing.x3, top: Spacing.x3, bottom: Spacing.x3 })
    .backgroundColor(this.theme.surface1)
    .borderRadius(LayoutMetrics.controlRadius)
    .alignItems(VerticalAlign.Center)
  }
}

/**
 * 空状态块（原生圆角容器 + 一句话 + 可选原生按钮）
 */
@Component
export struct EmptyBlock {
  @Prop title: string = '暂无内容';
  @Prop description: string = '';
  @Prop actionLabel: string = '';
  @Prop theme: ThemeColors;
  onAction: () => void = () => {};

  build() {
    Column({ space: Spacing.x2 }) {
      Text(this.title)
        .fontSize(FontScale.body)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.theme.text)

      if (this.description.length > 0) {
        Text(this.description)
          .fontSize(FontScale.caption)
          .fontColor(this.theme.text3)
          .textAlign(TextAlign.Center)
      }

      if (this.actionLabel.length > 0) {
        Button(this.actionLabel)
          .buttonStyle(ButtonStyleMode.NORMAL)
          .controlSize(ControlSize.SMALL)
          .fontColor(this.theme.pinkText)
          .margin({ top: Spacing.x1 })
          .onClick(() => {
            this.onAction();
          })
      }
    }
    .width('100%')
    .padding({ top: Spacing.x8, bottom: Spacing.x8, left: Spacing.x4, right: Spacing.x4 })
    .backgroundColor(this.theme.surface1)
    .borderRadius(LayoutMetrics.cardRadius)
    .alignItems(HorizontalAlign.Center)
  }
}

/**
 * 加载态占位（原生 LoadingProgress）
 */
@Component
export struct LoadingBlock {
  @Prop label: string = '加载中...';
  @Prop theme: ThemeColors;

  build() {
    Row({ space: Spacing.x3 }) {
      LoadingProgress()
        .width(20)
        .height(20)
        .color(this.theme.pink)
      Text(this.label)
        .fontSize(FontScale.bodySm)
        .fontColor(this.theme.text3)
    }
    .width('100%')
    .padding({ top: Spacing.x6, bottom: Spacing.x6 })
    .justifyContent(FlexAlign.Center)
    .alignItems(VerticalAlign.Center)
  }
}
