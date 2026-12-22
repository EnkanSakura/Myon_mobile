import {
  ChipItemStyle,
  ChipSize,
  CustomTheme,
  SegmentButtonItemTuple,
  SegmentButtonOptions,
  uiMaterial
} from '@kit.ArkUI';
import { DEFAULT_THEME_COLOR, ThemeMode } from '../model/Types';

export interface ImmersiveTierOption {
  value: number;
  shortLabel: string;
  styleLabel: string;
  desc: string;
  style: uiMaterial.ImmersiveStyle;
  materialColorDark: string | undefined;
  materialColorLight: string | undefined;
  interactive: boolean;
  lightEffectColor: string | null;
}

/**
 * 沉浸光感五档原生配置（对齐 API 26.0.0 uiMaterial.ImmersiveStyle 枚举）
 * 默认档位 75 → THIN（官方悬浮底部页签默认样式）
 */
export const IMMERSIVE_TIERS: ImmersiveTierOption[] = [
  {
    value: 0,
    shortLabel: '极厚',
    styleLabel: 'ULTRA_THICK · 极厚',
    desc: '强模糊遮蔽，弱透底',
    style: uiMaterial.ImmersiveStyle.ULTRA_THICK,
    materialColorDark: '#8C1E1924',
    materialColorLight: '#A6EFE9E4',
    interactive: true,
    lightEffectColor: '#66FFFFFF'
  },
  {
    value: 25,
    shortLabel: '厚',
    styleLabel: 'THICK · 厚',
    desc: '较厚磨砂，背景轮廓柔和',
    style: uiMaterial.ImmersiveStyle.THICK,
    materialColorDark: '#4D1E1924',
    materialColorLight: '#66EFE9E4',
    interactive: true,
    lightEffectColor: '#99FFFFFF'
  },
  {
    value: 50,
    shortLabel: '常规',
    styleLabel: 'REGULAR · 常规',
    desc: '标准通透，均衡玻璃感',
    style: uiMaterial.ImmersiveStyle.REGULAR,
    materialColorDark: undefined,
    materialColorLight: undefined,
    interactive: true,
    lightEffectColor: '#FFFFFFFF'
  },
  {
    value: 75,
    shortLabel: '薄',
    styleLabel: 'THIN · 薄（默认）',
    desc: '官方悬浮底栏默认档位',
    style: uiMaterial.ImmersiveStyle.THIN,
    materialColorDark: undefined,
    materialColorLight: undefined,
    interactive: true,
    lightEffectColor: '#FFFFFFFF'
  },
  {
    value: 100,
    shortLabel: '超薄',
    styleLabel: 'ULTRA_THIN · 超薄',
    desc: '最通透折射，强沉浸光感',
    style: uiMaterial.ImmersiveStyle.ULTRA_THIN,
    materialColorDark: undefined,
    materialColorLight: undefined,
    interactive: true,
    lightEffectColor: '#FFFFFFFF'
  }
];

export function snapGlassIntensity(raw: number): number {
  if (!Number.isFinite(raw)) {
    return 75;
  }
  const clamped = Math.max(0, Math.min(100, raw));
  if (clamped < 15) {
    return 0;
  }
  if (clamped < 40) {
    return 25;
  }
  if (clamped < 60) {
    return 50;
  }
  if (clamped < 88) {
    return 75;
  }
  return 100;
}

export function resolveImmersiveMeta(intensity: number): ImmersiveTierOption {
  const snapped = snapGlassIntensity(intensity);
  for (let i = 0; i < IMMERSIVE_TIERS.length; i++) {
    if (IMMERSIVE_TIERS[i].value === snapped) {
      return IMMERSIVE_TIERS[i];
    }
  }
  return IMMERSIVE_TIERS[3];
}

