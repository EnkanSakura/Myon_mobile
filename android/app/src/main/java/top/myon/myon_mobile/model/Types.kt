package top.myon.myon_mobile.model

import kotlinx.serialization.Serializable

enum class ThemeMode(val wire: String) {
    SYSTEM("system"),
    LIGHT("light"),
    DARK("dark");

    companion object {
        fun fromWire(raw: String?): ThemeMode = when (raw) {
            "light" -> LIGHT
            "dark" -> DARK
            else -> SYSTEM
        }
    }
}

enum class AuthMode(val wire: String) {
    SERVICE_TOKEN("service_token"),
    ADMIN_TOKEN("admin_token");

    companion object {
        fun fromWire(raw: String?): AuthMode = when (raw) {
            "admin_token" -> ADMIN_TOKEN
            else -> SERVICE_TOKEN
        }
    }
}

enum class TopTabKey(val route: String, val label: String) {
    OVERVIEW("overview", "总览"),
    MOMENTS("moments", "动态"),
    ARTICLES("articles", "内容"),
    BANGUMI("bangumi", "追番"),
    MORE("more", "更多"),
    SETTINGS("settings", "设置");
}

enum class PostStatus(val wire: String, val label: String) {
    DRAFT("draft", "草稿"),
    PUBLISHED("published", "已发布"),
    ARCHIVED("archived", "归档");

    companion object {
        fun fromWire(raw: String?): PostStatus = when (raw) {
            "published" -> PUBLISHED
            "archived" -> ARCHIVED
            else -> DRAFT
        }
    }
}

enum class MomentVisibility(val wire: String, val label: String) {
    PUBLIC("public", "公开"),
    PRIVATE("private", "私密");

    companion object {
        fun fromWire(raw: String?): MomentVisibility = when (raw) {
            "private" -> PRIVATE
            else -> PUBLIC
        }
    }
}

enum class BangumiSyncPhase(val wire: String) {
    FULL("full"),
    COLLECTIONS("collections"),
    METADATA("metadata")
}

data class AppSettings(
    val themeMode: ThemeMode = ThemeMode.SYSTEM,
    val autoHideNav: Boolean = true,
    val baseUrl: String = DEFAULT_BASE_URL,
    val authMode: AuthMode = AuthMode.SERVICE_TOKEN,
    val accentHex: String = DEFAULT_THEME_COLOR
)

data class AccentPreset(
    val name: String,
    val hex: String
)

data class AuthCredentials(
    val clientId: String = "",
    val clientSecret: String = "",
    val adminToken: String = ""
)

data class ApiResult<T>(
    val ok: Boolean,
    val status: Int,
    val data: T? = null,
    val error: String? = null,
    val reason: String? = null,
    val message: String? = null
)

@Serializable
data class HealthResponse(
    val ok: Boolean = false,
    val service: String = "",
    val apiVersion: Int = 1,
    val environment: String = "",
    val time: String = ""
)

@Serializable
data class CategoryCountItem(
    val name: String = "",
    val count: Int = 0
)

@Serializable
data class BangumiTypeCount(
    val total: Int = 0,
    val watching: Int = 0
)

@Serializable
data class BangumiByTypeStats(
    val anime: BangumiTypeCount = BangumiTypeCount(),
    val book: BangumiTypeCount = BangumiTypeCount(),
    val music: BangumiTypeCount = BangumiTypeCount(),
    val game: BangumiTypeCount = BangumiTypeCount(),
    val real: BangumiTypeCount = BangumiTypeCount()
)

@Serializable
data class PostsStats(
    val published: Int = 0,
    val draft: Int = 0,
    val words: Int = 0
)

@Serializable
data class MomentsStats(
    val total: Int = 0
)

@Serializable
data class GalleryStats(
    val total: Int = 0,
    val displayed: Int = 0,
    val categories: List<CategoryCountItem> = emptyList()
)

@Serializable
data class BangumiStats(
    val total: Int = 0,
    val watching: Int = 0,
    val byType: BangumiByTypeStats = BangumiByTypeStats()
)

@Serializable
data class MediaStats(
    val total: Int = 0
)

@Serializable
data class ToolsStats(
    val total: Int = 0,
    val enabled: Int = 0
)

@Serializable
data class CategoriesStats(
    val posts: List<CategoryCountItem> = emptyList(),
    val moments: List<CategoryCountItem> = emptyList()
)

@Serializable
data class SiteStats(
    val lastUpdated: String? = null,
    val posts: PostsStats = PostsStats(),
    val moments: MomentsStats = MomentsStats(),
    val gallery: GalleryStats = GalleryStats(),
    val bangumi: BangumiStats = BangumiStats(),
    val media: MediaStats = MediaStats(),
    val tools: ToolsStats = ToolsStats(),
    val categories: CategoriesStats = CategoriesStats()
)

