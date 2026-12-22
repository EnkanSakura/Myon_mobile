import { RoutePlaceholderParam } from '../model/Types';
import { LayoutMetrics, Spacing } from '../theme/LayoutTokens';
import { ThemeColors } from '../theme/ThemeTokens';
import { EmptyBlock } from '../components/CommonUi';

@Component
export struct PlaceholderModuleView {
  @Prop theme: ThemeColors;
  @Prop safeTopVp: number = 38;
  @Prop currentBp: string = 'sm';
  @Prop param: RoutePlaceholderParam;
  onBack: () => void = () => {};

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Column() {
        EmptyBlock({
          title: `${this.param.title} · 待开放`,
          description: this.param.subtitle,
          actionLabel: '返回上一页',
          theme: this.theme,
          onAction: () => {
            this.onBack();
          }
        })
      }
      .width('100%')
      .padding({
        left: LayoutMetrics.marginFor(this.currentBp),
        right: LayoutMetrics.marginFor(this.currentBp),
        top: this.safeTopVp + LayoutMetrics.topBarHeight + Spacing.x6
      })
    }
    .width('100%')
    .height('100%')
    .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
  }
}
