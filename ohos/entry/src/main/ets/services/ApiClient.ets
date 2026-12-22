import { http } from '@kit.NetworkKit';
import { BusinessError } from '@kit.BasicServicesKit';
import {
  AboutItemResponse,
  AboutPutPayload,
  AboutResponse,
  AdminSettingsResponse,
  ApiErrorBody,
  ApiResult,
  AuthCredentials,
  AuthMode,
  BangumiCategoriesPutPayload,
  BangumiCategoriesResponse,
  BangumiCategoryConfigItem,
  BangumiFeaturedPutPayload,
  BangumiFeaturedResponse,
  BangumiListResponse,
  BangumiRankingPutPayload,
  BangumiRankingResponse,
  BangumiSyncPhase,
  BangumiSyncResult,
  DEFAULT_BASE_URL,
  GalleryCreatePayload,
  GalleryItemResponse,
  GalleryListResponse,
  GalleryPatchPayload,
  HealthResponse,
  MaintenancePatchPayload,
  MediaCategoryListResponse,
  MediaItemResponse,
  MediaListResponse,
  MediaPatchPayload,
  MomentCreatePayload,
  MomentItemResponse,
  MomentListResponse,
  MomentPatchPayload,
  OkResponse,
  PostCreatePayload,
  PostItemResponse,
  PostListResponse,
  PostPatchPayload,
  SiteSettingsPatchPayload,
  SiteStats,
  ToolCreatePayload,
  ToolItemResponse,
  ToolListResponse,
  ToolPatchPayload,
  TrafficSummary
} from '../model/Types';

export class ApiClient {
  private baseUrl: string = DEFAULT_BASE_URL;
  private authMode: AuthMode = 'service_token';
  private creds: AuthCredentials = { clientId: '', clientSecret: '', adminToken: '' };

  configure(baseUrl: string, authMode: AuthMode, creds: AuthCredentials): void {
    let cleaned = baseUrl.trim();
    if (cleaned.length === 0) {
      cleaned = DEFAULT_BASE_URL;
    }
    while (cleaned.endsWith('/')) {
      cleaned = cleaned.slice(0, cleaned.length - 1);
    }
    this.baseUrl = cleaned;
    this.authMode = authMode;
    this.creds = creds;
  }

  hasCredentials(): boolean {
    if (this.authMode === 'service_token') {
      return this.creds.clientId.trim().length > 0 && this.creds.clientSecret.trim().length > 0;
    }
    return this.creds.adminToken.trim().length > 0;
  }

  getBaseUrl(): string {
    return this.baseUrl;
  }

  mediaUrl(key: string, size?: number, quality?: number): string {
    const cleanKey = key.startsWith('/') ? key.slice(1) : key;
    if (size && size > 0) {
      const q = quality && quality > 0 ? quality : 70;
      return `${this.baseUrl}/media/${cleanKey}?size=${size}&q=${q}`;
    }
    return `${this.baseUrl}/media/${cleanKey}`;
  }

  private buildHeaders(contentType?: string, accept?: string): Record<string, string> {
    const headers: Record<string, string> = {};
    headers['Accept'] = accept ?? 'application/json';
    if (contentType) {
      headers['Content-Type'] = contentType;
    }
    if (this.authMode === 'service_token') {
      if (this.creds.clientId.trim().length > 0) {
        headers['CF-Access-Client-Id'] = this.creds.clientId.trim();
      }
      if (this.creds.clientSecret.trim().length > 0) {
        headers['CF-Access-Client-Secret'] = this.creds.clientSecret.trim();
      }
    } else if (this.creds.adminToken.trim().length > 0) {
      headers['x-admin-token'] = this.creds.adminToken.trim();
    }
    return headers;
  }

  private translateBangumiReason(reason: string): string {
    if (reason === 'bgm_401') {
      return 'Bangumi 令牌无效或已过期（bgm_401），请更新 BANGUMI_ACCESS_TOKEN';
    }
    if (reason === 'bgm_403') {
      return '访问被 Bangumi 上游拒绝（bgm_403）';
    }
    if (reason === 'bgm_404') {
      return 'Bangumi 用户名不存在（bgm_404），请检查 BANGUMI_USERNAME';
    }
    if (reason === 'bgm_429') {
      return 'Bangumi 触发限流（bgm_429），请稍后重试';
    }
    if (reason === 'fetch_timeout') {
      return 'Worker 请求 api.bgm.tv 超时（fetch_timeout）';
    }
    if (reason === 'fetch_failed') {
      return 'Worker 连接 api.bgm.tv 失败（fetch_failed）';
    }
    if (reason === 'bgm_invalid_payload') {
      return 'Bangumi 返回数据格式异常（bgm_invalid_payload）';
    }
    if (reason.startsWith('bgm_5')) {
      return `Bangumi 上游服务暂不可用（${reason}）`;
    }
    return `同步失败（${reason}）`;
  }

