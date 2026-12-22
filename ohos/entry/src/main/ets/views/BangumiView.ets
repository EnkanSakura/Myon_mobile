import { ChipGroup, ChipGroupItemOptions } from '@kit.ArkUI';
import {
  BANGUMI_FEATURED_MAX,
  BangumiCategoryConfigItem,
  BangumiFeaturedIdsByType,
  BangumiFeaturedPutPayload,
  BangumiFeaturedResponse,
  BangumiFeaturedScope,
  BangumiRankCategoryEntry,
  BangumiRankingInputByType,
  BangumiRankingPutPayload,
  BangumiRankingResponse,
  BangumiRankTier,
  BangumiRankTierGroup,
  BangumiRankTierInput,
  BangumiShow,
  BangumiSubjectType,
  BangumiSyncResult,
  SiteStats,
  SyncLogEntry
} from '../model/Types';
import { FontScale, LayoutMetrics, Spacing } from '../theme/LayoutTokens';
import { buildChipItemStyle, buildHeaderBlurStops, headerBlurRadiusFor, ThemeColors } from '../theme/ThemeTokens';
import { formatNowTime } from '../utils/FormatUtils';
import { apiClient } from '../services/ApiClient';
import { ImmersiveHeaderBar, LoadingBlock, StateNotice, TopBlurScrim } from '../components/CommonUi';

interface TypeCellData {
  label: string;
  count: number;
}

type BangumiSubTab = 'sync' | 'featured' | 'ranking' | 'categories';

const ALL_TYPES: BangumiSubjectType[] = ['anime', 'book', 'music', 'game', 'real'];
const ALL_SCOPES: BangumiFeaturedScope[] = ['overview', 'anime', 'book', 'music', 'game', 'real'];
const SUB_TAB_KEYS: BangumiSubTab[] = ['sync', 'featured', 'ranking', 'categories'];
const SCOPE_CHIPS: ChipGroupItemOptions[] = ALL_SCOPES.map((s: BangumiFeaturedScope): ChipGroupItemOptions => {
  return { label: { text: typeLabel(s) } };
});
const TYPE_CHIPS: ChipGroupItemOptions[] = ALL_TYPES.map((t: BangumiSubjectType): ChipGroupItemOptions => {
  return { label: { text: typeLabel(t) } };
});

function typeLabel(t: string): string {
  if (t === 'overview') {
    return '总览';
  }
  if (t === 'anime') {
    return '动画';
  }
  if (t === 'book') {
    return '书籍';
  }
  if (t === 'music') {
    return '音乐';
  }
  if (t === 'game') {
    return '游戏';
  }
  return '三次元';
}

function getFeaturedList(resp: BangumiFeaturedResponse, scope: BangumiFeaturedScope): BangumiShow[] {
  if (scope === 'overview') {
    return resp.overview;
  }
  if (scope === 'anime') {
    return resp.byType.anime;
  }
  if (scope === 'book') {
    return resp.byType.book;
  }
  if (scope === 'music') {
    return resp.byType.music;
  }
  if (scope === 'game') {
    return resp.byType.game;
  }
  return resp.byType.real;
}

function getRankingGroups(resp: BangumiRankingResponse, t: BangumiSubjectType): BangumiRankTierGroup[] {
  if (t === 'anime') {
    return resp.byType.anime;
  }
  if (t === 'book') {
    return resp.byType.book;
  }
  if (t === 'music') {
    return resp.byType.music;
  }
  if (t === 'game') {
    return resp.byType.game;
  }
  return resp.byType.real;
}

@Component
export struct BangumiView {
  @Prop theme: ThemeColors;
  @Prop @Watch('onSubBarPosChanged') safeTopVp: number = 38;
  @Prop safeBottomVp: number = 16;
  @Prop windowHeightVp: number = 809;
  @Prop currentBp: string = 'sm';
  @Prop glassIntensity: number = 75;
  @Prop stats: SiteStats | null = null;
  @Prop hasAuth: boolean = false;

  onRefreshStats: () => void = () => {};
  onOpenAuth: () => void = () => {};
  onToast: (msg: string) => void = () => {};
  onScrollDelta: (deltaY: number, offsetY: number) => void = () => {};

  @State subTab: BangumiSubTab = 'sync';
  @State headerScrolled: boolean = false;

  onSubBarPosChanged(): void {
    if (this.subTabsMounted) {
      this.applySubBarTranslate();
    }
  }

  private coupledHeaderHeight(): number {
    return this.safeTopVp + LayoutMetrics.topBarHeight + LayoutMetrics.subTabHeight;
  }

  private applySubBarTranslate(): void {
    const y = this.safeTopVp + LayoutMetrics.topBarHeight;
    try {
      this.subTabsController.setTabBarTranslate({ y: y });
    } catch {
      // Tabs 尚未挂载完成时忽略
    }
  }

  private buildSubTabStyle(key: BangumiSubTab, label: string): SubTabBarStyle {
    const active = this.subTab === key;
    return SubTabBarStyle.of(label)
      .selectedMode(SelectedMode.INDICATOR)
      .indicator({
        color: this.theme.pink,
        height: 3,
        width: 24,
        borderRadius: 2,
        marginTop: 4
      })
      .labelStyle({
        selectedColor: this.theme.pinkText,
        unselectedColor: this.theme.text2,
        font: {
          size: FontScale.bodyLg,
          weight: active ? FontWeight.Bold : FontWeight.Regular
        },
        maxLines: 1
      })
      .padding({ left: Spacing.x3, right: Spacing.x3, top: 8, bottom: 8 });
  }

  private handlePaneScroll(tabIdx: number, y: number): void {
    const prev = this.lastOffsetByTab[tabIdx];
    this.lastOffsetByTab[tabIdx] = y;
    if (tabIdx === this.subTabIndex()) {
      const scrolled = y > 4;
      if (scrolled !== this.headerScrolled) {
        this.headerScrolled = scrolled;
      }
      this.onScrollDelta(y - prev, y);
    }
  }

  // ---- 同步态 ----
  @State syncing: boolean = false;
  @State cancelRequested: boolean = false;
  @State phaseLabel: string = '空闲';
  @State collectionsDone: boolean = false;
  @State metadataTotal: number = 0;
  @State metadataProcessed: number = 0;
  @State rateLimited: boolean = false;
  @State errorText: string = '';
  @State logs: SyncLogEntry[] = [];

  // ---- 策展公共数据 ----
  @State curationLoading: boolean = false;
  @State curationSaving: boolean = false;
  @State shows: BangumiShow[] = [];
  @State curationLoaded: boolean = false;

  // ---- 推荐态 ----
  @State featuredScope: BangumiFeaturedScope = 'overview';
  @State featuredOverview: BangumiShow[] = [];
  @State featAnime: BangumiShow[] = [];
  @State featBook: BangumiShow[] = [];
  @State featMusic: BangumiShow[] = [];
  @State featGame: BangumiShow[] = [];
  @State featReal: BangumiShow[] = [];
  @State featuredPickerOpen: boolean = false;
  @State featuredSearch: string = '';

