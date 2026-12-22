export type ThemeMode = 'system' | 'light' | 'dark';
export type AuthMode = 'service_token' | 'admin_token';
export type TopTabKey = 'overview' | 'moments' | 'articles' | 'bangumi' | 'more' | 'settings';
export type PostStatus = 'draft' | 'published' | 'archived';
export type MomentVisibility = 'public' | 'private';
export type BangumiSyncPhase = 'full' | 'collections' | 'metadata';

export interface AppSettings {
  themeMode: ThemeMode;
  autoHideNav: boolean;
  glassIntensity: number;
  baseUrl: string;
  authMode: AuthMode;
  accentHex: string;
}

export interface AccentPreset {
  name: string;
  hex: string;
}

export interface AuthCredentials {
  clientId: string;
  clientSecret: string;
  adminToken: string;
}

export interface ApiResult<T> {
  ok: boolean;
  status: number;
  data?: T;
  error?: string;
  reason?: string;
  message?: string;
}

export interface HealthResponse {
  ok: boolean;
  service: string;
  apiVersion: number;
  environment: string;
  time: string;
}

export interface CategoryCountItem {
  name: string;
  count: number;
}

export interface BangumiTypeCount {
  total: number;
  watching: number;
}

export interface BangumiByTypeStats {
  anime: BangumiTypeCount;
  book: BangumiTypeCount;
  music: BangumiTypeCount;
  game: BangumiTypeCount;
  real: BangumiTypeCount;
}

export interface PostsStats {
  published: number;
  draft: number;
  words: number;
}

export interface MomentsStats {
  total: number;
}

export interface GalleryStats {
  total: number;
  displayed: number;
  categories: CategoryCountItem[];
}

export interface BangumiStats {
  total: number;
  watching: number;
  byType: BangumiByTypeStats;
}

export interface MediaStats {
  total: number;
}

export interface ToolsStats {
  total: number;
  enabled: number;
}

export interface CategoriesStats {
  posts: CategoryCountItem[];
  moments: CategoryCountItem[];
}

export interface SiteStats {
  lastUpdated: string | null;
  posts: PostsStats;
  moments: MomentsStats;
  gallery: GalleryStats;
  bangumi: BangumiStats;
  media: MediaStats;
  tools: ToolsStats;
  categories: CategoriesStats;
}

export interface TrafficDay {
  date: string;
  pv: number;
  uv: number;
}

export interface TrafficTotals {
  pv: number;
  uv: number;
}

export interface TrafficSummary {
  days: TrafficDay[];
  today?: TrafficDay;
  totals?: TrafficTotals;
}

export interface SiteSettingsMap {
  site_name: string;
  site_subtitle: string;
  site_description: string;
  site_author: string;
  theme_color: string;
  footer_tech: string;
  footer_icp: string;
  footer_rss: string;
  footer_email: string;
  home_links: string;
  home_cover_image: string;
  home_p2_figure_a: string;
  home_p2_figure_b: string;
  home_afterword_body: string;
  home_afterword_sign: string;
  home_afterword_next: string;
  maintenance_enabled: string;
  bangumi_categories: string;
}

export interface AdminSettingsResponse {
  settings: SiteSettingsMap;
}

export interface PostItem {
  id: string;
  slug: string;
  title: string;
  excerpt: string;
  bodyMd: string;
  status: PostStatus;
  category: string;
  coverKey: string | null;
  readingMinutes: number;
  publishedAt: string | null;
  updatedAt: string;
  createdAt: string;
}

export interface PostListResponse {
  items: PostItem[];
  total: number;
  limit: number;
  offset: number;
}

export interface PostItemResponse {
  item: PostItem;
}

export interface PostCreatePayload {
  slug: string;
  title: string;
  excerpt: string;
  bodyMd: string;
  status: PostStatus;
  category: string;
  coverKey?: string | null;
}

export interface PostPatchPayload {
  slug?: string;
  title?: string;
  excerpt?: string;
  bodyMd?: string;
  status?: PostStatus;
  category?: string;
  coverKey?: string | null;
}

export interface MomentMediaEntry {
  key: string;
  size?: string | null;
}

export interface MomentItem {
  id: string;
  body: string;
  category: string;
  visibility: MomentVisibility;
  pinned: boolean;
  mediaKey: string | null;
  mediaSize: string | null;
  media: MomentMediaEntry[];
  createdAt: string;
}

export interface MomentListResponse {
  items: MomentItem[];
  total: number;
  limit: number;
  offset: number;
}

export interface MomentItemResponse {
  item: MomentItem;
}