  private errorMessageFor(status: number, bodyText: string): ApiErrorBody {
    const parsed: ApiErrorBody = {};
    try {
      const obj = JSON.parse(bodyText) as ApiErrorBody;
      parsed.error = obj.error;
      parsed.reason = obj.reason;
      parsed.message = obj.message;
    } catch {
      parsed.error = status === 302 ? 'access_redirect' : `http_${status}`;
    }
    if (!parsed.message && parsed.reason) {
      parsed.message = this.translateBangumiReason(parsed.reason);
    }
    if (!parsed.message) {
      if (status === 401 || status === 302 || status === 403) {
        parsed.message = '鉴权失败或凭据无效，请检查 Service Token 或 ADMIN_TOKEN';
      } else if (status === 503) {
        parsed.message = '服务端未配置后台鉴权或外部转换服务';
      } else if (status === 409) {
        parsed.message = '存在重复标识（slug 或编号冲突）';
      } else if (status === 413) {
        parsed.message = '文件体积超出限制（上限 8MB）';
      } else if (status >= 500) {
        parsed.message = `服务端错误（HTTP ${status}）`;
      } else {
        parsed.message = `请求失败（HTTP ${status}）`;
      }
    }
    return parsed;
  }

  private async requestJson<T>(
    method: http.RequestMethod,
    path: string,
    body?: string,
    readTimeoutMs: number = 30000
  ): Promise<ApiResult<T>> {
    const client = http.createHttp();
    const url = `${this.baseUrl}${path}`;
    try {
      const options: http.HttpRequestOptions = {
        method: method,
        header: this.buildHeaders(body ? 'application/json' : undefined),
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 15000,
        readTimeout: readTimeoutMs,
        usingCache: false
      };
      if (body !== undefined) {
        options.extraData = body;
      }
      const response = await client.request(url, options);
      const code = response.responseCode;
      const text = typeof response.result === 'string' ? response.result : '';
      if (code >= 200 && code < 300) {
        if (text.trim().length === 0) {
          const okRes: ApiResult<T> = { ok: true, status: code };
          return okRes;
        }
        const data = JSON.parse(text) as T;
        const result: ApiResult<T> = { ok: true, status: code, data: data };
        return result;
      }
      const errInfo = this.errorMessageFor(code, text);
      const failRes: ApiResult<T> = {
        ok: false,
        status: code,
        error: errInfo.error,
        reason: errInfo.reason,
        message: errInfo.message
      };
      return failRes;
    } catch (error) {
      const err = error as BusinessError;
      const failRes: ApiResult<T> = {
        ok: false,
        status: 0,
        error: 'network_error',
        message: err.message ? `网络异常：${err.message}` : '无法连接站点，请检查网络与服务地址'
      };
      return failRes;
    } finally {
      client.destroy();
    }
  }

  async healthCheck(): Promise<ApiResult<HealthResponse>> {
    return this.requestJson<HealthResponse>(http.RequestMethod.GET, '/api/health');
  }

  async getStats(): Promise<ApiResult<SiteStats>> {
    return this.requestJson<SiteStats>(http.RequestMethod.GET, '/api/v1/stats');
  }

  async getTraffic(): Promise<ApiResult<TrafficSummary>> {
    return this.requestJson<TrafficSummary>(http.RequestMethod.GET, '/api/v1/admin/traffic');
  }

  async getAdminSettings(): Promise<ApiResult<AdminSettingsResponse>> {
    return this.requestJson<AdminSettingsResponse>(http.RequestMethod.GET, '/api/v1/admin/settings');
  }

  async setMaintenance(enabled: boolean): Promise<ApiResult<AdminSettingsResponse>> {
    const payload: MaintenancePatchPayload = {
      maintenance_enabled: enabled ? 'true' : 'false'
    };
    return this.requestJson<AdminSettingsResponse>(
      http.RequestMethod.PUT,
      '/api/v1/admin/settings',
      JSON.stringify(payload)
    );
  }

