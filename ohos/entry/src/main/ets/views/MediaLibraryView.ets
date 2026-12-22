import { ChipGroup, ChipGroupItemOptions } from '@kit.ArkUI';
import {
  MEDIA_ALIAS_MAX_COUNT,
  MEDIA_UNCATEGORIZED_ID,
  MediaCategory,
  MediaItem,
  MediaPatchPayload
} from '../model/Types';
import { FontScale, LayoutMetrics, Spacing } from '../theme/LayoutTokens';
import { buildChipItemStyle, buildHeaderBlurStops, glassBlurStyleFor, headerBlurRadiusFor, ThemeColors } from '../theme/ThemeTokens';
import { apiClient } from '../services/ApiClient';
import { MediaPipeline } from '../services/MediaPipeline';
import { splitAliases } from '../utils/FormatUtils';
import { EmptyBlock, LoadingBlock, StateNotice, TopBlurScrim } from '../components/CommonUi';

@Component
export struct MediaLibraryView {
  @Prop theme: ThemeColors;
  @Prop safeTopVp: number = 38;
  @Prop safeBottomVp: number = 16;
  @Prop windowHeightVp: number = 809;
  @Prop currentBp: string = 'sm';
  @Prop glassIntensity: number = 75;

  onBindAction: (label: string, enabled: boolean, fn: () => void) => void = () => {};
  onToast: (msg: string) => void = () => {};
  onStatsChanged: () => void = () => {};

  @State items: MediaItem[] = [];
  @State categories: MediaCategory[] = [];
  @State uncategorizedCount: number = 0;
  @State activeCategory: string = MEDIA_UNCATEGORIZED_ID;
  @State selectedId: string = '';
  @State loading: boolean = false;
  @State uploading: boolean = false;
  @State errorText: string = '';
  @State headerScrolled: boolean = false;

  private scroller: Scroller = new Scroller();

  @State showMetaEditor: boolean = false;
  @State editCategoryId: string = '';
  @State editAliasesText: string = '';
  @State savingMeta: boolean = false;

  aboutToAppear(): void {
    this.syncMenu();
    this.loadMedia(MEDIA_UNCATEGORIZED_ID);
  }

  private syncMenu(): void {
    this.onBindAction(
      this.uploading ? '上传中' : '+ 上传',
      !this.uploading,
      () => {
        this.uploadFromPicker();
      }
    );
  }

  private filterChipItems(): ChipGroupItemOptions[] {
    const out: ChipGroupItemOptions[] = [{ label: { text: `未分类 ${this.uncategorizedCount}` } }];
    for (let i = 0; i < this.categories.length; i++) {
      const cat = this.categories[i];
      out.push({ label: { text: `${cat.name} ${cat.count ?? 0}` } });
    }
    return out;
  }

  private filterSelectedIndex(): number[] {
    if (this.activeCategory === MEDIA_UNCATEGORIZED_ID) {
      return [0];
    }
    for (let i = 0; i < this.categories.length; i++) {
      if (this.categories[i].id === this.activeCategory) {
        return [i + 1];
      }
    }
    return [0];
  }

  private editChipItems(): ChipGroupItemOptions[] {
    const out: ChipGroupItemOptions[] = [{ label: { text: '未分类' } }];
    for (let i = 0; i < this.categories.length; i++) {
      out.push({ label: { text: this.categories[i].name } });
    }
    return out;
  }

  private editSelectedIndex(): number[] {
    if (this.editCategoryId.length === 0) {
      return [0];
    }
    for (let i = 0; i < this.categories.length; i++) {
      if (this.categories[i].id === this.editCategoryId) {
        return [i + 1];
      }
    }
    return [0];
  }

  private async loadMedia(category: string): Promise<void> {
    this.loading = true;
    this.errorText = '';
    this.activeCategory = category;
    const res = await apiClient.listMedia(category, '', 'added', 60, 0);
    if (res.ok && res.data) {
      this.items = res.data.items;
      this.categories = res.data.categories;
      this.uncategorizedCount = res.data.uncategorizedCount;
      if (this.selectedId.length > 0 && !this.items.some((m: MediaItem) => m.id === this.selectedId)) {
        this.selectedId = '';
      }
    } else {
      this.errorText = res.message ?? '加载媒体库失败';
    }
    this.loading = false;
  }

  private selectedItem(): MediaItem | null {
    for (let i = 0; i < this.items.length; i++) {
      if (this.items[i].id === this.selectedId) {
        return this.items[i];
      }
    }
    return null;
  }

