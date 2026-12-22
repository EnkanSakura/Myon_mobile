import { SegmentButton, SegmentButtonItemTuple, SegmentButtonOptions, uiMaterial } from '@kit.ArkUI';
import {
  APP_ACCENT_PRESETS,
  AccentPreset,
  AppSettings,
  DEFAULT_THEME_COLOR,
  ThemeMode
} from '../model/Types';
import { FontScale, LayoutMetrics, Spacing } from '../theme/LayoutTokens';
import {
  IMMERSIVE_TIERS,
  buildCapsuleSegmentOptions,
  buildHeaderBlurStops,
  headerBlurRadiusFor,
  normalizeHexColor,
  resolveImmersiveMeta,
  snapGlassIntensity,
  ThemeColors
} from '../theme/ThemeTokens';
import { MediaPipeline } from '../services/MediaPipeline';
import { ImmersiveHeaderBar, TopBlurScrim } from '../components/CommonUi';

@Component
export struct AppSettingsView {
  @Prop @Watch('onThemeChanged') theme: ThemeColors;
  @Prop safeTopVp: number = 38;
  @Prop safeBottomVp: number = 16;
  @Prop windowHeightVp: number = 809;
  @Prop currentBp: string = 'sm';
  @Prop @Watch('onSettingsChanged') settings: AppSettings;
  @Prop hasAuth: boolean = false;

  onUpdateSettings: (next: AppSettings) => void = () => {};
  onOpenAuth: () => void = () => {};
  onToast: (msg: string) => void = () => {};
  onScrollDelta: (deltaY: number, offsetY: number) => void = () => {};

  @State cacheSizeText: string = '0 B';
  @State materialSupportText: string = '';
  @State customHexInput: string = DEFAULT_THEME_COLOR;
  @State headerScrolled: boolean = false;

  @State themeModeOptions: SegmentButtonOptions = SegmentButtonOptions.capsule({
    buttons: [
      { text: '跟随系统' },
      { text: '浅色' },
      { text: '深色' }
    ] as SegmentButtonItemTuple,
    multiply: false,
    fontSize: FontScale.bodySm
  });
  @State @Watch('onThemeModeIndexChanged') themeModeIndexes: number[] = [0];

  @State glassOptions: SegmentButtonOptions = SegmentButtonOptions.capsule({
    buttons: [
      { text: '极厚' },
      { text: '厚' },
      { text: '常规' },
      { text: '薄' },
      { text: '超薄' }
    ] as SegmentButtonItemTuple,
    multiply: false,
    fontSize: FontScale.caption
  });
  @State @Watch('onGlassIndexChanged') glassIndexes: number[] = [3];

  private syncingFromProps: boolean = false;
  private scroller: Scroller = new Scroller();
  private lastOffsetY: number = 0;

  aboutToAppear(): void {
    this.refreshSegmentOptions();
    this.syncSegmentIndexes();
    this.customHexInput = this.settings.accentHex;
    this.refreshCacheSize();
    this.detectSystemMaterial();
  }

  onThemeChanged(): void {
    this.refreshSegmentOptions();
  }

  private refreshSegmentOptions(): void {
    this.themeModeOptions = buildCapsuleSegmentOptions(
      [
        { text: '跟随系统' },
        { text: '浅色' },
        { text: '深色' }
      ] as SegmentButtonItemTuple,
      this.theme,
      FontScale.bodySm
    );
    this.glassOptions = buildCapsuleSegmentOptions(
      [
        { text: '极厚' },
        { text: '厚' },
        { text: '常规' },
        { text: '薄' },
        { text: '超薄' }
      ] as SegmentButtonItemTuple,
      this.theme,
      FontScale.caption
    );
  }

  onSettingsChanged(): void {
    this.syncSegmentIndexes();
    this.customHexInput = this.settings.accentHex;
  }

  private syncSegmentIndexes(): void {
    this.syncingFromProps = true;
    const modeIdx = this.settings.themeMode === 'light' ? 1 : this.settings.themeMode === 'dark' ? 2 : 0;
    if (this.themeModeIndexes[0] !== modeIdx) {
      this.themeModeIndexes = [modeIdx];
    }
    const snapped = snapGlassIntensity(this.settings.glassIntensity);
    let tierIdx = 3;
    for (let i = 0; i < IMMERSIVE_TIERS.length; i++) {
      if (IMMERSIVE_TIERS[i].value === snapped) {
        tierIdx = i;
        break;
      }
    }
    if (this.glassIndexes[0] !== tierIdx) {
      this.glassIndexes = [tierIdx];
    }
    this.syncingFromProps = false;
  }