  async updateAdminSettings(patch: SiteSettingsPatchPayload): Promise<ApiResult<AdminSettingsResponse>> {
    return this.requestJson<AdminSettingsResponse>(
      http.RequestMethod.PUT,
      '/api/v1/admin/settings',
      JSON.stringify(patch)
    );
  }

  async getAbout(): Promise<ApiResult<AboutResponse>> {
    return this.requestJson<AboutResponse>(http.RequestMethod.GET, '/api/v1/about');
  }

  async updateAbout(markdown: string): Promise<ApiResult<AboutItemResponse>> {
    const payload: AboutPutPayload = { markdown: markdown };
    return this.requestJson<AboutItemResponse>(
      http.RequestMethod.PUT,
      '/api/v1/admin/about',
      JSON.stringify(payload)
    );
  }

  async listGallery(limit: number = 50, offset: number = 0): Promise<ApiResult<GalleryListResponse>> {
    return this.requestJson<GalleryListResponse>(
      http.RequestMethod.GET,
      `/api/v1/admin/gallery?limit=${limit}&offset=${offset}`
    );
  }

  async createGallery(payload: GalleryCreatePayload): Promise<ApiResult<GalleryItemResponse>> {
    return this.requestJson<GalleryItemResponse>(
      http.RequestMethod.POST,
      '/api/v1/admin/gallery',
      JSON.stringify(payload)
    );
  }

  async patchGallery(id: string, patch: GalleryPatchPayload): Promise<ApiResult<GalleryItemResponse>> {
    return this.requestJson<GalleryItemResponse>(
      http.RequestMethod.PATCH,
      `/api/v1/admin/gallery/${encodeURIComponent(id)}`,
      JSON.stringify(patch)
    );
  }

  async deleteGallery(id: string): Promise<ApiResult<OkResponse>> {
    return this.requestJson<OkResponse>(
      http.RequestMethod.DELETE,
      `/api/v1/admin/gallery/${encodeURIComponent(id)}`
    );
  }

  async listTools(): Promise<ApiResult<ToolListResponse>> {
    return this.requestJson<ToolListResponse>(http.RequestMethod.GET, '/api/v1/admin/tools');
  }

  async createTool(payload: ToolCreatePayload): Promise<ApiResult<ToolItemResponse>> {
    return this.requestJson<ToolItemResponse>(
      http.RequestMethod.POST,
      '/api/v1/admin/tools',
      JSON.stringify(payload)
    );
  }

  async patchTool(id: string, patch: ToolPatchPayload): Promise<ApiResult<ToolItemResponse>> {
    return this.requestJson<ToolItemResponse>(
      http.RequestMethod.PATCH,
      `/api/v1/admin/tools/${encodeURIComponent(id)}`,
      JSON.stringify(patch)
    );
  }

  async deleteTool(id: string): Promise<ApiResult<OkResponse>> {
    return this.requestJson<OkResponse>(
      http.RequestMethod.DELETE,
      `/api/v1/admin/tools/${encodeURIComponent(id)}`
    );
  }

  async listPosts(limit: number = 20, offset: number = 0): Promise<ApiResult<PostListResponse>> {
    return this.requestJson<PostListResponse>(
      http.RequestMethod.GET,
      `/api/v1/admin/posts?limit=${limit}&offset=${offset}`
    );
  }

  async createPost(payload: PostCreatePayload): Promise<ApiResult<PostItemResponse>> {
    return this.requestJson<PostItemResponse>(
      http.RequestMethod.POST,
      '/api/v1/admin/posts',
      JSON.stringify(payload)
    );
  }

  async patchPost(id: string, patch: PostPatchPayload): Promise<ApiResult<PostItemResponse>> {
    return this.requestJson<PostItemResponse>(
      http.RequestMethod.PATCH,
      `/api/v1/admin/posts/${encodeURIComponent(id)}`,
      JSON.stringify(patch)
    );
  }

  async deletePost(id: string): Promise<ApiResult<OkResponse>> {
    return this.requestJson<OkResponse>(
      http.RequestMethod.DELETE,
      `/api/v1/admin/posts/${encodeURIComponent(id)}`
    );
  }

  async listMoments(limit: number = 20, offset: number = 0): Promise<ApiResult<MomentListResponse>> {
    return this.requestJson<MomentListResponse>(
      http.RequestMethod.GET,
      `/api/v1/admin/moments?limit=${limit}&offset=${offset}`
    );
  }

