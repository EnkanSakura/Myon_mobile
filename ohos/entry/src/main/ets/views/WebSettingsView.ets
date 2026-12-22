import {
  DEFAULT_THEME_COLOR,
  SiteSettingsMap,
  SiteSettingsPatchPayload
} from '../model/Types';
import { FontScale, LayoutMetrics, Spacing } from '../theme/LayoutTokens';
import { buildHeaderBlurStops, headerBlurRadiusFor, normalizeHexColor, ThemeColors } from '../theme/ThemeTokens';
import { apiClient } from '../services/ApiClient';
import { LoadingBlock, StateNotice, TopBlurScrim } from '../components/CommonUi';

@Component
export struct WebSettingsView {
  @Prop theme: ThemeColors;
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
  onSettingsSaved: (settings: SiteSettingsMap) => void = () => {};

  @State loading: boolean = false;
  @State saving: boolean = false;
  @State errorText: string = '';
  @State headerScrolled: boolean = false;

  private scroller: Scroller = new Scroller();

  @State siteName: string = '';
  @State siteSubtitle: string = '';
  @State siteAuthor: string = '';
  @State siteDescription: string = '';
  @State themeColor: string = DEFAULT_THEME_COLOR;
  @State maintenanceEnabled: boolean = false;

  @State footerTech: string = '';
  @State footerIcp: string = '';
  @State footerRss: string = '';
  @State footerEmail: string = '';

  @State homeCoverImage: string = '';
  @State homeP2FigureA: string = '';
  @State homeP2FigureB: string = '';
  @State homeAfterwordBody: string = '';
  @State homeAfterwordSign: string = '';
  @State homeAfterwordNext: string = '';
  @State homeLinks: string = '[]';

  aboutToAppear(): void {
    this.syncMenu();
    if (this.hasAuth) {
      this.loadSettings();
    }
  }

  private syncMenu(): void {
    this.onBindAction(
      this.saving ? '保存中' : '保存',
      this.hasAuth && !this.saving && !this.loading,
      () => {
        this.saveAll();
      }
    );
  }

  private async loadSettings(): Promise<void> {
    if (!this.hasAuth) {
      return;
    }
    this.loading = true;
    this.errorText = '';
    this.syncMenu();
    const res = await apiClient.getAdminSettings();
    if (res.ok && res.data) {
      const s = res.data.settings;
      this.siteName = s.site_name;
      this.siteSubtitle = s.site_subtitle;
      this.siteAuthor = s.site_author;
      this.siteDescription = s.site_description;
      this.themeColor = s.theme_color || DEFAULT_THEME_COLOR;
      this.maintenanceEnabled = s.maintenance_enabled === 'true';
      this.footerTech = s.footer_tech;
      this.footerIcp = s.footer_icp;
      this.footerRss = s.footer_rss;
      this.footerEmail = s.footer_email;
      this.homeCoverImage = s.home_cover_image;
      this.homeP2FigureA = s.home_p2_figure_a;
      this.homeP2FigureB = s.home_p2_figure_b;
      this.homeAfterwordBody = s.home_afterword_body;
      this.homeAfterwordSign = s.home_afterword_sign;
      this.homeAfterwordNext = s.home_afterword_next;
      this.homeLinks = s.home_links;
    } else {
      this.errorText = res.message ?? '加载网页设置失败';
    }
    this.loading = false;
    this.syncMenu();
  }

  private async saveAll(): Promise<void> {
    if (this.saving || !this.hasAuth) {
      return;
    }
    const color = this.themeColor.trim().toUpperCase();
    if (!/^#[0-9A-F]{6}$/.test(color)) {
      this.errorText = '主题色须为 #RRGGBB 六位十六进制格式';
      return;
    }
    const rss = this.footerRss.trim();
    if (rss.length > 0 && !/^(\/|https?:\/\/)/.test(rss)) {
      this.errorText = 'RSS 地址须以 / 或 http(s):// 开头';
      return;
    }
    const cover = this.homeCoverImage.trim();
    if (cover.length === 0 || !/^(\/|https?:\/\/)/.test(cover)) {
      this.errorText = '封面图须以 / 或 http(s):// 开头';
      return;
    }
    const figA = this.homeP2FigureA.trim();
    const figB = this.homeP2FigureB.trim();
    if ((figA.length > 0 && !/^(\/|https?:\/\/)/.test(figA)) ||
        (figB.length > 0 && !/^(\/|https?:\/\/)/.test(figB))) {
      this.errorText = '装饰图须以 / 或 http(s):// 开头，或留空沿用封面';
      return;
    }
    try {
      const parsed: Object = JSON.parse(this.homeLinks);
      if (!Array.isArray(parsed)) {
        this.errorText = '首页链接须为合法 JSON 数组';
        return;
      }
    } catch {
      this.errorText = '首页链接 JSON 格式有误';
      return;
    }

    this.saving = true;
    this.errorText = '';
    this.syncMenu();
    const patch: SiteSettingsPatchPayload = {
      site_name: this.siteName,
      site_subtitle: this.siteSubtitle,
      site_author: this.siteAuthor,
      site_description: this.siteDescription,
      theme_color: color,
      maintenance_enabled: this.maintenanceEnabled ? 'true' : 'false',
      footer_tech: this.footerTech,
      footer_icp: this.footerIcp,
      footer_rss: rss,
      footer_email: this.footerEmail,
      home_cover_image: cover,
      home_p2_figure_a: figA,
      home_p2_figure_b: figB,
      home_afterword_body: this.homeAfterwordBody,
      home_afterword_sign: this.homeAfterwordSign,
      home_afterword_next: this.homeAfterwordNext,
      home_links: this.homeLinks
    };
    const res = await apiClient.updateAdminSettings(patch);
    this.saving = false;
    this.syncMenu();
    if (res.ok && res.data) {
      this.themeColor = res.data.settings.theme_color;
      this.maintenanceEnabled = res.data.settings.maintenance_enabled === 'true';
      this.onSettingsSaved(res.data.settings);
      this.onToast('网页设置已保存至 KV');
    } else {
      this.errorText = res.message ?? '保存网页设置失败';
    }
  }