  // ---- 排行态 ----
  @State rankType: BangumiSubjectType = 'book';
  @State rankTiers: BangumiRankTier[] = [];
  @State rankResp: BangumiRankingResponse | null = null;
  @State newTierName: string = '';
  @State rankPickerTierId: string = '';
  @State rankPickerBoundary: boolean = false;
  @State rankSearch: string = '';

  // ---- 类别态 ----
  @State categories: BangumiCategoryConfigItem[] = [
    { type: 'anime', visible: true },
    { type: 'book', visible: true },
    { type: 'music', visible: true },
    { type: 'game', visible: true },
    { type: 'real', visible: true }
  ];

  private subTabsController: TabsController = new TabsController();
  private syncScroller: Scroller = new Scroller();
  private featuredScroller: Scroller = new Scroller();
  private rankingScroller: Scroller = new Scroller();
  private categoriesScroller: Scroller = new Scroller();
  private lastOffsetByTab: number[] = [0, 0, 0, 0];
  private subTabsMounted: boolean = false;

  private subTabIndex(): number {
    const idx = SUB_TAB_KEYS.indexOf(this.subTab);
    return idx >= 0 ? idx : 0;
  }

  private typeCells(): TypeCellData[] {
    const bt = this.stats?.bangumi.byType;
    const list: TypeCellData[] = [
      { label: '动画', count: bt?.anime.total ?? 0 },
      { label: '书籍', count: bt?.book.total ?? 0 },
      { label: '音乐', count: bt?.music.total ?? 0 },
      { label: '游戏', count: bt?.game.total ?? 0 },
      { label: '三次元', count: bt?.real.total ?? 0 }
    ];
    return list;
  }

  private pushLog(title: string, detail: string, isError: boolean = false): void {
    const entry: SyncLogEntry = {
      id: `${Date.now()}_${this.logs.length}`,
      title: title,
      detail: detail,
      timeText: formatNowTime(),
      isError: isError
    };
    this.logs = [entry, ...this.logs].slice(0, 24);
  }

  private progressRatio(): number {
    if (this.metadataTotal <= 0) {
      return this.collectionsDone ? 1 : 0;
    }
    return Math.min(1, this.metadataProcessed / this.metadataTotal);
  }

  private async sleepMs(ms: number): Promise<void> {
    await new Promise<void>((resolve) => {
      setTimeout(() => {
        resolve();
      }, ms);
    });
  }

  private async runCollectionsOnly(): Promise<void> {
    if (this.syncing || !this.hasAuth) {
      return;
    }
    this.syncing = true;
    this.errorText = '';
    this.rateLimited = false;
    this.phaseLabel = '拉取收藏中';
    const res = await apiClient.syncBangumi('collections');
    if (res.ok && res.data && res.data.ok) {
      this.collectionsDone = true;
      this.metadataTotal = res.data.metadataTotal ?? 0;
      this.metadataProcessed = 0;
      if (res.data.reason === 'not_configured') {
        this.phaseLabel = '未配置凭据';
        this.pushLog('已跳过同步', 'Worker 未配置 BANGUMI_ACCESS_TOKEN / BANGUMI_USERNAME', true);
      } else {
        this.phaseLabel = '收藏同步完成';
        this.pushLog('collections 同步完成', `共处理 ${res.data.synced} 条，待补全详情 ${this.metadataTotal} 条`);
      }
      this.onRefreshStats();
      this.curationLoaded = false;
    } else {
      const msg = res.message ?? (res.reason ? `上游错误（${res.reason}）` : '收藏同步失败');
      this.errorText = msg;
      this.phaseLabel = res.reason ?? '同步失败';
      this.pushLog(`collections 失败（HTTP ${res.status}）`, msg, true);
    }
    this.syncing = false;
  }

  private async runFullPhasedSync(): Promise<void> {
    if (this.syncing || !this.hasAuth) {
      return;
    }
    this.syncing = true;
    this.cancelRequested = false;
    this.errorText = '';
    this.rateLimited = false;
    this.collectionsDone = false;
    this.metadataProcessed = 0;
    this.phaseLabel = '阶段 1：收藏同步';

    const colRes = await apiClient.syncBangumi('collections');
    if (!colRes.ok || !colRes.data || !colRes.data.ok) {
      const msg = colRes.message ?? (colRes.reason ? `上游错误（${colRes.reason}）` : '收藏同步失败');
      this.errorText = msg;
      this.phaseLabel = colRes.reason ?? '同步失败';
      this.pushLog(`collections 失败（HTTP ${colRes.status}）`, msg, true);
      this.syncing = false;
      return;
    }

    if (colRes.data.reason === 'not_configured') {
      this.errorText = 'Worker 未配置 BANGUMI_ACCESS_TOKEN 或 BANGUMI_USERNAME';
      this.phaseLabel = '未配置';
      this.pushLog('已跳过同步', this.errorText, true);
      this.syncing = false;
      return;
    }

    this.collectionsDone = true;
    this.metadataTotal = colRes.data.metadataTotal ?? 0;
    this.pushLog('collections 全量拉取成功', `共 ${colRes.data.synced} 条 · 待补全 ${this.metadataTotal} 条`);
    this.onRefreshStats();

    // 阶段 2：游标分批补全详情（对齐 Web 端 429 自动退避重试 2 次）
    let cursor: string | undefined = undefined;
    let batch = 0;
    let retries = 0;
    this.phaseLabel = '阶段 2：详情补全';
    const maxBatches = Math.max(20, Math.ceil(this.metadataTotal / 8) + 10);
    while (!this.cancelRequested && batch < maxBatches) {
      batch += 1;
      const metaRes = await apiClient.syncBangumi('metadata', cursor, 15);
      if (!metaRes.ok || !metaRes.data || !metaRes.data.ok) {
        const msg = metaRes.message ?? `第 ${batch} 批详情补全失败`;
        this.errorText = msg;
        this.pushLog(`metadata #${batch} 失败（HTTP ${metaRes.status}）`, msg, true);
        break;
      }
      const d: BangumiSyncResult = metaRes.data;
      this.metadataProcessed += d.metadataProcessed ?? 0;
      this.rateLimited = Boolean(d.rateLimited);
      this.pushLog(
        `metadata #${batch} 完成`,
        `补全 ${d.metadataEnriched ?? 0} 条 · 剩余 ${d.metadataRemaining ?? 0} 条${d.rateLimited ? '（限流）' : ''}`
      );
      if (d.rateLimited) {
        if (retries < 2 && (d.metadataRemaining ?? 0) > 0) {
          retries += 1;
          cursor = d.nextCursor ?? cursor;
          this.phaseLabel = `限流退避 (${retries}/2)`;
          await this.sleepMs(1500);
          continue;
        }
        this.phaseLabel = '触发限流，已暂停';
        break;
      }
      retries = 0;
      if (!d.nextCursor || (d.metadataRemaining ?? 0) === 0 || d.nextCursor === cursor) {
        this.phaseLabel = '全部完成';
        break;
      }
      cursor = d.nextCursor;
    }
    if (this.cancelRequested) {
      this.phaseLabel = '已手动停止';
    }
    this.onRefreshStats();
    this.curationLoaded = false;
    this.syncing = false;
  }

