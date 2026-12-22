import { SegmentButton, SegmentButtonItemTuple, SegmentButtonOptions } from '@kit.ArkUI';
import {
  PostCreatePayload,
  PostItem,
  PostPatchPayload,
  PostStatus
} from '../model/Types';
import { FontScale, LayoutMetrics, Spacing } from '../theme/LayoutTokens';
import { buildCapsuleSegmentOptions, buildHeaderBlurStops, headerBlurRadiusFor, ThemeColors } from '../theme/ThemeTokens';
import { apiClient } from '../services/ApiClient';
import { MediaPipeline } from '../services/MediaPipeline';
import { StateNotice, TopBlurScrim } from '../components/CommonUi';
import { MarkdownPreview } from '../components/MarkdownPreview';

const POST_STATUS_LIST: PostStatus[] = ['draft', 'published', 'archived'];
const ARTICLE_SNIPPETS: string[] = ['# ', '## ', '### ', '- ', '> ', '**加粗**', '`代码`', '```', '---'];

@Component
export struct ArticleEditorView {
  @Prop @Watch('onThemeChanged') theme: ThemeColors;
  @Prop safeTopVp: number = 38;
  @Prop safeBottomVp: number = 16;
  @Prop windowHeightVp: number = 809;
  @Prop glassIntensity: number = 75;
  @Prop keyboardVp: number = 0;
  @Prop currentBp: string = 'sm';
  @Prop hasAuth: boolean = false;
  @Prop editingPost: PostItem | null = null;

  onBindAction: (label: string, enabled: boolean, fn: () => void) => void = () => {};
  onSaved: () => void = () => {};
  onDeleted: () => void = () => {};
  onOpenAuth: () => void = () => {};
  onToast: (msg: string) => void = () => {};

  @State title: string = '';
  @State slug: string = '';
  @State category: string = '随笔';
  @State status: PostStatus = 'draft';
  @State excerpt: string = '';
  @State coverKey: string = '';
  @State bodyMd: string = '';
  @State previewMode: boolean = false;
  @State showMeta: boolean = true;
  @State saving: boolean = false;
  @State uploading: boolean = false;
  @State errorText: string = '';
  @State headerScrolled: boolean = false;

  private scroller: Scroller = new Scroller();

  @State statusOptions: SegmentButtonOptions = SegmentButtonOptions.capsule({
    buttons: [
      { text: '草稿' },
      { text: '已发布' },
      { text: '归档' }
    ] as SegmentButtonItemTuple,
    multiply: false,
    fontSize: FontScale.bodySm
  });
  @State @Watch('onStatusIdxChange') statusIndexes: number[] = [0];

  @State modeOptions: SegmentButtonOptions = SegmentButtonOptions.capsule({
    buttons: [
      { text: '编辑' },
      { text: '预览' }
    ] as SegmentButtonItemTuple,
    multiply: false,
    fontSize: FontScale.bodySm
  });
  @State @Watch('onModeIdxChange') modeIndexes: number[] = [0];

  aboutToAppear(): void {
    this.refreshSegmentOptions();
    if (this.editingPost) {
      this.title = this.editingPost.title;
      this.slug = this.editingPost.slug;
      this.category = this.editingPost.category;
      this.status = this.editingPost.status;
      this.excerpt = this.editingPost.excerpt;
      this.coverKey = this.editingPost.coverKey ?? '';
      this.bodyMd = this.editingPost.bodyMd;
    } else {
      this.title = '';
      this.slug = '';
      this.category = '随笔';
      this.status = 'draft';
      this.excerpt = '';
      this.coverKey = '';
      this.bodyMd = '';
    }
    this.statusIndexes = [Math.max(0, POST_STATUS_LIST.indexOf(this.status))];
    this.syncMenu();
  }

  onThemeChanged(): void {
    this.refreshSegmentOptions();
  }

  private refreshSegmentOptions(): void {
    this.statusOptions = buildCapsuleSegmentOptions(
      [
        { text: '草稿' },
        { text: '已发布' },
        { text: '归档' }
      ] as SegmentButtonItemTuple,
      this.theme,
      FontScale.bodySm
    );
    this.modeOptions = buildCapsuleSegmentOptions(
      [
        { text: '编辑' },
        { text: '预览' }
      ] as SegmentButtonItemTuple,
      this.theme,
      FontScale.bodySm
    );
  }

  private syncMenu(): void {
    this.onBindAction(
      this.saving ? '保存中' : '保存',
      this.hasAuth && !this.saving && !this.uploading,
      () => {
        this.savePost();
      }
    );
  }