export function buildTabImmersiveMaterial(isDark: boolean, intensity: number): uiMaterial.ImmersiveMaterial {
  const meta = resolveImmersiveMeta(intensity);
  const tint = isDark ? meta.materialColorDark : meta.materialColorLight;
  return new uiMaterial.ImmersiveMaterial({
    style: meta.style,
    materialColor: tint,
    colorInvert: false,
    applyShadow: true,
    interactive: meta.interactive,
    lightEffect: meta.lightEffectColor === null ? null : { color: meta.lightEffectColor }
  });
}

export function buildNavTitleOptions(isDark: boolean, intensity: number): NavigationTitleOptions {
  // 标题栏与状态栏保持完全透明；BarStyle.STACK 让内容滚至顶部后方且隐藏标题栏时不跳动；
  // systemMaterial 仅保留给返回/菜单按钮维持原生沉浸材质。
  const options: NavigationTitleOptions = {
    barStyle: BarStyle.STACK,
    backgroundColor: Color.Transparent,
    systemMaterial: buildTabImmersiveMaterial(isDark, intensity)
  };
  return options;
}

export function buildChipItemStyle(theme: ThemeColors): ChipItemStyle {
  const style: ChipItemStyle = {
    size: ChipSize.NORMAL,
    backgroundColor: theme.surface2,
    fontColor: theme.text2,
    selectedFontColor: theme.onPink,
    selectedBackgroundColor: theme.pink
  };
  return style;
}

export function buildCapsuleSegmentOptions(
  buttons: SegmentButtonItemTuple,
  theme: ThemeColors,
  fontSize: number
): SegmentButtonOptions {
  return SegmentButtonOptions.capsule({
    buttons: buttons,
    multiply: false,
    fontSize: fontSize,
    selectedFontSize: fontSize,
    fontColor: theme.text2,
    selectedFontColor: theme.onPink,
    backgroundColor: theme.surface2,
    selectedBackgroundColor: theme.pink
  });
}

export function buildCustomTheme(colors: ThemeColors): CustomTheme {
  const lightThemeColors = buildThemeColors(false, colors.pink);
  const darkThemeColors = buildThemeColors(true, colors.pink);
  // 注意：不要设置 primary / container，API 26 中 primary 会覆盖正文/标题/占位符主色，
  // container 会把输入框与 NORMAL 按钮背景推导为低对比度暗色。
  const custom: CustomTheme = {
    colors: {
      brand: lightThemeColors.pink,
      backgroundEmphasize: lightThemeColors.pink,
      compBackgroundEmphasize: lightThemeColors.pink,
      compEmphasizeSecondary: lightThemeColors.pinkWash,
      compEmphasizeTertiary: lightThemeColors.pinkWash,
      fontEmphasize: lightThemeColors.pinkText,
      iconEmphasize: lightThemeColors.pink,
      iconSubEmphasize: lightThemeColors.pinkSoft,
      fontOnPrimary: lightThemeColors.onPink,
      iconOnPrimary: lightThemeColors.onPink,
      interactiveFocus: lightThemeColors.pink,
      interactiveActive: lightThemeColors.pinkDeep,
      interactiveSelect: lightThemeColors.pinkWash,
      // ButtonRole.ERROR 读取 CustomColors.warning（alert 在 API 26 未绑定组件）
      warning: lightThemeColors.danger,
      alert: lightThemeColors.danger,
      confirm: lightThemeColors.ok
    },
    darkColors: {
      brand: darkThemeColors.pink,
      backgroundEmphasize: darkThemeColors.pink,
      compBackgroundEmphasize: darkThemeColors.pink,
      compEmphasizeSecondary: darkThemeColors.pinkWash,
      compEmphasizeTertiary: darkThemeColors.pinkWash,
      fontEmphasize: darkThemeColors.pinkText,
      iconEmphasize: darkThemeColors.pink,
      iconSubEmphasize: darkThemeColors.pinkSoft,
      fontOnPrimary: darkThemeColors.onPink,
      iconOnPrimary: darkThemeColors.onPink,
      interactiveFocus: darkThemeColors.pink,
      interactiveActive: darkThemeColors.pinkSoft,
      interactiveSelect: darkThemeColors.pinkWash,
      warning: darkThemeColors.danger,
      alert: darkThemeColors.danger,
      confirm: darkThemeColors.ok
    }
  };
  return custom;
}

