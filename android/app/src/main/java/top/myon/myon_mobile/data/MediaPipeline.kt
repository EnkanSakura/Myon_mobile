package top.myon.myon_mobile.data

import android.content.Context
import android.graphics.Bitmap
import android.graphics.ImageDecoder
import android.net.Uri
import android.provider.OpenableColumns
import coil3.SingletonImageLoader
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import top.myon.myon_mobile.model.MEDIA_MAX_BYTES
import top.myon.myon_mobile.model.MEDIA_MAX_EDGE
import top.myon.myon_mobile.model.MEDIA_WEBP_QUALITY
import top.myon.myon_mobile.model.MediaUploadResult
import java.io.ByteArrayOutputStream
import java.io.File
import java.nio.ByteBuffer
import java.util.Locale
import kotlin.math.max
import kotlin.math.roundToInt

object MediaPipeline {

    internal fun webpFileName(name: String): String {
        val dot = name.lastIndexOf('.')
        val base = if (dot > 0) name.substring(0, dot) else name
        return "${base.ifBlank { "image" }}.webp"
    }

    internal fun isGifHeader(bytes: ByteArray): Boolean {
        if (bytes.size < 6) return false
        return bytes[0] == 0x47.toByte() &&
            bytes[1] == 0x49.toByte() &&
            bytes[2] == 0x46.toByte() &&
            bytes[3] == 0x38.toByte()
    }

    internal fun isWebpHeader(bytes: ByteArray): Boolean {
        if (bytes.size < 12) return false
        return bytes[0] == 0x52.toByte() &&
            bytes[1] == 0x49.toByte() &&
            bytes[2] == 0x46.toByte() &&
            bytes[3] == 0x46.toByte() &&
            bytes[8] == 0x57.toByte() &&
            bytes[9] == 0x45.toByte() &&
            bytes[10] == 0x42.toByte() &&
            bytes[11] == 0x50.toByte()
    }

    fun resolveDisplayName(context: Context, uri: Uri): String {
        runCatching {
            context.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (idx >= 0) {
                        val name = cursor.getString(idx)
                        if (!name.isNullOrBlank()) return name
                    }
                }
            }
        }
        val segment = uri.lastPathSegment?.substringAfterLast('/')?.substringBefore('?')
        return segment?.takeIf { it.isNotBlank() } ?: "image.webp"
    }

    suspend fun prepareForUpload(
        context: Context,
        uri: Uri,
        apiClient: ApiClient
    ): MediaUploadResult = withContext(Dispatchers.IO) {
        val originalName = resolveDisplayName(context, uri)
        val lowerName = originalName.lowercase(Locale.US)
        val rawBytes = context.contentResolver.openInputStream(uri)?.use { it.readBytes() }
            ?: throw IllegalStateException("无法读取所选图片内容")

        if (rawBytes.isEmpty()) {
            throw IllegalStateException("所选图片内容为空")
        }

        // GIF：走服务端 img2webp 代理转为动态 WebP
        if (lowerName.endsWith(".gif") || isGifHeader(rawBytes)) {
            val converted = apiClient.convertGifToWebp(rawBytes, originalName)
            val data = converted.data
            if (!converted.ok || data == null) {
                throw IllegalStateException(converted.message ?: "GIF 转码失败")
            }
            if (data.size > MEDIA_MAX_BYTES) {
                throw IllegalStateException("转码后动图超过 8MB 上限")
            }
            return@withContext MediaUploadResult(
                bytes = data,
                filename = webpFileName(originalName),
                mime = "image/webp",
                sizeBytes = data.size
            )
        }

        // 已经是合规 WebP 且 ≤ 8MB 时原样上传
        if (isWebpHeader(rawBytes) && rawBytes.size <= MEDIA_MAX_BYTES) {
            return@withContext MediaUploadResult(
                bytes = rawBytes,
                filename = webpFileName(originalName),
                mime = "image/webp",
                sizeBytes = rawBytes.size
            )
        }

        // 其余位图（JPEG / PNG / HEIC 等）：解码、按长边 ≤ 2560 缩放、转码 WebP q85
        val source = ImageDecoder.createSource(ByteBuffer.wrap(rawBytes))
        val bitmap = ImageDecoder.decodeBitmap(source) { decoder, info, _ ->
            decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            val width = info.size.width
            val height = info.size.height
            val longEdge = max(width, height)
            if (longEdge > MEDIA_MAX_EDGE) {
                val scale = MEDIA_MAX_EDGE.toFloat() / longEdge.toFloat()
                val targetW = max(1, (width * scale).roundToInt())
                val targetH = max(1, (height * scale).roundToInt())
                decoder.setTargetSize(targetW, targetH)
            }
        }
        val outBytes = try {
            ByteArrayOutputStream().use { out ->
                val ok = bitmap.compress(Bitmap.CompressFormat.WEBP_LOSSY, MEDIA_WEBP_QUALITY, out)
                if (!ok) throw IllegalStateException("WebP 编码失败")
                out.toByteArray()
            }
        } finally {
            bitmap.recycle()
        }

        if (outBytes.isEmpty()) {
            throw IllegalStateException("WebP 编码输出为空")
        }
        if (outBytes.size > MEDIA_MAX_BYTES) {
            throw IllegalStateException("转码后图片仍超过 8MB 上限")
        }
        MediaUploadResult(
            bytes = outBytes,
            filename = webpFileName(originalName),
            mime = "image/webp",
            sizeBytes = outBytes.size
        )
    }

    private fun dirSize(dir: File): Long {
        if (!dir.exists()) return 0L
        var total = 0L
        dir.walkTopDown().forEach { file ->
            if (file.isFile) {
                total += runCatching { file.length() }.getOrDefault(0L)
            }
        }
        return total
    }

    fun getCacheSizeBytes(context: Context): Long {
        return dirSize(context.cacheDir)
    }

    fun clearCache(context: Context) {
        runCatching {
            val loader = SingletonImageLoader.get(context)
            loader.memoryCache?.clear()
            loader.diskCache?.clear()
        }
        context.cacheDir.listFiles()?.forEach { child ->
            runCatching { child.deleteRecursively() }
        }
    }

    fun formatBytes(bytes: Long): String {
        if (bytes < 1024L) return "$bytes B"
        if (bytes < 1024L * 1024L) return String.format(Locale.US, "%.1f KB", bytes / 1024.0)
        return String.format(Locale.US, "%.1f MB", bytes / (1024.0 * 1024.0))
    }
}
