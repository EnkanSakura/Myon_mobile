package top.myon.myon_mobile

import android.app.Application
import android.content.Context
import coil3.ImageLoader
import coil3.SingletonImageLoader
import coil3.disk.DiskCache
import coil3.disk.directory
import coil3.network.okhttp.OkHttpNetworkFetcherFactory
import coil3.request.crossfade
import okhttp3.OkHttpClient
import top.myon.myon_mobile.data.ApiClient
import top.myon.myon_mobile.data.AppStorageService
import java.util.concurrent.TimeUnit

class MyonApplication : Application(), SingletonImageLoader.Factory {

    lateinit var storage: AppStorageService
        private set

    lateinit var apiClient: ApiClient
        private set

    private val sharedOkHttp: OkHttpClient by lazy {
        OkHttpClient.Builder()
            .connectTimeout(15, TimeUnit.SECONDS)
            .readTimeout(30, TimeUnit.SECONDS)
            .writeTimeout(30, TimeUnit.SECONDS)
            .followRedirects(false)
            .build()
    }

    override fun onCreate() {
        super.onCreate()
        storage = AppStorageService(applicationContext)
        apiClient = ApiClient(sharedOkHttp)
    }

    override fun newImageLoader(context: Context): ImageLoader {
        return ImageLoader.Builder(context)
            .crossfade(true)
            .components {
                add(
                    OkHttpNetworkFetcherFactory(
                        callFactory = {
                            sharedOkHttp.newBuilder().followRedirects(true).build()
                        }
                    )
                )
            }
            .diskCache {
                DiskCache.Builder()
                    .directory(context.cacheDir.resolve("image_cache"))
                    .maxSizeBytes(128L * 1024L * 1024L)
                    .build()
            }
            .build()
    }
}