  onThemeModeIndexChanged(): void {
    if (this.syncingFromProps || this.themeModeIndexes.length === 0) {
      return;
    }
    const idx = this.themeModeIndexes[0];
    const mode: ThemeMode = idx === 1 ? 'light' : idx === 2 ? 'dark' : 'system';
    if (mode !== this.settings.themeMode) {
      this.updateSettings(mode, this.settings.autoHideNav, this.settings.glassIntensity, this.settings.accentHex);
    }
  }

  onGlassIndexChanged(): void {
    if (this.syncingFromProps || this.glassIndexes.length === 0) {
      return;
    }
    const idx = this.glassIndexes[0];
    if (idx >= 0 && idx < IMMERSIVE_TIERS.length) {
      const value = IMMERSIVE_TIERS[idx].value;
      if (value !== snapGlassIntensity(this.settings.glassIntensity)) {
        this.updateSettings(this.settings.themeMode, this.settings.autoHideNav, value, this.settings.accentHex);
      }
    }
  }

  private refreshCacheSize(): void {
    this.cacheSizeText = MediaPipeline.formatBytes(MediaPipeline.getCacheSizeBytes());
  }

  private detectSystemMaterial(): void {
    try {
      const supported = uiMaterial.isImmersiveMaterialSupported();
      if (!supported) {
        this.materialSupportText = '当前设备不支持沉浸式系统材质，已回退默认背景';
        return;
      }
      const level = uiMaterial.getGlobalMaterialLevel();
      const levelName = level === uiMaterial.MaterialLevel.EXQUISITE
        ? 'EXQUISITE（高算力）'
        : level === uiMaterial.MaterialLevel.GENTLE
          ? 'GENTLE（中算力）'
          : 'SMOOTH（低算力）';
      this.materialSupportText = `系统材质：已支持 · ${levelName}`;
    } catch {
      this.materialSupportText = '系统材质能力检测暂不可用';
    }
  }

  private updateSettings(mode: ThemeMode, autoHide: boolean, glass: number, accentHex: string): void {
    const next: AppSettings = {
      themeMode: mode,
      autoHideNav: autoHide,
      glassIntensity: snapGlassIntensity(glass),
      baseUrl: this.settings.baseUrl,
      authMode: this.settings.authMode,
      accentHex: normalizeHexColor(accentHex)
    };
    this.onUpdateSettings(next);
  }

  private applyCustomHex(): void {
    const cleaned = this.customHexInput.trim().toUpperCase();
    if (!/^#[0-9A-F]{6}$/.test(cleaned)) {
      this.onToast('请输入合法的 #RRGGBB 颜色值');
      return;
    }
    this.updateSettings(this.settings.themeMode, this.settings.autoHideNav, this.settings.glassIntensity, cleaned);
    this.onToast(`已应用主题色 ${cleaned}`);
  }