  private async uploadFromPicker(): Promise<void> {
    if (this.uploading) {
      return;
    }
    try {
      const uris = await MediaPipeline.pickImages(5);
      if (uris.length === 0) {
        return;
      }
      this.uploading = true;
      this.syncMenu();
      let okCount = 0;
      const catId = this.activeCategory === MEDIA_UNCATEGORIZED_ID ? undefined : this.activeCategory;
      for (let i = 0; i < uris.length; i++) {
        try {
          const prepared = await MediaPipeline.prepareForUpload(uris[i]);
          const res = await apiClient.uploadMedia(prepared.buffer, prepared.filename, prepared.mime, catId);
          if (res.ok) {
            okCount += 1;
          } else {
            this.errorText = res.message ?? '部分图片上传失败';
          }
        } catch (err) {
          this.errorText = err instanceof Error ? err.message : '图片转码失败';
        }
      }
      this.uploading = false;
      this.syncMenu();
      if (okCount > 0) {
        this.onToast(`已上传 ${okCount} 张图片`);
        this.onStatsChanged();
        await this.loadMedia(this.activeCategory);
      }
    } catch (err) {
      this.uploading = false;
      this.syncMenu();
      this.errorText = err instanceof Error ? err.message : '打开相册失败';
    }
  }

  private openMetaEditor(): void {
    const item = this.selectedItem();
    if (!item) {
      return;
    }
    this.editCategoryId = item.categoryId ?? '';
    this.editAliasesText = item.aliases.join(', ');
    this.showMetaEditor = true;
  }

  private async saveMeta(): Promise<void> {
    const item = this.selectedItem();
    if (!item || this.savingMeta) {
      return;
    }
    const aliases = splitAliases(this.editAliasesText);
    if (aliases.length > MEDIA_ALIAS_MAX_COUNT) {
      this.onToast(`别名最多 ${MEDIA_ALIAS_MAX_COUNT} 个`);
      return;
    }
    this.savingMeta = true;
    const patch: MediaPatchPayload = {
      categoryId: this.editCategoryId.length > 0 ? this.editCategoryId : null,
      aliases: aliases
    };
    const res = await apiClient.updateMediaMeta(item.id, patch);
    this.savingMeta = false;
    if (res.ok) {
      this.showMetaEditor = false;
      this.onToast('已更新媒体信息');
      await this.loadMedia(this.activeCategory);
    } else {
      this.onToast(res.message ?? '更新失败');
    }
  }

  private confirmDeleteSelected(): void {
    const item = this.selectedItem();
    if (!item) {
      return;
    }
    this.getUIContext().showAlertDialog({
      title: '删除媒体文件',
      message: `将从 R2 与 D1 中永久移除「${item.filename}」，确认继续？`,
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: {
        value: '删除',
        fontColor: this.theme.danger,
        action: () => {
          this.deleteSelected(item.id);
        }
      }
    });
  }