  private async ensureCurationLoaded(force: boolean = false): Promise<void> {
    if (this.curationLoaded && !force) {
      return;
    }
    this.curationLoading = true;
    this.errorText = '';
    const catRes = await apiClient.getBangumiCategories();
    if (catRes.ok && catRes.data) {
      this.categories = catRes.data.categories;
      const firstVisible = this.categories.find((c: BangumiCategoryConfigItem) => c.visible);
      if (firstVisible) {
        this.rankType = firstVisible.type;
      }
    }
    const featRes = await apiClient.getBangumiFeatured();
    if (featRes.ok && featRes.data) {
      this.featuredOverview = featRes.data.overview;
      this.featAnime = featRes.data.byType.anime;
      this.featBook = featRes.data.byType.book;
      this.featMusic = featRes.data.byType.music;
      this.featGame = featRes.data.byType.game;
      this.featReal = featRes.data.byType.real;
    }
    const rankRes = await apiClient.getBangumiRanking();
    if (rankRes.ok && rankRes.data) {
      this.rankResp = rankRes.data;
      this.rankTiers = rankRes.data.tiers;
    }
    // 分页拉取最多 200 条追番供选择器检索
    const list1 = await apiClient.listBangumi(undefined, 100, 0);
    if (list1.ok && list1.data) {
      let all = list1.data.items;
      if (list1.data.total > 100) {
        const list2 = await apiClient.listBangumi(undefined, 100, 100);
        if (list2.ok && list2.data) {
          all = [...all, ...list2.data.items];
        }
      }
      this.shows = all;
    } else if (!list1.ok) {
      this.errorText = list1.message ?? '读取追番列表失败';
    }
    this.curationLoaded = true;
    this.curationLoading = false;
  }

  private switchSubTab(tab: BangumiSubTab): void {
    this.subTab = tab;
    this.errorText = '';
    if (tab !== 'sync') {
      this.ensureCurationLoaded(false);
    }
  }

  // ---- 推荐 helpers ----
  private currentFeatured(): BangumiShow[] {
    if (this.featuredScope === 'overview') {
      return this.featuredOverview;
    }
    if (this.featuredScope === 'anime') {
      return this.featAnime;
    }
    if (this.featuredScope === 'book') {
      return this.featBook;
    }
    if (this.featuredScope === 'music') {
      return this.featMusic;
    }
    if (this.featuredScope === 'game') {
      return this.featGame;
    }
    return this.featReal;
  }

  private setCurrentFeatured(list: BangumiShow[]): void {
    if (this.featuredScope === 'overview') {
      this.featuredOverview = list;
    } else if (this.featuredScope === 'anime') {
      this.featAnime = list;
    } else if (this.featuredScope === 'book') {
      this.featBook = list;
    } else if (this.featuredScope === 'music') {
      this.featMusic = list;
    } else if (this.featuredScope === 'game') {
      this.featGame = list;
    } else {
      this.featReal = list;
    }
  }

  private moveFeatured(index: number, dir: number): void {
    const arr = [...this.currentFeatured()];
    const next = index + dir;
    if (next < 0 || next >= arr.length) {
      return;
    }
    const tmp = arr[index];
    arr[index] = arr[next];
    arr[next] = tmp;
    this.setCurrentFeatured(arr);
  }

  private removeFeatured(id: string): void {
    const next = this.currentFeatured().filter((s: BangumiShow) => s.id !== id);
    this.setCurrentFeatured(next);
    // 从类别移除时同步移出总览，保证符合后端校验
    if (this.featuredScope !== 'overview') {
      this.featuredOverview = this.featuredOverview.filter((s: BangumiShow) => s.id !== id);
    }
  }

  private addFeatured(show: BangumiShow): void {
    const cur = this.currentFeatured();
    if (cur.length >= BANGUMI_FEATURED_MAX) {
      this.onToast(`每栏最多推荐 ${BANGUMI_FEATURED_MAX} 部`);
      return;
    }
    if (cur.some((s: BangumiShow) => s.id === show.id)) {
      return;
    }
    this.setCurrentFeatured([...cur, show]);
  }

  private featuredCandidates(): BangumiShow[] {
    const currentIds = new Set(this.currentFeatured().map((s: BangumiShow) => s.id));
    const q = this.featuredSearch.trim().toLowerCase();
    const pool = this.featuredScope === 'overview'
      ? [...this.featAnime, ...this.featBook, ...this.featMusic, ...this.featGame, ...this.featReal]
      : this.shows.filter((s: BangumiShow) => s.subjectType === this.featuredScope);
    return pool.filter((s: BangumiShow) => {
      if (currentIds.has(s.id)) {
        return false;
      }
      if (q.length === 0) {
        return true;
      }
      return s.title.toLowerCase().includes(q) || (s.originalTitle?.toLowerCase().includes(q) ?? false);
    }).slice(0, 30);
  }

  private async saveFeatured(): Promise<void> {
    if (this.curationSaving || !this.hasAuth) {
      return;
    }
    this.curationSaving = true;
    this.errorText = '';
    const byType: BangumiFeaturedIdsByType = {
      anime: this.featAnime.map((s: BangumiShow) => s.id),
      book: this.featBook.map((s: BangumiShow) => s.id),
      music: this.featMusic.map((s: BangumiShow) => s.id),
      game: this.featGame.map((s: BangumiShow) => s.id),
      real: this.featReal.map((s: BangumiShow) => s.id)
    };
    const payload: BangumiFeaturedPutPayload = {
      overview: this.featuredOverview.map((s: BangumiShow) => s.id),
      byType: byType
    };
    const res = await apiClient.saveBangumiFeatured(payload);
    this.curationSaving = false;
    if (res.ok && res.data) {
      this.featuredOverview = res.data.overview;
      this.featAnime = res.data.byType.anime;
      this.featBook = res.data.byType.book;
      this.featMusic = res.data.byType.music;
      this.featGame = res.data.byType.game;
      this.featReal = res.data.byType.real;
      this.onToast('推荐条目已保存');
    } else {
      this.errorText = res.message ?? '保存推荐失败';
    }
  }

  // ---- 排行 helpers ----
  private groupsForType(t: BangumiSubjectType): BangumiRankTierGroup[] {
    if (!this.rankResp) {
      return [];
    }
    return getRankingGroups(this.rankResp, t);
  }

  private setGroupsForType(t: BangumiSubjectType, groups: BangumiRankTierGroup[]): void {
    if (!this.rankResp) {
      return;
    }
    const next: BangumiRankingResponse = {
      tiers: this.rankTiers,
      byType: {
        anime: t === 'anime' ? groups : this.rankResp.byType.anime,
        book: t === 'book' ? groups : this.rankResp.byType.book,
        music: t === 'music' ? groups : this.rankResp.byType.music,
        game: t === 'game' ? groups : this.rankResp.byType.game,
        real: t === 'real' ? groups : this.rankResp.byType.real
      }
    };
    this.rankResp = next;
  }

