import { SegmentButton, SegmentButtonItemTuple, SegmentButtonOptions } from '@kit.ArkUI';
import { AppSettings, AuthCredentials, AuthMode, DEFAULT_BASE_URL } from '../model/Types';
import { FontScale, LayoutMetrics, Spacing } from '../theme/LayoutTokens';
import { buildCapsuleSegmentOptions, buildHeaderBlurStops, headerBlurRadiusFor, ThemeColors } from '../theme/ThemeTokens';
import { AppStorageService } from '../storage/AppStorageService';
import { apiClient } from '../services/ApiClient';
import { StateNotice, TopBlurScrim } from '../components/CommonUi';

@Component
export struct AuthView {
  @Prop @Watch('onThemeChanged') theme: ThemeColors;
  @Prop safeTopVp: number = 38;
  @Prop safeBottomVp: number = 16;
  @Prop windowHeightVp: number = 809;
  @Prop glassIntensity: number = 75;
  @Prop keyboardVp: number = 0;
  @Prop currentBp: string = 'sm';
  @Prop settings: AppSettings;

  onConnected: (settings: AppSettings, creds: AuthCredentials, maintEnabled: boolean) => void = () => {};
  onCleared: () => void = () => {};

  @State baseUrl: string = DEFAULT_BASE_URL;
  @State authMode: AuthMode = 'service_token';
  @State clientId: string = '';
  @State clientSecret: string = '';
  @State adminToken: string = '';
  @State busy: boolean = false;
  @State statusMessage: string = '';
  @State statusTone: 'info' | 'ok' | 'warn' | 'error' = 'info';
  @State headerScrolled: boolean = false;

  private scroller: Scroller = new Scroller();

  @State authModeOptions: SegmentButtonOptions = SegmentButtonOptions.capsule({
    buttons: [
      { text: 'Service Token' },
      { text: 'ADMIN_TOKEN' }
    ] as SegmentButtonItemTuple,
    multiply: false,
    fontSize: FontScale.bodySm
  });
  @State @Watch('onAuthModeIdxChange') authModeIndexes: number[] = [0];

  async aboutToAppear(): Promise<void> {
    this.refreshSegmentOptions();
    this.baseUrl = this.settings.baseUrl || DEFAULT_BASE_URL;
    this.authMode = this.settings.authMode;
    this.authModeIndexes = [this.authMode === 'admin_token' ? 1 : 0];
    const creds = await AppStorageService.loadCredentials();
    this.clientId = creds.clientId;
    this.clientSecret = creds.clientSecret;
    this.adminToken = creds.adminToken;
  }

  onThemeChanged(): void {
    this.refreshSegmentOptions();
  }

  private refreshSegmentOptions(): void {
    this.authModeOptions = buildCapsuleSegmentOptions(
      [
        { text: 'Service Token' },
        { text: 'ADMIN_TOKEN' }
      ] as SegmentButtonItemTuple,
      this.theme,
      FontScale.bodySm
    );
  }

  onAuthModeIdxChange(): void {
    if (this.authModeIndexes.length === 0) {
      return;
    }
    this.authMode = this.authModeIndexes[0] === 1 ? 'admin_token' : 'service_token';
  }

  private async verifyAndSave(): Promise<void> {
    if (this.busy) {
      return;
    }
    const cleanUrl = this.baseUrl.trim();
    if (!cleanUrl.startsWith('http://') && !cleanUrl.startsWith('https://')) {
      this.statusTone = 'error';
      this.statusMessage = '服务地址须以 https:// 或 http:// 开头';
      return;
    }
    const creds: AuthCredentials = {
      clientId: this.clientId.trim(),
      clientSecret: this.clientSecret.trim(),
      adminToken: this.adminToken.trim()
    };
    if (this.authMode === 'service_token' && (creds.clientId.length === 0 || creds.clientSecret.length === 0)) {
      this.statusTone = 'warn';
      this.statusMessage = '请填写完整的 CF-Access-Client-Id 与 Secret';
      return;
    }
    if (this.authMode === 'admin_token' && creds.adminToken.length === 0) {
      this.statusTone = 'warn';
      this.statusMessage = '请填写 ADMIN_TOKEN';
      return;
    }

    this.busy = true;
    this.statusTone = 'info';
    this.statusMessage = '正在验证站点连通性与鉴权...';
    apiClient.configure(cleanUrl, this.authMode, creds);
    const res = await apiClient.getAdminSettings();
    if (res.ok && res.data) {
      try {
        await AppStorageService.saveCredentials(creds);
      } catch (err) {
        this.busy = false;
        this.statusTone = 'error';
        this.statusMessage = err instanceof Error ? err.message : '保存凭据至 Asset Store 失败';
        return;
      }
      const nextSettings: AppSettings = {
        themeMode: this.settings.themeMode,
        autoHideNav: this.settings.autoHideNav,
        glassIntensity: this.settings.glassIntensity,
        baseUrl: cleanUrl,
        authMode: this.authMode,
        accentHex: this.settings.accentHex
      };
      AppStorageService.saveSettings(nextSettings);
      this.busy = false;
      this.statusTone = 'ok';
      this.statusMessage = '连接并验证成功';
      this.onConnected(
        nextSettings,
        creds,
        res.data.settings.maintenance_enabled === 'true'
      );
    } else {
      this.busy = false;
      this.statusTone = 'error';
      this.statusMessage = res.message ?? '验证失败，请核对地址与凭据';
    }
  }