export interface MomentCreatePayload {
  body: string;
  category: string;
  visibility: MomentVisibility;
  pinned: boolean;
  media?: MomentMediaEntry[];
}

export interface MomentPatchPayload {
  body?: string;
  category?: string;
  visibility?: MomentVisibility;
  pinned?: boolean;
  media?: MomentMediaEntry[];
}

export interface MediaCategory {
  id: string;
  name: string;
  position: number;
  count?: number;
}

export interface MediaCategoryListResponse {
  items: MediaCategory[];
}

export interface MediaItem {
  id: string;
  key: string;
  filename: string;
  mime: string;
  size: number;
  width: number | null;
  height: number | null;
  createdAt: string;
  categoryId: string | null;
  categoryName: string | null;
  aliases: string[];
}

export interface MediaListResponse {
  items: MediaItem[];
  total: number;
  limit: number;
  offset: number;
  categories: MediaCategory[];
  uncategorizedCount: number;
}

export interface MediaItemResponse {
  item: MediaItem;
}

export interface MediaPatchPayload {
  categoryId?: string | null;
  aliases?: string[];
}

export interface BangumiSyncResult {
  ok: boolean;
  synced: number;
  reason?: string;
  metadataTotal?: number;
  metadataEnriched?: number;
  metadataProcessed?: number;
  metadataRemaining?: number;
  nextCursor?: string | null;
  rateLimited?: boolean;
}

export interface SyncLogEntry {
  id: string;
  title: string;
  detail: string;
  timeText: string;
  isError: boolean;
}

export interface OkResponse {
  ok: boolean;
}

export interface ApiErrorBody {
  error?: string;
  reason?: string;
  message?: string;
}

export interface MaintenancePatchPayload {
  maintenance_enabled: string;
}

export interface SiteSettingsPatchPayload {
  site_name?: string;
  site_subtitle?: string;
  site_description?: string;
  site_author?: string;
  theme_color?: string;
  footer_tech?: string;
  footer_icp?: string;
  footer_rss?: string;
  footer_email?: string;
  home_links?: string;
  home_cover_image?: string;
  home_p2_figure_a?: string;
  home_p2_figure_b?: string;
  home_afterword_body?: string;
  home_afterword_sign?: string;
  home_afterword_next?: string;
  maintenance_enabled?: string;
  bangumi_categories?: string;
}

export interface HomeLinkItem {
  label: string;
  href: string;
  icon?: string;
}

export interface GalleryItem {
  id: string;
  no: string;
  name: string;
  category: string;
  era: string | null;
  note: string | null;
  mediaKey: string | null;
  mediaSize: string | null;
  displayed: boolean;
  position: number;
  createdAt: string;
}

export interface GalleryListResponse {
  items: GalleryItem[];
  total: number;
  limit: number;
  offset: number;
}

export interface GalleryItemResponse {
  item: GalleryItem;
}

export interface GalleryCreatePayload {
  no: string;
  name: string;
  category: string;
  era?: string | null;
  note?: string | null;
  mediaKey?: string | null;
  displayed: boolean;
  position: number;
}

export interface GalleryPatchPayload {
  no?: string;
  name?: string;
  category?: string;
  era?: string | null;
  note?: string | null;
  mediaKey?: string | null;
  displayed?: boolean;
  position?: number;
}

export interface ToolItem {
  id: string;
  slug: string;
  toolKey: string | null;
  name: string;
  description: string;
  kind: string;
  keywords: string;
  href: string | null;
  enabled: boolean;
  position: number;
  createdAt: string;
  updatedAt: string;
}

export interface ToolListResponse {
  items: ToolItem[];
  total: number;
}

export interface ToolItemResponse {
  item: ToolItem;
}

export interface ToolCreatePayload {
  slug: string;
  name: string;
  description: string;
  kind: string;
  keywords: string;
  toolKey?: string | null;
  href?: string | null;
  enabled: boolean;
  position: number;
}

export interface ToolPatchPayload {
  slug?: string;
  name?: string;
  description?: string;
  kind?: string;
  keywords?: string;
  toolKey?: string | null;
  href?: string | null;
  enabled?: boolean;
  position?: number;
}

export interface AboutResponse {
  key: string;
  markdown: string;
  html: string;
  updatedAt: string | null;
}

export interface AboutItemResponse {
  item: AboutResponse;
}

export interface AboutPutPayload {
  markdown: string;
}

export interface RoutePlaceholderParam {
  title: string;
  code: string;
  subtitle: string;
}