  @Builder
  TopMenu() {
    Row() {
      Text('v1.0.0')
        .fontSize(FontScale.micro)
        .fontColor(this.theme.text3)
        .fontFeature('"tnum" 1')
    }
    .alignItems(VerticalAlign.Center)
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Scroll(this.scroller) {
        Column({ space: Spacing.x4 }) {
          // 外观与主题色
          Column({ space: Spacing.x2 }) {
            Row() {
              Text('外观与交互')
                .fontSize(FontScale.bodySm)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.theme.text)
              Blank()
              Text('仅影响本机 App')
                .fontSize(FontScale.micro)
                .fontColor(this.theme.text3)
            }
            .width('100%')

            Column({ space: Spacing.x4 }) {
              Column({ space: 8 }) {
                Text('主题模式')
                  .fontSize(FontScale.caption)
                  .fontColor(this.theme.text2)
                SegmentButton({
                  options: this.themeModeOptions,
                  selectedIndexes: $themeModeIndexes
                })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)

              Column({ space: Spacing.x2 }) {
                Row() {
                  Text('APP 主题色')
                    .fontSize(FontScale.caption)
                    .fontColor(this.theme.text2)
                  Blank()
                  Text(normalizeHexColor(this.settings.accentHex))
                    .fontSize(FontScale.caption)
                    .fontColor(this.theme.pinkText)
                    .fontFeature('"tnum" 1')
                }
                .width('100%')

                GridRow({ columns: 6, gutter: { x: Spacing.x2, y: Spacing.x2 } }) {
                  ForEach(APP_ACCENT_PRESETS, (preset: AccentPreset) => {
                    GridCol({ span: 1 }) {
                      Column({ space: 4 }) {
                        Stack({ alignContent: Alignment.Center }) {
                          Circle()
                            .width(34)
                            .height(34)
                            .fill(preset.hex)
                            .stroke(
                              normalizeHexColor(this.settings.accentHex) === preset.hex ? this.theme.text : Color.Transparent
                            )
                            .strokeWidth(2)
                          if (normalizeHexColor(this.settings.accentHex) === preset.hex) {
                            Text('✓')
                              .fontSize(FontScale.caption)
                              .fontWeight(FontWeight.Bold)
                              .fontColor('#FFFFFF')
                          }
                        }
                        Text(preset.name)
                          .fontSize(FontScale.micro)
                          .fontColor(
                            normalizeHexColor(this.settings.accentHex) === preset.hex ? this.theme.text : this.theme.text3
                          )
                      }
                      .width('100%')
                      .alignItems(HorizontalAlign.Center)
                      .onClick(() => {
                        this.updateSettings(
                          this.settings.themeMode,
                          this.settings.autoHideNav,
                          this.settings.glassIntensity,
                          preset.hex
                        );
                      })
                    }
                  }, (preset: AccentPreset) => `${preset.hex}_${normalizeHexColor(this.settings.accentHex) === preset.hex}`)
                }
                .width('100%')

                Row({ space: Spacing.x2 }) {
                  TextInput({ text: this.customHexInput, placeholder: '#EC88C2' })
                    .layoutWeight(1)
                    .maxLength(7)
                    .onChange((val: string) => {
                      this.customHexInput = val;
                    })
                  Button('应用')
                    .buttonStyle(ButtonStyleMode.NORMAL)
                    .controlSize(ControlSize.SMALL)
                    .fontColor(this.theme.pinkText)
                    .onClick(() => {
                      this.applyCustomHex();
                    })
                  Button('默认')
                    .buttonStyle(ButtonStyleMode.TEXTUAL)
                    .controlSize(ControlSize.SMALL)
                    .fontColor(this.theme.pinkText)
                    .onClick(() => {
                      this.updateSettings(
                        this.settings.themeMode,
                        this.settings.autoHideNav,
                        this.settings.glassIntensity,
                        DEFAULT_THEME_COLOR
                      );
                    })
                }
                .width('100%')
                .alignItems(VerticalAlign.Center)
              }
              .width('100%')

              Row() {
                Column({ space: 2 }) {
                  Text('底栏上滑自动隐藏')
                    .fontSize(FontScale.body)
                    .fontColor(this.theme.text)
                  Text('向下浏览内容时收起悬浮胶囊底栏')
                    .fontSize(FontScale.caption)
                    .fontColor(this.theme.text3)
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)
                Toggle({ type: ToggleType.Switch, isOn: this.settings.autoHideNav })
                  .selectedColor(this.theme.pink)
                  .onChange((next: boolean) => {
                    if (next !== this.settings.autoHideNav) {
                      this.updateSettings(this.settings.themeMode, next, this.settings.glassIntensity, this.settings.accentHex);
                    }
                  })
              }
              .width('100%')
              .constraintSize({ minHeight: LayoutMetrics.touchTarget })

              Column({ space: 8 }) {
                Row() {
                  Text('沉浸光感档位')
                    .fontSize(FontScale.body)
                    .fontColor(this.theme.text)
                  Blank()
                  Text(resolveImmersiveMeta(this.settings.glassIntensity).shortLabel)
                    .fontSize(FontScale.caption)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.theme.pinkText)
                }
                .width('100%')
                SegmentButton({
                  options: this.glassOptions,
                  selectedIndexes: $glassIndexes
                })
                Text(`${resolveImmersiveMeta(this.settings.glassIntensity).styleLabel} · ${resolveImmersiveMeta(this.settings.glassIntensity).desc}`)
                  .fontSize(FontScale.caption)
                  .fontColor(this.theme.text3)
                  .width('100%')
                if (this.materialSupportText.length > 0) {
                  Text(this.materialSupportText)
                    .fontSize(FontScale.micro)
                    .fontColor(this.theme.text3)
                    .width('100%')
                }
              }
              .width('100%')
            }
            .width('100%')
            .padding(Spacing.x4)
            .backgroundColor(this.theme.surface1)
            .borderRadius(LayoutMetrics.cardRadius)
          }
          .width('100%')

          // 连接与安全
          Column({ space: Spacing.x2 }) {
            Row() {
              Text('连接与安全')
                .fontSize(FontScale.bodySm)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.theme.text)
              Blank()
              Text('ASSET')
                .fontSize(FontScale.micro)
                .fontColor(this.theme.text3)
            }
            .width('100%')

            Row() {
              Column({ space: 2 }) {
                Text('服务地址与鉴权凭据')
                  .fontSize(FontScale.body)
                  .fontColor(this.theme.text)
                Text(`${this.settings.baseUrl} · ${this.settings.authMode === 'service_token' ? 'Service Token' : 'ADMIN_TOKEN'}`)
                  .fontSize(FontScale.caption)
                  .fontColor(this.theme.text3)
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)
              Row({ space: 6 }) {
                Circle()
                  .width(6)
                  .height(6)
                  .fill(this.hasAuth ? this.theme.ok : this.theme.warn)
                Text(this.hasAuth ? '已配置 ›' : '未配置 ›')
                  .fontSize(FontScale.caption)
                  .fontColor(this.theme.text2)
              }
            }
            .width('100%')
            .constraintSize({ minHeight: 60 })
            .padding({ left: Spacing.x4, right: Spacing.x4 })
            .backgroundColor(this.theme.surface1)
            .borderRadius(LayoutMetrics.cardRadius)
            .onClick(() => {
              this.onOpenAuth();
            })
          }
          .width('100%')

