import { ChipGroup, ChipGroupItemOptions } from '@kit.ArkUI';
import {
  GalleryCreatePayload,
  GalleryItem,
  GalleryPatchPayload
} from '../model/Types';
import { FontScale, LayoutMetrics, Spacing } from '../theme/LayoutTokens';
import { buildChipItemStyle, buildHeaderBlurStops, headerBlurRadiusFor, ThemeColors } from '../theme/ThemeTokens';
import { apiClient } from '../services/ApiClient';
import { MediaPipeline } from '../services/MediaPipeline';
import { EmptyBlock, LoadingBlock, StateNotice, TopBlurScrim } from '../components/CommonUi';

@Component
export struct GalleryView {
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
  onStatsChanged: () => void = () => {};

  @State items: GalleryItem[] = [];
  @State total: number = 0;
  @State loading: boolean = false;
  @State saving: boolean = false;
  @State uploading: boolean = false;
  @State errorText: string = '';
  @State headerScrolled: boolean = false;

  private scroller: Scroller = new Scroller();
  @State selectedCategory: string = '全部';
  @State busyId: string = '';

  @State editorOpen: boolean = false;
  @State editingId: string = '';
  @State editNo: string = '';
  @State editName: string = '';
  @State editCategory: string = '手办';
  @State editEra: string = '';
  @State editNote: string = '';
  @State editMediaKey: string = '';
  @State editPosition: string = '0';
  @State editDisplayed: boolean = true;

  aboutToAppear(): void {
    this.syncMenu();
    if (this.hasAuth) {
      this.loadGallery();
    }
  }

  private syncMenu(): void {
    this.onBindAction(
      this.editorOpen ? '收起' : '+ 新增',
      this.hasAuth,
      () => {
        if (this.editorOpen) {
          this.editorOpen = false;
          this.syncMenu();
        } else {
          this.openCreate();
        }
      }
    );
  }

  private async loadGallery(): Promise<void> {
    if (!this.hasAuth) {
      return;
    }
    this.loading = true;
    this.errorText = '';
    const res = await apiClient.listGallery(100, 0);
    if (res.ok && res.data) {
      this.items = res.data.items;
      this.total = res.data.total;
    } else {
      this.errorText = res.message ?? '加载展柜失败';
    }
    this.loading = false;
  }

  private categories(): string[] {
    const seen = new Set<string>();
    const out: string[] = ['全部'];
    for (let i = 0; i < this.items.length; i++) {
      const cat = this.items[i].category.trim();
      if (cat.length > 0 && !seen.has(cat)) {
        seen.add(cat);
        out.push(cat);
      }
    }
    return out;
  }

  private categoryChips(): ChipGroupItemOptions[] {
    return this.categories().map((cat: string): ChipGroupItemOptions => {
      return { label: { text: cat } };
    });
  }

  private filteredItems(): GalleryItem[] {
    if (this.selectedCategory === '全部') {
      return this.items;
    }
    return this.items.filter((item: GalleryItem) => item.category === this.selectedCategory);
  }

  private openCreate(): void {
    this.editingId = '';
    this.editNo = '';
    this.editName = '';
    this.editCategory = this.selectedCategory === '全部' ? '手办' : this.selectedCategory;
    this.editEra = '';
    this.editNote = '';
    this.editMediaKey = '';
    this.editPosition = String(this.items.length);
    this.editDisplayed = true;
    this.errorText = '';
    this.editorOpen = true;
    this.syncMenu();
  }

  private openEdit(item: GalleryItem): void {
    if (this.editorOpen && this.editingId === item.id) {
      this.editorOpen = false;
      this.syncMenu();
      return;
    }
    this.editingId = item.id;
    this.editNo = item.no;
    this.editName = item.name;
    this.editCategory = item.category;
    this.editEra = item.era ?? '';
    this.editNote = item.note ?? '';
    this.editMediaKey = item.mediaKey ?? '';
    this.editPosition = String(item.position);
    this.editDisplayed = item.displayed;
    this.errorText = '';
    this.editorOpen = true;
    this.syncMenu();
  }

  private async pickAndUploadImage(): Promise<void> {
    if (this.uploading || !this.hasAuth) {
      return;
    }
    try {
      const uris = await MediaPipeline.pickImages(1);
      if (uris.length === 0) {
        return;
      }
      this.uploading = true;
      this.errorText = '';
      const prepared = await MediaPipeline.prepareForUpload(uris[0]);
      const res = await apiClient.uploadMedia(prepared.buffer, prepared.filename, prepared.mime, 'cat_gallery');
      this.uploading = false;
      if (res.ok && res.data) {
        this.editMediaKey = res.data.item.key;
        this.onToast('藏品图片已上传');
      } else {
        this.errorText = res.message ?? '上传图片失败';
      }
    } catch (err) {
      this.uploading = false;
      this.errorText = err instanceof Error ? err.message : '选择或转码图片失败';
    }
  }