  async createMoment(payload: MomentCreatePayload): Promise<ApiResult<MomentItemResponse>> {
    return this.requestJson<MomentItemResponse>(
      http.RequestMethod.POST,
      '/api/v1/admin/moments',
      JSON.stringify(payload)
    );
  }

  async patchMoment(id: string, patch: MomentPatchPayload): Promise<ApiResult<MomentItemResponse>> {
    return this.requestJson<MomentItemResponse>(
      http.RequestMethod.PATCH,
      `/api/v1/admin/moments/${encodeURIComponent(id)}`,
      JSON.stringify(patch)
    );
  }

  async deleteMoment(id: string): Promise<ApiResult<OkResponse>> {
    return this.requestJson<OkResponse>(
      http.RequestMethod.DELETE,
      `/api/v1/admin/moments/${encodeURIComponent(id)}`
    );
  }

  async listMediaCategories(): Promise<ApiResult<MediaCategoryListResponse>> {
    return this.requestJson<MediaCategoryListResponse>(
      http.RequestMethod.GET,
      '/api/v1/admin/media/categories'
    );
  }

  async listMedia(
    category: string,
    q: string,
    sort: string,
    limit: number = 30,
    offset: number = 0
  ): Promise<ApiResult<MediaListResponse>> {
    let query = `limit=${limit}&offset=${offset}&sort=${encodeURIComponent(sort)}`;
    if (category.trim().length > 0) {
      query += `&category=${encodeURIComponent(category.trim())}`;
    }
    if (q.trim().length > 0) {
      query += `&q=${encodeURIComponent(q.trim())}`;
    }
    return this.requestJson<MediaListResponse>(
      http.RequestMethod.GET,
      `/api/v1/admin/media?${query}`
    );
  }

  async uploadMedia(
    buffer: ArrayBuffer,
    filename: string,
    mime: string,
    categoryId?: string
  ): Promise<ApiResult<MediaItemResponse>> {
    const client = http.createHttp();
    const url = `${this.baseUrl}/api/v1/admin/media`;
    try {
      const formList: Array<http.MultiFormData> = [];
      const fileItem: http.MultiFormData = {
        name: 'file',
        contentType: mime,
        data: buffer,
        remoteFileName: filename
      };
      formList.push(fileItem);
      if (categoryId && categoryId.trim().length > 0 && categoryId !== 'uncategorized') {
        const catItem: http.MultiFormData = {
          name: 'categoryId',
          contentType: 'text/plain',
          data: categoryId.trim()
        };
        formList.push(catItem);
      }
      const response = await client.request(url, {
        method: http.RequestMethod.POST,
        header: this.buildHeaders('multipart/form-data', 'application/json'),
        multiFormDataList: formList,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 20000,
        readTimeout: 60000,
        usingCache: false
      });
      const code = response.responseCode;
      const text = typeof response.result === 'string' ? response.result : '';
      if (code >= 200 && code < 300) {
        const data = JSON.parse(text) as MediaItemResponse;
        const okRes: ApiResult<MediaItemResponse> = { ok: true, status: code, data: data };
        return okRes;
      }
      const errInfo = this.errorMessageFor(code, text);
      const failRes: ApiResult<MediaItemResponse> = {
        ok: false,
        status: code,
        error: errInfo.error,
        message: errInfo.message
      };
      return failRes;
    } catch (error) {
      const err = error as BusinessError;
      const failRes: ApiResult<MediaItemResponse> = {
        ok: false,
        status: 0,
        error: 'upload_network_error',
        message: err.message ? `上传失败：${err.message}` : '上传连接中断'
      };
      return failRes;
    } finally {
      client.destroy();
    }
  }