  private confirmClear(): void {
    this.getUIContext().showAlertDialog({
      title: '清除已保存凭据',
      message: '将从本机 Asset Store 移除已保存的 Service Token 与 ADMIN_TOKEN。',
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: {
        value: '清除',
        fontColor: this.theme.danger,
        action: () => {
          this.clearAll();
        }
      }
    });
  }

  private async clearAll(): Promise<void> {
    await AppStorageService.clearCredentials();
    this.clientId = '';
    this.clientSecret = '';
    this.adminToken = '';
    apiClient.configure(this.baseUrl, this.authMode, { clientId: '', clientSecret: '', adminToken: '' });
    this.statusTone = 'info';
    this.statusMessage = '已清除本机保存的凭据';
    this.onCleared();
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Scroll(this.scroller) {
        Column({ space: Spacing.x4 }) {
          Column({ space: 6 }) {
            Text('连接 Myon 后台')
              .fontSize(FontScale.heading)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.theme.text)
            Text('凭据仅加密存于本机 Asset Store 关键资产库，不会随应用打包或上传至第三方。')
              .fontSize(FontScale.bodySm)
              .lineHeight(20)
              .fontColor(this.theme.text3)
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)

          Column({ space: Spacing.x3 }) {
            Column({ space: 6 }) {
              Text('服务基址（直连 Cloudflare）')
                .fontSize(FontScale.caption)
                .fontColor(this.theme.text2)
              TextInput({ text: this.baseUrl, placeholder: 'https://myon.top' })
                .onChange((val: string) => {
                  this.baseUrl = val;
                })
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)

            Column({ space: 6 }) {
              Text('鉴权模式')
                .fontSize(FontScale.caption)
                .fontColor(this.theme.text2)
              SegmentButton({
                options: this.authModeOptions,
                selectedIndexes: $authModeIndexes
              })
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)

            if (this.authMode === 'service_token') {
              Column({ space: 6 }) {
                Text('CF-Access-Client-Id')
                  .fontSize(FontScale.caption)
                  .fontColor(this.theme.text2)
                TextInput({ text: this.clientId, placeholder: 'xxxxxxxx.access' })
                  .onChange((val: string) => {
                    this.clientId = val;
                  })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)

              Column({ space: 6 }) {
                Text('CF-Access-Client-Secret')
                  .fontSize(FontScale.caption)
                  .fontColor(this.theme.text2)
                TextInput({ text: this.clientSecret, placeholder: '输入 Service Token Secret' })
                  .type(InputType.Password)
                  .onChange((val: string) => {
                    this.clientSecret = val;
                  })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            } else {
              Column({ space: 6 }) {
                Text('ADMIN_TOKEN')
                  .fontSize(FontScale.caption)
                  .fontColor(this.theme.text2)
                TextInput({ text: this.adminToken, placeholder: '输入本地/回退管理令牌' })
                  .type(InputType.Password)
                  .onChange((val: string) => {
                    this.adminToken = val;
                  })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }
          }
          .width('100%')
          .padding(Spacing.x4)
          .backgroundColor(this.theme.surface1)
          .borderRadius(LayoutMetrics.cardRadius)

          if (this.statusMessage.length > 0) {
            StateNotice({
              message: this.statusMessage,
              tone: this.statusTone,
              theme: this.theme
            })
          }

          Column({ space: Spacing.x2 }) {
            Button(this.busy ? '验证中...' : '验证并保存')
              .buttonStyle(ButtonStyleMode.EMPHASIZED)
              .width('100%')
              .height(LayoutMetrics.touchTarget)
              .enabled(!this.busy)
              .onClick(() => {
                this.verifyAndSave();
              })

            Button('清除已保存凭据')
              .buttonStyle(ButtonStyleMode.TEXTUAL)
              .role(ButtonRole.ERROR)
              .width('100%')
              .onClick(() => {
                this.confirmClear();
              })
          }
          .width('100%')
          .padding({ top: Spacing.x1 })
        }
        .width('100%')
        .padding({
          left: LayoutMetrics.marginFor(this.currentBp),
          right: LayoutMetrics.marginFor(this.currentBp),
          top: this.safeTopVp + LayoutMetrics.topBarHeight + Spacing.x2,
          bottom: Math.max(32, this.safeBottomVp + this.keyboardVp + 24)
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