@Serializable
data class TrafficDay(
    val date: String = "",
    val pv: Int = 0,
    val uv: Int = 0
)

@Serializable
data class TrafficTotals(
    val pv: Int = 0,
    val uv: Int = 0
)

@Serializable
data class TrafficSummary(
    val days: List<TrafficDay> = emptyList(),
    val today: TrafficDay? = null,
    val totals: TrafficTotals? = null
)

@Serializable
data class SiteSettingsMap(
    val site_name: String = "",
    val site_subtitle: String = "",
    val site_description: String = "",
    val site_author: String = "",
    val theme_color: String = DEFAULT_THEME_COLOR,
    val footer_tech: String = "",
    val footer_icp: String = "",
    val footer_rss: String = "",
    val footer_email: String = "",
    val home_links: String = "[]",
    val home_cover_image: String = "",
    val home_p2_figure_a: String = "",
    val home_p2_figure_b: String = "",
    val home_afterword_body: String = "",
    val home_afterword_sign: String = "",
    val home_afterword_next: String = "",
    val maintenance_enabled: String = "false",
    val bangumi_categories: String = ""
)

@Serializable
data class AdminSettingsResponse(
    val settings: SiteSettingsMap = SiteSettingsMap()
)

@Serializable
data class PostItem(
    val id: String = "",
    val slug: String = "",
    val title: String = "",
    val excerpt: String = "",
    val bodyMd: String = "",
    val status: String = "draft",
    val category: String = "",
    val coverKey: String? = null,
    val readingMinutes: Int = 0,
    val publishedAt: String? = null,
    val updatedAt: String = "",
    val createdAt: String = ""
)

@Serializable
data class PostListResponse(
    val items: List<PostItem> = emptyList(),
    val total: Int = 0,
    val limit: Int = 20,
    val offset: Int = 0
)

@Serializable
data class PostItemResponse(
    val item: PostItem = PostItem()
)

@Serializable
data class PostCreatePayload(
    val slug: String,
    val title: String,
    val excerpt: String,
    val bodyMd: String,
    val status: String,
    val category: String,
    val coverKey: String? = null
)

@Serializable
data class PostPatchPayload(
    val slug: String? = null,
    val title: String? = null,
    val excerpt: String? = null,
    val bodyMd: String? = null,
    val status: String? = null,
    val category: String? = null,
    val coverKey: String? = null
)

@Serializable
data class MomentMediaEntry(
    val key: String = "",
    val size: String? = null
)

@Serializable
data class MomentItem(
    val id: String = "",
    val body: String = "",
    val category: String = "",
    val visibility: String = "public",
    val pinned: Boolean = false,
    val mediaKey: String? = null,
    val mediaSize: String? = null,
    val media: List<MomentMediaEntry> = emptyList(),
    val createdAt: String = ""
)

@Serializable
data class MomentListResponse(
    val items: List<MomentItem> = emptyList(),
    val total: Int = 0,
    val limit: Int = 20,
    val offset: Int = 0
)

@Serializable
data class MomentItemResponse(
    val item: MomentItem = MomentItem()
)

@Serializable
data class MomentCreatePayload(
    val body: String,
    val category: String,
    val visibility: String,
    val pinned: Boolean,
    val media: List<MomentMediaEntry>? = null
)

@Serializable
data class MomentPatchPayload(
    val body: String? = null,
    val category: String? = null,
    val visibility: String? = null,
    val pinned: Boolean? = null,
    val media: List<MomentMediaEntry>? = null
)

@Serializable
data class MediaCategory(
    val id: String = "",
    val name: String = "",
    val position: Int = 0,
    val count: Int? = null
)

@Serializable
data class MediaCategoryListResponse(
    val items: List<MediaCategory> = emptyList()
)

@Serializable
data class MediaItem(
    val id: String = "",
    val key: String = "",
    val filename: String = "",
    val mime: String = "",
    val size: Long = 0,
    val width: Int? = null,
    val height: Int? = null,
    val createdAt: String = "",
    val categoryId: String? = null,
    val categoryName: String? = null,
    val aliases: List<String> = emptyList()
)

@Serializable
data class MediaListResponse(
    val items: List<MediaItem> = emptyList(),
    val total: Int = 0,
    val limit: Int = 30,
    val offset: Int = 0,
    val categories: List<MediaCategory> = emptyList(),
    val uncategorizedCount: Int = 0
)

@Serializable
data class MediaItemResponse(
    val item: MediaItem = MediaItem()
)

@Serializable
data class MediaPatchPayload(
    val categoryId: String? = null,
    val aliases: List<String>? = null
)