  onStatusIdxChange(): void {
    if (this.statusIndexes.length > 0 && this.statusIndexes[0] >= 0 && this.statusIndexes[0] < POST_STATUS_LIST.length) {
      this.status = POST_STATUS_LIST[this.statusIndexes[0]];
    }
  }

  onModeIdxChange(): void {
    if (this.modeIndexes.length > 0) {
      this.previewMode = this.modeIndexes[0] === 1;
    }
  }

  private appendSnippet(token: string): void {
    if (token === '```') {
      const block = '\n```\n\n```\n';
      this.bodyMd = `${this.bodyMd}${block}`;
      return;
    }
    if (this.bodyMd.length > 0 && !this.bodyMd.endsWith('\n')) {
      this.bodyMd = `${this.bodyMd}\n${token}`;
    } else {
      this.bodyMd = `${this.bodyMd}${token}`;
    }
  }

  private async pickCover(): Promise<void> {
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
      this.syncMenu();
      const prepared = await MediaPipeline.prepareForUpload(uris[0]);
      const res = await apiClient.uploadMedia(prepared.buffer, prepared.filename, prepared.mime, 'cat_posts');
      this.uploading = false;
      this.syncMenu();
      if (res.ok && res.data) {
        this.coverKey = res.data.item.key;
        this.onToast('封面已上传');
      } else {
        this.errorText = res.message ?? '封面上传失败';
      }
    } catch (err) {
      this.uploading = false;
      this.syncMenu();
      this.errorText = err instanceof Error ? err.message : '选择或转码封面失败';
    }
  }

  private async savePost(): Promise<void> {
    if (this.saving || this.uploading || !this.hasAuth) {
      return;
    }
    const cleanTitle = this.title.trim();
    const cleanSlug = this.slug.trim().toLowerCase();
    const cleanCategory = this.category.trim();
    if (cleanTitle.length === 0) {
      this.errorText = '请填写文章标题';
      return;
    }
    if (!/^[a-z0-9-]+$/.test(cleanSlug)) {
      this.errorText = 'slug 仅支持小写字母、数字和连字符';
      return;
    }
    if (cleanCategory.length === 0) {
      this.errorText = '请填写文章分类';
      return;
    }

    this.saving = true;
    this.errorText = '';
    this.syncMenu();
    const cleanCover = this.coverKey.trim();
    if (!this.editingPost) {
      const payload: PostCreatePayload = {
        slug: cleanSlug,
        title: cleanTitle,
        excerpt: this.excerpt,
        bodyMd: this.bodyMd,
        status: this.status,
        category: cleanCategory,
        coverKey: cleanCover.length > 0 ? cleanCover : null
      };
      const res = await apiClient.createPost(payload);
      this.saving = false;
      this.syncMenu();
      if (res.ok) {
        this.onToast('文章已创建');
        this.onSaved();
      } else {
        this.errorText = res.message ?? '创建文章失败';
      }
    } else {
      const patch: PostPatchPayload = {
        slug: cleanSlug,
        title: cleanTitle,
        excerpt: this.excerpt,
        bodyMd: this.bodyMd,
        status: this.status,
        category: cleanCategory,
        coverKey: cleanCover.length > 0 ? cleanCover : null
      };
      const res = await apiClient.patchPost(this.editingPost.id, patch);
      this.saving = false;
      this.syncMenu();
      if (res.ok) {
        this.onToast('文章已保存');
        this.onSaved();
      } else {
        this.errorText = res.message ?? '保存文章失败';
      }
    }
  }

  private confirmDelete(): void {
    if (!this.editingPost) {
      return;
    }
    const targetId = this.editingPost.id;
    const targetTitle = this.editingPost.title;
    this.getUIContext().showAlertDialog({
      title: '删除文章',
      message: `确认删除「${targetTitle}」？删除后无法恢复。`,
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: {
        value: '删除',
        fontColor: this.theme.danger,
        action: () => {
          this.doDelete(targetId);
        }
      }
    });
  }

  private async doDelete(id: string): Promise<void> {
    this.saving = true;
    this.syncMenu();
    const res = await apiClient.deletePost(id);
    this.saving = false;
    this.syncMenu();
    if (res.ok) {
      this.onToast('已删除文章');
      this.onDeleted();
    } else {
      this.errorText = res.message ?? '删除文章失败';
    }
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Scroll(this.scroller) {
        Column({ space: Spacing.x3 }) {
          if (!this.hasAuth) {
            StateNotice({
              message: '配置凭据后可保存文章',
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

          // 基础元数据（可折叠）
          Column({ space: Spacing.x3 }) {
            Row() {
              Text('文章信息')
                .fontSize(FontScale.bodySm)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.theme.text)
              Blank()
              Button(this.showMeta ? '收起' : '展开')
                .buttonStyle(ButtonStyleMode.TEXTUAL)
                .controlSize(ControlSize.SMALL)
                .fontColor(this.theme.pinkText)
                .onClick(() => {
                  this.showMeta = !this.showMeta;
                })
            }
            .width('100%')

            if (this.showMeta) {
              TextInput({ text: this.title, placeholder: '文章标题' })
                .maxLength(200)
                .onChange((v: string) => { this.title = v; })

              Row({ space: Spacing.x2 }) {
                TextInput({ text: this.slug, placeholder: 'slug（英文/数字/-）' })
                  .layoutWeight(1)
                  .maxLength(120)
                  .onChange((v: string) => { this.slug = v; })

                TextInput({ text: this.category, placeholder: '分类' })
                  .width(108)
                  .maxLength(40)
                  .onChange((v: string) => { this.category = v; })
              }
              .width('100%')

              SegmentButton({
                options: this.statusOptions,
                selectedIndexes: $statusIndexes
              })

              TextArea({ text: this.excerpt, placeholder: '摘要（可选，上限 400 字）' })
                .height(68)
                .maxLength(400)
                .onChange((v: string) => { this.excerpt = v; })

              Row({ space: Spacing.x2 }) {
                if (this.coverKey.trim().length > 0) {
                  Image(apiClient.mediaUrl(this.coverKey.trim(), 240, 70))
                    .width(42)
                    .height(42)
                    .objectFit(ImageFit.Cover)
                    .backgroundColor(this.theme.surface2)
                    .borderRadius(LayoutMetrics.mediaRadius)
                }
                TextInput({ text: this.coverKey, placeholder: '封面图 R2 Key（可选）' })
                  .layoutWeight(1)
                  .onChange((v: string) => { this.coverKey = v; })
                Button(this.uploading ? '上传中' : '选封面')
                  .buttonStyle(ButtonStyleMode.NORMAL)
                  .controlSize(ControlSize.SMALL)
                  .fontColor(this.theme.pinkText)
                  .enabled(!this.uploading && this.hasAuth)
                  .onClick(() => {
                    this.pickCover();
                  })
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)
            }
          }
          .width('100%')
          .padding(Spacing.x4)
          .backgroundColor(this.theme.surface1)
          .borderRadius(LayoutMetrics.cardRadius)

          // 正文编辑 / 预览切换
          Row({ space: Spacing.x2 }) {
            Row() {
              SegmentButton({
                options: this.modeOptions,
                selectedIndexes: $modeIndexes
              })
            }
            .width(156)

            Blank()

            Text(`${this.bodyMd.length} 字`)
              .fontSize(FontScale.micro)
              .fontColor(this.theme.text3)
              .fontFeature('"tnum" 1')
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)

          if (!this.previewMode) {
            Scroll() {
              Row({ space: 8 }) {
                ForEach(ARTICLE_SNIPPETS, (token: string) => {
                  Button(token.trim(), { type: ButtonType.Capsule })
                    .buttonStyle(ButtonStyleMode.NORMAL)
                    .controlSize(ControlSize.SMALL)
                    .fontColor(this.theme.pinkText)
                    .onClick(() => {
                      this.appendSnippet(token);
                    })
                }, (token: string) => token)
              }
            }
            .width('100%')
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Off)
            .align(Alignment.Start)

            TextArea({ text: this.bodyMd, placeholder: '输入 Markdown 正文...' })
              .width('100%')
              .constraintSize({ minHeight: 360 })
              .fontSize(FontScale.body)
              .lineHeight(22)
              .onChange((v: string) => {
                this.bodyMd = v;
              })
          } else {
            MarkdownPreview({
              source: this.bodyMd,
              theme: this.theme
            })
          }

          if (this.editingPost) {
            Button('删除文章')
              .buttonStyle(ButtonStyleMode.NORMAL)
              .role(ButtonRole.ERROR)
              .width('100%')
              .height(LayoutMetrics.touchTarget)
              .margin({ top: Spacing.x2 })
              .enabled(!this.saving && this.hasAuth)
              .onClick(() => {
                this.confirmDelete();
              })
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