          // 媒体与缓存
          Column({ space: Spacing.x2 }) {
            Row() {
              Text('媒体与缓存')
                .fontSize(FontScale.bodySm)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.theme.text)
              Blank()
              Text('CACHE')
                .fontSize(FontScale.micro)
                .fontColor(this.theme.text3)
            }
            .width('100%')

            Column() {
              Row() {
                Column({ space: 2 }) {
                  Text('上传前转码参数')
                    .fontSize(FontScale.body)
                    .fontColor(this.theme.text)
                  Text('WebP · q85 · 长边 2560px · 上限 8MB')
                    .fontSize(FontScale.caption)
                    .fontColor(this.theme.text3)
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)
              }
              .width('100%')
              .constraintSize({ minHeight: 56 })
              .border({ width: { bottom: 1 }, color: this.theme.hairline })

              Row() {
                Column({ space: 2 }) {
                  Text('本地缓存')
                    .fontSize(FontScale.body)
                    .fontColor(this.theme.text)
                  Text(`当前占用 ${this.cacheSizeText}`)
                    .fontSize(FontScale.caption)
                    .fontColor(this.theme.text3)
                    .fontFeature('"tnum" 1')
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)
                Button('清理')
                  .buttonStyle(ButtonStyleMode.TEXTUAL)
                  .controlSize(ControlSize.SMALL)
                  .fontColor(this.theme.pinkText)
                  .onClick(() => {
                    MediaPipeline.clearCache();
                    this.refreshCacheSize();
                    this.onToast('已清理本地缓存');
                  })
              }
              .width('100%')
              .constraintSize({ minHeight: 56 })
            }
            .width('100%')
            .padding({ left: Spacing.x4, right: Spacing.x4 })
            .backgroundColor(this.theme.surface1)
            .borderRadius(LayoutMetrics.cardRadius)
          }
          .width('100%')

          // 关于应用
          Row() {
            Column({ space: 2 }) {
              Text('Myon 移动控制台')
                .fontSize(FontScale.body)
                .fontColor(this.theme.text)
              Text('top.myon.myon_mobile · API 26.0.0')
                .fontSize(FontScale.caption)
                .fontColor(this.theme.text3)
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
            Text('1.0.0')
              .fontSize(FontScale.caption)
              .fontColor(this.theme.text3)
              .fontFeature('"tnum" 1')
          }
          .width('100%')
          .constraintSize({ minHeight: 56 })
          .padding({ left: Spacing.x4, right: Spacing.x4 })
          .backgroundColor(this.theme.surface1)
          .borderRadius(LayoutMetrics.cardRadius)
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
      .linearGradientBlur(headerBlurRadiusFor(this.settings.glassIntensity), {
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
        glassIntensity: this.settings.glassIntensity,
        title: 'APP 设置',
        subtitle: 'SETTINGS',
        trailing: () => { this.TopMenu(); }
      })
    }
    .width('100%')
    .height('100%')
  }
}