  private rebuildRankWithTiers(newTiers: BangumiRankTier[]): void {
    const oldResp = this.rankResp;
    const mapFor = (t: BangumiSubjectType): BangumiRankTierGroup[] => {
      const oldGroups = oldResp ? getRankingGroups(oldResp, t) : [];
      return newTiers.map((tier: BangumiRankTier, idx: number): BangumiRankTierGroup => {
        const hit = oldGroups.find((g: BangumiRankTierGroup) => g.tier.id === tier.id);
        return {
          tier: { id: tier.id, name: tier.name, position: idx },
          items: hit ? hit.items : [],
          boundaryItems: (hit && idx < newTiers.length - 1) ? hit.boundaryItems : []
        };
      });
    };
    this.rankTiers = newTiers.map((tier: BangumiRankTier, idx: number): BangumiRankTier => ({
      id: tier.id,
      name: tier.name,
      position: idx
    }));
    this.rankResp = {
      tiers: this.rankTiers,
      byType: {
        anime: mapFor('anime'),
        book: mapFor('book'),
        music: mapFor('music'),
        game: mapFor('game'),
        real: mapFor('real')
      }
    };
  }

  private addTier(): void {
    const name = this.newTierName.trim();
    if (name.length === 0) {
      this.onToast('请输入档位名称');
      return;
    }
    if (this.rankTiers.length >= 10) {
      this.onToast('最多设置 10 个档位');
      return;
    }
    const id = `tier_${Date.now().toString(36)}`;
    const next: BangumiRankTier[] = [...this.rankTiers, { id: id, name: name.slice(0, 16), position: this.rankTiers.length }];
    this.newTierName = '';
    this.rebuildRankWithTiers(next);
  }

  private removeTier(tierId: string): void {
    if (this.rankTiers.length <= 1) {
      this.onToast('至少保留 1 个档位');
      return;
    }
    const hasShows = ALL_TYPES.some((t: BangumiSubjectType) => {
      const grp = this.groupsForType(t).find((g: BangumiRankTierGroup) => g.tier.id === tierId);
      return grp ? (grp.items.length > 0 || grp.boundaryItems.length > 0) : false;
    });
    if (hasShows) {
      this.onToast('请先移出该档位内作品');
      return;
    }
    this.rebuildRankWithTiers(this.rankTiers.filter((t: BangumiRankTier) => t.id !== tierId));
  }

  private removeRankedShow(tierId: string, showId: string, boundary: boolean): void {
    const groups = this.groupsForType(this.rankType).map((g: BangumiRankTierGroup): BangumiRankTierGroup => {
      if (g.tier.id !== tierId) {
        return g;
      }
      return {
        tier: g.tier,
        items: boundary ? g.items : g.items.filter((s: BangumiShow) => s.id !== showId),
        boundaryItems: boundary ? g.boundaryItems.filter((s: BangumiShow) => s.id !== showId) : g.boundaryItems
      };
    });
    this.setGroupsForType(this.rankType, groups);
  }

  private addRankedShow(tierId: string, show: BangumiShow, boundary: boolean): void {
    const groups = this.groupsForType(this.rankType).map((g: BangumiRankTierGroup): BangumiRankTierGroup => {
      if (g.tier.id !== tierId) {
        return g;
      }
      return {
        tier: g.tier,
        items: boundary ? g.items : [...g.items, show],
        boundaryItems: boundary ? [...g.boundaryItems, show] : g.boundaryItems
      };
    });
    this.setGroupsForType(this.rankType, groups);
  }

  private rankCandidates(): BangumiShow[] {
    const usedIds = new Set<string>();
    const groups = this.groupsForType(this.rankType);
    for (let i = 0; i < groups.length; i++) {
      for (let j = 0; j < groups[i].items.length; j++) {
        usedIds.add(groups[i].items[j].id);
      }
      for (let j = 0; j < groups[i].boundaryItems.length; j++) {
        usedIds.add(groups[i].boundaryItems[j].id);
      }
    }
    const q = this.rankSearch.trim().toLowerCase();
    return this.shows.filter((s: BangumiShow) => {
      if (s.subjectType !== this.rankType || usedIds.has(s.id)) {
        return false;
      }
      if (q.length === 0) {
        return true;
      }
      return s.title.toLowerCase().includes(q) || (s.originalTitle?.toLowerCase().includes(q) ?? false);
    }).slice(0, 30);
  }

  private async saveRanking(): Promise<void> {
    if (this.curationSaving || !this.hasAuth || !this.rankResp) {
      return;
    }
    this.curationSaving = true;
    this.errorText = '';
    const encodeType = (t: BangumiSubjectType): BangumiRankCategoryEntry[] => {
      return this.groupsForType(t).map((g: BangumiRankTierGroup, idx: number): BangumiRankCategoryEntry => ({
        tierId: g.tier.id,
        showIds: g.items.map((s: BangumiShow) => s.id),
        boundaryShowIds: idx < this.rankTiers.length - 1 ? g.boundaryItems.map((s: BangumiShow) => s.id) : []
      }));
    };
    const tiersInput: BangumiRankTierInput[] = this.rankTiers.map((t: BangumiRankTier): BangumiRankTierInput => ({
      id: t.id,
      name: t.name
    }));
    const byType: BangumiRankingInputByType = {
      anime: encodeType('anime'),
      book: encodeType('book'),
      music: encodeType('music'),
      game: encodeType('game'),
      real: encodeType('real')
    };
    const payload: BangumiRankingPutPayload = { tiers: tiersInput, byType: byType };
    const res = await apiClient.saveBangumiRanking(payload);
    this.curationSaving = false;
    if (res.ok && res.data) {
      this.rankResp = res.data;
      this.rankTiers = res.data.tiers;
      this.onToast('作品排行已保存');
    } else {
      this.errorText = res.message ?? '保存排行失败';
    }
  }

  // ---- 类别 helpers ----
  private moveCategory(index: number, dir: number): void {
    const arr = [...this.categories];
    const next = index + dir;
    if (next < 0 || next >= arr.length) {
      return;
    }
    const tmp = arr[index];
    arr[index] = arr[next];
    arr[next] = tmp;
    this.categories = arr;
  }

  private toggleCategoryVisible(type: BangumiSubjectType, visible: boolean): void {
    const visibleCount = this.categories.filter((c: BangumiCategoryConfigItem) => c.visible).length;
    if (!visible && visibleCount <= 1) {
      this.onToast('至少保留一个可见类别');
      return;
    }
    this.categories = this.categories.map((c: BangumiCategoryConfigItem): BangumiCategoryConfigItem => (
      c.type === type ? { type: c.type, visible: visible } : c
    ));
  }

