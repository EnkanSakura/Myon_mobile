package top.myon.myon_mobile.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.*
import androidx.compose.material3.Snackbar
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.rememberNavController
import top.myon.myon_mobile.model.TopTabKey
import top.myon.myon_mobile.ui.components.FloatingCapsuleNavBar
import top.myon.myon_mobile.ui.screens.*
import top.myon.myon_mobile.ui.theme.LayoutMetrics
import top.myon.myon_mobile.ui.theme.MyonTheme
import top.myon.myon_mobile.ui.theme.MyonThemeTokens
import top.myon.myon_mobile.ui.theme.resolveIsDark

object Routes {
    const val HOME = "home"
    const val COMPOSE = "compose"
    const val ARTICLE_EDITOR = "article-editor"
    const val MEDIA = "media"
    const val AUTH = "auth"
    const val GALLERY = "gallery"
    const val TOOLS = "tools"
    const val WEB_SETTINGS = "web-settings"
    const val ABOUT = "about"
}

@Composable
fun MyonConsoleApp(
    viewModel: MainViewModel,
    onSystemBarDarkChanged: (Boolean) -> Unit
) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()
    val systemDark = isSystemInDarkTheme()
    val isDark = resolveIsDark(state.settings.themeMode, systemDark)

    LaunchedEffect(isDark) {
        onSystemBarDarkChanged(isDark)
    }

    val snackbarHostState = remember { SnackbarHostState() }
    LaunchedEffect(Unit) {
        viewModel.toasts.collect { msg ->
            snackbarHostState.currentSnackbarData?.dismiss()
            snackbarHostState.showSnackbar(msg)
        }
    }

    MyonTheme(isDark = isDark, accentHex = state.settings.accentHex) {
        val colors = MyonThemeTokens.colors
        val navController = rememberNavController()

        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(colors.canvas)
        ) {
            NavHost(
                navController = navController,
                startDestination = Routes.HOME,
                modifier = Modifier.fillMaxSize()
            ) {
                composable(Routes.HOME) {
                    Box(modifier = Modifier.fillMaxSize()) {
                        when (state.currentTab) {
                            TopTabKey.OVERVIEW -> OverviewScreen(
                                stats = state.stats,
                                traffic = state.traffic,
                                maintenanceEnabled = state.maintenanceEnabled,
                                loading = state.overviewLoading,
                                maintBusy = state.maintBusy,
                                errorText = state.overviewError,
                                hasAuth = state.hasAuth,
                                autoHideNav = state.settings.autoHideNav,
                                onNavHiddenChange = viewModel::setNavHidden,
                                onRefresh = viewModel::loadOverviewData,
                                onToggleMaintenance = viewModel::toggleMaintenance,
                                onOpenCompose = {
                                    viewModel.setEditingMoment(null)
                                    navController.navigate(Routes.COMPOSE)
                                },
                                onNavigateTab = viewModel::selectTab,
                                onOpenMedia = { navController.navigate(Routes.MEDIA) },
                                onOpenAuth = { navController.navigate(Routes.AUTH) },
                                onOpenGallery = { navController.navigate(Routes.GALLERY) },
                                onOpenTools = { navController.navigate(Routes.TOOLS) }
                            )

                            TopTabKey.MOMENTS -> MomentsScreen(
                                apiClient = viewModel.apiClient,
                                hasAuth = state.hasAuth,
                                refreshSignal = state.momentsRefreshSignal,
                                autoHideNav = state.settings.autoHideNav,
                                onNavHiddenChange = viewModel::setNavHidden,
                                onOpenCompose = {
                                    viewModel.setEditingMoment(null)
                                    navController.navigate(Routes.COMPOSE)
                                },
                                onEditMoment = { moment ->
                                    viewModel.setEditingMoment(moment)
                                    navController.navigate(Routes.COMPOSE)
                                },
                                onOpenAuth = { navController.navigate(Routes.AUTH) },
                                onToast = viewModel::showToast,
                                onStatsChanged = viewModel::loadOverviewData
                            )

                            TopTabKey.ARTICLES -> ArticlesScreen(
                                apiClient = viewModel.apiClient,
                                hasAuth = state.hasAuth,
                                refreshSignal = state.articlesRefreshSignal,
                                autoHideNav = state.settings.autoHideNav,
                                onNavHiddenChange = viewModel::setNavHidden,
                                onOpenAuth = { navController.navigate(Routes.AUTH) },
                                onOpenEditor = { post ->
                                    viewModel.setEditingPost(post)
                                    navController.navigate(Routes.ARTICLE_EDITOR)
                                }
                            )

                            TopTabKey.BANGUMI -> BangumiScreen(
                                apiClient = viewModel.apiClient,
                                stats = state.stats,
                                hasAuth = state.hasAuth,
                                autoHideNav = state.settings.autoHideNav,
                                onNavHiddenChange = viewModel::setNavHidden,
                                onRefreshStats = viewModel::loadOverviewData,
                                onOpenAuth = { navController.navigate(Routes.AUTH) },
                                onToast = viewModel::showToast
                            )

                            TopTabKey.MORE -> MoreScreen(
                                stats = state.stats,
                                baseUrl = state.settings.baseUrl,
                                hasAuth = state.hasAuth,
                                autoHideNav = state.settings.autoHideNav,
                                onNavHiddenChange = viewModel::setNavHidden,
                                onOpenMedia = { navController.navigate(Routes.MEDIA) },
                                onOpenGallery = { navController.navigate(Routes.GALLERY) },
                                onOpenTools = { navController.navigate(Routes.TOOLS) },
                                onOpenWebSettings = { navController.navigate(Routes.WEB_SETTINGS) },
                                onOpenAbout = { navController.navigate(Routes.ABOUT) }
                            )

                            TopTabKey.SETTINGS -> AppSettingsScreen(
                                settings = state.settings,
                                hasAuth = state.hasAuth,
                                onNavHiddenChange = viewModel::setNavHidden,
                                onUpdateSettings = viewModel::updateSettings,
                                onOpenAuth = { navController.navigate(Routes.AUTH) },
                                onToast = viewModel::showToast
                            )
                        }

                        FloatingCapsuleNavBar(
                            currentTab = state.currentTab,
                            hidden = state.navHidden,
                            onSelectTab = viewModel::selectTab,
                            modifier = Modifier.align(Alignment.BottomCenter)
                        )
                    }
                }

                composable(Routes.COMPOSE) {
                    ComposeMomentScreen(
                        apiClient = viewModel.apiClient,
                        editingMoment = state.editingMoment,
                        onBack = { navController.popBackStack() },
                        onPublished = {
                            viewModel.onMomentSaved()
                            navController.popBackStack()
                        },
                        onToast = viewModel::showToast
                    )
                }

                composable(Routes.ARTICLE_EDITOR) {
                    ArticleEditorScreen(
                        apiClient = viewModel.apiClient,
                        hasAuth = state.hasAuth,
                        editingPost = state.editingPost,
                        onBack = { navController.popBackStack() },
                        onSaved = {
                            viewModel.onPostChanged()
                            navController.popBackStack()
                        },
                        onDeleted = {
                            viewModel.onPostChanged()
                            navController.popBackStack()
                        },
                        onOpenAuth = { navController.navigate(Routes.AUTH) },
                        onToast = viewModel::showToast
                    )
                }

                composable(Routes.MEDIA) {
                    MediaLibraryScreen(
                        apiClient = viewModel.apiClient,
                        onBack = { navController.popBackStack() },
                        onToast = viewModel::showToast,
                        onStatsChanged = viewModel::loadOverviewData
                    )
                }

                composable(Routes.AUTH) {
                    AuthScreen(
                        apiClient = viewModel.apiClient,
                        storage = viewModel.storage,
                        settings = state.settings,
                        onBack = { navController.popBackStack() },
                        onConnected = { nextSettings, maint ->
                            viewModel.onAuthConnected(nextSettings, maint)
                            navController.popBackStack()
                        },
                        onCleared = viewModel::onAuthCleared
                    )
                }

                composable(Routes.GALLERY) {
                    GalleryScreen(
                        apiClient = viewModel.apiClient,
                        hasAuth = state.hasAuth,
                        onBack = { navController.popBackStack() },
                        onOpenAuth = { navController.navigate(Routes.AUTH) },
                        onToast = viewModel::showToast,
                        onStatsChanged = viewModel::loadOverviewData
                    )
                }

                composable(Routes.TOOLS) {
                    ToolsScreen(
                        apiClient = viewModel.apiClient,
                        hasAuth = state.hasAuth,
                        onBack = { navController.popBackStack() },
                        onOpenAuth = { navController.navigate(Routes.AUTH) },
                        onToast = viewModel::showToast,
                        onStatsChanged = viewModel::loadOverviewData
                    )
                }

                composable(Routes.WEB_SETTINGS) {
                    WebSettingsScreen(
                        apiClient = viewModel.apiClient,
                        hasAuth = state.hasAuth,
                        onBack = { navController.popBackStack() },
                        onOpenAuth = { navController.navigate(Routes.AUTH) },
                        onToast = viewModel::showToast,
                        onSettingsSaved = viewModel::onWebSettingsSaved
                    )
                }

                composable(Routes.ABOUT) {
                    AboutScreen(
                        apiClient = viewModel.apiClient,
                        hasAuth = state.hasAuth,
                        onBack = { navController.popBackStack() },
                        onOpenAuth = { navController.navigate(Routes.AUTH) },
                        onToast = viewModel::showToast
                    )
                }
            }

            SnackbarHost(
                hostState = snackbarHostState,
                modifier = Modifier
                    .align(Alignment.BottomCenter)
                    .navigationBarsPadding()
                    .padding(bottom = LayoutMetrics.floatingTabHeight + 24.dp, start = 16.dp, end = 16.dp)
            ) { data ->
                Snackbar(
                    snackbarData = data,
                    containerColor = colors.surface2,
                    contentColor = colors.text
                )
            }
        }
    }
}