  async convertGifToWebp(buffer: ArrayBuffer, filename: string): Promise<ApiResult<ArrayBuffer>> {
    const client = http.createHttp();
    const url = `${this.baseUrl}/api/v1/admin/media/gif-webp`;
    try {
      const formList: Array<http.MultiFormData> = [
        {
          name: 'file',
          contentType: 'image/gif',
          data: buffer,
          remoteFileName: filename.length > 0 ? filename : 'image.gif'
        }
      ];
      const response = await client.request(url, {
        method: http.RequestMethod.POST,
        header: this.buildHeaders('multipart/form-data', 'image/webp'),
        multiFormDataList: formList,
        expectDataType: http.HttpDataType.ARRAY_BUFFER,
        connectTimeout: 20000,
        readTimeout: 45000,
        usingCache: false
      });
      const code = response.responseCode;
      if (code >= 200 && code < 300 && response.result instanceof ArrayBuffer) {
        const okRes: ApiResult<ArrayBuffer> = { ok: true, status: code, data: response.result };
        return okRes;
      }
      const failRes: ApiResult<ArrayBuffer> = {
        ok: false,
        status: code,
        error: code === 503 ? 'img2webp_not_configured' : `gif_convert_${code}`,
        message: code === 503 ? 'Worker 未配置 IMG2WEBP_TOKEN，暂不支持 GIF 转码' : `GIF 转码失败（HTTP ${code}）`
      };
      return failRes;
    } catch (error) {
      const err = error as BusinessError;
      const failRes: ApiResult<ArrayBuffer> = {
        ok: false,
        status: 0,
        error: 'gif_network_error',
        message: err.message ? `GIF 转码异常：${err.message}` : 'GIF 转码网络中断'
      };
      return failRes;
    } finally {
      client.destroy();
    }
  }

  async updateMediaMeta(id: string, patch: MediaPatchPayload): Promise<ApiResult<MediaItemResponse>> {
    return this.requestJson<MediaItemResponse>(
      http.RequestMethod.PATCH,
      `/api/v1/admin/media/${encodeURIComponent(id)}`,
      JSON.stringify(patch)
    );
  }

  async deleteMedia(id: string): Promise<ApiResult<OkResponse>> {
    return this.requestJson<OkResponse>(
      http.RequestMethod.DELETE,
      `/api/v1/admin/media/${encodeURIComponent(id)}`
    );
  }

  async syncBangumi(
    phase: BangumiSyncPhase,
    cursor?: string,
    limit?: number
  ): Promise<ApiResult<BangumiSyncResult>> {
    let query = `phase=${encodeURIComponent(phase)}`;
    if (cursor && cursor.trim().length > 0) {
      query += `&cursor=${encodeURIComponent(cursor.trim())}`;
    }
    if (limit && limit >= 1 && limit <= 20) {
      query += `&limit=${limit}`;
    }
    return this.requestJson<BangumiSyncResult>(
      http.RequestMethod.POST,
      `/api/v1/admin/bangumi/sync?${query}`,
      undefined,
      60000
    );
  }

  async listBangumi(type?: string, limit: number = 100, offset: number = 0): Promise<ApiResult<BangumiListResponse>> {
    let query = `limit=${limit}&offset=${offset}&sort=recent`;
    if (type && type.trim().length > 0) {
      query += `&type=${encodeURIComponent(type.trim())}`;
    }
    return this.requestJson<BangumiListResponse>(http.RequestMethod.GET, `/api/v1/bangumi?${query}`);
  }

  async getBangumiFeatured(): Promise<ApiResult<BangumiFeaturedResponse>> {
    return this.requestJson<BangumiFeaturedResponse>(http.RequestMethod.GET, '/api/v1/bangumi/featured');
  }

  async saveBangumiFeatured(payload: BangumiFeaturedPutPayload): Promise<ApiResult<BangumiFeaturedResponse>> {
    return this.requestJson<BangumiFeaturedResponse>(
      http.RequestMethod.PUT,
      '/api/v1/admin/bangumi/featured',
      JSON.stringify(payload)
    );
  }

  async getBangumiRanking(): Promise<ApiResult<BangumiRankingResponse>> {
    return this.requestJson<BangumiRankingResponse>(http.RequestMethod.GET, '/api/v1/bangumi/ranking');
  }

  async saveBangumiRanking(payload: BangumiRankingPutPayload): Promise<ApiResult<BangumiRankingResponse>> {
    return this.requestJson<BangumiRankingResponse>(
      http.RequestMethod.PUT,
      '/api/v1/admin/bangumi/ranking',
      JSON.stringify(payload)
    );
  }

  async getBangumiCategories(): Promise<ApiResult<BangumiCategoriesResponse>> {
    return this.requestJson<BangumiCategoriesResponse>(http.RequestMethod.GET, '/api/v1/bangumi/categories');
  }

  async saveBangumiCategories(categories: BangumiCategoryConfigItem[]): Promise<ApiResult<BangumiCategoriesResponse>> {
    const payload: BangumiCategoriesPutPayload = { categories: categories };
    return this.requestJson<BangumiCategoriesResponse>(
      http.RequestMethod.PUT,
      '/api/v1/admin/bangumi/categories',
      JSON.stringify(payload)
    );
  }
}

export const apiClient: ApiClient = new ApiClient();