export function glassBlurStyleFor(intensity: number): BlurStyle {
  const snapped = snapGlassIntensity(intensity);
  if (snapped === 0) {
    return BlurStyle.COMPONENT_ULTRA_THICK;
  }
  if (snapped === 25) {
    return BlurStyle.Thick;
  }
  if (snapped === 50) {
    return BlurStyle.Regular;
  }
  if (snapped === 75) {
    return BlurStyle.Thin;
  }
  return BlurStyle.COMPONENT_ULTRA_THIN;
}

export function headerBlurRadiusFor(intensity: number): number {
  const snapped = snapGlassIntensity(intensity);
  if (snapped === 0) {
    return 24;
  }
  if (snapped === 25) {
    return 18;
  }
  if (snapped === 50) {
    return 14;
  }
  if (snapped === 75) {
    return 10;
  }
  return 6;
}

export function buildHeaderBlurStops(headerVp: number, winHeightVp: number): FractionStop[] {
  const safeWin = Math.max(400, winHeightVp);
  const solidStop = Math.min(0.42, Math.max(0.06, (headerVp * 0.9) / safeWin));
  const endStop = Math.min(0.48, Math.max(solidStop + 0.03, (headerVp + 24) / safeWin));
  const stops: FractionStop[] = [
    [1.0, 0.0],
    [0.85, solidStop],
    [0.0, endStop]
  ];
  return stops;
}

export interface ThemeColors {
  isDark: boolean;
  canvas: string;
  surface1: string;
  surface2: string;
  desk: string;
  text: string;
  text2: string;
  text3: string;
  hairline: string;
  barMuted: string;
  pink: string;
  pinkSoft: string;
  pinkDeep: string;
  pinkText: string;
  pinkWash: string;
  pinkHair: string;
  onPink: string;
  ok: string;
  warn: string;
  danger: string;
  ambientTop: string;
  ambientBottom: string;
  topGlassStart: string;
  topGlassEnd: string;
  navGlassBorder: string;
  navTextInactive: string;
  gestureIndicator: string;
}

interface RgbColor {
  r: number;
  g: number;
  b: number;
}

function parseHex(hex: string): RgbColor | null {
  const cleaned = hex.trim();
  if (!/^#[0-9a-fA-F]{6}$/.test(cleaned)) {
    return null;
  }
  const value = Number.parseInt(cleaned.slice(1), 16);
  const rgb: RgbColor = {
    r: (value >> 16) & 0xff,
    g: (value >> 8) & 0xff,
    b: value & 0xff
  };
  return rgb;
}

function toHexByte(n: number): string {
  const clamped = Math.max(0, Math.min(255, Math.round(n)));
  const hex = clamped.toString(16).toUpperCase();
  return hex.length === 1 ? `0${hex}` : hex;
}

function toHex(rgb: RgbColor): string {
  return `#${toHexByte(rgb.r)}${toHexByte(rgb.g)}${toHexByte(rgb.b)}`;
}

function mixColor(from: RgbColor, to: RgbColor, amount: number): RgbColor {
  const mixed: RgbColor = {
    r: from.r + (to.r - from.r) * amount,
    g: from.g + (to.g - from.g) * amount,
    b: from.b + (to.b - from.b) * amount
  };
  return mixed;
}

function withAlpha(rgb: RgbColor, alpha: number): string {
  const byte = Math.max(0, Math.min(255, Math.round(alpha * 255)));
  return `#${toHexByte(byte)}${toHexByte(rgb.r)}${toHexByte(rgb.g)}${toHexByte(rgb.b)}`;
}