export interface MediaPickerDraft {
  id: string;
  uri: string;
  displayName: string;
  uploadedKey: string;
  status: 'pending' | 'uploading' | 'done' | 'error';
  progressText: string;
  errorText: string;
}

export interface MediaUploadResult {
  buffer: ArrayBuffer;
  filename: string;
  mime: string;
  sizeBytes: number;
}

export type BangumiSubjectType = 'anime' | 'book' | 'music' | 'game' | 'real';
export type BangumiStatus = 'wish' | 'collect' | 'do' | 'on_hold' | 'dropped';
export type BangumiFeaturedScope = 'overview' | BangumiSubjectType;

export interface BangumiShow {
  id: string;
  subjectType: BangumiSubjectType;
  bangumiId: number | null;
  title: string;
  originalTitle: string | null;
  nameCn: string | null;
  aliases: string[];
  author: string | null;
  publisher: string | null;
  studio: string | null;
  metaSyncedAt: string | null;
  status: BangumiStatus;
  totalEps: number;
  watchedEps: number;
  score: number | null;
  comment: string | null;
  coverSource: string | null;
  nextAirAt: string | null;
  coverKey: string | null;
  updatedAt: string;
}

export interface BangumiListResponse {
  items: BangumiShow[];
  total: number;
  limit: number;
  offset: number;
}

export interface BangumiCategoryConfigItem {
  type: BangumiSubjectType;
  visible: boolean;
}

export interface BangumiCategoriesResponse {
  categories: BangumiCategoryConfigItem[];
}

export interface BangumiCategoriesPutPayload {
  categories: BangumiCategoryConfigItem[];
}

export interface BangumiFeaturedByType {
  anime: BangumiShow[];
  book: BangumiShow[];
  music: BangumiShow[];
  game: BangumiShow[];
  real: BangumiShow[];
}

export interface BangumiFeaturedResponse {
  overview: BangumiShow[];
  byType: BangumiFeaturedByType;
}

export interface BangumiFeaturedIdsByType {
  anime: string[];
  book: string[];
  music: string[];
  game: string[];
  real: string[];
}

export interface BangumiFeaturedPutPayload {
  overview: string[];
  byType: BangumiFeaturedIdsByType;
}

export interface BangumiRankTier {
  id: string;
  name: string;
  position: number;
}

export interface BangumiRankTierGroup {
  tier: BangumiRankTier;
  items: BangumiShow[];
  boundaryItems: BangumiShow[];
}

export interface BangumiRankingByType {
  anime: BangumiRankTierGroup[];
  book: BangumiRankTierGroup[];
  music: BangumiRankTierGroup[];
  game: BangumiRankTierGroup[];
  real: BangumiRankTierGroup[];
}

export interface BangumiRankingResponse {
  tiers: BangumiRankTier[];
  byType: BangumiRankingByType;
}

export interface BangumiRankTierInput {
  id: string;
  name: string;
}

export interface BangumiRankCategoryEntry {
  tierId: string;
  showIds: string[];
  boundaryShowIds: string[];
}

export interface BangumiRankingInputByType {
  anime: BangumiRankCategoryEntry[];
  book: BangumiRankCategoryEntry[];
  music: BangumiRankCategoryEntry[];
  game: BangumiRankCategoryEntry[];
  real: BangumiRankCategoryEntry[];
}

export interface BangumiRankingPutPayload {
  tiers: BangumiRankTierInput[];
  byType: BangumiRankingInputByType;
}

export const DEFAULT_BASE_URL: string = 'https://myon.top';
export const DEFAULT_THEME_COLOR: string = '#EC88C2';
export const APP_ACCENT_PRESETS: AccentPreset[] = [
  { name: '樱粉', hex: '#EC88C2' },
  { name: '雾蓝', hex: '#5B9BD5' },
  { name: '青提', hex: '#48B88C' },
  { name: '琥珀', hex: '#E59A4B' },
  { name: '鸢尾', hex: '#9278E6' },
  { name: '绯红', hex: '#E06C75' }
];
export const DEFAULT_GLASS_INTENSITY: number = 75;
export const BANGUMI_FEATURED_MAX: number = 6;
export const MEDIA_MAX_BYTES: number = 8 * 1024 * 1024;
export const MEDIA_MAX_EDGE: number = 2560;
export const MEDIA_WEBP_QUALITY: number = 85;
export const MOMENT_MEDIA_MAX: number = 9;
export const MEDIA_UNCATEGORIZED_ID: string = 'uncategorized';
export const MEDIA_ALIAS_MAX_COUNT: number = 8;
export const MEDIA_ALIAS_MAX_LENGTH: number = 30;