@Serializable
data class BangumiSyncResult(
    val ok: Boolean = false,
    val synced: Int = 0,
    val reason: String? = null,
    val metadataTotal: Int? = null,
    val metadataEnriched: Int? = null,
    val metadataProcessed: Int? = null,
    val metadataRemaining: Int? = null,
    val nextCursor: String? = null,
    val rateLimited: Boolean? = null
)

data class SyncLogEntry(
    val id: String,
    val title: String,
    val detail: String,
    val timeText: String,
    val isError: Boolean
)

@Serializable
data class OkResponse(
    val ok: Boolean = false
)

@Serializable
data class ApiErrorBody(
    val error: String? = null,
    val reason: String? = null,
    val message: String? = null
)

@Serializable
data class MaintenancePatchPayload(
    val maintenance_enabled: String
)

@Serializable
data class SiteSettingsPatchPayload(
    val site_name: String? = null,
    val site_subtitle: String? = null,
    val site_description: String? = null,
    val site_author: String? = null,
    val theme_color: String? = null,
    val footer_tech: String? = null,
    val footer_icp: String? = null,
    val footer_rss: String? = null,
    val footer_email: String? = null,
    val home_links: String? = null,
    val home_cover_image: String? = null,
    val home_p2_figure_a: String? = null,
    val home_p2_figure_b: String? = null,
    val home_afterword_body: String? = null,
    val home_afterword_sign: String? = null,
    val home_afterword_next: String? = null,
    val maintenance_enabled: String? = null,
    val bangumi_categories: String? = null
)

@Serializable
data class GalleryItem(
    val id: String = "",
    val no: String = "",
    val name: String = "",
    val category: String = "",
    val era: String? = null,
    val note: String? = null,
    val mediaKey: String? = null,
    val mediaSize: String? = null,
    val displayed: Boolean = false,
    val position: Int = 0,
    val createdAt: String = ""
)

@Serializable
data class GalleryListResponse(
    val items: List<GalleryItem> = emptyList(),
    val total: Int = 0,
    val limit: Int = 50,
    val offset: Int = 0
)

@Serializable
data class GalleryItemResponse(
    val item: GalleryItem = GalleryItem()
)

@Serializable
data class GalleryCreatePayload(
    val no: String,
    val name: String,
    val category: String,
    val era: String? = null,
    val note: String? = null,
    val mediaKey: String? = null,
    val displayed: Boolean,
    val position: Int
)

@Serializable
data class GalleryPatchPayload(
    val no: String? = null,
    val name: String? = null,
    val category: String? = null,
    val era: String? = null,
    val note: String? = null,
    val mediaKey: String? = null,
    val displayed: Boolean? = null,
    val position: Int? = null
)

@Serializable
data class ToolItem(
    val id: String = "",
    val slug: String = "",
    val toolKey: String? = null,
    val name: String = "",
    val description: String = "",
    val kind: String = "",
    val keywords: String = "",
    val href: String? = null,
    val enabled: Boolean = false,
    val position: Int = 0,
    val createdAt: String = "",
    val updatedAt: String = ""
)

@Serializable
data class ToolListResponse(
    val items: List<ToolItem> = emptyList(),
    val total: Int = 0
)

@Serializable
data class ToolItemResponse(
    val item: ToolItem = ToolItem()
)

@Serializable
data class ToolCreatePayload(
    val slug: String,
    val name: String,
    val description: String,
    val kind: String,
    val keywords: String,
    val toolKey: String? = null,
    val href: String? = null,
    val enabled: Boolean,
    val position: Int
)

@Serializable
data class ToolPatchPayload(
    val slug: String? = null,
    val name: String? = null,
    val description: String? = null,
    val kind: String? = null,
    val keywords: String? = null,
    val toolKey: String? = null,
    val href: String? = null,
    val enabled: Boolean? = null,
    val position: Int? = null
)

@Serializable
data class AboutResponse(
    val key: String = "",
    val markdown: String = "",
    val html: String = "",
    val updatedAt: String? = null
)

@Serializable
data class AboutItemResponse(
    val item: AboutResponse = AboutResponse()
)

@Serializable
data class AboutPutPayload(
    val markdown: String
)

enum class DraftStatus {
    PENDING,
    UPLOADING,
    DONE,
    ERROR
}

data class MediaPickerDraft(
    val id: String,
    val uriString: String,
    val displayName: String,
    val uploadedKey: String = "",
    val status: DraftStatus = DraftStatus.PENDING,
    val progressText: String = "",
    val errorText: String = ""
)

data class MediaUploadResult(
    val bytes: ByteArray,
    val filename: String,
    val mime: String,
    val sizeBytes: Int
)