export function normalizeHexColor(raw: string): string {
  const trimmed = raw.trim().toUpperCase();
  return /^#[0-9A-F]{6}$/.test(trimmed) ? trimmed : DEFAULT_THEME_COLOR;
}

export function resolveIsDark(mode: ThemeMode, systemColorMode: number): boolean {
  if (mode === 'dark') {
    return true;
  }
  if (mode === 'light') {
    return false;
  }
  // ConfigurationConstant.ColorMode.COLOR_MODE_DARK === 0
  return systemColorMode === 0;
}

export function buildThemeColors(isDark: boolean, accentHex: string, glassIntensity: number = 70): ThemeColors {
  const safeAccent = normalizeHexColor(accentHex);
  const rgb = parseHex(safeAccent) ?? { r: 236, g: 136, b: 194 };
  const isDefault = safeAccent === DEFAULT_THEME_COLOR;
  const t = Math.max(0, Math.min(100, glassIntensity)) / 100;

  const white: RgbColor = { r: 255, g: 255, b: 255 };
  const black: RgbColor = { r: 0, g: 0, b: 0 };
  const pinkSoft = isDefault ? '#F6BEDC' : toHex(mixColor(rgb, white, 0.55));
  const pinkDeep = isDefault ? '#A93B75' : toHex(mixColor(rgb, black, 0.34));
  const lum = 0.2126 * rgb.r + 0.7152 * rgb.g + 0.0722 * rgb.b;
  const onPink = lum > 150 ? '#17131A' : '#F7F3EF';

  if (isDark) {
    const colors: ThemeColors = {
      isDark: true,
      canvas: '#17131A',
      surface1: '#1E1924',
      surface2: '#261F2E',
      desk: '#100D14',
      text: '#F7F3EF',
      text2: '#C2F7F3EF',
      text3: '#94F7F3EF',
      hairline: '#17F7F3EF',
      barMuted: '#3A3240',
      pink: safeAccent,
      pinkSoft: pinkSoft,
      pinkDeep: pinkDeep,
      pinkText: safeAccent,
      pinkWash: withAlpha(rgb, 0.16),
      pinkHair: withAlpha(rgb, 0.45),
      onPink: onPink,
      ok: '#3AD189',
      warn: '#F0B45A',
      danger: '#F0737C',
      ambientTop: withAlpha(rgb, 0.10 + 0.18 * t),
      ambientBottom: withAlpha(rgb, 0.04 + 0.12 * t),
      topGlassStart: '#B817131A',
      topGlassEnd: '#0017131A',
      navGlassBorder: withAlpha(white, 0.10 + 0.16 * t),
      navTextInactive: '#CCF7F3EF',
      gestureIndicator: '#6BFFFFFF'
    };
    return colors;
  }

  const lightColors: ThemeColors = {
    isDark: false,
    canvas: '#F7F3EF',
    surface1: '#EFE9E4',
    surface2: '#FFFFFF',
    desk: '#E6DFD9',
    text: '#17131A',
    text2: '#C717131A',
    text3: '#9E17131A',
    hairline: '#1717131A',
    barMuted: '#D8D0CA',
    pink: safeAccent,
    pinkSoft: pinkSoft,
    pinkDeep: pinkDeep,
    pinkText: pinkDeep,
    pinkWash: withAlpha(rgb, 0.18),
    pinkHair: withAlpha(rgb, 0.48),
    onPink: onPink,
    ok: '#0C6B40',
    warn: '#9E630D',
    danger: '#B8323E',
    ambientTop: withAlpha(rgb, 0.12 + 0.18 * t),
    ambientBottom: withAlpha(rgb, 0.06 + 0.14 * t),
    topGlassStart: '#C7F7F3EF',
    topGlassEnd: '#00F7F3EF',
    navGlassBorder: withAlpha(white, 0.45 + 0.35 * t),
    navTextInactive: '#B817131A',
    gestureIndicator: '#4D17131A'
  };
  return lightColors;
}