  @Builder
  FieldLabel(label: string) {
    Text(label)
      .fontSize(FontScale.caption)
      .fontColor(this.theme.text3)
      .width('100%')
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Scroll(this.scroller) {
        Column({ space: Spacing.x4 }) {
          StateNotice({
            message: '此处编辑网站 KV site-settings:v1，仅影响线上网页；APP 主题色请到「设置」页独立调整。',
            tone: 'info',
            theme: this.theme
          })

          if (!this.hasAuth) {
            StateNotice({
              message: '配置凭据后可编辑网页设置',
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
              actionLabel: this.hasAuth ? '重试' : '',
              theme: this.theme,
              onAction: () => {
                this.loadSettings();
              }
            })
          }

          if (this.loading) {
            LoadingBlock({ label: '正在读取 KV 设置...', theme: this.theme })
          } else {
            // 维护模式
            Column({ space: Spacing.x2 }) {
              Text('站点状态').fontSize(FontScale.bodySm).fontWeight(FontWeight.Medium).fontColor(this.theme.text).width('100%')
              Row() {
                Column({ space: 2 }) {
                  Text('维护模式').fontSize(FontScale.body).fontColor(this.theme.text)
                  Text('开启后前台页面返回维护提示页').fontSize(FontScale.caption).fontColor(this.theme.text3)
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)
                Toggle({ type: ToggleType.Switch, isOn: this.maintenanceEnabled })
                  .selectedColor(this.theme.pink)
                  .enabled(this.hasAuth)
                  .onChange((next: boolean) => {
                    this.maintenanceEnabled = next;
                  })
              }
              .width('100%')
              .padding(Spacing.x4)
              .backgroundColor(this.theme.surface1)
              .borderRadius(LayoutMetrics.cardRadius)
            }
            .width('100%')

            // 站点身份与网站主题色
            Column({ space: Spacing.x2 }) {
              Text('站点身份与网站主题色').fontSize(FontScale.bodySm).fontWeight(FontWeight.Medium).fontColor(this.theme.text).width('100%')
              Column({ space: Spacing.x3 }) {
                Column({ space: 4 }) {
                  this.FieldLabel('站点名称')
                  TextInput({ text: this.siteName, placeholder: 'Myon' })
                    .maxLength(60).onChange((v: string) => { this.siteName = v; })
                }

                Row({ space: Spacing.x2 }) {
                  Column({ space: 4 }) {
                    this.FieldLabel('副标题')
                    TextInput({ text: this.siteSubtitle, placeholder: '同人志' })
                      .maxLength(60).onChange((v: string) => { this.siteSubtitle = v; })
                  }.layoutWeight(1)

                  Column({ space: 4 }) {
                    this.FieldLabel('作者')
                    TextInput({ text: this.siteAuthor, placeholder: 'Myon' })
                      .maxLength(60).onChange((v: string) => { this.siteAuthor = v; })
                  }.layoutWeight(1)
                }.width('100%')

                Column({ space: 4 }) {
                  this.FieldLabel('站点描述（SEO）')
                  TextArea({ text: this.siteDescription, placeholder: '一句话介绍站点' })
                    .height(68).maxLength(200).onChange((v: string) => { this.siteDescription = v; })
                }

                Column({ space: 4 }) {
                  this.FieldLabel('网站主题色（#RRGGBB，不影响本机 App）')
                  Row({ space: Spacing.x2 }) {
                    Circle()
                      .width(34)
                      .height(34)
                      .fill(normalizeHexColor(this.themeColor))
                      .stroke(this.theme.hairline)
                      .strokeWidth(1)
                    TextInput({ text: this.themeColor, placeholder: '#EC88C2' })
                      .layoutWeight(1)
                      .maxLength(7).onChange((v: string) => { this.themeColor = v; })
                    Button('默认粉')
                      .buttonStyle(ButtonStyleMode.NORMAL)
                      .controlSize(ControlSize.SMALL)
                      .fontColor(this.theme.pinkText)
                      .onClick(() => {
                        this.themeColor = DEFAULT_THEME_COLOR;
                      })
                  }.width('100%').alignItems(VerticalAlign.Center)
                }
              }
              .width('100%')
              .padding(Spacing.x4)
              .backgroundColor(this.theme.surface1)
              .borderRadius(LayoutMetrics.cardRadius)
            }
            .width('100%')

            // 页脚信息
            Column({ space: Spacing.x2 }) {
              Text('页脚信息').fontSize(FontScale.bodySm).fontWeight(FontWeight.Medium).fontColor(this.theme.text).width('100%')
              Column({ space: Spacing.x3 }) {
                Column({ space: 4 }) {
                  this.FieldLabel('技术支持（支持 <a> 白名单）')
                  TextInput({ text: this.footerTech })
                    .maxLength(500).onChange((v: string) => { this.footerTech = v; })
                }
                Column({ space: 4 }) {
                  this.FieldLabel('备案号')
                  TextInput({ text: this.footerIcp })
                    .maxLength(300).onChange((v: string) => { this.footerIcp = v; })
                }
                Row({ space: Spacing.x2 }) {
                  Column({ space: 4 }) {
                    this.FieldLabel('RSS 地址')
                    TextInput({ text: this.footerRss, placeholder: '/rss.xml' })
                      .maxLength(300).onChange((v: string) => { this.footerRss = v; })
                  }.layoutWeight(1)
                  Column({ space: 4 }) {
                    this.FieldLabel('联系邮箱')
                    TextInput({ text: this.footerEmail, placeholder: 'hi@myon.top' })
                      .maxLength(120).onChange((v: string) => { this.footerEmail = v; })
                  }.layoutWeight(1)
                }.width('100%')
              }
              .width('100%')
              .padding(Spacing.x4)
              .backgroundColor(this.theme.surface1)
              .borderRadius(LayoutMetrics.cardRadius)
            }
            .width('100%')

            // 首页图片与后记
            Column({ space: Spacing.x2 }) {
              Text('首页图片与后记').fontSize(FontScale.bodySm).fontWeight(FontWeight.Medium).fontColor(this.theme.text).width('100%')
              Column({ space: Spacing.x3 }) {
                Column({ space: 4 }) {
                  this.FieldLabel('封面图路径')
                  TextInput({ text: this.homeCoverImage, placeholder: '/media/cabinet.jpg' })
                    .maxLength(300).onChange((v: string) => { this.homeCoverImage = v; })
                }
                Column({ space: 4 }) {
                  this.FieldLabel('第 2 页装饰图 A（留空沿用封面）')
                  TextInput({ text: this.homeP2FigureA })
                    .maxLength(300).onChange((v: string) => { this.homeP2FigureA = v; })
                }
                Column({ space: 4 }) {
                  this.FieldLabel('第 2 页装饰图 B（留空沿用封面）')
                  TextInput({ text: this.homeP2FigureB })
                    .maxLength(300).onChange((v: string) => { this.homeP2FigureB = v; })
                }
                Column({ space: 4 }) {
                  this.FieldLabel('后记正文')
                  TextArea({ text: this.homeAfterwordBody })
                    .height(92).maxLength(600).onChange((v: string) => { this.homeAfterwordBody = v; })
                }
                Row({ space: Spacing.x2 }) {
                  Column({ space: 4 }) {
                    this.FieldLabel('后记落款')
                    TextInput({ text: this.homeAfterwordSign })
                      .maxLength(120).onChange((v: string) => { this.homeAfterwordSign = v; })
                  }.layoutWeight(1)
                  Column({ space: 4 }) {
                    this.FieldLabel('下期预告')
                    TextInput({ text: this.homeAfterwordNext })
                      .maxLength(80).onChange((v: string) => { this.homeAfterwordNext = v; })
                  }.layoutWeight(1)
                }.width('100%')
              }
              .width('100%')
              .padding(Spacing.x4)
              .backgroundColor(this.theme.surface1)
              .borderRadius(LayoutMetrics.cardRadius)
            }
            .width('100%')

            // 首页链接 JSON
            Column({ space: Spacing.x2 }) {
              Text('首页链接（JSON 数组）').fontSize(FontScale.bodySm).fontWeight(FontWeight.Medium).fontColor(this.theme.text).width('100%')
              Column({ space: 6 }) {
                Text('格式：[{"label":"名称","href":"链接"}]（最多 6 项）')
                  .fontSize(FontScale.micro).fontColor(this.theme.text3).width('100%')
                TextArea({ text: this.homeLinks })
                  .height(108).fontSize(FontScale.caption)
                  .maxLength(3000).onChange((v: string) => { this.homeLinks = v; })
              }
              .width('100%')
              .padding(Spacing.x4)
              .backgroundColor(this.theme.surface1)
              .borderRadius(LayoutMetrics.cardRadius)
            }
            .width('100%')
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
