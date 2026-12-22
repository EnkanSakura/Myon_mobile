import { ConfigurationConstant } from '@kit.AbilityKit';
import { ThemeControl } from '@kit.ArkUI';
import {
  AppSettings,
  AuthCredentials,
  DEFAULT_BASE_URL,
  DEFAULT_GLASS_INTENSITY,
  DEFAULT_THEME_COLOR,
  MomentItem,
  PostItem,
  RoutePlaceholderParam,
  SiteSettingsMap,
  SiteStats,
  ThemeMode,
  TopTabKey,
  TrafficSummary
} from '../model/Types';
import {
  STORAGE_KEY_BREAKPOINT,
  STORAGE_KEY_INDICATOR_BOTTOM,
  STORAGE_KEY_KEYBOARD_HEIGHT,
  STORAGE_KEY_STATUS_TOP,
  STORAGE_KEY_SYSTEM_COLOR_MODE,
  STORAGE_KEY_WINDOW_HEIGHT,
  FontScale,
  LayoutMetrics,
  Spacing
} from '../theme/LayoutTokens';
import { syncSystemBarColors } from '../entryability/EntryAbility';
import {
  buildCustomTheme,
  buildTabImmersiveMaterial,
  buildThemeColors,
  resolveIsDark,
  ThemeColors
} from '../theme/ThemeTokens';
import { AppStorageService } from '../storage/AppStorageService';
import { apiClient } from '../services/ApiClient';
import { AmbientBackdrop, ImmersiveHeaderBar } from '../components/CommonUi';
import { OverviewView } from '../views/OverviewView';
import { MomentsView } from '../views/MomentsView';
import { ComposeMomentView } from '../views/ComposeMomentView';
import { ArticlesView } from '../views/ArticlesView';
import { BangumiView } from '../views/BangumiView';
import { MoreView } from '../views/MoreView';
import { AppSettingsView } from '../views/AppSettingsView';
import { MediaLibraryView } from '../views/MediaLibraryView';
import { AuthView } from '../views/AuthView';
import { GalleryView } from '../views/GalleryView';
import { ToolsView } from '../views/ToolsView';
import { WebSettingsView } from '../views/WebSettingsView';
import { AboutView } from '../views/AboutView';
import { ArticleEditorView } from '../views/ArticleEditorView';
import { PlaceholderModuleView } from '../views/PlaceholderModuleView';

const ROUTE_COMPOSE = 'compose';
const ROUTE_ARTICLE_EDITOR = 'article-editor';
const ROUTE_MEDIA = 'media';
const ROUTE_AUTH = 'auth';
const ROUTE_GALLERY = 'gallery';
const ROUTE_TOOLS = 'tools';
const ROUTE_WEB_SETTINGS = 'web-settings';
const ROUTE_ABOUT = 'about';
const ROUTE_PLACEHOLDER = 'placeholder';

const TOP_TAB_ORDER: TopTabKey[] = ['overview', 'moments', 'articles', 'bangumi', 'more', 'settings'];

interface RouteMenuAction {
  label: string;
  enabled: boolean;
  action: () => void;
}

@Entry
@Component
struct Index {
  @StorageProp(STORAGE_KEY_STATUS_TOP) safeTopVp: number = 38;
  @StorageProp(STORAGE_KEY_INDICATOR_BOTTOM) safeBottomVp: number = 20;
  @StorageProp(STORAGE_KEY_KEYBOARD_HEIGHT) keyboardVp: number = 0;
  @StorageProp(STORAGE_KEY_SYSTEM_COLOR_MODE) @Watch('onSystemColorModeChanged') systemColorMode: number = 0;
  @StorageProp(STORAGE_KEY_BREAKPOINT) currentBp: string = 'sm';
  @StorageProp(STORAGE_KEY_WINDOW_HEIGHT) windowHeightVp: number = 809;

  @State settings: AppSettings = {
    themeMode: 'system',
    autoHideNav: true,
    glassIntensity: DEFAULT_GLASS_INTENSITY,
    baseUrl: DEFAULT_BASE_URL,
    authMode: 'service_token',
    accentHex: DEFAULT_THEME_COLOR
  };
  @State hasAuth: boolean = false;
  @State currentTab: TopTabKey = 'overview';
  @State currentTabIndex: number = 0;
  @State navHidden: boolean = false;
  @State pathStack: NavPathStack = new NavPathStack();
  @State stats: SiteStats | null = null;
  @State traffic: TrafficSummary | null = null;
  @State maintenanceEnabled: boolean = false;
  @State overviewLoading: boolean = false;
  @State maintBusy: boolean = false;
  @State overviewError: string = '';
  @State momentsRefreshSignal: number = 0;
  @State articlesRefreshSignal: number = 0;
  @State placeholderParam: RoutePlaceholderParam = { title: '', code: '', subtitle: '' };
  @State editingPost: PostItem | null = null;
  @State editingMoment: MomentItem | null = null;
  @State menuRev: number = 0;