  private async saveCategories(): Promise<void> {
    if (this.curationSaving || !this.hasAuth) {
      return;
    }
    this.curationSaving = true;
    this.errorText = '';
    const res = await apiClient.saveBangumiCategories(this.categories);
    this.curationSaving = false;
    if (res.ok && res.data) {
      this.categories = res.data.categories;
      this.onToast('类别排序与显隐已保存');
    } else {
      this.errorText = res.message ?? '保存类别失败';
    }
  }

  @Builder
  TopMenu() {
    Row() {
      Text('BGM')
        .fontSize(FontScale.micro)
        .fontColor(this.theme.text3)
    }
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  SyncSection() {
    Column({ space: Spacing.x4 }) {
      // 五类统计条
      Row({ space: 6 }) {
        ForEach(this.typeCells(), (cell: TypeCellData) => {
          Column({ space: 4 }) {
            Text(`${cell.count}`)
              .fontSize(FontScale.title)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.theme.text)
              .fontFeature('"tnum" 1')
            Text(cell.label)
              .fontSize(FontScale.micro)
              .fontColor(this.theme.text3)
          }
          .layoutWeight(1)
          .padding({ top: Spacing.x3, bottom: Spacing.x3, left: 4, right: 4 })
          .backgroundColor(this.theme.surface1)
          .borderRadius(LayoutMetrics.controlRadius)
          .alignItems(HorizontalAlign.Center)
        }, (cell: TypeCellData) => `${cell.label}_${cell.count}`)
      }
      .width('100%')

      // 分阶段同步卡片
      Column({ space: Spacing.x3 }) {
        Row({ space: Spacing.x2 }) {
          Row() {
            Text('1. 收藏同步')
              .fontSize(FontScale.caption)
              .fontColor(this.theme.text)
            Blank()
            Text(this.collectionsDone ? '完成' : '待执行')
              .fontSize(FontScale.micro)
              .fontColor(this.collectionsDone ? this.theme.ok : this.theme.text3)
          }
          .layoutWeight(1)
          .padding({ left: Spacing.x3, right: Spacing.x3, top: Spacing.x2, bottom: Spacing.x2 })
          .backgroundColor(this.theme.surface2)
          .borderRadius(LayoutMetrics.controlRadius)

          Text('›').fontSize(FontScale.caption).fontColor(this.theme.text3)

          Row() {
            Text('2. 详情补全')
              .fontSize(FontScale.caption)
              .fontColor(this.theme.text)
            Blank()
            Text(this.phaseLabel)
              .fontSize(FontScale.micro)
              .fontColor(this.rateLimited ? this.theme.warn : this.theme.text3)
              .maxLines(1)
          }
          .layoutWeight(1)
          .padding({ left: Spacing.x3, right: Spacing.x3, top: Spacing.x2, bottom: Spacing.x2 })
          .backgroundColor(this.theme.surface2)
          .borderRadius(LayoutMetrics.controlRadius)
        }
        .width('100%')

        Column({ space: Spacing.x2 }) {
          Row() {
            Text('游标分批刷新 infobox / 制作人员')
              .fontSize(FontScale.caption)
              .fontColor(this.theme.text3)
            Blank()
            Text(`${this.metadataProcessed} / ${this.metadataTotal}`)
              .fontSize(FontScale.micro)
              .fontColor(this.theme.text3)
              .fontFeature('"tnum" 1')
          }
          .width('100%')

          Progress({ value: Math.round(this.progressRatio() * 100), total: 100, type: ProgressType.Linear })
            .width('100%')
            .color(this.theme.pink)
            .backgroundColor(this.theme.barMuted)

          Text(this.rateLimited ? '上游触发 429 限流，自动退避重试最多 2 次' : '单批上限 15 条 · 遇到 502 会直接展示真实 reason 原因')
            .fontSize(FontScale.micro)
            .fontColor(this.rateLimited ? this.theme.warn : this.theme.text3)
        }
        .width('100%')

        Row({ space: Spacing.x2 }) {
          Button(this.syncing ? '停止同步' : '开始分阶段同步')
            .buttonStyle(this.syncing ? ButtonStyleMode.NORMAL : ButtonStyleMode.EMPHASIZED)
            .fontColor(this.syncing ? this.theme.pinkText : this.theme.onPink)
            .layoutWeight(1)
            .height(44)
            .enabled(this.hasAuth)
            .onClick(() => {
              if (this.syncing) {
                this.cancelRequested = true;
              } else {
                this.runFullPhasedSync();
              }
            })

          Button('仅拉收藏')
            .buttonStyle(ButtonStyleMode.NORMAL)
            .fontColor(this.theme.pinkText)
            .layoutWeight(1)
            .height(44)
            .enabled(this.hasAuth && !this.syncing)
            .onClick(() => {
              this.runCollectionsOnly();
            })
        }
        .width('100%')
      }
      .width('100%')
      .padding(Spacing.x4)
      .backgroundColor(this.theme.surface1)
      .borderRadius(LayoutMetrics.cardRadius)

      // 同步记录
      Column({ space: Spacing.x2 }) {
        Row() {
          Text('本次同步记录').fontSize(FontScale.bodySm).fontWeight(FontWeight.Medium).fontColor(this.theme.text)
          Blank()
          Text('LOG').fontSize(FontScale.micro).fontColor(this.theme.text3)
        }
        .width('100%')

        if (this.logs.length === 0) {
          Text('触发同步后，批次日志会显示在此处。')
            .fontSize(FontScale.caption)
            .fontColor(this.theme.text3)
            .width('100%')
            .padding({ top: Spacing.x4, bottom: Spacing.x4 })
        } else {
          Column() {
            ForEach(this.logs, (item: SyncLogEntry) => {
              Row() {
                Column({ space: 2 }) {
                  Text(item.title)
                    .fontSize(FontScale.body)
                    .fontColor(item.isError ? this.theme.danger : this.theme.text)
                  Text(item.detail)
                    .fontSize(FontScale.caption)
                    .fontColor(this.theme.text3)
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                Text(item.timeText)
                  .fontSize(FontScale.micro)
                  .fontColor(this.theme.text3)
                  .fontFeature('"tnum" 1')
              }
              .width('100%')
              .padding({ top: Spacing.x3, bottom: Spacing.x3 })
              .border({ width: { bottom: 1 }, color: this.theme.hairline })
            }, (item: SyncLogEntry) => item.id)
          }
          .width('100%')
          .padding({ left: Spacing.x4, right: Spacing.x4 })
          .backgroundColor(this.theme.surface1)
          .borderRadius(LayoutMetrics.cardRadius)
        }
      }
      .width('100%')
    }
    .width('100%')
  }

  @Builder
  FeaturedSection() {
    Column({ space: Spacing.x3 }) {
      ChipGroup({
        items: SCOPE_CHIPS,
        itemStyle: buildChipItemStyle(this.theme),
        selectedIndexes: [Math.max(0, ALL_SCOPES.indexOf(this.featuredScope))],
        multiple: false,
        chipGroupSpace: { itemSpace: 8, startSpace: 0, endSpace: 0 },
        chipGroupPadding: { top: 0, bottom: 0 },
        onChange: (indexes: Array<number>) => {
          const idx = indexes.length > 0 ? indexes[0] : 0;
          this.featuredScope = ALL_SCOPES[idx] ?? 'overview';
          this.featuredPickerOpen = false;
        }
      })

      Row() {
        Text(`当前已选 ${this.currentFeatured().length} / ${BANGUMI_FEATURED_MAX}`)
          .fontSize(FontScale.caption)
          .fontColor(this.theme.text3)
        Blank()
        Button(this.featuredPickerOpen ? '收起选择' : '+ 添加作品')
          .buttonStyle(ButtonStyleMode.NORMAL)
          .controlSize(ControlSize.SMALL)
          .fontColor(this.theme.pinkText)
          .onClick(() => {
            this.featuredPickerOpen = !this.featuredPickerOpen;
          })
      }
      .width('100%')

      if (this.featuredScope === 'overview') {
        Text('总览推荐只能从各分类已推荐的作品中选取。')
          .fontSize(FontScale.micro)
          .fontColor(this.theme.text3)
          .width('100%')
      }

      if (this.featuredPickerOpen) {
        Column({ space: Spacing.x2 }) {
          Search({ value: this.featuredSearch, placeholder: '搜索候选作品' })
            .onChange((v: string) => { this.featuredSearch = v; })

          if (this.featuredCandidates().length === 0) {
            Text(this.featuredScope === 'overview' ? '暂无可选，请先在其他分类添加推荐' : '没有匹配的候选作品')
              .fontSize(FontScale.caption)
              .fontColor(this.theme.text3)
              .padding({ top: Spacing.x2, bottom: Spacing.x2 })
          } else {
            ForEach(this.featuredCandidates(), (show: BangumiShow) => {
              Row({ space: Spacing.x2 }) {
                Text(show.title)
                  .layoutWeight(1)
                  .fontSize(FontScale.bodySm)
                  .fontColor(this.theme.text)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                Button('+ 加入')
                  .buttonStyle(ButtonStyleMode.TEXTUAL)
                  .controlSize(ControlSize.SMALL)
                  .fontColor(this.theme.pinkText)
                  .onClick(() => {
                    this.addFeatured(show);
                  })
              }
              .width('100%')
              .padding({ top: 4, bottom: 4 })
              .border({ width: { bottom: 1 }, color: this.theme.hairline })
            }, (show: BangumiShow) => `${this.featuredScope}_cand_${show.id}`)
          }
        }
        .width('100%')
        .padding(Spacing.x3)
        .backgroundColor(this.theme.surface1)
        .borderRadius(LayoutMetrics.cardRadius)
      }

      ForEach(this.currentFeatured(), (show: BangumiShow, idx: number) => {
        Row({ space: Spacing.x1 }) {
          Text(`${idx + 1}`)
            .width(20)
            .fontSize(FontScale.caption)
            .fontColor(this.theme.pinkText)
            .fontFeature('"tnum" 1')
          Column({ space: 2 }) {
            Text(show.title)
              .fontSize(FontScale.body)
              .fontColor(this.theme.text)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            Text(typeLabel(show.subjectType))
              .fontSize(FontScale.micro)
              .fontColor(this.theme.text3)
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          Button('↑')
            .buttonStyle(ButtonStyleMode.TEXTUAL)
            .controlSize(ControlSize.SMALL)
            .fontColor(this.theme.pinkText)
            .enabled(idx > 0)
            .onClick(() => { this.moveFeatured(idx, -1); })
          Button('↓')
            .buttonStyle(ButtonStyleMode.TEXTUAL)
            .controlSize(ControlSize.SMALL)
            .fontColor(this.theme.pinkText)
            .enabled(idx < this.currentFeatured().length - 1)
            .onClick(() => { this.moveFeatured(idx, 1); })
          Button('移除')
            .buttonStyle(ButtonStyleMode.TEXTUAL)
            .controlSize(ControlSize.SMALL)
            .role(ButtonRole.ERROR)
            .onClick(() => { this.removeFeatured(show.id); })
        }
        .width('100%')
        .padding(Spacing.x3)
        .backgroundColor(this.theme.surface1)
        .borderRadius(LayoutMetrics.cardRadius)
      }, (show: BangumiShow, idx: number) => `${this.featuredScope}_${idx}_${show.id}`)

      Button(this.curationSaving ? '保存中...' : '保存推荐配置')
        .buttonStyle(ButtonStyleMode.EMPHASIZED)
        .width('100%')
        .height(44)
        .enabled(this.hasAuth && !this.curationSaving)
        .onClick(() => {
          this.saveFeatured();
        })
    }
    .width('100%')
  }

  @Builder
  RankingSection() {
    Column({ space: Spacing.x3 }) {
      ChipGroup({
        items: TYPE_CHIPS,
        itemStyle: buildChipItemStyle(this.theme),
        selectedIndexes: [Math.max(0, ALL_TYPES.indexOf(this.rankType))],
        multiple: false,
        chipGroupSpace: { itemSpace: 8, startSpace: 0, endSpace: 0 },
        chipGroupPadding: { top: 0, bottom: 0 },
        onChange: (indexes: Array<number>) => {
          const idx = indexes.length > 0 ? indexes[0] : 0;
          this.rankType = ALL_TYPES[idx] ?? 'book';
          this.rankPickerTierId = '';
        }
      })

      // 新增全局档位
      Row({ space: Spacing.x2 }) {
        TextInput({ text: this.newTierName, placeholder: '新增全局档位（如：夯）' })
          .layoutWeight(1)
          .maxLength(16)
          .onChange((v: string) => { this.newTierName = v; })
        Button('+ 档位')
          .buttonStyle(ButtonStyleMode.NORMAL)
          .controlSize(ControlSize.SMALL)
          .fontColor(this.theme.pinkText)
          .onClick(() => {
            this.addTier();
          })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      ForEach(this.groupsForType(this.rankType), (grp: BangumiRankTierGroup, idx: number) => {
        Column({ space: Spacing.x2 }) {
          Row({ space: Spacing.x1 }) {
            Text(grp.tier.name)
              .fontSize(FontScale.body)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.theme.pinkText)
              .layoutWeight(1)
            Button('+ 作品')
              .buttonStyle(ButtonStyleMode.TEXTUAL)
              .controlSize(ControlSize.SMALL)
              .fontColor(this.theme.pinkText)
              .onClick(() => {
                this.rankPickerTierId = this.rankPickerTierId === grp.tier.id && !this.rankPickerBoundary ? '' : grp.tier.id;
                this.rankPickerBoundary = false;
              })
            if (idx < this.rankTiers.length - 1) {
              Button('+ 骑线')
                .buttonStyle(ButtonStyleMode.TEXTUAL)
                .controlSize(ControlSize.SMALL)
                .fontColor(this.theme.pinkText)
                .onClick(() => {
                  this.rankPickerTierId = this.rankPickerTierId === grp.tier.id && this.rankPickerBoundary ? '' : grp.tier.id;
                  this.rankPickerBoundary = true;
                })
            }
            Button('删档')
              .buttonStyle(ButtonStyleMode.TEXTUAL)
              .controlSize(ControlSize.SMALL)
              .role(ButtonRole.ERROR)
              .onClick(() => {
                this.removeTier(grp.tier.id);
              })
          }
          .width('100%')

          if (grp.items.length === 0) {
            Text('该档位暂无作品')
              .fontSize(FontScale.micro)
              .fontColor(this.theme.text3)
          } else {
            ForEach(grp.items, (s: BangumiShow) => {
              Row() {
                Text(s.title)
                  .layoutWeight(1)
                  .fontSize(FontScale.bodySm)
                  .fontColor(this.theme.text)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                Button('移除')
                  .buttonStyle(ButtonStyleMode.TEXTUAL)
                  .controlSize(ControlSize.SMALL)
                  .role(ButtonRole.ERROR)
                  .onClick(() => {
                    this.removeRankedShow(grp.tier.id, s.id, false);
                  })
              }
              .width('100%')
            }, (s: BangumiShow) => `${grp.tier.id}_t_${s.id}`)
          }

          if (grp.boundaryItems.length > 0) {
            Column({ space: 4 }) {
              Text('↓ 与下一档骑线跨档').fontSize(FontScale.micro).fontColor(this.theme.text3)
              ForEach(grp.boundaryItems, (s: BangumiShow) => {
                Row() {
                  Text(s.title)
                    .layoutWeight(1)
                    .fontSize(FontScale.caption)
                    .fontColor(this.theme.text2)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Button('移除')
                    .buttonStyle(ButtonStyleMode.TEXTUAL)
                    .controlSize(ControlSize.SMALL)
                    .role(ButtonRole.ERROR)
                    .onClick(() => {
                      this.removeRankedShow(grp.tier.id, s.id, true);
                    })
                }
                .width('100%')
              }, (s: BangumiShow) => `${grp.tier.id}_b_${s.id}`)
            }
            .width('100%')
            .padding({ top: Spacing.x1 })
            .border({ width: { top: 1 }, color: this.theme.hairline, style: BorderStyle.Dashed })
          }

          if (this.rankPickerTierId === grp.tier.id) {
            Column({ space: 6 }) {
              Search({ value: this.rankSearch, placeholder: `搜索未入榜${typeLabel(this.rankType)}` })
                .onChange((v: string) => { this.rankSearch = v; })
              ForEach(this.rankCandidates(), (s: BangumiShow) => {
                Row() {
                  Text(s.title)
                    .layoutWeight(1)
                    .fontSize(FontScale.caption)
                    .fontColor(this.theme.text)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Button(this.rankPickerBoundary ? '+ 骑线' : '+ 入档')
                    .buttonStyle(ButtonStyleMode.TEXTUAL)
                    .controlSize(ControlSize.SMALL)
                    .fontColor(this.theme.pinkText)
                    .onClick(() => {
                      this.addRankedShow(grp.tier.id, s, this.rankPickerBoundary);
                    })
                }
                .width('100%')
                .border({ width: { bottom: 1 }, color: this.theme.hairline })
              }, (s: BangumiShow) => `rc_${grp.tier.id}_${s.id}`)
            }
            .width('100%')
            .padding(Spacing.x2)
            .backgroundColor(this.theme.canvas)
            .borderRadius(LayoutMetrics.controlRadius)
          }
        }
        .width('100%')
        .padding(Spacing.x3)
        .backgroundColor(this.theme.surface1)
        .borderRadius(LayoutMetrics.cardRadius)
      }, (grp: BangumiRankTierGroup, idx: number) => `${this.rankType}_${idx}_${grp.tier.id}_${grp.tier.name}_${grp.items.length}_${grp.boundaryItems.length}_${this.rankPickerTierId === grp.tier.id}`)

      Button(this.curationSaving ? '保存中...' : '保存作品排行')
        .buttonStyle(ButtonStyleMode.EMPHASIZED)
        .width('100%')
        .height(44)
        .enabled(this.hasAuth && !this.curationSaving)
        .onClick(() => {
          this.saveRanking();
        })
    }
    .width('100%')
  }

  @Builder
  CategoriesSection() {
    Column({ space: Spacing.x3 }) {
      Text('调整前台追番页类别的显示顺序与可见性（至少保留 1 个可见）。')
        .fontSize(FontScale.caption)
        .fontColor(this.theme.text3)
        .width('100%')

      ForEach(this.categories, (item: BangumiCategoryConfigItem, idx: number) => {
        Row({ space: Spacing.x1 }) {
          Text(`${idx + 1}`)
            .width(20)
            .fontSize(FontScale.caption)
            .fontColor(this.theme.pinkText)
            .fontFeature('"tnum" 1')
          Text(typeLabel(item.type))
            .fontSize(FontScale.body)
            .fontColor(this.theme.text)
            .layoutWeight(1)
          Button('↑')
            .buttonStyle(ButtonStyleMode.TEXTUAL)
            .controlSize(ControlSize.SMALL)
            .fontColor(this.theme.pinkText)
            .enabled(idx > 0)
            .onClick(() => { this.moveCategory(idx, -1); })
          Button('↓')
            .buttonStyle(ButtonStyleMode.TEXTUAL)
            .controlSize(ControlSize.SMALL)
            .fontColor(this.theme.pinkText)
            .enabled(idx < this.categories.length - 1)
            .onClick(() => { this.moveCategory(idx, 1); })
          Toggle({ type: ToggleType.Switch, isOn: item.visible })
            .selectedColor(this.theme.pink)
            .enabled(this.hasAuth)
            .onChange((next: boolean) => {
              if (next !== item.visible) {
                this.toggleCategoryVisible(item.type, next);
              }
            })
        }
        .width('100%')
        .padding(Spacing.x3)
        .backgroundColor(this.theme.surface1)
        .borderRadius(LayoutMetrics.cardRadius)
        .alignItems(VerticalAlign.Center)
      }, (item: BangumiCategoryConfigItem, idx: number) => `${idx}_${item.type}_${item.visible}`)

      Button(this.curationSaving ? '保存中...' : '保存类别配置')
        .buttonStyle(ButtonStyleMode.EMPHASIZED)
        .width('100%')
        .height(44)
        .enabled(this.hasAuth && !this.curationSaving)
        .onClick(() => {
          this.saveCategories();
        })
    }
    .width('100%')
  }

  @Builder
  BangumiNotices() {
    if (!this.hasAuth) {
      StateNotice({
        message: '配置凭据后可触发同步与保存策展',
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
        theme: this.theme
      })
    }
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Tabs({ barPosition: BarPosition.Start, index: this.subTabIndex(), controller: this.subTabsController }) {
        TabContent() {
          Stack({ alignContent: Alignment.Top }) {
            Scroll(this.syncScroller) {
              Column({ space: Spacing.x3 }) {
                this.BangumiNotices()
                this.SyncSection()
              }
              .width('100%')
              .padding({
                left: LayoutMetrics.marginFor(this.currentBp),
                right: LayoutMetrics.marginFor(this.currentBp),
                top: this.coupledHeaderHeight() + Spacing.x2,
                bottom: LayoutMetrics.floatingTabHeight + this.safeBottomVp + 48
              })
            }
            .width('100%')
            .height('100%')
            .align(Alignment.Top)
            .scrollBar(BarState.Off)
            .linearGradientBlur(headerBlurRadiusFor(this.glassIntensity), {
              fractionStops: buildHeaderBlurStops(this.coupledHeaderHeight(), this.windowHeightVp),
              direction: GradientDirection.Bottom
            })
            .onDidScroll(() => {
              this.handlePaneScroll(0, this.syncScroller.currentOffset().yOffset);
            })

            TopBlurScrim({
              theme: this.theme,
              headerHeight: this.coupledHeaderHeight(),
              active: this.headerScrolled
            })
          }
          .width('100%')
          .height('100%')
        }
        .backgroundColor(Color.Transparent)
        .tabBar(this.buildSubTabStyle('sync', '同步'))

        TabContent() {
          Stack({ alignContent: Alignment.Top }) {
            Scroll(this.featuredScroller) {
              Column({ space: Spacing.x3 }) {
                this.BangumiNotices()
                if (this.curationLoading) {
                  LoadingBlock({ label: '正在加载追番策展数据...', theme: this.theme })
                } else {
                  this.FeaturedSection()
                }
              }
              .width('100%')
              .padding({
                left: LayoutMetrics.marginFor(this.currentBp),
                right: LayoutMetrics.marginFor(this.currentBp),
                top: this.coupledHeaderHeight() + Spacing.x2,
                bottom: LayoutMetrics.floatingTabHeight + this.safeBottomVp + 48
              })
            }
            .width('100%')
            .height('100%')
            .align(Alignment.Top)
            .scrollBar(BarState.Off)
            .linearGradientBlur(headerBlurRadiusFor(this.glassIntensity), {
              fractionStops: buildHeaderBlurStops(this.coupledHeaderHeight(), this.windowHeightVp),
              direction: GradientDirection.Bottom
            })
            .onDidScroll(() => {
              this.handlePaneScroll(1, this.featuredScroller.currentOffset().yOffset);
            })

            TopBlurScrim({
              theme: this.theme,
              headerHeight: this.coupledHeaderHeight(),
              active: this.headerScrolled
            })
          }
          .width('100%')
          .height('100%')
        }
        .backgroundColor(Color.Transparent)
        .tabBar(this.buildSubTabStyle('featured', '推荐'))

        TabContent() {
          Stack({ alignContent: Alignment.Top }) {
            Scroll(this.rankingScroller) {
              Column({ space: Spacing.x3 }) {
                this.BangumiNotices()
                if (this.curationLoading) {
                  LoadingBlock({ label: '正在加载追番策展数据...', theme: this.theme })
                } else {
                  this.RankingSection()
                }
              }
              .width('100%')
              .padding({
                left: LayoutMetrics.marginFor(this.currentBp),
                right: LayoutMetrics.marginFor(this.currentBp),
                top: this.coupledHeaderHeight() + Spacing.x2,
                bottom: LayoutMetrics.floatingTabHeight + this.safeBottomVp + 48
              })
            }
            .width('100%')
            .height('100%')
            .align(Alignment.Top)
            .scrollBar(BarState.Off)
            .linearGradientBlur(headerBlurRadiusFor(this.glassIntensity), {
              fractionStops: buildHeaderBlurStops(this.coupledHeaderHeight(), this.windowHeightVp),
              direction: GradientDirection.Bottom
            })
            .onDidScroll(() => {
              this.handlePaneScroll(2, this.rankingScroller.currentOffset().yOffset);
            })

            TopBlurScrim({
              theme: this.theme,
              headerHeight: this.coupledHeaderHeight(),
              active: this.headerScrolled
            })
          }
          .width('100%')
          .height('100%')
        }
        .backgroundColor(Color.Transparent)
        .tabBar(this.buildSubTabStyle('ranking', '排行'))

        TabContent() {
          Stack({ alignContent: Alignment.Top }) {
            Scroll(this.categoriesScroller) {
              Column({ space: Spacing.x3 }) {
                this.BangumiNotices()
                if (this.curationLoading) {
                  LoadingBlock({ label: '正在加载追番策展数据...', theme: this.theme })
                } else {
                  this.CategoriesSection()
                }
              }
              .width('100%')
              .padding({
                left: LayoutMetrics.marginFor(this.currentBp),
                right: LayoutMetrics.marginFor(this.currentBp),
                top: this.coupledHeaderHeight() + Spacing.x2,
                bottom: LayoutMetrics.floatingTabHeight + this.safeBottomVp + 48
              })
            }
            .width('100%')
            .height('100%')
            .align(Alignment.Top)
            .scrollBar(BarState.Off)
            .linearGradientBlur(headerBlurRadiusFor(this.glassIntensity), {
              fractionStops: buildHeaderBlurStops(this.coupledHeaderHeight(), this.windowHeightVp),
              direction: GradientDirection.Bottom
            })
            .onDidScroll(() => {
              this.handlePaneScroll(3, this.categoriesScroller.currentOffset().yOffset);
            })

            TopBlurScrim({
              theme: this.theme,
              headerHeight: this.coupledHeaderHeight(),
              active: this.headerScrolled
            })
          }
          .width('100%')
          .height('100%')
        }
        .backgroundColor(Color.Transparent)
        .tabBar(this.buildSubTabStyle('categories', '类别'))
      }
      .width('100%')
      .height('100%')
      .backgroundColor(Color.Transparent)
      .vertical(false)
      .scrollable(true)
      .barMode(BarMode.Fixed)
      .barHeight(LayoutMetrics.subTabHeight)
      .barOverlap(true)
      .divider(null)
      .barBackgroundColor(Color.Transparent)
      .barBackgroundBlurStyle(BlurStyle.NONE)
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
      .onAppear(() => {
        this.subTabsMounted = true;
        this.applySubBarTranslate();
      })
      .onChange((idx: number) => {
        if (idx >= 0 && idx < SUB_TAB_KEYS.length) {
          this.headerScrolled = this.lastOffsetByTab[idx] > 4;
          if (SUB_TAB_KEYS[idx] !== this.subTab) {
            this.switchSubTab(SUB_TAB_KEYS[idx]);
          }
        }
      })

      ImmersiveHeaderBar({
        theme: this.theme,
        safeTopVp: this.safeTopVp,
        glassIntensity: this.glassIntensity,
        title: '追番',
        subtitle: 'BANGUMI',
        trailing: () => { this.TopMenu(); }
      })
    }
    .width('100%')
    .height('100%')
  }
}