  private async saveEditor(): Promise<void> {
    if (this.saving || this.uploading || !this.hasAuth) {
      return;
    }
    const noVal = this.editNo.trim();
    const nameVal = this.editName.trim();
    const catVal = this.editCategory.trim();
    if (noVal.length === 0 || nameVal.length === 0 || catVal.length === 0) {
      this.errorText = '请填写编号、名称与分类';
      return;
    }
    const posNum = Number.parseInt(this.editPosition.trim(), 10);
    const position = Number.isFinite(posNum) && posNum >= 0 ? Math.min(9999, posNum) : 0;
    const eraVal = this.editEra.trim();
    const noteVal = this.editNote.trim();
    const keyVal = this.editMediaKey.trim();

    this.saving = true;
    this.errorText = '';
    if (this.editingId.length === 0) {
      const payload: GalleryCreatePayload = {
        no: noVal,
        name: nameVal,
        category: catVal,
        era: eraVal.length > 0 ? eraVal : null,
        note: noteVal.length > 0 ? noteVal : null,
        mediaKey: keyVal.length > 0 ? keyVal : null,
        displayed: this.editDisplayed,
        position: position
      };
      const res = await apiClient.createGallery(payload);
      this.saving = false;
      if (res.ok) {
        this.editorOpen = false;
        this.syncMenu();
        this.onToast('已添加藏品');
        this.onStatsChanged();
        await this.loadGallery();
      } else {
        this.errorText = res.message ?? '创建藏品失败';
      }
    } else {
      const patch: GalleryPatchPayload = {
        no: noVal,
        name: nameVal,
        category: catVal,
        era: eraVal.length > 0 ? eraVal : null,
        note: noteVal.length > 0 ? noteVal : null,
        mediaKey: keyVal.length > 0 ? keyVal : null,
        displayed: this.editDisplayed,
        position: position
      };
      const res = await apiClient.patchGallery(this.editingId, patch);
      this.saving = false;
      if (res.ok) {
        this.editorOpen = false;
        this.syncMenu();
        this.onToast('藏品已保存');
        this.onStatsChanged();
        await this.loadGallery();
      } else {
        this.errorText = res.message ?? '更新藏品失败';
      }
    }
  }

  private async toggleDisplayed(item: GalleryItem, next: boolean): Promise<void> {
    if (this.busyId.length > 0 || !this.hasAuth) {
      return;
    }
    this.busyId = item.id;
    const patch: GalleryPatchPayload = { displayed: next };
    const res = await apiClient.patchGallery(item.id, patch);
    this.busyId = '';
    if (res.ok && res.data) {
      const updated = res.data.item;
      this.items = this.items.map((g: GalleryItem) => g.id === item.id ? updated : g);
      this.onToast(next ? '已设为陈列展示' : '已设为暂不展示');
      this.onStatsChanged();
    } else {
      this.onToast(res.message ?? '切换状态失败');
    }
  }

  private confirmDelete(item: GalleryItem): void {
    this.getUIContext().showAlertDialog({
      title: '删除藏品',
      message: `确认从展柜删除「${item.name}」（#${item.no}）？`,
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: {
        value: '删除',
        fontColor: this.theme.danger,
        action: () => {
          this.deleteItem(item.id);
        }
      }
    });
  }