  private tabsController: TabsController = new TabsController();
  private routeMenus: Map<string, RouteMenuAction> = new Map();
  private scrollAccum: number = 0;

  onSystemColorModeChanged(): void {
    syncSystemBarColors(this.activeTheme().isDark);
  }

  private setRouteMenu(route: string, label: string, enabled: boolean, action: () => void): void {
    this.routeMenus.set(route, { label: label, enabled: enabled, action: action });
    this.menuRev += 1;
  }

  private tabIndexOf(tab: TopTabKey): number {
    const idx = TOP_TAB_ORDER.indexOf(tab);
    return idx >= 0 ? idx : 0;
  }

  private tabKeyAt(index: number): TopTabKey {
    if (index >= 0 && index < TOP_TAB_ORDER.length) {
      return TOP_TAB_ORDER[index];
    }
    return 'overview';
  }

  private setNavHidden(hidden: boolean): void {
    if (this.navHidden === hidden) {
      return;
    }
    this.navHidden = hidden;
    const offsetY = hidden ? (LayoutMetrics.floatingTabHeight + Math.max(20, this.safeBottomVp) + 56) : 0;
    try {
      this.getUIContext().animateTo({ duration: 240, curve: Curve.FastOutSlowIn }, () => {
        // 仅平移 TabBar，避免在沉浸材质 GPU 层叠加 opacity 动画导致两侧残留横条
        this.tabsController.setTabBarTranslate({ y: offsetY });
      });
    } catch {
      // Tabs 尚未挂载完成时忽略
    }
  }

  private buildTabBarStyle(
    index: number,
    label: string,
    iconFill: Resource,
    iconLine: Resource,
    theme: ThemeColors
  ): BottomTabBarStyle {
    const active = this.currentTabIndex === index;
    return BottomTabBarStyle.of(active ? iconFill : iconLine, label)
      .iconStyle({
        selectedColor: theme.pink,
        unselectedColor: theme.navTextInactive
      })
      .labelStyle({
        selectedColor: theme.pinkText,
        unselectedColor: theme.navTextInactive,
        font: {
          size: FontScale.micro,
          weight: active ? FontWeight.Medium : FontWeight.Regular
        },
        maxLines: 1
      })
      .padding({ left: 2, right: 2, top: 0, bottom: 0 });
  }

  private activeTheme(): ThemeColors {
    const isDark = resolveIsDark(this.settings.themeMode, this.systemColorMode);
    return buildThemeColors(isDark, this.settings.accentHex, this.settings.glassIntensity);
  }

