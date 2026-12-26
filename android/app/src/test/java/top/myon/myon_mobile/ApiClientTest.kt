package top.myon.myon_mobile

import kotlinx.coroutines.test.runTest
import okhttp3.mockwebserver.MockResponse
import okhttp3.mockwebserver.MockWebServer
import okio.Buffer
import org.junit.After
import org.junit.Assert.*
import org.junit.Before
import org.junit.Test
import top.myon.myon_mobile.data.ApiClient
import top.myon.myon_mobile.model.AuthCredentials
import top.myon.myon_mobile.model.AuthMode
import top.myon.myon_mobile.model.BangumiSyncPhase

class ApiClientTest {

    private lateinit var server: MockWebServer
    private lateinit var client: ApiClient

    @Before
    fun setUp() {
        server = MockWebServer()
        server.start()
        client = ApiClient()
        client.configure(
            baseUrl = server.url("/").toString(),
            authMode = AuthMode.SERVICE_TOKEN,
            creds = AuthCredentials(clientId = "cid.access", clientSecret = "csecret", adminToken = "adm")
        )
    }

    @After
    fun tearDown() {
        server.shutdown()
    }

    @Test
    fun getStats_sendsServiceTokenHeadersAndParsesJson() = runTest {
        server.enqueue(
            MockResponse().setResponseCode(200).setBody(
                """{"lastUpdated":"2026-12-26T00:00:00Z","posts":{"published":12,"draft":3,"words":5000},"moments":{"total":42},"gallery":{"total":8,"displayed":6,"categories":[]},"bangumi":{"total":100,"watching":5,"byType":{"anime":{"total":50,"watching":4},"book":{"total":20,"watching":1},"music":{"total":10,"watching":0},"game":{"total":15,"watching":0},"real":{"total":5,"watching":0}}},"media":{"total":99},"tools":{"total":4,"enabled":3},"categories":{"posts":[],"moments":[]}}"""
            )
        )

        val res = client.getStats()
        assertTrue(res.ok)
        assertEquals(12, res.data?.posts?.published)
        assertEquals(42, res.data?.moments?.total)
        assertEquals(99, res.data?.media?.total)

        val req = server.takeRequest()
        assertEquals("/api/v1/stats", req.path)
        assertEquals("cid.access", req.getHeader("CF-Access-Client-Id"))
        assertEquals("csecret", req.getHeader("CF-Access-Client-Secret"))
        assertNull(req.getHeader("x-admin-token"))
    }

    @Test
    fun adminTokenMode_sendsAdminHeaderAndTranslatesBangumiReason() = runTest {
        client.configure(
            baseUrl = server.url("/").toString(),
            authMode = AuthMode.ADMIN_TOKEN,
            creds = AuthCredentials(adminToken = "secret-admin")
        )
        server.enqueue(
            MockResponse().setResponseCode(502).setBody("""{"error":"upstream","reason":"bgm_429"}""")
        )

        val res = client.syncBangumi(BangumiSyncPhase.METADATA, cursor = "abc", limit = 15)
        assertFalse(res.ok)
        assertEquals(502, res.status)
        assertEquals("bgm_429", res.reason)
        assertTrue(res.message?.contains("限流") == true)

        val req = server.takeRequest()
        assertEquals("/api/v1/admin/bangumi/sync?phase=metadata&cursor=abc&limit=15", req.path)
        assertEquals("secret-admin", req.getHeader("x-admin-token"))
    }

    @Test
    fun uploadMedia_and_convertGifToWebp_handleMultipartAndBinary() = runTest {
        server.enqueue(
            MockResponse().setResponseCode(200).setBody(
                """{"item":{"id":"m1","key":"moments/demo.webp","filename":"demo.webp","mime":"image/webp","size":123,"createdAt":"2026-12-26T00:00:00Z","aliases":[]}}"""
            )
        )
        val uploadRes = client.uploadMedia(byteArrayOf(1, 2, 3), "demo.webp", "image/webp", "cat_moments")
        assertTrue(uploadRes.ok)
        assertEquals("moments/demo.webp", uploadRes.data?.item?.key)

        val uploadReq = server.takeRequest()
        val bodyStr = uploadReq.body.readUtf8()
        assertTrue(bodyStr.contains("name=\"file\""))
        assertTrue(bodyStr.contains("name=\"categoryId\""))
        assertTrue(bodyStr.contains("cat_moments"))

        val fakeWebp = "RIFF0000WEBP".toByteArray()
        server.enqueue(
            MockResponse().setResponseCode(200).setBody(Buffer().write(fakeWebp))
        )
        val gifRes = client.convertGifToWebp("GIF89a".toByteArray(), "anim.gif")
        assertTrue(gifRes.ok)
        assertArrayEquals(fakeWebp, gifRes.data)
    }

    @Test
    fun mediaUrl_buildsExpectedQuery() {
        client.configure("https://myon.top/", AuthMode.SERVICE_TOKEN, AuthCredentials())
        assertEquals("https://myon.top/media/a/b.webp", client.mediaUrl("/a/b.webp"))
        assertEquals("https://myon.top/media/a/b.webp?size=360&q=70", client.mediaUrl("a/b.webp", 360, 70))
    }
}
