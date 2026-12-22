import { ChipGroup, ChipGroupItemOptions, SegmentButton, SegmentButtonItemTuple, SegmentButtonOptions } from '@kit.ArkUI';
import {
  MediaPickerDraft,
  MOMENT_MEDIA_MAX,
  MomentCreatePayload,
  MomentItem,
  MomentMediaEntry,
  MomentPatchPayload,
  MomentVisibility
} from '../model/Types';
import { FontScale, LayoutMetrics, Spacing } from '../theme/LayoutTokens';
import { buildCapsuleSegmentOptions, buildChipItemStyle, buildHeaderBlurStops, headerBlurRadiusFor, ThemeColors } from '../theme/ThemeTokens';
import { apiClient } from '../services/ApiClient';
import { MediaPipeline } from '../services/MediaPipeline';
import { StateNotice, TopBlurScrim } from '../components/CommonUi';

const PRESET_CATEGORIES: string[] = ['日常', '摄影', '碎碎念', '折腾'];
const PRESET_CHIPS: ChipGroupItemOptions[] = PRESET_CATEGORIES.map((c: string): ChipGroupItemOptions => {
  return { label: { text: c } };
});

@Component
export struct ComposeMomentView {
  @Prop @Watch('onThemeChanged') theme: ThemeColors;
  @Prop safeTopVp: number = 38;
  @Prop safeBottomVp: number = 16;
  @Prop windowHeightVp: number = 809;
  @Prop glassIntensity: number = 75;
  @Prop keyboardVp: number = 0;
  @Prop currentBp: string = 'sm';
  @Prop editingMoment: MomentItem | null = null;

  onBindAction: (label: string, enabled: boolean, fn: () => void) => void = () => {};
  onPublished: () => void = () => {};
  onToast: (msg: string) => void = () => {};

  @State bodyText: string = '';
  @State category: string = '日常';
  @State momentVisibility: MomentVisibility = 'public';
  @State pinned: boolean = false;
  @State drafts: MediaPickerDraft[] = [];
  @State uploading: boolean = false;
  @State publishing: boolean = false;
  @State errorText: string = '';
  @State headerScrolled: boolean = false;

  private scroller: Scroller = new Scroller();

  @State visOptions: SegmentButtonOptions = SegmentButtonOptions.capsule({
    buttons: [
      { text: '公开' },
      { text: '私密' }
    ] as SegmentButtonItemTuple,
    multiply: false,
    fontSize: FontScale.bodySm
  });
  @State @Watch('onVisIdxChange') visIndexes: number[] = [0];

  aboutToAppear(): void {
    this.refreshSegmentOptions();
    if (this.editingMoment) {
      this.bodyText = this.editingMoment.body;
      this.category = this.editingMoment.category;
      this.momentVisibility = this.editingMoment.visibility;
      this.visIndexes = [this.momentVisibility === 'private' ? 1 : 0];
      this.pinned = this.editingMoment.pinned;
      const existing: MediaPickerDraft[] = [];
      const keys: string[] = this.editingMoment.media && this.editingMoment.media.length > 0
        ? this.editingMoment.media.map((entry: MomentMediaEntry) => entry.key)
        : (this.editingMoment.mediaKey && this.editingMoment.mediaKey.trim().length > 0
          ? [this.editingMoment.mediaKey.trim()]
          : []);
      for (let i = 0; i < keys.length; i++) {
        const key = keys[i];
        existing.push({
          id: `existing_${i}_${key}`,
          uri: apiClient.mediaUrl(key, 360, 70),
          displayName: key,
          uploadedKey: key,
          status: 'done',
          progressText: '已上传',
          errorText: ''
        });
      }
      this.drafts = existing;
    }
    this.syncMenu();
  }

  onThemeChanged(): void {
    this.refreshSegmentOptions();
  }

  private refreshSegmentOptions(): void {
    this.visOptions = buildCapsuleSegmentOptions(
      [
        { text: '公开' },
        { text: '私密' }
      ] as SegmentButtonItemTuple,
      this.theme,
      FontScale.bodySm
    );
  }

  private syncMenu(): void {
    const label = this.editingMoment
      ? (this.publishing ? '保存中' : '保存')
      : (this.publishing ? '发布中' : '发布');
    this.onBindAction(label, !this.publishing && !this.uploading, () => {
      this.publish();
    });
  }

  onVisIdxChange(): void {
    if (this.visIndexes.length > 0) {
      this.momentVisibility = this.visIndexes[0] === 1 ? 'private' : 'public';
    }
  }