  private showToast(msg: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({
        message: msg,
        duration: 2600
      });
    } catch {
      // 忽略页面销毁期间的提示调用
    }
  }

  private applyColorMode(mode: ThemeMode): void {
    try {
      const ctx = this.getUIContext().getHostContext();
      if (!ctx) {
        return;
      }
      const modeConst = mode === 'dark'
        ? ConfigurationConstant.ColorMode.COLOR_MODE_DARK
        : mode === 'light'
          ? ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT
          : ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET;
      ctx.getApplicationContext().setColorMode(modeConst);
    } catch {
      // 忽略颜色模式切换异常
    }
  }

  async aboutToAppear(): Promise<void> {
    this.settings = AppStorageService.loadSettings();
    ThemeControl.setDefaultTheme(buildCustomTheme(this.activeTheme()));
    syncSystemBarColors(this.activeTheme().isDark);
    const creds = await AppStorageService.loadCredentials();
    apiClient.configure(this.settings.baseUrl, this.settings.authMode, creds);
    this.hasAuth = apiClient.hasCredentials();
    if (this.hasAuth) {
      this.momentsRefreshSignal += 1;
      this.articlesRefreshSignal += 1;
    }
    await this.loadOverviewData();
  }

  private async loadOverviewData(): Promise<void> {
    this.overviewLoading = true;
    this.overviewError = '';
    const statsRes = await apiClient.getStats();
    if (statsRes.ok && statsRes.data) {
      this.stats = statsRes.data;
    } else if (!this.hasAuth) {
      this.overviewError = statsRes.message ?? '无法读取站点公开统计';
    }

    if (this.hasAuth) {
      const settingsRes = await apiClient.getAdminSettings();
      if (settingsRes.ok && settingsRes.data) {
        this.maintenanceEnabled = settingsRes.data.settings.maintenance_enabled === 'true';
      } else if (settingsRes.status === 401 || settingsRes.status === 302) {
        this.overviewError = '鉴权已失效或凭据不匹配，请重新验证连接';
      } else if (!settingsRes.ok) {
        this.overviewError = settingsRes.message ?? '无法读取站点设置';
      }

      const trafficRes = await apiClient.getTraffic();
      if (trafficRes.ok && trafficRes.data) {
        this.traffic = trafficRes.data;
      }
    }
    this.overviewLoading = false;
  }

  private async toggleMaintenance(next: boolean): Promise<void> {
    if (this.maintBusy || !this.hasAuth) {
      return;
    }
    this.maintBusy = true;
    const res = await apiClient.setMaintenance(next);
    this.maintBusy = false;
    if (res.ok && res.data) {
      this.maintenanceEnabled = res.data.settings.maintenance_enabled === 'true';
      this.showToast(this.maintenanceEnabled ? '已开启维护模式' : '已恢复站点营业');
    } else {
      this.showToast(res.message ?? '切换维护模式失败');
    }
  }

  private handleScrollDelta(deltaY: number, offsetY: number): void {
    if (!this.settings.autoHideNav) {
      this.scrollAccum = 0;
      this.setNavHidden(false);
      return;
    }
    if (offsetY <= 16) {
      this.scrollAccum = 0;
      this.setNavHidden(false);
      return;
    }
    if (Math.abs(deltaY) < 0.5) {
      return;
    }
    if ((deltaY > 0 && this.scrollAccum < 0) || (deltaY < 0 && this.scrollAccum > 0)) {
      this.scrollAccum = 0;
    }
    this.scrollAccum += deltaY;
    if (this.scrollAccum >= 28 && offsetY > 48) {
      this.setNavHidden(true);
      this.scrollAccum = 0;
    } else if (this.scrollAccum <= -20) {
      this.setNavHidden(false);
      this.scrollAccum = 0;
    }
  }

  private selectTab(tab: TopTabKey): void {
    const nextIdx = this.tabIndexOf(tab);
    this.currentTab = tab;
    this.currentTabIndex = nextIdx;
    try {
      this.tabsController.changeIndex(nextIdx);
    } catch {
      // 忽略尚未挂载时的切换异常
    }
    this.setNavHidden(false);
    this.scrollAccum = 0;
  }

  private handleUpdateSettings(next: AppSettings): void {
    const modeChanged = next.themeMode !== this.settings.themeMode;
    const accentChanged = next.accentHex !== this.settings.accentHex;
    this.settings = next;
    AppStorageService.saveSettings(next);
    if (accentChanged || modeChanged) {
      ThemeControl.setDefaultTheme(buildCustomTheme(this.activeTheme()));
    }
    if (!next.autoHideNav) {
      this.setNavHidden(false);
    }
    if (modeChanged) {
      syncSystemBarColors(this.activeTheme().isDark);
      this.applyColorMode(next.themeMode);
    }
  }

  @Builder
  RouteMenuBuilder(route: string) {
    Row() {
      if (this.menuRev >= 0 && this.routeMenus.get(route) && this.routeMenus.get(route)!.label.length > 0) {
        Button(this.routeMenus.get(route)!.label)
          .buttonStyle(ButtonStyleMode.EMPHASIZED)
          .controlSize(ControlSize.SMALL)
          .enabled(this.routeMenus.get(route)!.enabled)
          .onClick(() => {
            this.routeMenus.get(route)?.action();
          })
      }
    }
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  EmptyMenuBuilder() {}

  @Builder
  SubpageBackdropBuilder() {
    AmbientBackdrop({ theme: this.activeTheme() })
  }

  @Builder
  RouteBuilder(name: string) {
    if (name === ROUTE_COMPOSE) {
      NavDestination() {
        Stack({ alignContent: Alignment.Top }) {
          ComposeMomentView({
            theme: this.activeTheme(),
            safeTopVp: this.safeTopVp,
            safeBottomVp: this.safeBottomVp,
            windowHeightVp: this.windowHeightVp,
            glassIntensity: this.settings.glassIntensity,
            keyboardVp: this.keyboardVp,
            currentBp: this.currentBp,
            editingMoment: this.editingMoment,
            onBindAction: (label: string, enabled: boolean, fn: () => void) => {
              this.setRouteMenu(ROUTE_COMPOSE, label, enabled, fn);
            },
            onPublished: () => {
              this.editingMoment = null;
              this.pathStack.pop();
              this.selectTab('moments');
              this.momentsRefreshSignal += 1;
              this.loadOverviewData();
            },
            onToast: (msg: string) => {
              this.showToast(msg);
            }
          })

          ImmersiveHeaderBar({
            theme: this.activeTheme(),
            safeTopVp: this.safeTopVp,
            glassIntensity: this.settings.glassIntensity,
            title: this.editingMoment ? '编辑动态' : '发布动态',
            subtitle: 'MOMENT',
            showBack: true,
            onBack: () => { this.pathStack.pop(); },
            trailing: () => { this.RouteMenuBuilder(ROUTE_COMPOSE); }
          })
        }
        .width('100%')
        .height('100%')
      }
      .hideTitleBar(true)
      .background(this.SubpageBackdropBuilder())
    } else if (name === ROUTE_ARTICLE_EDITOR) {
      NavDestination() {
        Stack({ alignContent: Alignment.Top }) {
          ArticleEditorView({
            theme: this.activeTheme(),
            safeTopVp: this.safeTopVp,
            safeBottomVp: this.safeBottomVp,
            windowHeightVp: this.windowHeightVp,
            glassIntensity: this.settings.glassIntensity,
            keyboardVp: this.keyboardVp,
            currentBp: this.currentBp,
            hasAuth: this.hasAuth,
            editingPost: this.editingPost,
            onBindAction: (label: string, enabled: boolean, fn: () => void) => {
              this.setRouteMenu(ROUTE_ARTICLE_EDITOR, label, enabled, fn);
            },
            onSaved: () => {
              this.pathStack.pop();
              this.articlesRefreshSignal += 1;
              this.loadOverviewData();
            },
            onDeleted: () => {
              this.pathStack.pop();
              this.articlesRefreshSignal += 1;
              this.loadOverviewData();
            },
            onOpenAuth: () => {
              this.pathStack.pushPath({ name: ROUTE_AUTH });
            },
            onToast: (msg: string) => {
              this.showToast(msg);
            }
          })

          ImmersiveHeaderBar({
            theme: this.activeTheme(),
            safeTopVp: this.safeTopVp,
            glassIntensity: this.settings.glassIntensity,
            title: this.editingPost ? '编辑文章' : '写文章',
            subtitle: 'MARKDOWN',
            showBack: true,
            onBack: () => { this.pathStack.pop(); },
            trailing: () => { this.RouteMenuBuilder(ROUTE_ARTICLE_EDITOR); }
          })
        }
        .width('100%')
        .height('100%')
      }
      .hideTitleBar(true)
      .background(this.SubpageBackdropBuilder())
    } else if (name === ROUTE_MEDIA) {
      NavDestination() {
        Stack({ alignContent: Alignment.Top }) {
          MediaLibraryView({
            theme: this.activeTheme(),
            safeTopVp: this.safeTopVp,
            safeBottomVp: this.safeBottomVp,
            windowHeightVp: this.windowHeightVp,
            currentBp: this.currentBp,
            glassIntensity: this.settings.glassIntensity,
            onBindAction: (label: string, enabled: boolean, fn: () => void) => {
              this.setRouteMenu(ROUTE_MEDIA, label, enabled, fn);
            },
            onToast: (msg: string) => {
              this.showToast(msg);
            },
            onStatsChanged: () => {
              this.loadOverviewData();
            }
          })

          ImmersiveHeaderBar({
            theme: this.activeTheme(),
            safeTopVp: this.safeTopVp,
            glassIntensity: this.settings.glassIntensity,
            title: '媒体库',
            subtitle: 'MEDIA',
            showBack: true,
            onBack: () => { this.pathStack.pop(); },
            trailing: () => { this.RouteMenuBuilder(ROUTE_MEDIA); }
          })
        }
        .width('100%')
        .height('100%')
      }
      .hideTitleBar(true)
      .background(this.SubpageBackdropBuilder())
    } else if (name === ROUTE_AUTH) {
      NavDestination() {
        Stack({ alignContent: Alignment.Top }) {
          AuthView({
            theme: this.activeTheme(),
            safeTopVp: this.safeTopVp,
            safeBottomVp: this.safeBottomVp,
            windowHeightVp: this.windowHeightVp,
            glassIntensity: this.settings.glassIntensity,
            keyboardVp: this.keyboardVp,
            currentBp: this.currentBp,
            settings: this.settings,
            onConnected: (nextSettings: AppSettings, _creds: AuthCredentials, maint: boolean) => {
              this.settings = nextSettings;
              this.hasAuth = true;
              this.maintenanceEnabled = maint;
              this.pathStack.pop();
              this.momentsRefreshSignal += 1;
              this.articlesRefreshSignal += 1;
              this.loadOverviewData();
              this.showToast('站点连接成功');
            },
            onCleared: () => {
              this.hasAuth = false;
              this.traffic = null;
              this.maintenanceEnabled = false;
              this.momentsRefreshSignal += 1;
              this.articlesRefreshSignal += 1;
            }
          })

          ImmersiveHeaderBar({
            theme: this.activeTheme(),
            safeTopVp: this.safeTopVp,
            glassIntensity: this.settings.glassIntensity,
            title: '连接站点',
            subtitle: 'AUTH',
            showBack: true,
            onBack: () => { this.pathStack.pop(); },
            trailing: () => { this.EmptyMenuBuilder(); }
          })
        }
        .width('100%')
        .height('100%')
      }
      .hideTitleBar(true)
      .background(this.SubpageBackdropBuilder())
    } else if (name === ROUTE_GALLERY) {
      NavDestination() {
        Stack({ alignContent: Alignment.Top }) {
          GalleryView({
            theme: this.activeTheme(),
            safeTopVp: this.safeTopVp,
            safeBottomVp: this.safeBottomVp,
            windowHeightVp: this.windowHeightVp,
            glassIntensity: this.settings.glassIntensity,
            keyboardVp: this.keyboardVp,
            currentBp: this.currentBp,
            hasAuth: this.hasAuth,
            onBindAction: (label: string, enabled: boolean, fn: () => void) => {
              this.setRouteMenu(ROUTE_GALLERY, label, enabled, fn);
            },
            onOpenAuth: () => {
              this.pathStack.pushPath({ name: ROUTE_AUTH });
            },
            onToast: (msg: string) => {
              this.showToast(msg);
            },
            onStatsChanged: () => {
              this.loadOverviewData();
            }
          })

          ImmersiveHeaderBar({
            theme: this.activeTheme(),
            safeTopVp: this.safeTopVp,
            glassIntensity: this.settings.glassIntensity,
            title: '展柜管理',
            subtitle: 'GALLERY',
            showBack: true,
            onBack: () => { this.pathStack.pop(); },
            trailing: () => { this.RouteMenuBuilder(ROUTE_GALLERY); }
          })
        }
        .width('100%')
        .height('100%')
      }
      .hideTitleBar(true)
      .background(this.SubpageBackdropBuilder())
    } else if (name === ROUTE_TOOLS) {
      NavDestination() {
        Stack({ alignContent: Alignment.Top }) {
          ToolsView({
            theme: this.activeTheme(),
            safeTopVp: this.safeTopVp,
            safeBottomVp: this.safeBottomVp,
            windowHeightVp: this.windowHeightVp,
            glassIntensity: this.settings.glassIntensity,
            keyboardVp: this.keyboardVp,
            currentBp: this.currentBp,
            hasAuth: this.hasAuth,
            onBindAction: (label: string, enabled: boolean, fn: () => void) => {
              this.setRouteMenu(ROUTE_TOOLS, label, enabled, fn);
            },
            onOpenAuth: () => {
              this.pathStack.pushPath({ name: ROUTE_AUTH });
            },
            onToast: (msg: string) => {
              this.showToast(msg);
            },
            onStatsChanged: () => {
              this.loadOverviewData();
            }
          })

          ImmersiveHeaderBar({
            theme: this.activeTheme(),
            safeTopVp: this.safeTopVp,
            glassIntensity: this.settings.glassIntensity,
            title: '工具管理',
            subtitle: 'TOOLS',
            showBack: true,
            onBack: () => { this.pathStack.pop(); },
            trailing: () => { this.RouteMenuBuilder(ROUTE_TOOLS); }
          })
        }
        .width('100%')
        .height('100%')
      }
      .hideTitleBar(true)
      .background(this.SubpageBackdropBuilder())
    } else if (name === ROUTE_WEB_SETTINGS) {
      NavDestination() {
        Stack({ alignContent: Alignment.Top }) {
          WebSettingsView({
            theme: this.activeTheme(),
            safeTopVp: this.safeTopVp,
            safeBottomVp: this.safeBottomVp,
            windowHeightVp: this.windowHeightVp,
            glassIntensity: this.settings.glassIntensity,
            keyboardVp: this.keyboardVp,
            currentBp: this.currentBp,
            hasAuth: this.hasAuth,
            onBindAction: (label: string, enabled: boolean, fn: () => void) => {
              this.setRouteMenu(ROUTE_WEB_SETTINGS, label, enabled, fn);
            },
            onOpenAuth: () => {
              this.pathStack.pushPath({ name: ROUTE_AUTH });
            },
            onToast: (msg: string) => {
              this.showToast(msg);
            },
            onSettingsSaved: (saved: SiteSettingsMap) => {
              this.maintenanceEnabled = saved.maintenance_enabled === 'true';
            }
          })

          ImmersiveHeaderBar({
            theme: this.activeTheme(),
            safeTopVp: this.safeTopVp,
            glassIntensity: this.settings.glassIntensity,
            title: '网页设置',
            subtitle: 'SITE SETTINGS',
            showBack: true,
            onBack: () => { this.pathStack.pop(); },
            trailing: () => { this.RouteMenuBuilder(ROUTE_WEB_SETTINGS); }
          })
        }
        .width('100%')
        .height('100%')
      }
      .hideTitleBar(true)
      .background(this.SubpageBackdropBuilder())
    } else if (name === ROUTE_ABOUT) {
      NavDestination() {
        Stack({ alignContent: Alignment.Top }) {
          AboutView({
            theme: this.activeTheme(),
            safeTopVp: this.safeTopVp,
            safeBottomVp: this.safeBottomVp,
            windowHeightVp: this.windowHeightVp,
            glassIntensity: this.settings.glassIntensity,
            keyboardVp: this.keyboardVp,
            currentBp: this.currentBp,
            hasAuth: this.hasAuth,
            onBindAction: (label: string, enabled: boolean, fn: () => void) => {
              this.setRouteMenu(ROUTE_ABOUT, label, enabled, fn);
            },
            onOpenAuth: () => {
              this.pathStack.pushPath({ name: ROUTE_AUTH });
            },
            onToast: (msg: string) => {
              this.showToast(msg);
            }
          })

          ImmersiveHeaderBar({
            theme: this.activeTheme(),
            safeTopVp: this.safeTopVp,
            glassIntensity: this.settings.glassIntensity,
            title: '关于页',
            subtitle: 'README',
            showBack: true,
            onBack: () => { this.pathStack.pop(); },
            trailing: () => { this.RouteMenuBuilder(ROUTE_ABOUT); }
          })
        }
        .width('100%')
        .height('100%')
      }
      .hideTitleBar(true)
      .background(this.SubpageBackdropBuilder())
    } else if (name === ROUTE_PLACEHOLDER) {
      NavDestination() {
        Stack({ alignContent: Alignment.Top }) {
          PlaceholderModuleView({
            theme: this.activeTheme(),
            safeTopVp: this.safeTopVp,
            currentBp: this.currentBp,
            param: this.placeholderParam,
            onBack: () => {
              this.pathStack.pop();
            }
          })

          ImmersiveHeaderBar({
            theme: this.activeTheme(),
            safeTopVp: this.safeTopVp,
            glassIntensity: this.settings.glassIntensity,
            title: this.placeholderParam.title,
            subtitle: this.placeholderParam.code,
            showBack: true,
            onBack: () => { this.pathStack.pop(); },
            trailing: () => { this.EmptyMenuBuilder(); }
          })
        }
        .width('100%')
        .height('100%')
      }
      .hideTitleBar(true)
      .background(this.SubpageBackdropBuilder())
    }
  }

  build() {
    WithTheme({ theme: buildCustomTheme(this.activeTheme()) }) {
      Navigation(this.pathStack) {
        Stack({ alignContent: Alignment.Bottom }) {
          AmbientBackdrop({ theme: this.activeTheme() })

          Tabs({ barPosition: BarPosition.End, index: this.currentTabIndex, controller: this.tabsController }) {
            TabContent() {
              OverviewView({
                theme: this.activeTheme(),
                safeTopVp: this.safeTopVp,
                safeBottomVp: this.safeBottomVp,
                windowHeightVp: this.windowHeightVp,
                currentBp: this.currentBp,
                glassIntensity: this.settings.glassIntensity,
                stats: this.stats,
                traffic: this.traffic,
                maintenanceEnabled: this.maintenanceEnabled,
                loading: this.overviewLoading,
                maintBusy: this.maintBusy,
                errorText: this.overviewError,
                hasAuth: this.hasAuth,
                onRefresh: () => {
                  this.loadOverviewData();
                },
                onToggleMaintenance: (next: boolean) => {
                  this.toggleMaintenance(next);
                },
                onOpenCompose: () => {
                  this.editingMoment = null;
                  this.pathStack.pushPath({ name: ROUTE_COMPOSE });
                },
                onNavigateTab: (tab: TopTabKey) => {
                  this.selectTab(tab);
                },
                onOpenMedia: () => {
                  this.pathStack.pushPath({ name: ROUTE_MEDIA });
                },
                onOpenGallery: () => {
                  this.pathStack.pushPath({ name: ROUTE_GALLERY });
                },
                onOpenTools: () => {
                  this.pathStack.pushPath({ name: ROUTE_TOOLS });
                },
                onScrollDelta: (d: number, y: number) => {
                  this.handleScrollDelta(d, y);
                }
              })
            }
            .backgroundColor(Color.Transparent)
            .tabBar(this.buildTabBarStyle(
              0,
              '总览',
              $r('app.media.ic_tab_overview_fill'),
              $r('app.media.ic_tab_overview_line'),
              this.activeTheme()
            ))

            TabContent() {
              MomentsView({
                theme: this.activeTheme(),
                safeTopVp: this.safeTopVp,
                safeBottomVp: this.safeBottomVp,
                windowHeightVp: this.windowHeightVp,
                currentBp: this.currentBp,
                glassIntensity: this.settings.glassIntensity,
                hasAuth: this.hasAuth,
                refreshSignal: this.momentsRefreshSignal,
                onOpenCompose: () => {
                  this.editingMoment = null;
                  this.pathStack.pushPath({ name: ROUTE_COMPOSE });
                },
                onEditMoment: (item: MomentItem) => {
                  this.editingMoment = item;
                  this.pathStack.pushPath({ name: ROUTE_COMPOSE });
                },
                onOpenAuth: () => {
                  this.pathStack.pushPath({ name: ROUTE_AUTH });
                },
                onToast: (msg: string) => {
                  this.showToast(msg);
                },
                onStatsChanged: () => {
                  this.loadOverviewData();
                },
                onScrollDelta: (d: number, y: number) => {
                  this.handleScrollDelta(d, y);
                }
              })
            }
            .backgroundColor(Color.Transparent)
            .tabBar(this.buildTabBarStyle(
              1,
              '动态',
              $r('app.media.ic_tab_moments_fill'),
              $r('app.media.ic_tab_moments_line'),
              this.activeTheme()
            ))

            TabContent() {
              ArticlesView({
                theme: this.activeTheme(),
                safeTopVp: this.safeTopVp,
                safeBottomVp: this.safeBottomVp,
                windowHeightVp: this.windowHeightVp,
                currentBp: this.currentBp,
                glassIntensity: this.settings.glassIntensity,
                hasAuth: this.hasAuth,
                refreshSignal: this.articlesRefreshSignal,
                onOpenAuth: () => {
                  this.pathStack.pushPath({ name: ROUTE_AUTH });
                },
                onOpenEditor: (post: PostItem | null) => {
                  this.editingPost = post;
                  this.pathStack.pushPath({ name: ROUTE_ARTICLE_EDITOR });
                },
                onToast: (msg: string) => {
                  this.showToast(msg);
                },
                onStatsChanged: () => {
                  this.loadOverviewData();
                },
                onScrollDelta: (d: number, y: number) => {
                  this.handleScrollDelta(d, y);
                }
              })
            }
            .backgroundColor(Color.Transparent)
            .tabBar(this.buildTabBarStyle(
              2,
              '内容',
              $r('app.media.ic_tab_articles_fill'),
              $r('app.media.ic_tab_articles_line'),
              this.activeTheme()
            ))

            TabContent() {
              BangumiView({
                theme: this.activeTheme(),
                safeTopVp: this.safeTopVp,
                safeBottomVp: this.safeBottomVp,
                windowHeightVp: this.windowHeightVp,
                currentBp: this.currentBp,
                glassIntensity: this.settings.glassIntensity,
                stats: this.stats,
                hasAuth: this.hasAuth,
                onRefreshStats: () => {
                  this.loadOverviewData();
                },
                onOpenAuth: () => {
                  this.pathStack.pushPath({ name: ROUTE_AUTH });
                },
                onToast: (msg: string) => {
                  this.showToast(msg);
                },
                onScrollDelta: (d: number, y: number) => {
                  this.handleScrollDelta(d, y);
                }
              })
            }
            .backgroundColor(Color.Transparent)
            .tabBar(this.buildTabBarStyle(
              3,
              '追番',
              $r('app.media.ic_tab_bangumi_fill'),
              $r('app.media.ic_tab_bangumi_line'),
              this.activeTheme()
            ))

            TabContent() {
              MoreView({
                theme: this.activeTheme(),
                safeTopVp: this.safeTopVp,
                safeBottomVp: this.safeBottomVp,
                windowHeightVp: this.windowHeightVp,
                currentBp: this.currentBp,
                glassIntensity: this.settings.glassIntensity,
                stats: this.stats,
                baseUrl: this.settings.baseUrl,
                hasAuth: this.hasAuth,
                onOpenMedia: () => {
                  this.pathStack.pushPath({ name: ROUTE_MEDIA });
                },
                onOpenGallery: () => {
                  this.pathStack.pushPath({ name: ROUTE_GALLERY });
                },
                onOpenTools: () => {
                  this.pathStack.pushPath({ name: ROUTE_TOOLS });
                },
                onOpenWebSettings: () => {
                  this.pathStack.pushPath({ name: ROUTE_WEB_SETTINGS });
                },
                onOpenAbout: () => {
                  this.pathStack.pushPath({ name: ROUTE_ABOUT });
                },
                onScrollDelta: (d: number, y: number) => {
                  this.handleScrollDelta(d, y);
                }
              })
            }
            .backgroundColor(Color.Transparent)
            .tabBar(this.buildTabBarStyle(
              4,
              '更多',
              $r('app.media.ic_tab_more_fill'),
              $r('app.media.ic_tab_more_line'),
              this.activeTheme()
            ))

            TabContent() {
              AppSettingsView({
                theme: this.activeTheme(),
                safeTopVp: this.safeTopVp,
                safeBottomVp: this.safeBottomVp,
                windowHeightVp: this.windowHeightVp,
                currentBp: this.currentBp,
                settings: this.settings,
                hasAuth: this.hasAuth,
                onUpdateSettings: (next: AppSettings) => {
                  this.handleUpdateSettings(next);
                },
                onOpenAuth: () => {
                  this.pathStack.pushPath({ name: ROUTE_AUTH });
                },
                onToast: (msg: string) => {
                  this.showToast(msg);
                },
                onScrollDelta: (d: number, y: number) => {
                  this.handleScrollDelta(d, y);
                }
              })
            }
            .backgroundColor(Color.Transparent)
            .tabBar(this.buildTabBarStyle(
              5,
              '设置',
              $r('app.media.ic_tab_settings_fill'),
              $r('app.media.ic_tab_settings_line'),
              this.activeTheme()
            ))
          }
          .width('100%')
          .height('100%')
          .backgroundColor(Color.Transparent)
          .vertical(false)
          .scrollable(false)
          .animationDuration(0)
          .barMode(BarMode.Fixed)
          .barOverlap(true)
          .barBackgroundBlurStyle(BlurStyle.NONE)
          .divider(null)
          .barBackgroundColor(Color.Transparent)
          .barFloatingStyle({
            barBottomMargin: Math.max(20, this.safeBottomVp),
            maskColor: Color.Transparent,
            maskHeight: 0,
            adaptToHandedness: false,
            systemMaterial: buildTabImmersiveMaterial(this.activeTheme().isDark, this.settings.glassIntensity)
          })
          .onChange((index: number) => {
            this.currentTabIndex = index;
            this.currentTab = this.tabKeyAt(index);
            this.setNavHidden(false);
            this.scrollAccum = 0;
          })
        }
        .width('100%')
        .height('100%')
      }
      .hideTitleBar(true)
      .mode(NavigationMode.Stack)
      .navDestination(this.RouteBuilder)
      .backgroundColor(this.activeTheme().canvas)
      .width('100%')
      .height('100%')
    }
  }
}