@Serializable
data class BangumiShow(
    val id: String = "",
    val subjectType: String = "anime",
    val bangumiId: Int? = null,
    val title: String = "",
    val originalTitle: String? = null,
    val nameCn: String? = null,
    val aliases: List<String> = emptyList(),
    val author: String? = null,
    val publisher: String? = null,
    val studio: String? = null,
    val metaSyncedAt: String? = null,
    val status: String = "collect",
    val totalEps: Int = 0,
    val watchedEps: Int = 0,
    val score: Double? = null,
    val comment: String? = null,
    val coverSource: String? = null,
    val nextAirAt: String? = null,
    val coverKey: String? = null,
    val updatedAt: String = ""
)

@Serializable
data class BangumiListResponse(
    val items: List<BangumiShow> = emptyList(),
    val total: Int = 0,
    val limit: Int = 100,
    val offset: Int = 0
)

@Serializable
data class BangumiCategoryConfigItem(
    val type: String = "anime",
    val visible: Boolean = true
)

@Serializable
data class BangumiCategoriesResponse(
    val categories: List<BangumiCategoryConfigItem> = emptyList()
)

@Serializable
data class BangumiCategoriesPutPayload(
    val categories: List<BangumiCategoryConfigItem>
)

@Serializable
data class BangumiFeaturedByType(
    val anime: List<BangumiShow> = emptyList(),
    val book: List<BangumiShow> = emptyList(),
    val music: List<BangumiShow> = emptyList(),
    val game: List<BangumiShow> = emptyList(),
    val real: List<BangumiShow> = emptyList()
)

@Serializable
data class BangumiFeaturedResponse(
    val overview: List<BangumiShow> = emptyList(),
    val byType: BangumiFeaturedByType = BangumiFeaturedByType()
)

@Serializable
data class BangumiFeaturedIdsByType(
    val anime: List<String>,
    val book: List<String>,
    val music: List<String>,
    val game: List<String>,
    val real: List<String>
)

@Serializable
data class BangumiFeaturedPutPayload(
    val overview: List<String>,
    val byType: BangumiFeaturedIdsByType
)

@Serializable
data class BangumiRankTier(
    val id: String = "",
    val name: String = "",
    val position: Int = 0
)

@Serializable
data class BangumiRankTierGroup(
    val tier: BangumiRankTier = BangumiRankTier(),
    val items: List<BangumiShow> = emptyList(),
    val boundaryItems: List<BangumiShow> = emptyList()
)

@Serializable
data class BangumiRankingByType(
    val anime: List<BangumiRankTierGroup> = emptyList(),
    val book: List<BangumiRankTierGroup> = emptyList(),
    val music: List<BangumiRankTierGroup> = emptyList(),
    val game: List<BangumiRankTierGroup> = emptyList(),
    val real: List<BangumiRankTierGroup> = emptyList()
)

@Serializable
data class BangumiRankingResponse(
    val tiers: List<BangumiRankTier> = emptyList(),
    val byType: BangumiRankingByType = BangumiRankingByType()
)

@Serializable
data class BangumiRankTierInput(
    val id: String,
    val name: String
)

@Serializable
data class BangumiRankCategoryEntry(
    val tierId: String,
    val showIds: List<String>,
    val boundaryShowIds: List<String>
)

@Serializable
data class BangumiRankingInputByType(
    val anime: List<BangumiRankCategoryEntry>,
    val book: List<BangumiRankCategoryEntry>,
    val music: List<BangumiRankCategoryEntry>,
    val game: List<BangumiRankCategoryEntry>,
    val real: List<BangumiRankCategoryEntry>
)

@Serializable
data class BangumiRankingPutPayload(
    val tiers: List<BangumiRankTierInput>,
    val byType: BangumiRankingInputByType
)

const val DEFAULT_BASE_URL: String = "https://myon.top"
const val DEFAULT_THEME_COLOR: String = "#EC88C2"

val APP_ACCENT_PRESETS: List<AccentPreset> = listOf(
    AccentPreset("樱粉", "#EC88C2"),
    AccentPreset("雾蓝", "#5B9BD5"),
    AccentPreset("青提", "#48B88C"),
    AccentPreset("琥珀", "#E59A4B"),
    AccentPreset("鸢尾", "#9278E6"),
    AccentPreset("绯红", "#E06C75")
)

const val BANGUMI_FEATURED_MAX: Int = 6
const val MEDIA_MAX_BYTES: Int = 8 * 1024 * 1024
const val MEDIA_MAX_EDGE: Int = 2560
const val MEDIA_WEBP_QUALITY: Int = 85
const val MOMENT_MEDIA_MAX: Int = 9
const val MEDIA_UNCATEGORIZED_ID: String = "uncategorized"
const val MEDIA_ALIAS_MAX_COUNT: Int = 8
const val MEDIA_ALIAS_MAX_LENGTH: Int = 30
