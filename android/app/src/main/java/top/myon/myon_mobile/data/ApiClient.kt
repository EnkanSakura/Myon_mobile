package top.myon.myon_mobile.data

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.SerializationStrategy
import kotlinx.serialization.json.Json
import kotlinx.serialization.serializer
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.MultipartBody
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import top.myon.myon_mobile.model.*
import java.net.URLEncoder
import java.util.concurrent.TimeUnit

class ApiClient(
    baseClient: OkHttpClient = OkHttpClient.Builder()
        .connectTimeout(15, TimeUnit.SECONDS)
        .readTimeout(30, TimeUnit.SECONDS)
        .writeTimeout(30, TimeUnit.SECONDS)
        .followRedirects(false)
        .build()
) {
    private val httpClient: OkHttpClient = baseClient

    private val json: Json = Json {
        ignoreUnknownKeys = true
        isLenient = true
        explicitNulls = true
        encodeDefaults = false
    }

    private val jsonWithDefaults: Json = Json {
        ignoreUnknownKeys = true
        isLenient = true
        explicitNulls = true
        encodeDefaults = true
    }

    @Volatile
    private var baseUrl: String = DEFAULT_BASE_URL

    @Volatile
    private var authMode: AuthMode = AuthMode.SERVICE_TOKEN

    @Volatile
    private var creds: AuthCredentials = AuthCredentials()

    fun configure(baseUrl: String, authMode: AuthMode, creds: AuthCredentials) {
        var cleaned = baseUrl.trim()
        if (cleaned.isEmpty()) cleaned = DEFAULT_BASE_URL
        while (cleaned.endsWith("/")) {
            cleaned = cleaned.dropLast(1)
        }
        this.baseUrl = cleaned
        this.authMode = authMode
        this.creds = creds
    }

    fun hasCredentials(): Boolean {
        return when (authMode) {
            AuthMode.SERVICE_TOKEN -> creds.clientId.trim().isNotEmpty() && creds.clientSecret.trim().isNotEmpty()
            AuthMode.ADMIN_TOKEN -> creds.adminToken.trim().isNotEmpty()
        }
    }

    fun getBaseUrl(): String = baseUrl

    fun mediaUrl(key: String, size: Int? = null, quality: Int? = null): String {
        val cleanKey = if (key.startsWith("/")) key.substring(1) else key
        return if (size != null && size > 0) {
            val q = if (quality != null && quality > 0) quality else 70
            "$baseUrl/media/$cleanKey?size=$size&q=$q"
        } else {
            "$baseUrl/media/$cleanKey"
        }
    }

    private fun Request.Builder.applyHeaders(accept: String = "application/json"): Request.Builder {
        header("Accept", accept)
        if (authMode == AuthMode.SERVICE_TOKEN) {
            val id = creds.clientId.trim()
            val secret = creds.clientSecret.trim()
            if (id.isNotEmpty()) header("CF-Access-Client-Id", id)
            if (secret.isNotEmpty()) header("CF-Access-Client-Secret", secret)
        } else {
            val token = creds.adminToken.trim()
            if (token.isNotEmpty()) header("x-admin-token", token)
        }
        return this
    }

    private fun encodeParam(value: String): String = URLEncoder.encode(value, "UTF-8")

    internal fun translateBangumiReason(reason: String): String = when {
        reason == "bgm_401" -> "Bangumi 令牌无效或已过期（bgm_401），请更新 BANGUMI_ACCESS_TOKEN"
        reason == "bgm_403" -> "访问被 Bangumi 上游拒绝（bgm_403）"
        reason == "bgm_404" -> "Bangumi 用户名不存在（bgm_404），请检查 BANGUMI_USERNAME"
        reason == "bgm_429" -> "Bangumi 触发限流（bgm_429），请稍后重试"
        reason == "fetch_timeout" -> "Worker 请求 api.bgm.tv 超时（fetch_timeout）"
        reason == "fetch_failed" -> "Worker 连接 api.bgm.tv 失败（fetch_failed）"
        reason == "bgm_invalid_payload" -> "Bangumi 返回数据格式异常（bgm_invalid_payload）"
        reason.startsWith("bgm_5") -> "Bangumi 上游服务暂不可用（$reason）"
        else -> "同步失败（$reason）"
    }

    internal fun errorMessageFor(status: Int, bodyText: String): ApiErrorBody {
        val parsed = runCatching {
            json.decodeFromString<ApiErrorBody>(bodyText)
        }.getOrElse {
            ApiErrorBody(error = if (status == 302) "access_redirect" else "http_$status")
        }
        val msg = when {
            !parsed.message.isNullOrBlank() -> parsed.message
            !parsed.reason.isNullOrBlank() -> translateBangumiReason(parsed.reason)
            status == 401 || status == 302 || status == 403 -> "鉴权失败或凭据无效，请检查 Service Token 或 ADMIN_TOKEN"
            status == 503 -> "服务端未配置后台鉴权或外部转换服务"
            status == 409 -> "存在重复标识（slug 或编号冲突）"
            status == 413 -> "文件体积超出限制（上限 8MB）"
            status >= 500 -> "服务端错误（HTTP $status）"
            else -> "请求失败（HTTP $status）"
        }
        return parsed.copy(message = msg)
    }

    private suspend inline fun <reified T> requestJson(
        method: String,
        path: String,
        bodyJson: String? = null,
        readTimeoutSec: Long = 30L
    ): ApiResult<T> = withContext(Dispatchers.IO) {
        val url = "$baseUrl$path"
        try {
            val client = if (readTimeoutSec == 30L) {
                httpClient
            } else {
                httpClient.newBuilder().readTimeout(readTimeoutSec, TimeUnit.SECONDS).build()
            }
            val requestBody = bodyJson?.toRequestBody("application/json; charset=utf-8".toMediaType())
                ?: if (method == "POST" || method == "PUT" || method == "PATCH") {
                    ByteArray(0).toRequestBody(null)
                } else {
                    null
                }
            val request = Request.Builder()
                .url(url)
                .applyHeaders("application/json")
                .method(method, requestBody)
                .build()

            client.newCall(request).execute().use { response ->
                val code = response.code
                val text = response.body?.string().orEmpty()
                if (code in 200..299) {
                    if (text.isBlank()) {
                        return@withContext ApiResult(ok = true, status = code)
                    }
                    val data = json.decodeFromString<T>(text)
                    return@withContext ApiResult(ok = true, status = code, data = data)
                }
                val errInfo = errorMessageFor(code, text)
                ApiResult(
                    ok = false,
                    status = code,
                    error = errInfo.error,
                    reason = errInfo.reason,
                    message = errInfo.message
                )
            }
        } catch (err: Exception) {
            val detail = err.message?.takeIf { it.isNotBlank() }
            ApiResult(
                ok = false,
                status = 0,
                error = "network_error",
                message = if (detail != null) "网络异常：$detail" else "无法连接站点，请检查网络与服务地址"
            )
        }
    }

    private fun <T> encodePayload(serializer: SerializationStrategy<T>, value: T, includeDefaults: Boolean = false): String {
        return (if (includeDefaults) jsonWithDefaults else json).encodeToString(serializer, value)
    }

    suspend fun healthCheck(): ApiResult<HealthResponse> =
        requestJson("GET", "/api/health")

    suspend fun getStats(): ApiResult<SiteStats> =
        requestJson("GET", "/api/v1/stats")

    suspend fun getTraffic(): ApiResult<TrafficSummary> =
        requestJson("GET", "/api/v1/admin/traffic")

    suspend fun getAdminSettings(): ApiResult<AdminSettingsResponse> =
        requestJson("GET", "/api/v1/admin/settings")

    suspend fun setMaintenance(enabled: Boolean): ApiResult<AdminSettingsResponse> =
        requestJson(
            "PUT",
            "/api/v1/admin/settings",
            encodePayload(MaintenancePatchPayload.serializer(), MaintenancePatchPayload(if (enabled) "true" else "false"), true)
        )

    suspend fun updateAdminSettings(patch: SiteSettingsPatchPayload): ApiResult<AdminSettingsResponse> =
        requestJson("PUT", "/api/v1/admin/settings", encodePayload(SiteSettingsPatchPayload.serializer(), patch))

    suspend fun getAbout(): ApiResult<AboutResponse> =
        requestJson("GET", "/api/v1/about")

    suspend fun updateAbout(markdown: String): ApiResult<AboutItemResponse> =
        requestJson(
            "PUT",
            "/api/v1/admin/about",
            encodePayload(AboutPutPayload.serializer(), AboutPutPayload(markdown), true)
        )

    suspend fun listGallery(limit: Int = 50, offset: Int = 0): ApiResult<GalleryListResponse> =
        requestJson("GET", "/api/v1/admin/gallery?limit=$limit&offset=$offset")

    suspend fun createGallery(payload: GalleryCreatePayload): ApiResult<GalleryItemResponse> =
        requestJson("POST", "/api/v1/admin/gallery", encodePayload(GalleryCreatePayload.serializer(), payload, true))

    suspend fun patchGallery(id: String, patch: GalleryPatchPayload): ApiResult<GalleryItemResponse> =
        requestJson("PATCH", "/api/v1/admin/gallery/${encodeParam(id)}", encodePayload(GalleryPatchPayload.serializer(), patch))

    suspend fun deleteGallery(id: String): ApiResult<OkResponse> =
        requestJson("DELETE", "/api/v1/admin/gallery/${encodeParam(id)}")

    suspend fun listTools(): ApiResult<ToolListResponse> =
        requestJson("GET", "/api/v1/admin/tools")

    suspend fun createTool(payload: ToolCreatePayload): ApiResult<ToolItemResponse> =
        requestJson("POST", "/api/v1/admin/tools", encodePayload(ToolCreatePayload.serializer(), payload, true))

    suspend fun patchTool(id: String, patch: ToolPatchPayload): ApiResult<ToolItemResponse> =
        requestJson("PATCH", "/api/v1/admin/tools/${encodeParam(id)}", encodePayload(ToolPatchPayload.serializer(), patch))

    suspend fun deleteTool(id: String): ApiResult<OkResponse> =
        requestJson("DELETE", "/api/v1/admin/tools/${encodeParam(id)}")

    suspend fun listPosts(limit: Int = 20, offset: Int = 0): ApiResult<PostListResponse> =
        requestJson("GET", "/api/v1/admin/posts?limit=$limit&offset=$offset")

    suspend fun createPost(payload: PostCreatePayload): ApiResult<PostItemResponse> =
        requestJson("POST", "/api/v1/admin/posts", encodePayload(PostCreatePayload.serializer(), payload, true))

    suspend fun patchPost(id: String, patch: PostPatchPayload): ApiResult<PostItemResponse> =
        requestJson("PATCH", "/api/v1/admin/posts/${encodeParam(id)}", encodePayload(PostPatchPayload.serializer(), patch))

    suspend fun deletePost(id: String): ApiResult<OkResponse> =
        requestJson("DELETE", "/api/v1/admin/posts/${encodeParam(id)}")

    suspend fun listMoments(limit: Int = 20, offset: Int = 0): ApiResult<MomentListResponse> =
        requestJson("GET", "/api/v1/admin/moments?limit=$limit&offset=$offset")

    suspend fun createMoment(payload: MomentCreatePayload): ApiResult<MomentItemResponse> =
        requestJson("POST", "/api/v1/admin/moments", encodePayload(MomentCreatePayload.serializer(), payload, true))

    suspend fun patchMoment(id: String, patch: MomentPatchPayload): ApiResult<MomentItemResponse> =
        requestJson("PATCH", "/api/v1/admin/moments/${encodeParam(id)}", encodePayload(MomentPatchPayload.serializer(), patch))

    suspend fun deleteMoment(id: String): ApiResult<OkResponse> =
        requestJson("DELETE", "/api/v1/admin/moments/${encodeParam(id)}")

    suspend fun listMediaCategories(): ApiResult<MediaCategoryListResponse> =
        requestJson("GET", "/api/v1/admin/media/categories")

    suspend fun listMedia(
        category: String,
        q: String = "",
        sort: String = "added",
        limit: Int = 30,
        offset: Int = 0
    ): ApiResult<MediaListResponse> {
        val sb = StringBuilder("limit=$limit&offset=$offset&sort=${encodeParam(sort)}")
        if (category.trim().isNotEmpty()) sb.append("&category=${encodeParam(category.trim())}")
        if (q.trim().isNotEmpty()) sb.append("&q=${encodeParam(q.trim())}")
        return requestJson("GET", "/api/v1/admin/media?$sb")
    }

    suspend fun uploadMedia(
        bytes: ByteArray,
        filename: String,
        mime: String,
        categoryId: String? = null
    ): ApiResult<MediaItemResponse> = withContext(Dispatchers.IO) {
        val url = "$baseUrl/api/v1/admin/media"
        try {
            val client = httpClient.newBuilder()
                .connectTimeout(20, TimeUnit.SECONDS)
                .readTimeout(60, TimeUnit.SECONDS)
                .writeTimeout(60, TimeUnit.SECONDS)
                .build()
            val bodyBuilder = MultipartBody.Builder()
                .setType(MultipartBody.FORM)
                .addFormDataPart(
                    "file",
                    filename.ifBlank { "image.webp" },
                    bytes.toRequestBody(mime.toMediaType())
                )
            val cleanCat = categoryId?.trim().orEmpty()
            if (cleanCat.isNotEmpty() && cleanCat != MEDIA_UNCATEGORIZED_ID) {
                bodyBuilder.addFormDataPart("categoryId", cleanCat)
            }
            val request = Request.Builder()
                .url(url)
                .applyHeaders("application/json")
                .post(bodyBuilder.build())
                .build()
            client.newCall(request).execute().use { response ->
                val code = response.code
                val text = response.body?.string().orEmpty()
                if (code in 200..299) {
                    val data = json.decodeFromString<MediaItemResponse>(text)
                    return@withContext ApiResult(ok = true, status = code, data = data)
                }
                val errInfo = errorMessageFor(code, text)
                ApiResult(ok = false, status = code, error = errInfo.error, message = errInfo.message)
            }
        } catch (err: Exception) {
            val detail = err.message?.takeIf { it.isNotBlank() }
            ApiResult(
                ok = false,
                status = 0,
                error = "upload_network_error",
                message = if (detail != null) "上传失败：$detail" else "上传连接中断"
            )
        }
    }

    suspend fun convertGifToWebp(bytes: ByteArray, filename: String): ApiResult<ByteArray> = withContext(Dispatchers.IO) {
        val url = "$baseUrl/api/v1/admin/media/gif-webp"
        try {
            val client = httpClient.newBuilder()
                .connectTimeout(20, TimeUnit.SECONDS)
                .readTimeout(45, TimeUnit.SECONDS)
                .writeTimeout(45, TimeUnit.SECONDS)
                .build()
            val multipart = MultipartBody.Builder()
                .setType(MultipartBody.FORM)
                .addFormDataPart(
                    "file",
                    filename.ifBlank { "image.gif" },
                    bytes.toRequestBody("image/gif".toMediaType())
                )
                .build()
            val request = Request.Builder()
                .url(url)
                .applyHeaders("image/webp")
                .post(multipart)
                .build()
            client.newCall(request).execute().use { response ->
                val code = response.code
                val outBytes = response.body?.bytes()
                if (code in 200..299 && outBytes != null && outBytes.isNotEmpty()) {
                    return@withContext ApiResult(ok = true, status = code, data = outBytes)
                }
                ApiResult(
                    ok = false,
                    status = code,
                    error = if (code == 503) "img2webp_not_configured" else "gif_convert_$code",
                    message = if (code == 503) "Worker 未配置 IMG2WEBP_TOKEN，暂不支持 GIF 转码" else "GIF 转码失败（HTTP $code）"
                )
            }
        } catch (err: Exception) {
            val detail = err.message?.takeIf { it.isNotBlank() }
            ApiResult(
                ok = false,
                status = 0,
                error = "gif_network_error",
                message = if (detail != null) "GIF 转码异常：$detail" else "GIF 转码网络中断"
            )
        }
    }

    suspend fun updateMediaMeta(id: String, patch: MediaPatchPayload): ApiResult<MediaItemResponse> =
        requestJson(
            "PATCH",
            "/api/v1/admin/media/${encodeParam(id)}",
            encodePayload(MediaPatchPayload.serializer(), patch, includeDefaults = true)
        )

    suspend fun deleteMedia(id: String): ApiResult<OkResponse> =
        requestJson("DELETE", "/api/v1/admin/media/${encodeParam(id)}")

    suspend fun syncBangumi(
        phase: BangumiSyncPhase,
        cursor: String? = null,
        limit: Int? = null
    ): ApiResult<BangumiSyncResult> {
        val sb = StringBuilder("phase=${encodeParam(phase.wire)}")
        if (!cursor.isNullOrBlank()) sb.append("&cursor=${encodeParam(cursor.trim())}")
        if (limit != null && limit in 1..20) sb.append("&limit=$limit")
        return requestJson("POST", "/api/v1/admin/bangumi/sync?$sb", readTimeoutSec = 60L)
    }

    suspend fun listBangumi(type: String? = null, limit: Int = 100, offset: Int = 0): ApiResult<BangumiListResponse> {
        val sb = StringBuilder("limit=$limit&offset=$offset&sort=recent")
        if (!type.isNullOrBlank()) sb.append("&type=${encodeParam(type.trim())}")
        return requestJson("GET", "/api/v1/bangumi?$sb")
    }

    suspend fun getBangumiFeatured(): ApiResult<BangumiFeaturedResponse> =
        requestJson("GET", "/api/v1/bangumi/featured")

    suspend fun saveBangumiFeatured(payload: BangumiFeaturedPutPayload): ApiResult<BangumiFeaturedResponse> =
        requestJson("PUT", "/api/v1/admin/bangumi/featured", encodePayload(BangumiFeaturedPutPayload.serializer(), payload, true))

    suspend fun getBangumiRanking(): ApiResult<BangumiRankingResponse> =
        requestJson("GET", "/api/v1/bangumi/ranking")

    suspend fun saveBangumiRanking(payload: BangumiRankingPutPayload): ApiResult<BangumiRankingResponse> =
        requestJson("PUT", "/api/v1/admin/bangumi/ranking", encodePayload(BangumiRankingPutPayload.serializer(), payload, true))

    suspend fun getBangumiCategories(): ApiResult<BangumiCategoriesResponse> =
        requestJson("GET", "/api/v1/bangumi/categories")

    suspend fun saveBangumiCategories(categories: List<BangumiCategoryConfigItem>): ApiResult<BangumiCategoriesResponse> =
        requestJson(
            "PUT",
            "/api/v1/admin/bangumi/categories",
            encodePayload(BangumiCategoriesPutPayload.serializer(), BangumiCategoriesPutPayload(categories), true)
        )
}