  private async pickAndUploadPhotos(): Promise<void> {
    if (this.uploading || this.drafts.length >= MOMENT_MEDIA_MAX) {
      return;
    }
    const remain = MOMENT_MEDIA_MAX - this.drafts.length;
    try {
      const uris = await MediaPipeline.pickImages(remain);
      if (uris.length === 0) {
        return;
      }
      const next: MediaPickerDraft[] = [...this.drafts];
      for (let i = 0; i < uris.length; i++) {
        const uri = uris[i];
        next.push({
          id: `${Date.now()}_${i}`,
          uri: uri,
          displayName: `image_${i + 1}.webp`,
          uploadedKey: '',
          status: 'pending',
          progressText: '待转码',
          errorText: ''
        });
      }
      this.drafts = next;
      await this.uploadPendingDrafts();
    } catch (err) {
      this.errorText = err instanceof Error ? err.message : '打开相册失败';
    }
  }

  private updateDraft(id: string, status: 'pending' | 'uploading' | 'done' | 'error', text: string, key: string, errText: string): void {
    this.drafts = this.drafts.map((d: MediaPickerDraft): MediaPickerDraft => {
      if (d.id !== id) {
        return d;
      }
      return {
        id: d.id,
        uri: d.uri,
        displayName: d.displayName,
        uploadedKey: key.length > 0 ? key : d.uploadedKey,
        status: status,
        progressText: text,
        errorText: errText
      };
    });
  }

  private async uploadPendingDrafts(): Promise<void> {
    this.uploading = true;
    this.errorText = '';
    this.syncMenu();
    for (let i = 0; i < this.drafts.length; i++) {
      const current = this.drafts[i];
      if (current.status === 'done') {
        continue;
      }
      this.updateDraft(current.id, 'uploading', '转码 WebP 中...', '', '');
      try {
        const prepared = await MediaPipeline.prepareForUpload(current.uri);
        this.updateDraft(current.id, 'uploading', `上传中（${MediaPipeline.formatBytes(prepared.sizeBytes)}）`, '', '');
        const res = await apiClient.uploadMedia(prepared.buffer, prepared.filename, prepared.mime, 'cat_moments');
        if (res.ok && res.data) {
          this.updateDraft(current.id, 'done', '已上传', res.data.item.key, '');
        } else {
          this.updateDraft(current.id, 'error', '上传失败', '', res.message ?? '上传失败');
        }
      } catch (err) {
        const msg = err instanceof Error ? err.message : '转码失败';
        this.updateDraft(current.id, 'error', '失败', '', msg);
      }
    }
    this.uploading = false;
    this.syncMenu();
  }

  private removeDraft(id: string): void {
    this.drafts = this.drafts.filter((d: MediaPickerDraft) => d.id !== id);
  }

  private hasFailedDraft(): boolean {
    return this.drafts.some((d: MediaPickerDraft) => d.status === 'error');
  }