  private async deleteItem(id: string): Promise<void> {
    this.busyId = id;
    const res = await apiClient.deleteGallery(id);
    this.busyId = '';
    if (res.ok) {
      if (this.editingId === id) {
        this.editorOpen = false;
        this.syncMenu();
      }
      this.items = this.items.filter((g: GalleryItem) => g.id !== id);
      this.total = Math.max(0, this.total - 1);
      this.onToast('已删除藏品');
      this.onStatsChanged();
    } else {
      this.onToast(res.message ?? '删除失败');
    }
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Scroll(this.scroller) {
        Column({ space: Spacing.x3 }) {
          if (!this.hasAuth) {
            StateNotice({
              message: '配置凭据后可管理展柜藏品',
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
                this.loadGallery();
              }
            })
          }

          if (this.editorOpen) {
            Column({ space: Spacing.x3 }) {
              Row() {
                Text(this.editingId.length === 0 ? '新增藏品' : '编辑藏品')
                  .fontSize(FontScale.bodyLg)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.theme.text)
                Blank()
                Button('取消')
                  .buttonStyle(ButtonStyleMode.TEXTUAL)
                  .controlSize(ControlSize.SMALL)
                  .fontColor(this.theme.pinkText)
                  .onClick(() => {
                    this.editorOpen = false;
                    this.syncMenu();
                  })
              }
              .width('100%')

              Row({ space: Spacing.x2 }) {
                Column({ space: 4 }) {
                  Text('编号').fontSize(FontScale.caption).fontColor(this.theme.text3)
                  TextInput({ text: this.editNo, placeholder: '如 K-01' })
                    .maxLength(20)
                    .onChange((val: string) => { this.editNo = val; })
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)

                Column({ space: 4 }) {
                  Text('排序').fontSize(FontScale.caption).fontColor(this.theme.text3)
                  TextInput({ text: this.editPosition, placeholder: '0' })
                    .type(InputType.Number)
                    .onChange((val: string) => { this.editPosition = val; })
                }
                .width(96)
                .alignItems(HorizontalAlign.Start)
              }
              .width('100%')

              Column({ space: 4 }) {
                Text('名称').fontSize(FontScale.caption).fontColor(this.theme.text3)
                TextInput({ text: this.editName, placeholder: '藏品名称' })
                  .maxLength(120)
                  .onChange((val: string) => { this.editName = val; })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)

              Row({ space: Spacing.x2 }) {
                Column({ space: 4 }) {
                  Text('分类').fontSize(FontScale.caption).fontColor(this.theme.text3)
                  TextInput({ text: this.editCategory, placeholder: '手办 / 小物' })
                    .maxLength(40)
                    .onChange((val: string) => { this.editCategory = val; })
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)

                Column({ space: 4 }) {
                  Text('年代 / 来源').fontSize(FontScale.caption).fontColor(this.theme.text3)
                  TextInput({ text: this.editEra, placeholder: '可选' })
                    .maxLength(40)
                    .onChange((val: string) => { this.editEra = val; })
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)
              }
              .width('100%')

              Column({ space: 4 }) {
                Text('说明').fontSize(FontScale.caption).fontColor(this.theme.text3)
                TextArea({ text: this.editNote, placeholder: '展签说明（可选，上限 400 字）' })
                  .height(72)
                  .maxLength(400)
                  .onChange((val: string) => { this.editNote = val; })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)

              Row({ space: Spacing.x2 }) {
                if (this.editMediaKey.trim().length > 0) {
                  Image(apiClient.mediaUrl(this.editMediaKey.trim(), 240, 70))
                    .width(48)
                    .height(48)
                    .objectFit(ImageFit.Cover)
                    .backgroundColor(this.theme.surface2)
                    .borderRadius(LayoutMetrics.mediaRadius)
                }
                Column({ space: 4 }) {
                  Text('图片 Key（R2）').fontSize(FontScale.caption).fontColor(this.theme.text3)
                  TextInput({ text: this.editMediaKey, placeholder: 'gallery/xxx.webp' })
                    .onChange((val: string) => { this.editMediaKey = val; })
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)

                Button(this.uploading ? '上传中' : '选图')
                  .buttonStyle(ButtonStyleMode.NORMAL)
                  .controlSize(ControlSize.SMALL)
                  .fontColor(this.theme.pinkText)
                  .enabled(!this.uploading)
                  .onClick(() => {
                    this.pickAndUploadImage();
                  })
              }
              .width('100%')
              .alignItems(VerticalAlign.Bottom)

              Row() {
                Text('陈列展示')
                  .fontSize(FontScale.body)
                  .fontColor(this.theme.text)
                Blank()
                Toggle({ type: ToggleType.Switch, isOn: this.editDisplayed })
                  .selectedColor(this.theme.pink)
                  .onChange((next: boolean) => {
                    this.editDisplayed = next;
                  })
              }
              .width('100%')
              .constraintSize({ minHeight: LayoutMetrics.touchTarget })

              Button(this.saving ? '保存中...' : (this.editingId.length === 0 ? '创建藏品' : '保存修改'))
                .buttonStyle(ButtonStyleMode.EMPHASIZED)
                .width('100%')
                .height(LayoutMetrics.touchTarget)
                .enabled(!this.saving && !this.uploading)
                .onClick(() => {
                  this.saveEditor();
                })
            }
            .width('100%')
            .padding(Spacing.x4)
            .backgroundColor(this.theme.surface1)
            .borderRadius(LayoutMetrics.cardRadius)
          }

          if (this.hasAuth && this.items.length > 0) {
            ChipGroup({
              items: this.categoryChips(),
              itemStyle: buildChipItemStyle(this.theme),
              selectedIndexes: [Math.max(0, this.categories().indexOf(this.selectedCategory))],
              multiple: false,
              chipGroupSpace: { itemSpace: 8, startSpace: 0, endSpace: 0 },
              chipGroupPadding: { top: 0, bottom: 0 },
              onChange: (indexes: Array<number>) => {
                const cats = this.categories();
                const idx = indexes.length > 0 ? indexes[0] : 0;
                this.selectedCategory = cats[idx] ?? '全部';
              }
            })
          }

          if (this.loading) {
            LoadingBlock({ label: '正在加载展柜...', theme: this.theme })
          } else if (this.hasAuth && this.filteredItems().length === 0) {
            EmptyBlock({
              title: '展柜暂无藏品',
              description: '点击右上角「+ 新增」登记第一件展品。',
              actionLabel: '新增藏品',
              theme: this.theme,
              onAction: () => {
                this.openCreate();
              }
            })
          } else {
            ForEach(this.filteredItems(), (item: GalleryItem) => {
              Row({ space: Spacing.x3 }) {
                if (item.mediaKey && item.mediaKey.trim().length > 0) {
                  Image(apiClient.mediaUrl(item.mediaKey.trim(), 240, 70))
                    .width(64)
                    .height(64)
                    .objectFit(ImageFit.Cover)
                    .backgroundColor(this.theme.surface2)
                    .borderRadius(LayoutMetrics.mediaRadius)
                } else {
                  Column() {
                    Text(item.no)
                      .fontSize(FontScale.micro)
                      .fontColor(this.theme.text3)
                  }
                  .width(64)
                  .height(64)
                  .justifyContent(FlexAlign.Center)
                  .alignItems(HorizontalAlign.Center)
                  .backgroundColor(this.theme.surface2)
                  .borderRadius(LayoutMetrics.mediaRadius)
                }

                Column({ space: 4 }) {
                  Row({ space: 6 }) {
                    Text(item.no)
                      .fontSize(FontScale.micro)
                      .fontColor(this.theme.pinkText)
                      .fontFeature('"tnum" 1')
                    Text(item.name)
                      .fontSize(FontScale.body)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.theme.text)
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .layoutWeight(1)
                  }
                  .width('100%')

                  Text(`${item.category}${item.era ? ' · ' + item.era : ''} · #${item.position}`)
                    .fontSize(FontScale.caption)
                    .fontColor(this.theme.text3)
                    .fontFeature('"tnum" 1')
                    .maxLines(1)

                  Row({ space: Spacing.x1 }) {
                    Button('编辑')
                      .buttonStyle(ButtonStyleMode.TEXTUAL)
                      .controlSize(ControlSize.SMALL)
                      .fontColor(this.theme.pinkText)
                      .onClick(() => {
                        this.openEdit(item);
                      })
                    Button(this.busyId === item.id ? '处理中' : '删除')
                      .buttonStyle(ButtonStyleMode.TEXTUAL)
                      .controlSize(ControlSize.SMALL)
                      .role(ButtonRole.ERROR)
                      .enabled(this.busyId.length === 0)
                      .onClick(() => {
                        this.confirmDelete(item);
                      })
                  }
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)

                Column({ space: 4 }) {
                  Toggle({ type: ToggleType.Switch, isOn: item.displayed })
                    .selectedColor(this.theme.pink)
                    .enabled(this.busyId !== item.id && this.hasAuth)
                    .onChange((next: boolean) => {
                      if (next !== item.displayed) {
                        this.toggleDisplayed(item, next);
                      }
                    })
                  Text(item.displayed ? '陈列' : '隐藏')
                    .fontSize(FontScale.micro)
                    .fontColor(item.displayed ? this.theme.ok : this.theme.text3)
                }
                .alignItems(HorizontalAlign.End)
              }
              .width('100%')
              .padding(Spacing.x3)
              .backgroundColor(this.theme.surface1)
              .borderRadius(LayoutMetrics.cardRadius)
              .alignItems(VerticalAlign.Center)
              .onClick(() => {
                this.openEdit(item);
              })
            }, (item: GalleryItem) => `${item.id}_${item.no}_${item.name}_${item.displayed}_${item.position}_${item.mediaKey ?? ''}`)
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
