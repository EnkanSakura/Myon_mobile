import {
  ToolCreatePayload,
  ToolItem,
  ToolPatchPayload
} from '../model/Types';
import { FontScale, LayoutMetrics, Spacing } from '../theme/LayoutTokens';
import { buildHeaderBlurStops, headerBlurRadiusFor, ThemeColors } from '../theme/ThemeTokens';
import { apiClient } from '../services/ApiClient';
import { EmptyBlock, LoadingBlock, StateNotice, TopBlurScrim } from '../components/CommonUi';

@Component
export struct ToolsView {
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

  @State items: ToolItem[] = [];
  @State loading: boolean = false;
  @State saving: boolean = false;
  @State busyId: string = '';
  @State errorText: string = '';
  @State headerScrolled: boolean = false;

  private scroller: Scroller = new Scroller();

  @State editorOpen: boolean = false;
  @State editingId: string = '';
  @State editingToolKey: string | null = null;
  @State editName: string = '';
  @State editSlug: string = '';
  @State editDescription: string = '';
  @State editKind: string = '';
  @State editKeywords: string = '';
  @State editHref: string = '';
  @State editPosition: string = '0';
  @State editEnabled: boolean = true;

  aboutToAppear(): void {
    this.syncMenu();
    if (this.hasAuth) {
      this.loadTools();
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

  private async loadTools(): Promise<void> {
    if (!this.hasAuth) {
      return;
    }
    this.loading = true;
    this.errorText = '';
    const res = await apiClient.listTools();
    if (res.ok && res.data) {
      this.items = res.data.items;
    } else {
      this.errorText = res.message ?? '加载工具列表失败';
    }
    this.loading = false;
  }

  private openCreate(): void {
    this.editingId = '';
    this.editingToolKey = null;
    this.editName = '';
    this.editSlug = '';
    this.editDescription = '';
    this.editKind = '外链工具';
    this.editKeywords = '';
    this.editHref = '';
    this.editPosition = String(this.items.length);
    this.editEnabled = true;
    this.errorText = '';
    this.editorOpen = true;
    this.syncMenu();
  }

  private openEdit(item: ToolItem): void {
    if (this.editorOpen && this.editingId === item.id) {
      this.editorOpen = false;
      this.syncMenu();
      return;
    }
    this.editingId = item.id;
    this.editingToolKey = item.toolKey;
    this.editName = item.name;
    this.editSlug = item.slug;
    this.editDescription = item.description;
    this.editKind = item.kind;
    this.editKeywords = item.keywords;
    this.editHref = item.href ?? '';
    this.editPosition = String(item.position);
    this.editEnabled = item.enabled;
    this.errorText = '';
    this.editorOpen = true;
    this.syncMenu();
  }

  private async saveEditor(): Promise<void> {
    if (this.saving || !this.hasAuth) {
      return;
    }
    const nameVal = this.editName.trim();
    const slugVal = this.editSlug.trim().toLowerCase();
    const hrefVal = this.editHref.trim();
    if (nameVal.length === 0) {
      this.errorText = '请填写工具名称';
      return;
    }
    if (!/^[a-z0-9]+(?:-[a-z0-9]+)*$/.test(slugVal) || slugVal.length < 2) {
      this.errorText = 'slug 仅支持小写字母、数字与连字符（至少 2 位）';
      return;
    }
    if (hrefVal.length > 0 && !/^(\/|https?:\/\/)/.test(hrefVal)) {
      this.errorText = '链接须以 / 或 http(s):// 开头，或留空';
      return;
    }
    const posNum = Number.parseInt(this.editPosition.trim(), 10);
    const position = Number.isFinite(posNum) && posNum >= 0 ? Math.min(9999, posNum) : 0;

    this.saving = true;
    this.errorText = '';
    if (this.editingId.length === 0) {
      const payload: ToolCreatePayload = {
        name: nameVal,
        slug: slugVal,
        description: this.editDescription.trim(),
        kind: this.editKind.trim(),
        keywords: this.editKeywords.trim(),
        toolKey: null,
        href: hrefVal.length > 0 ? hrefVal : null,
        enabled: this.editEnabled,
        position: position
      };
      const res = await apiClient.createTool(payload);
      this.saving = false;
      if (res.ok) {
        this.editorOpen = false;
        this.syncMenu();
        this.onToast('已创建工具');
        this.onStatsChanged();
        await this.loadTools();
      } else {
        this.errorText = res.message ?? '创建工具失败';
      }
    } else {
      const patch: ToolPatchPayload = {
        name: nameVal,
        slug: slugVal,
        description: this.editDescription.trim(),
        kind: this.editKind.trim(),
        keywords: this.editKeywords.trim(),
        href: hrefVal.length > 0 ? hrefVal : null,
        enabled: this.editEnabled,
        position: position
      };
      const res = await apiClient.patchTool(this.editingId, patch);
      this.saving = false;
      if (res.ok) {
        this.editorOpen = false;
        this.syncMenu();
        this.onToast('工具已保存');
        this.onStatsChanged();
        await this.loadTools();
      } else {
        this.errorText = res.message ?? '更新工具失败';
      }
    }
  }

  private async toggleEnabled(item: ToolItem, next: boolean): Promise<void> {
    if (this.busyId.length > 0 || !this.hasAuth) {
      return;
    }
    this.busyId = item.id;
    const patch: ToolPatchPayload = { enabled: next };
    const res = await apiClient.patchTool(item.id, patch);
    this.busyId = '';
    if (res.ok && res.data) {
      const updated = res.data.item;
      this.items = this.items.map((t: ToolItem) => t.id === item.id ? updated : t);
      this.onToast(next ? `已启用「${item.name}」` : `已停用「${item.name}」`);
      this.onStatsChanged();
    } else {
      this.onToast(res.message ?? '切换启停失败');
    }
  }

  private confirmDelete(item: ToolItem): void {
    const warn = item.toolKey ? '（注意：这是内置工作台工具，建议优先停用而非删除。）' : '';
    this.getUIContext().showAlertDialog({
      title: '删除工具',
      message: `确认删除「${item.name}」？${warn}`,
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
    const res = await apiClient.deleteTool(id);
    this.busyId = '';
    if (res.ok) {
      if (this.editingId === id) {
        this.editorOpen = false;
        this.syncMenu();
      }
      this.items = this.items.filter((t: ToolItem) => t.id !== id);
      this.onToast('已删除工具');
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
              message: '配置凭据后可管理站内工具',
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
                this.loadTools();
              }
            })
          }

          if (this.editorOpen) {
            Column({ space: Spacing.x3 }) {
              Row() {
                Text(this.editingId.length === 0 ? '新增外链工具' : `编辑工具${this.editingToolKey ? '（内置）' : ''}`)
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
                  Text('名称').fontSize(FontScale.caption).fontColor(this.theme.text3)
                  TextInput({ text: this.editName, placeholder: '工具名称' })
                    .maxLength(60)
                    .onChange((val: string) => { this.editName = val; })
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)

                Column({ space: 4 }) {
                  Text('排序').fontSize(FontScale.caption).fontColor(this.theme.text3)
                  TextInput({ text: this.editPosition, placeholder: '0' })
                    .type(InputType.Number)
                    .onChange((val: string) => { this.editPosition = val; })
                }
                .width(88)
                .alignItems(HorizontalAlign.Start)
              }
              .width('100%')

              Row({ space: Spacing.x2 }) {
                Column({ space: 4 }) {
                  Text('Slug（路由）').fontSize(FontScale.caption).fontColor(this.theme.text3)
                  TextInput({ text: this.editSlug, placeholder: 'my-tool' })
                    .maxLength(40)
                    .onChange((val: string) => { this.editSlug = val; })
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)

                Column({ space: 4 }) {
                  Text('类型标签').fontSize(FontScale.caption).fontColor(this.theme.text3)
                  TextInput({ text: this.editKind, placeholder: '外链 / 换算' })
                    .maxLength(80)
                    .onChange((val: string) => { this.editKind = val; })
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)
              }
              .width('100%')

              Column({ space: 4 }) {
                Text('简介').fontSize(FontScale.caption).fontColor(this.theme.text3)
                TextArea({ text: this.editDescription, placeholder: '一句话说明用途' })
                  .height(68)
                  .maxLength(200)
                  .onChange((val: string) => { this.editDescription = val; })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)

              Column({ space: 4 }) {
                Text('关键词（空格分隔）').fontSize(FontScale.caption).fontColor(this.theme.text3)
                TextInput({ text: this.editKeywords, placeholder: '如 twitter media download' })
                  .maxLength(200)
                  .onChange((val: string) => { this.editKeywords = val; })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)

              if (!this.editingToolKey) {
                Column({ space: 4 }) {
                  Text('目标链接（可选）').fontSize(FontScale.caption).fontColor(this.theme.text3)
                  TextInput({ text: this.editHref, placeholder: 'https://... 或 /path' })
                    .maxLength(300)
                    .onChange((val: string) => { this.editHref = val; })
                }
                .width('100%')
                .alignItems(HorizontalAlign.Start)
              }

              Row() {
                Text('启用状态')
                  .fontSize(FontScale.body)
                  .fontColor(this.theme.text)
                Blank()
                Toggle({ type: ToggleType.Switch, isOn: this.editEnabled })
                  .selectedColor(this.theme.pink)
                  .onChange((next: boolean) => {
                    this.editEnabled = next;
                  })
              }
              .width('100%')
              .constraintSize({ minHeight: LayoutMetrics.touchTarget })

              Button(this.saving ? '保存中...' : (this.editingId.length === 0 ? '创建工具' : '保存修改'))
                .buttonStyle(ButtonStyleMode.EMPHASIZED)
                .width('100%')
                .height(LayoutMetrics.touchTarget)
                .enabled(!this.saving)
                .onClick(() => {
                  this.saveEditor();
                })
            }
            .width('100%')
            .padding(Spacing.x4)
            .backgroundColor(this.theme.surface1)
            .borderRadius(LayoutMetrics.cardRadius)
          }

          if (this.loading) {
            LoadingBlock({ label: '正在加载工具...', theme: this.theme })
          } else if (this.hasAuth && this.items.length === 0) {
            EmptyBlock({
              title: '暂无工具记录',
              description: '点击右上角添加外链工具。',
              actionLabel: '新增工具',
              theme: this.theme,
              onAction: () => {
                this.openCreate();
              }
            })
          } else {
            ForEach(this.items, (item: ToolItem) => {
              Column({ space: Spacing.x2 }) {
                Row({ space: Spacing.x3 }) {
                  Column({ space: 4 }) {
                    Row({ space: 6 }) {
                      Text(item.name)
                        .fontSize(FontScale.body)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(this.theme.text)
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                      Text(item.toolKey ? '内置' : '外链')
                        .fontSize(FontScale.micro)
                        .fontColor(item.toolKey ? this.theme.pinkText : this.theme.text3)
                        .backgroundColor(item.toolKey ? this.theme.pinkWash : this.theme.surface2)
                        .borderRadius(LayoutMetrics.badgeRadius)
                        .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                    }
                    .width('100%')

                    Text(`/tools/${item.slug} · #${item.position}`)
                      .fontSize(FontScale.micro)
                      .fontColor(this.theme.text3)
                      .fontFeature('"tnum" 1')

                    if (item.description.length > 0) {
                      Text(item.description)
                        .fontSize(FontScale.caption)
                        .fontColor(this.theme.text2)
                        .maxLines(2)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                    }
                  }
                  .layoutWeight(1)
                  .alignItems(HorizontalAlign.Start)

                  Column({ space: 4 }) {
                    Toggle({ type: ToggleType.Switch, isOn: item.enabled })
                      .selectedColor(this.theme.pink)
                      .enabled(this.busyId !== item.id && this.hasAuth)
                      .onChange((next: boolean) => {
                        if (next !== item.enabled) {
                          this.toggleEnabled(item, next);
                        }
                      })
                    Text(item.enabled ? '启用' : '停用')
                      .fontSize(FontScale.micro)
                      .fontColor(item.enabled ? this.theme.ok : this.theme.text3)
                  }
                  .alignItems(HorizontalAlign.End)
                }
                .width('100%')

                Row({ space: Spacing.x1 }) {
                  if (item.kind.length > 0) {
                    Text(item.kind)
                      .fontSize(FontScale.micro)
                      .fontColor(this.theme.text3)
                      .layoutWeight(1)
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                  } else {
                    Blank()
                  }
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
                .width('100%')
                .padding({ top: Spacing.x1 })
                .border({ width: { top: 1 }, color: this.theme.hairline })
              }
              .width('100%')
              .padding(Spacing.x4)
              .backgroundColor(this.theme.surface1)
              .borderRadius(LayoutMetrics.cardRadius)
              .onClick(() => {
                this.openEdit(item);
              })
            }, (item: ToolItem) => `${item.id}_${item.name}_${item.slug}_${item.enabled}_${item.position}`)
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
