import { AbilityConstant, Configuration, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { display, window } from '@kit.ArkUI';
import {
  STORAGE_KEY_BREAKPOINT,
  STORAGE_KEY_INDICATOR_BOTTOM,
  STORAGE_KEY_KEYBOARD_HEIGHT,
  STORAGE_KEY_STATUS_TOP,
  STORAGE_KEY_SYSTEM_COLOR_MODE,
  STORAGE_KEY_WINDOW_HEIGHT,
  LayoutMetrics
} from '../theme/LayoutTokens';
import { AppStorageService } from '../storage/AppStorageService';
import { resolveIsDark } from '../theme/ThemeTokens';

const DOMAIN = 0x0000;
const TAG = 'MyonEntryAbility';

let activeMainWindow: window.Window | null = null;

/**
 * 同步系统状态栏/导航区域的颜色与前景图标色，保持与界面背景匹配且不隐藏避让区。
 */
export function syncSystemBarColors(isDark: boolean): void {
  if (!activeMainWindow) {
    return;
  }
  const props: window.SystemBarProperties = {
    statusBarColor: '#00000000',
    navigationBarColor: '#00000000',
    statusBarContentColor: isDark ? '#F7F3EF' : '#17131A',
    navigationBarContentColor: isDark ? '#F7F3EF' : '#17131A',
    enableStatusBarAnimation: true,
    enableNavigationBarAnimation: true
  };
  activeMainWindow.setWindowSystemBarProperties(props).catch((err: Error) => {
    hilog.warn(DOMAIN, TAG, 'setWindowSystemBarProperties failed: %{public}s', JSON.stringify(err));
  });
}

export default class EntryAbility extends UIAbility {
  private mainWindow: window.Window | null = null;

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(DOMAIN, TAG, '%{public}s', 'Ability onCreate');
    const colorMode = this.context.config.colorMode ?? ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    AppStorage.setOrCreate(STORAGE_KEY_SYSTEM_COLOR_MODE, colorMode);
    AppStorage.setOrCreate(STORAGE_KEY_STATUS_TOP, 38);
    AppStorage.setOrCreate(STORAGE_KEY_INDICATOR_BOTTOM, 20);
    AppStorage.setOrCreate(STORAGE_KEY_KEYBOARD_HEIGHT, 0);
    AppStorage.setOrCreate(STORAGE_KEY_BREAKPOINT, 'sm');
    AppStorage.setOrCreate(STORAGE_KEY_WINDOW_HEIGHT, 809);
  }

  onConfigurationUpdate(newConfig: Configuration): void {
    if (newConfig.colorMode !== undefined) {
      AppStorage.setOrCreate(STORAGE_KEY_SYSTEM_COLOR_MODE, newConfig.colorMode);
      const settings = AppStorageService.loadSettings();
      syncSystemBarColors(resolveIsDark(settings.themeMode, newConfig.colorMode));
    }
  }

  private pxToVpSafe(px: number): number {
    try {
      const density = display.getDefaultDisplaySync().densityPixels;
      if (density > 0) {
        return Math.round(px / density);
      }
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'density lookup failed: %{public}s', JSON.stringify(err));
    }
    return Math.round(px / 3);
  }

  private applyAvoidAreas(win: window.Window): void {
    try {
      const sysArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
      const navArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
      const cutoutArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_CUTOUT);
      const topPx = Math.max(sysArea.topRect.height, cutoutArea.topRect.height);
      const botPx = Math.max(navArea.bottomRect.height, sysArea.bottomRect.height);
      AppStorage.setOrCreate(STORAGE_KEY_STATUS_TOP, Math.max(0, this.pxToVpSafe(topPx)));
      AppStorage.setOrCreate(STORAGE_KEY_INDICATOR_BOTTOM, Math.max(0, this.pxToVpSafe(botPx)));
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'applyAvoidAreas failed: %{public}s', JSON.stringify(err));
    }
  }

  private updateWindowMetrics(widthPx: number, heightPx: number): void {
    const bp = LayoutMetrics.breakpointOf(this.pxToVpSafe(widthPx));
    AppStorage.setOrCreate(STORAGE_KEY_BREAKPOINT, bp);
    if (heightPx > 0) {
      AppStorage.setOrCreate(STORAGE_KEY_WINDOW_HEIGHT, Math.max(400, this.pxToVpSafe(heightPx)));
    }
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    hilog.info(DOMAIN, TAG, '%{public}s', 'Ability onWindowStageCreate');

    // 初始化本地偏好与主题色模式
    AppStorageService.init(this.context);
    const settings = AppStorageService.loadSettings();
    try {
      const modeConst = settings.themeMode === 'dark'
        ? ConfigurationConstant.ColorMode.COLOR_MODE_DARK
        : settings.themeMode === 'light'
          ? ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT
          : ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET;
      this.context.getApplicationContext().setColorMode(modeConst);
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'setColorMode failed: %{public}s', JSON.stringify(err));
    }

    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(DOMAIN, TAG, 'Failed to load content: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(DOMAIN, TAG, 'Succeeded in loading content.');

      windowStage.getMainWindow(async (winErr, win) => {
        if (winErr.code || !win) {
          hilog.error(DOMAIN, TAG, 'getMainWindow failed: %{public}s', JSON.stringify(winErr));
          return;
        }
        this.mainWindow = win;
        activeMainWindow = win;
        try {
          // 1. 强制全屏扩展布局，不隐藏系统状态栏与导航条避让区，窗口底色透明
          await win.setWindowLayoutFullScreen(true);
          await win.setWindowSystemBarEnable(['status', 'navigation']);
          win.setWindowBackgroundColor('#00000000');

          // 2. 匹配状态栏与导航区域颜色和前景色
          const sysMode = this.context.config.colorMode ?? ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
          syncSystemBarColors(resolveIsDark(settings.themeMode, sysMode));

          // 3. 初始化窗口尺寸与避让区高度
          const props = win.getWindowProperties();
          this.updateWindowMetrics(props.windowRect.width, props.windowRect.height);
          this.applyAvoidAreas(win);

          // 4. 动态监听避让区与窗口尺寸变化
          win.on('avoidAreaChange', (data) => {
            if (data.type === window.AvoidAreaType.TYPE_KEYBOARD) {
              AppStorage.setOrCreate(STORAGE_KEY_KEYBOARD_HEIGHT, Math.max(0, this.pxToVpSafe(data.area.bottomRect.height)));
            } else if (
              data.type === window.AvoidAreaType.TYPE_SYSTEM ||
              data.type === window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR ||
              data.type === window.AvoidAreaType.TYPE_CUTOUT
            ) {
              this.applyAvoidAreas(win);
            }
          });
          win.on('windowSizeChange', (size) => {
            this.updateWindowMetrics(size.width, size.height);
            this.applyAvoidAreas(win);
          });
        } catch (setupErr) {
          hilog.warn(DOMAIN, TAG, 'window setup failed: %{public}s', JSON.stringify(setupErr));
        }
      });
    });
  }

  onWindowStageDestroy(): void {
    if (this.mainWindow) {
      try {
        this.mainWindow.off('avoidAreaChange');
        this.mainWindow.off('windowSizeChange');
      } catch (err) {
        hilog.warn(DOMAIN, TAG, 'window listener cleanup failed: %{public}s', JSON.stringify(err));
      }
      this.mainWindow = null;
      activeMainWindow = null;
    }
  }

  onForeground(): void {
    hilog.info(DOMAIN, TAG, '%{public}s', 'Ability onForeground');
  }

  onBackground(): void {
    hilog.info(DOMAIN, TAG, '%{public}s', 'Ability onBackground');
  }
}