  private async publish(): Promise<void> {
    if (this.publishing || this.uploading) {
      return;
    }
    const text = this.bodyText.trim();
    if (text.length === 0) {
      this.errorText = '请输入动态正文';
      return;
    }
    if (this.category.trim().length === 0) {
      this.errorText = '请填写动态分类';
      return;
    }
    if (this.hasFailedDraft()) {
      this.errorText = '有配图上传失败，请重试或移除失败图片后再发布';
      return;
    }
    this.publishing = true;
    this.errorText = '';
    this.syncMenu();
    const media: MomentMediaEntry[] = [];
    for (let i = 0; i < this.drafts.length; i++) {
      if (this.drafts[i].uploadedKey.length > 0) {
        media.push({ key: this.drafts[i].uploadedKey });
      }
    }
    if (this.editingMoment) {
      const patch: MomentPatchPayload = {
        body: text,
        category: this.category.trim(),
        visibility: this.momentVisibility,
        pinned: this.pinned,
        media: media
      };
      const res = await apiClient.patchMoment(this.editingMoment.id, patch);
      this.publishing = false;
      this.syncMenu();
      if (res.ok) {
        this.onToast('动态已更新');
        this.onPublished();
      } else {
        this.errorText = res.message ?? '保存失败，请重试';
      }
      return;
    }
    const payload: MomentCreatePayload = {
      body: text,
      category: this.category.trim(),
      visibility: this.momentVisibility,
      pinned: this.pinned,
      media: media.length > 0 ? media : undefined
    };
    const res = await apiClient.createMoment(payload);
    this.publishing = false;
    this.syncMenu();
    if (res.ok) {
      this.onToast('动态已发布');
      this.onPublished();
    } else {
      this.errorText = res.message ?? '发布失败，草稿已保留';
    }
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Scroll(this.scroller) {
        Column({ space: Spacing.x4 }) {
          if (this.errorText.length > 0) {
            StateNotice({
              message: this.errorText,
              tone: 'error',
              actionLabel: this.hasFailedDraft() ? '重试上传' : '',
              theme: this.theme,
              onAction: () => {
                this.uploadPendingDrafts();
              }
            })
          }

          TextArea({ text: this.bodyText, placeholder: '写点什么…（上限 2000 字）' })
            .height(148)
            .fontSize(FontScale.bodyLg)
            .maxLength(2000)
            .onChange((val: string) => {
              this.bodyText = val;
            })

          // 配图网格
          Column({ space: Spacing.x2 }) {
            Row() {
              Text('配图')
                .fontSize(FontScale.bodySm)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.theme.text)
              Blank()
              Text(`已选 ${this.drafts.length} / ${MOMENT_MEDIA_MAX} · 自动转 WebP`)
                .fontSize(FontScale.micro)
                .fontColor(this.theme.text3)
            }
            .width('100%')

            GridRow({ columns: 3, gutter: { x: 6, y: 6 } }) {
              ForEach(this.drafts, (d: MediaPickerDraft) => {
                GridCol({ span: 1 }) {
                  Stack({ alignContent: Alignment.TopEnd }) {
                    Image(d.uri)
                      .width('100%')
                      .aspectRatio(1)
                      .objectFit(ImageFit.Cover)
                      .backgroundColor(this.theme.surface2)
                      .borderRadius(LayoutMetrics.mediaRadius)
                      .opacity(d.status === 'done' ? 1 : 0.65)

                    Button('×', { type: ButtonType.Circle })
                      .padding(0)
                      .fontSize(15)
                      .fontColor('#F7F3EF')
                      .backgroundColor('#B817131A')
                      .width(26)
                      .height(26)
                      .margin(4)
                      .onClick(() => {
                        this.removeDraft(d.id);
                      })

                    if (d.status !== 'done') {
                      Text(d.status === 'error' ? '失败' : d.progressText)
                        .fontSize(FontScale.micro)
                        .fontColor(d.status === 'error' ? this.theme.danger : '#F7F3EF')
                        .backgroundColor('#B817131A')
                        .borderRadius(LayoutMetrics.badgeRadius)
                        .width('100%')
                        .textAlign(TextAlign.Center)
                        .padding({ top: 3, bottom: 3 })
                        .position({ x: 0, y: '74%' })
                    }
                  }
                  .width('100%')
                  .aspectRatio(1)
                }
              }, (d: MediaPickerDraft) => `${d.id}_${d.status}_${d.progressText}`)

              if (this.drafts.length < MOMENT_MEDIA_MAX) {
                GridCol({ span: 1 }) {
                  Column({ space: 4 }) {
                    Text('+')
                      .fontSize(24)
                      .fontColor(this.theme.text3)
                    Text('添加图片')
                      .fontSize(FontScale.micro)
                      .fontColor(this.theme.text3)
                  }
                  .width('100%')
                  .aspectRatio(1)
                  .justifyContent(FlexAlign.Center)
                  .alignItems(HorizontalAlign.Center)
                  .backgroundColor(this.theme.surface1)
                  .borderRadius(LayoutMetrics.mediaRadius)
                  .border({ width: 1, color: this.theme.hairline, style: BorderStyle.Dashed })
                  .onClick(() => {
                    this.pickAndUploadPhotos();
                  })
                }
              }
            }
            .width('100%')
          }
          .width('100%')

          // 分类与属性
          Column({ space: Spacing.x3 }) {
            Text('分类')
              .fontSize(FontScale.caption)
              .fontColor(this.theme.text2)
              .width('100%')

            ChipGroup({
              items: PRESET_CHIPS,
              itemStyle: buildChipItemStyle(this.theme),
              selectedIndexes: PRESET_CATEGORIES.indexOf(this.category) >= 0
                ? [PRESET_CATEGORIES.indexOf(this.category)]
                : [-1],
              multiple: false,
              chipGroupSpace: { itemSpace: 8, startSpace: 0, endSpace: 0 },
              chipGroupPadding: { top: 0, bottom: 0 },
              onChange: (indexes: Array<number>) => {
                if (indexes.length > 0 && indexes[0] >= 0 && indexes[0] < PRESET_CATEGORIES.length) {
                  this.category = PRESET_CATEGORIES[indexes[0]];
                }
              }
            })

            TextInput({ text: this.category, placeholder: '自定义分类' })
              .onChange((val: string) => {
                this.category = val;
              })

            Row() {
              Text('可见性')
                .fontSize(FontScale.body)
                .fontColor(this.theme.text)
              Blank()
              Row() {
                SegmentButton({
                  options: this.visOptions,
                  selectedIndexes: $visIndexes
                })
              }
              .width(148)
            }
            .width('100%')
            .constraintSize({ minHeight: LayoutMetrics.touchTarget })
            .border({ width: { bottom: 1 }, color: this.theme.hairline })

            Row() {
              Text('置顶展示')
                .fontSize(FontScale.body)
                .fontColor(this.theme.text)
              Blank()
              Toggle({ type: ToggleType.Switch, isOn: this.pinned })
                .selectedColor(this.theme.pink)
                .onChange((next: boolean) => {
                  this.pinned = next;
                })
            }
            .width('100%')
            .constraintSize({ minHeight: LayoutMetrics.touchTarget })
          }
          .width('100%')
          .padding(Spacing.x4)
          .backgroundColor(this.theme.surface1)
          .borderRadius(LayoutMetrics.cardRadius)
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