  private async deleteSelected(id: string): Promise<void> {
    const res = await apiClient.deleteMedia(id);
    if (res.ok) {
      this.selectedId = '';
      this.onToast('已删除媒体');
      this.onStatsChanged();
      await this.loadMedia(this.activeCategory);
    } else {
      this.onToast(res.message ?? '删除失败');
    }
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Scroll(this.scroller) {
        Column({ space: Spacing.x3 }) {
          if (this.errorText.length > 0) {
            StateNotice({
              message: this.errorText,
              tone: 'error',
              actionLabel: '重试',
              theme: this.theme,
              onAction: () => {
                this.loadMedia(this.activeCategory);
              }
            })
          }

          ChipGroup({
            items: this.filterChipItems(),
            itemStyle: buildChipItemStyle(this.theme),
            selectedIndexes: this.filterSelectedIndex(),
            multiple: false,
            chipGroupSpace: { itemSpace: 8, startSpace: 0, endSpace: 0 },
            chipGroupPadding: { top: 0, bottom: 0 },
            onChange: (indexes: Array<number>) => {
              const idx = indexes.length > 0 ? indexes[0] : 0;
              if (idx === 0) {
                this.loadMedia(MEDIA_UNCATEGORIZED_ID);
              } else if (idx - 1 < this.categories.length) {
                this.loadMedia(this.categories[idx - 1].id);
              }
            }
          })

          if (this.loading) {
            LoadingBlock({ label: '正在读取媒体列表...', theme: this.theme })
          } else if (this.items.length === 0) {
            EmptyBlock({
              title: '该分类下暂无媒体',
              description: '点击右上角上传图片，系统会自动转为 WebP。',
              actionLabel: '上传图片',
              theme: this.theme,
              onAction: () => {
                this.uploadFromPicker();
              }
            })
          } else {
            GridRow({ columns: LayoutMetrics.mediaColsFor(this.currentBp), gutter: { x: 6, y: 6 } }) {
              ForEach(this.items, (item: MediaItem) => {
                GridCol({ span: 1 }) {
                  Stack({ alignContent: Alignment.TopEnd }) {
                    Image(apiClient.mediaUrl(item.key, 360, 70))
                      .width('100%')
                      .aspectRatio(1)
                      .objectFit(ImageFit.Cover)
                      .backgroundColor(this.theme.surface2)
                      .borderRadius(LayoutMetrics.mediaRadius)

                    if (this.selectedId === item.id) {
                      Column()
                        .width('100%')
                        .height('100%')
                        .borderRadius(LayoutMetrics.mediaRadius)
                        .border({ width: 2, color: this.theme.pink })
                      Text('✓')
                        .width(22)
                        .height(22)
                        .fontSize(FontScale.caption)
                        .fontWeight(FontWeight.Bold)
                        .fontColor(this.theme.onPink)
                        .backgroundColor(this.theme.pink)
                        .borderRadius(LayoutMetrics.capsuleRadius)
                        .textAlign(TextAlign.Center)
                        .margin(6)
                    }
                  }
                  .width('100%')
                  .aspectRatio(1)
                  .onClick(() => {
                    this.selectedId = this.selectedId === item.id ? '' : item.id;
                  })
                }
              }, (item: MediaItem) => `${item.id}_${this.selectedId === item.id}`)
            }
            .width('100%')
          }
        }
        .width('100%')
        .padding({
          left: LayoutMetrics.marginFor(this.currentBp),
          right: LayoutMetrics.marginFor(this.currentBp),
          top: this.safeTopVp + LayoutMetrics.topBarHeight + Spacing.x2,
          bottom: this.safeBottomVp + 104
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
        .position({ x: 0, y: 0 })

      // 选中项浮动玻璃操作条
      if (this.selectedId.length > 0 && !this.showMetaEditor) {
        Row() {
          Row() {
            Text('已选 1 项')
              .fontSize(FontScale.bodySm)
              .fontColor(this.theme.text)
            Blank()
            Row({ space: Spacing.x2 }) {
              Button('改分类 / 别名')
                .buttonStyle(ButtonStyleMode.TEXTUAL)
                .controlSize(ControlSize.SMALL)
                .fontColor(this.theme.pinkText)
                .onClick(() => {
                  this.openMetaEditor();
                })
              Button('删除')
                .buttonStyle(ButtonStyleMode.TEXTUAL)
                .controlSize(ControlSize.SMALL)
                .role(ButtonRole.ERROR)
                .onClick(() => {
                  this.confirmDeleteSelected();
                })
            }
          }
          .width('100%')
          .height(52)
          .padding({ left: Spacing.x4, right: Spacing.x3 })
          .borderRadius(LayoutMetrics.capsuleRadius)
          .backgroundBlurStyle(glassBlurStyleFor(this.glassIntensity), {
            colorMode: this.theme.isDark ? ThemeColorMode.DARK : ThemeColorMode.LIGHT,
            adaptiveColor: AdaptiveColor.DEFAULT,
            scale: 1.0
          })
          .border({ width: 1, color: this.theme.navGlassBorder })
        }
        .width('100%')
        .padding({ left: Spacing.x3, right: Spacing.x3, bottom: Math.max(16, this.safeBottomVp + 8) })
      }

      // 元数据编辑面板
      if (this.showMetaEditor) {
        Column({ space: Spacing.x3 }) {
          Row() {
            Text('编辑分类与别名')
              .fontSize(FontScale.bodyLg)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.theme.text)
            Blank()
            Button('关闭')
              .buttonStyle(ButtonStyleMode.TEXTUAL)
              .controlSize(ControlSize.SMALL)
              .fontColor(this.theme.pinkText)
              .onClick(() => {
                this.showMetaEditor = false;
              })
          }
          .width('100%')

          ChipGroup({
            items: this.editChipItems(),
            itemStyle: buildChipItemStyle(this.theme),
            selectedIndexes: this.editSelectedIndex(),
            multiple: false,
            chipGroupSpace: { itemSpace: 8, startSpace: 0, endSpace: 0 },
            chipGroupPadding: { top: 0, bottom: 0 },
            onChange: (indexes: Array<number>) => {
              const idx = indexes.length > 0 ? indexes[0] : 0;
              if (idx === 0) {
                this.editCategoryId = '';
              } else if (idx - 1 < this.categories.length) {
                this.editCategoryId = this.categories[idx - 1].id;
              }
            }
          })

          TextInput({ text: this.editAliasesText, placeholder: '别名用逗号分隔（最多 8 个）' })
            .onChange((val: string) => {
              this.editAliasesText = val;
            })

          Button(this.savingMeta ? '保存中...' : '保存')
            .buttonStyle(ButtonStyleMode.EMPHASIZED)
            .width('100%')
            .enabled(!this.savingMeta)
            .onClick(() => {
              this.saveMeta();
            })
        }
        .width('100%')
        .padding({
          left: Spacing.x4,
          right: Spacing.x4,
          top: Spacing.x4,
          bottom: Math.max(24, this.safeBottomVp + 12)
        })
        .borderRadius({ topLeft: LayoutMetrics.cardRadius, topRight: LayoutMetrics.cardRadius })
        .backgroundColor(this.theme.surface1)
      }
    }
    .width('100%')
    .height('100%')
    .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
  }
}
