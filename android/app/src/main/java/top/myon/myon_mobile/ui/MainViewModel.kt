package top.myon.myon_mobile.ui

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharedFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asSharedFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import top.myon.myon_mobile.MyonApplication
import top.myon.myon_mobile.data.ApiClient
import top.myon.myon_mobile.data.AppStorageService
import top.myon.myon_mobile.model.*

data class MainUiState(
    val initialized: Boolean = false,
    val settings: AppSettings = AppSettings(),
    val hasAuth: Boolean = false,
    val currentTab: TopTabKey = TopTabKey.OVERVIEW,
    val navHidden: Boolean = false,
    val stats: SiteStats? = null,
    val traffic: TrafficSummary? = null,
    val maintenanceEnabled: Boolean = false,
    val overviewLoading: Boolean = false,
    val maintBusy: Boolean = false,
    val overviewError: String = "",
    val momentsRefreshSignal: Int = 0,
    val articlesRefreshSignal: Int = 0,
    val editingPost: PostItem? = null,
    val editingMoment: MomentItem? = null
)

class MainViewModel(application: Application) : AndroidViewModel(application) {
    private val app = application as MyonApplication
    val storage: AppStorageService = app.storage
    val apiClient: ApiClient = app.apiClient

    private val _uiState = MutableStateFlow(MainUiState())
    val uiState: StateFlow<MainUiState> = _uiState.asStateFlow()

    private val _toasts = MutableSharedFlow<String>(extraBufferCapacity = 8)
    val toasts: SharedFlow<String> = _toasts.asSharedFlow()

    init {
        viewModelScope.launch {
            val loadedSettings = storage.loadSettings()
            val creds = storage.loadCredentials()
            apiClient.configure(loadedSettings.baseUrl, loadedSettings.authMode, creds)
            val authed = apiClient.hasCredentials()
            _uiState.update {
                it.copy(
                    initialized = true,
                    settings = loadedSettings,
                    hasAuth = authed,
                    momentsRefreshSignal = if (authed) it.momentsRefreshSignal + 1 else it.momentsRefreshSignal,
                    articlesRefreshSignal = if (authed) it.articlesRefreshSignal + 1 else it.articlesRefreshSignal
                )
            }
            loadOverviewData()
        }
    }

    fun showToast(message: String) {
        if (message.isNotBlank()) {
            _toasts.tryEmit(message)
        }
    }

    fun selectTab(tab: TopTabKey) {
        _uiState.update { it.copy(currentTab = tab, navHidden = false) }
    }

    fun setNavHidden(hidden: Boolean) {
        val current = _uiState.value
        val effective = if (current.settings.autoHideNav) hidden else false
        if (current.navHidden != effective) {
            _uiState.update { it.copy(navHidden = effective) }
        }
    }

    fun updateSettings(next: AppSettings) {
        _uiState.update {
            it.copy(
                settings = next,
                navHidden = if (!next.autoHideNav) false else it.navHidden
            )
        }
        viewModelScope.launch {
            storage.saveSettings(next)
        }
    }

    fun setEditingMoment(moment: MomentItem?) {
        _uiState.update { it.copy(editingMoment = moment) }
    }

    fun setEditingPost(post: PostItem?) {
        _uiState.update { it.copy(editingPost = post) }
    }

    fun loadOverviewData() {
        viewModelScope.launch {
            _uiState.update { it.copy(overviewLoading = true, overviewError = "") }
            val hasAuth = _uiState.value.hasAuth
            var err = ""

            val statsRes = apiClient.getStats()
            if (statsRes.ok && statsRes.data != null) {
                _uiState.update { it.copy(stats = statsRes.data) }
            } else if (!hasAuth) {
                err = statsRes.message ?: "无法读取站点公开统计"
            }

            if (hasAuth) {
                val settingsRes = apiClient.getAdminSettings()
                if (settingsRes.ok && settingsRes.data != null) {
                    _uiState.update {
                        it.copy(maintenanceEnabled = settingsRes.data.settings.maintenance_enabled == "true")
                    }
                } else if (settingsRes.status == 401 || settingsRes.status == 302) {
                    err = "鉴权已失效或凭据不匹配，请重新验证连接"
                } else if (!settingsRes.ok) {
                    err = settingsRes.message ?: "无法读取站点设置"
                }

                val trafficRes = apiClient.getTraffic()
                if (trafficRes.ok && trafficRes.data != null) {
                    _uiState.update { it.copy(traffic = trafficRes.data) }
                }
            }

            _uiState.update { it.copy(overviewLoading = false, overviewError = err) }
        }
    }

    fun toggleMaintenance(next: Boolean) {
        val state = _uiState.value
        if (state.maintBusy || !state.hasAuth) return
        viewModelScope.launch {
            _uiState.update { it.copy(maintBusy = true) }
            val res = apiClient.setMaintenance(next)
            if (res.ok && res.data != null) {
                val enabled = res.data.settings.maintenance_enabled == "true"
                _uiState.update { it.copy(maintBusy = false, maintenanceEnabled = enabled) }
                showToast(if (enabled) "已开启维护模式" else "已恢复站点营业")
            } else {
                _uiState.update { it.copy(maintBusy = false) }
                showToast(res.message ?: "切换维护模式失败")
            }
        }
    }

    fun onAuthConnected(nextSettings: AppSettings, maintEnabled: Boolean) {
        _uiState.update {
            it.copy(
                settings = nextSettings,
                hasAuth = true,
                maintenanceEnabled = maintEnabled,
                momentsRefreshSignal = it.momentsRefreshSignal + 1,
                articlesRefreshSignal = it.articlesRefreshSignal + 1
            )
        }
        loadOverviewData()
        showToast("站点连接成功")
    }

    fun onAuthCleared() {
        _uiState.update {
            it.copy(
                hasAuth = false,
                traffic = null,
                maintenanceEnabled = false,
                momentsRefreshSignal = it.momentsRefreshSignal + 1,
                articlesRefreshSignal = it.articlesRefreshSignal + 1
            )
        }
    }

    fun onMomentSaved() {
        _uiState.update {
            it.copy(
                editingMoment = null,
                currentTab = TopTabKey.MOMENTS,
                navHidden = false,
                momentsRefreshSignal = it.momentsRefreshSignal + 1
            )
        }
        loadOverviewData()
    }

    fun onPostChanged() {
        _uiState.update {
            it.copy(
                editingPost = null,
                articlesRefreshSignal = it.articlesRefreshSignal + 1
            )
        }
        loadOverviewData()
    }

    fun onWebSettingsSaved(saved: SiteSettingsMap) {
        _uiState.update { it.copy(maintenanceEnabled = saved.maintenance_enabled == "true") }
    }
}
