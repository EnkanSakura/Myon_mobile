/**
 * HarmonyOS 布局基础规范令牌（8vp 网格基数 / 4vp 精细对齐 / 原生圆角 / 栅格断点 / 安全区 / 48vp 触控热区）
 */
export type BreakpointName = 'xs' | 'sm' | 'md' | 'lg';

export class Spacing {
  static readonly x1: number = 4;
  static readonly x2: number = 8;
  static readonly x3: number = 12;
  static readonly x4: number = 16;
  static readonly x6: number = 24;
  static readonly x8: number = 32;
}

export class LayoutMetrics {
  /** 悬浮式胶囊底部页签高度（华为底部页签规范：56vp） */
  static readonly floatingTabHeight: number = 56;
  /** ≥5 个页签时的胶囊最大宽度（华为底部页签规范：360vp） */
  static readonly floatingTabMaxWidth: number = 360;
  /** 顶部原生标题栏高度 */
  static readonly topBarHeight: number = 56;
  /** 顶部原生子页签高度 */
  static readonly subTabHeight: number = 44;
  /** 触控热区推荐高度（≥48vp） */
  static readonly touchTarget: number = 48;
  /** 原生卡片圆角 */
  static readonly cardRadius: number = 16;
  /** 原生控件/内部面板圆角 */
  static readonly controlRadius: number = 12;
  /** 媒体缩略图圆角 */
  static readonly mediaRadius: number = 8;
  /** 小标签圆角 */
  static readonly badgeRadius: number = 6;
  /** 胶囊圆角 */
  static readonly capsuleRadius: number = 999;

  static marginFor(bp: string): number {
    if (bp === 'xs') {
      return 12;
    }
    if (bp === 'md') {
      return 24;
    }
    if (bp === 'lg') {
      return 32;
    }
    return 16;
  }

  static gutterFor(bp: string): number {
    if (bp === 'xs') {
      return 12;
    }
    if (bp === 'md' || bp === 'lg') {
      return 24;
    }
    return 16;
  }

  static mediaColsFor(bp: string): number {
    if (bp === 'lg') {
      return 6;
    }
    if (bp === 'md') {
      return 4;
    }
    return 3;
  }

  static moreColsFor(bp: string): number {
    if (bp === 'md' || bp === 'lg') {
      return 3;
    }
    return 2;
  }

  static breakpointOf(widthVp: number): BreakpointName {
    if (widthVp < 320) {
      return 'xs';
    }
    if (widthVp < 600) {
      return 'sm';
    }
    if (widthVp < 840) {
      return 'md';
    }
    return 'lg';
  }
}

export class FontScale {
  static readonly micro: number = 11;
  static readonly caption: number = 12;
  static readonly bodySm: number = 13;
  static readonly body: number = 14;
  static readonly bodyLg: number = 15;
  static readonly title: number = 17;
  static readonly heading: number = 22;
  static readonly kpi: number = 28;
  static readonly kpiSm: number = 24;
}

export const STORAGE_KEY_STATUS_TOP: string = 'safeTopVp';
export const STORAGE_KEY_INDICATOR_BOTTOM: string = 'safeBottomVp';
export const STORAGE_KEY_KEYBOARD_HEIGHT: string = 'keyboardVp';
export const STORAGE_KEY_SYSTEM_COLOR_MODE: string = 'systemColorMode';
export const STORAGE_KEY_BREAKPOINT: string = 'currentBp';
export const STORAGE_KEY_WINDOW_HEIGHT: string = 'windowHeightVp';
