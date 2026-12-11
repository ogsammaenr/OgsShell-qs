pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import ".."
import "../theme"
import "ControlCenterCatalog.js" as CCCatalog

Item {
  id: root
  visible: false

  // Active form-factor: "island" (floating pill) or "notch" (top-bezel attached)
  property string formFactor: "island"
  property string theme: (Style.activeThemeId && Style.activeThemeId.length > 0) ? Style.activeThemeId : "everforest"
  property bool initialLoadDone: false
  property bool showPinnedSystemMetrics: false
  property bool focusMode: false

  // Re-evaluation generation trigger counter (forces dependent bindings to re-evaluate)
  property int configRevision: 0

  // Signal emitted whenever configuration is reloaded from disk
  signal configUpdated(var fullConfig)

  // =========================================================================
  // Raw Configuration Presets (JSON Objects)
  // =========================================================================
  property var island: ({
    "top_margin": 8,
    "idle_width": 180,
    "idle_height": 36,
    "hover_width": 480,
    "hover_height": 58,
    "transient_width": 340,
    "transient_height": 56,
    "expanded_width": 490,
    "expanded_height": 315,
    "radius_full": 18,
    "radius_expanded": 24
  })

  property var notch: ({
    "top_margin": 0,
    "idle_width": 190,
    "idle_height": 32,
    "hover_width": 490,
    "hover_height": 56,
    "transient_width": 350,
    "transient_height": 58,
    "expanded_width": 490,
    "expanded_height": 315,
    "bottom_radius": 20,
    "bottom_radius_expanded": 26
  })

  property var notifications: ({
    "enabled": true,
    "default_timeout_ms": 2200
  })

  property var typography: ({
    "font_display": "Noto Sans Display",
    "font_weight_display": "SemiBold",
    "font_text": "Inter",
    "clock_idle_size": 18,
    "clock_hover_size": 22,
    "date_hover_size": 14,
    "media_title_size": 13,
    "media_artist_size": 12,
    "connectivity_text_size": 12,
    "connectivity_icon_size": 15,
    "notification_title_size": 14,
    "notification_body_size": 12,
    "pinned_metrics_size": 12,
    "pinned_metrics_icon_size": 14
  })

  property var animation: ({
    "duration_compact": 280,
    "duration_transient": 320,
    "duration_expanded": 360,
    "overshoot_factor": 1.08
  })

  property var screenCorners: ({
    "enabled": true,
    "radius": 14,
    "color": "#000000",
    "top_left": true,
    "top_right": true,
    "bottom_left": true,
    "bottom_right": true
  })

  property var audio: ({
    "over_amplification": false,
    "max_volume": 150
  })

  property var audioFeedback: ({
    "enabled": true,
    "volume_change_sound": true,
    "throttle_ms": 100,
    "custom_sound_path": ""
  })

  property var cornerHud: ({
    "enabled": true,
    "volume_enabled": true,
    "workspace_enabled": true,
    "capslock_enabled": true,
    "mic_enabled": true,
    "clipboard_enabled": true,
    "timeout_ms": 1200,
    "height": 34
  })

  property var cornerTray: ({
    "enabled": true,
    "height": 34,
    "trigger_mode": "click",
    "timeout_ms": 0
  })

  property var shadows: ({
    "enabled": true,
    "island_shadow": true,
    "notch_shadow": true,
    "corner_hud_shadow": true,
    "pinned_metrics_shadow": true,
    "blur_radius": 24,
    "spread": 0.12,
    "opacity": 0.55,
    "color": "#000000",
    "vertical_offset": 6,
    "expanded_blur_radius": 36,
    "expanded_opacity": 0.65,
    "expanded_vertical_offset": 10
  })

  property var currency: ({
    "enabled": true,
    "sync_interval_min": 30,
    "default_target": "TRY"
  })

  property var weather: ({
    "enabled": true,
    "unit": "celsius",
    "wind_unit": "kmh",
    "sync_interval_min": 30,
    "alerts_enabled": false
  })

  property var colorPicker: ({
    "default_format": "hex",
    "lowercase_hex": false,
    "zoom_scale": 5,
    "lens_radius": 100,
    "render_inactive": true,
    "max_history": 30
  })

  property var lockscreen: ({
    "blur_radius": 64,
    "dim_opacity": 0.46,
    "clock_font": "SF Pro Rounded",
    "clock_weight": "SemiBold",
    "date_font": "SF Pro Text",
    "clock_size": 196,
    "date_size": 18,
    "show_weather": true,
    "weather_style": "detailed",
    "show_media": true,
    "show_power": true,
    "pam_config": "login"
  })

  property var settingsApp: ({
    "font_scale": 1.0,
    "density": "comfortable",
    "sidebar_width": 244,
    "window_radius": 12,
    "window_width": 980,
    "window_height": 680,
    "show_search": true,
    "show_status_card": true,
    "show_subtitles": true,
    "remember_last_page": true,
    "last_page": "appearance",
    "window_rules_apply_mode": "auto"
  })

  property var controlCenter: CCCatalog.getDefaultConfig()

  property var nightLight: ({
    "enabled": false,
    "temperature": 3800
  })

  property var gameMode: ({
    "simple_bar": true,
    "bar_height": 36,
    "disable_screen_corners": true,
    "disable_shadows": true,
    "suppress_notifications": true,
    "show_metrics": true,
    "show_tray": true
  })

  // =========================================================================
  // First-Class Typed Reactive Geometry Accessors
  // =========================================================================
  readonly property bool isNotch: formFactor === "notch"

  readonly property int islandTopMargin: (island && island.top_margin !== undefined) ? island.top_margin : 8
  readonly property int islandIdleWidth: (island && island.idle_width) ? island.idle_width : 180
  readonly property int islandIdleHeight: (island && island.idle_height) ? island.idle_height : 36
  readonly property int islandHoverWidth: (island && island.hover_width) ? island.hover_width : 480
  readonly property int islandHoverHeight: (island && island.hover_height) ? island.hover_height : 58
  readonly property int islandTransientWidth: (island && island.transient_width) ? island.transient_width : 340
  readonly property int islandTransientHeight: (island && island.transient_height) ? island.transient_height : 56
  readonly property int islandExpandedWidth: (island && island.expanded_width) ? island.expanded_width : 490
  readonly property int islandExpandedHeight: (island && island.expanded_height) ? island.expanded_height : 315
  readonly property int islandRadiusFull: (island && island.radius_full) ? island.radius_full : 18
  readonly property int islandRadiusExpanded: (island && island.radius_expanded) ? island.radius_expanded : 24

  readonly property int notchTopMargin: (notch && notch.top_margin !== undefined) ? notch.top_margin : 0
  readonly property int notchIdleWidth: (notch && notch.idle_width) ? notch.idle_width : 190
  readonly property int notchIdleHeight: (notch && notch.idle_height) ? notch.idle_height : 32
  readonly property int notchHoverWidth: (notch && notch.hover_width) ? notch.hover_width : 490
  readonly property int notchHoverHeight: (notch && notch.hover_height) ? notch.hover_height : 56
  readonly property int notchTransientWidth: (notch && notch.transient_width) ? notch.transient_width : 350
  readonly property int notchTransientHeight: (notch && notch.transient_height) ? notch.transient_height : 58
  readonly property int notchExpandedWidth: (notch && notch.expanded_width) ? notch.expanded_width : 490
  readonly property int notchExpandedHeight: (notch && notch.expanded_height) ? notch.expanded_height : 315
  readonly property int notchBottomRadius: (notch && notch.bottom_radius) ? notch.bottom_radius : 20
  readonly property int notchBottomRadiusExpanded: (notch && notch.bottom_radius_expanded) ? notch.bottom_radius_expanded : 26

  // =========================================================================
  // First-Class Typed Reactive Notifications Accessors
  // =========================================================================
  readonly property bool notificationsEnabled: (notifications && notifications.enabled !== undefined) ? notifications.enabled : true
  readonly property int notificationTimeoutMs: (notifications && notifications.default_timeout_ms !== undefined) ? notifications.default_timeout_ms : 2200

  // Helper to parse human-readable font weight names or numbers to Qt Quick Font.Weight
  function parseFontWeight(val, defaultVal) {
    if (val === undefined || val === null || val === "") return (defaultVal !== undefined ? defaultVal : Font.DemiBold)
    if (typeof val === "number") return val
    let s = ("" + val).toLowerCase().replace(/[-_ ]/g, "")
    if (s === "thin" || s === "100") return Font.Thin
    if (s === "extralight" || s === "ultralight" || s === "200") return Font.ExtraLight
    if (s === "light" || s === "300") return Font.Light
    if (s === "normal" || s === "regular" || s === "400") return Font.Normal
    if (s === "medium" || s === "500") return Font.Medium
    if (s === "semibold" || s === "demibold" || s === "600") return Font.DemiBold
    if (s === "bold" || s === "700") return Font.Bold
    if (s === "extrabold" || s === "ultrabold" || s === "800") return Font.ExtraBold
    if (s === "black" || s === "heavy" || s === "900") return Font.Black
    let n = parseInt(val)
    return isNaN(n) ? (defaultVal !== undefined ? defaultVal : Font.DemiBold) : n
  }

  // =========================================================================
  // First-Class Typed Reactive Typography Accessors
  // =========================================================================
  readonly property string fontDisplay: {
    let f = (typography && typography.font_display) ? ("" + typography.font_display).trim() : "Noto Sans Display"
    let fl = f.toLowerCase()
    if (fl.endsWith(" semibold")) return f.substring(0, f.length - 9).trim()
    if (fl.endsWith(" demibold")) return f.substring(0, f.length - 9).trim()
    if (fl.endsWith(" extrabold")) return f.substring(0, f.length - 10).trim()
    if (fl.endsWith(" bold")) return f.substring(0, f.length - 5).trim()
    if (fl.endsWith(" medium")) return f.substring(0, f.length - 7).trim()
    if (fl.endsWith(" regular")) return f.substring(0, f.length - 8).trim()
    if (fl.endsWith(" light")) return f.substring(0, f.length - 6).trim()
    return f
  }
  readonly property string fontWeightDisplay: {
    if (typography && typography.font_weight_display) return ("" + typography.font_weight_display).trim()
    let raw = (typography && typography.font_display) ? ("" + typography.font_display).toLowerCase().trim() : ""
    if (raw.endsWith("semibold") || raw.endsWith("demibold")) return "SemiBold"
    if (raw.endsWith("extrabold")) return "ExtraBold"
    if (raw.endsWith("bold")) return "Bold"
    if (raw.endsWith("medium")) return "Medium"
    if (raw.endsWith("light")) return "Light"
    return "SemiBold"
  }
  readonly property int fontWeightDisplayInt: parseFontWeight(fontWeightDisplay, Font.DemiBold)
  readonly property string fontText: (typography && typography.font_text) ? typography.font_text : "Inter"
  readonly property int clockIdleSize: (typography && typography.clock_idle_size) ? typography.clock_idle_size : 18
  readonly property int clockHoverSize: (typography && typography.clock_hover_size) ? typography.clock_hover_size : 22
  readonly property int dateHoverSize: (typography && typography.date_hover_size) ? typography.date_hover_size : 14
  readonly property int mediaTitleSize: (typography && typography.media_title_size) ? typography.media_title_size : 13
  readonly property int mediaArtistSize: (typography && typography.media_artist_size) ? typography.media_artist_size : 12
  readonly property int connectivityTextSize: (typography && typography.connectivity_text_size) ? typography.connectivity_text_size : 12
  readonly property int connectivityIconSize: (typography && typography.connectivity_icon_size) ? typography.connectivity_icon_size : 15
  readonly property int notificationTitleSize: (typography && typography.notification_title_size) ? typography.notification_title_size : 14
  readonly property int notificationBodySize: (typography && typography.notification_body_size) ? typography.notification_body_size : 12
  readonly property int pinnedMetricsSize: (typography && typography.pinned_metrics_size) ? typography.pinned_metrics_size : 12
  readonly property int pinnedMetricsIconSize: (typography && typography.pinned_metrics_icon_size) ? typography.pinned_metrics_icon_size : 14

  // =========================================================================
  // First-Class Typed Reactive Screen Corners Accessors
  // =========================================================================
  readonly property bool screenCornersEnabled: (screenCorners && screenCorners.enabled !== undefined) ? screenCorners.enabled : true
  readonly property int screenCornersRadius: (screenCorners && screenCorners.radius !== undefined) ? screenCorners.radius : 14
  readonly property string screenCornersColor: (screenCorners && screenCorners.color) ? screenCorners.color : "#000000"
  readonly property bool screenCornerTopLeft: (screenCorners && screenCorners.top_left !== undefined) ? screenCorners.top_left : true
  readonly property bool screenCornerTopRight: (screenCorners && screenCorners.top_right !== undefined) ? screenCorners.top_right : true
  readonly property bool screenCornerBottomLeft: (screenCorners && screenCorners.bottom_left !== undefined) ? screenCorners.bottom_left : true
  readonly property bool screenCornerBottomRight: (screenCorners && screenCorners.bottom_right !== undefined) ? screenCorners.bottom_right : true

  // =========================================================================
  // First-Class Typed Reactive Audio & Over-Amplification Accessors
  // =========================================================================
  readonly property bool audioOverAmplification: (audio && audio.over_amplification !== undefined) ? !!audio.over_amplification : false
  readonly property int audioMaxVolume: audioOverAmplification ? Math.max(100, Math.min(150, (audio && audio.max_volume !== undefined) ? audio.max_volume : 150)) : 100

  // =========================================================================
  // First-Class Typed Reactive Audio Feedback Accessors
  // =========================================================================
  readonly property bool audioFeedbackEnabled: (audioFeedback && audioFeedback.enabled !== undefined) ? audioFeedback.enabled : true
  readonly property bool audioFeedbackVolumeChangeSound: (audioFeedback && audioFeedback.volume_change_sound !== undefined) ? audioFeedback.volume_change_sound : true
  readonly property int audioFeedbackThrottleMs: (audioFeedback && audioFeedback.throttle_ms !== undefined) ? audioFeedback.throttle_ms : 100
  readonly property string audioFeedbackCustomSoundPath: (audioFeedback && audioFeedback.custom_sound_path) ? audioFeedback.custom_sound_path : ""

  // =========================================================================
  // First-Class Typed Reactive Corner Island HUD Accessors
  // =========================================================================
  readonly property bool cornerHudEnabled: (cornerHud && cornerHud.enabled !== undefined) ? cornerHud.enabled : true
  readonly property bool cornerHudVolume: (cornerHud && cornerHud.volume_enabled !== undefined) ? cornerHud.volume_enabled : true
  readonly property bool cornerHudWorkspace: (cornerHud && cornerHud.workspace_enabled !== undefined) ? cornerHud.workspace_enabled : true
  readonly property bool cornerHudCapslock: (cornerHud && cornerHud.capslock_enabled !== undefined) ? cornerHud.capslock_enabled : true
  readonly property bool cornerHudMic: (cornerHud && cornerHud.mic_enabled !== undefined) ? cornerHud.mic_enabled : true
  readonly property bool cornerHudClipboard: (cornerHud && cornerHud.clipboard_enabled !== undefined) ? cornerHud.clipboard_enabled : true
  readonly property int cornerHudTimeoutMs: (cornerHud && cornerHud.timeout_ms !== undefined) ? cornerHud.timeout_ms : 1200
  readonly property int cornerHudHeight: (cornerHud && cornerHud.height !== undefined) ? cornerHud.height : 34

  // =========================================================================
  // First-Class Typed Reactive Corner System Tray HUD Accessors
  // =========================================================================
  readonly property bool cornerTrayEnabled: (cornerTray && cornerTray.enabled !== undefined) ? cornerTray.enabled : true
  readonly property int cornerTrayHeight: (cornerTray && cornerTray.height !== undefined) ? cornerTray.height : 34
  readonly property string cornerTrayTriggerMode: (cornerTray && cornerTray.trigger_mode) ? cornerTray.trigger_mode : "click"
  readonly property int cornerTrayTimeoutMs: (cornerTray && cornerTray.timeout_ms !== undefined) ? cornerTray.timeout_ms : 0

  // =========================================================================
  // First-Class Typed Reactive Shadows Accessors
  // =========================================================================
  readonly property bool shadowsEnabled: (shadows && shadows.enabled !== undefined) ? shadows.enabled : true
  readonly property bool shadowIsland: (shadows && shadows.island_shadow !== undefined) ? shadows.island_shadow : true
  readonly property bool shadowNotch: (shadows && shadows.notch_shadow !== undefined) ? shadows.notch_shadow : true
  readonly property bool shadowCornerHud: (shadows && shadows.corner_hud_shadow !== undefined) ? shadows.corner_hud_shadow : true
  readonly property bool shadowPinnedMetrics: (shadows && shadows.pinned_metrics_shadow !== undefined) ? shadows.pinned_metrics_shadow : true
  readonly property int shadowBlurRadius: (shadows && shadows.blur_radius !== undefined) ? shadows.blur_radius : 24
  readonly property real shadowSpread: (shadows && shadows.spread !== undefined) ? shadows.spread : 0.12
  readonly property real shadowOpacity: (shadows && shadows.opacity !== undefined) ? shadows.opacity : 0.55
  readonly property string shadowColor: (shadows && shadows.color) ? shadows.color : "#000000"
  readonly property int shadowVerticalOffset: (shadows && shadows.vertical_offset !== undefined) ? shadows.vertical_offset : 6
  readonly property int shadowExpandedBlurRadius: (shadows && shadows.expanded_blur_radius !== undefined) ? shadows.expanded_blur_radius : 36
  readonly property real shadowExpandedOpacity: (shadows && shadows.expanded_opacity !== undefined) ? shadows.expanded_opacity : 0.65
  readonly property int shadowExpandedVerticalOffset: (shadows && shadows.expanded_vertical_offset !== undefined) ? shadows.expanded_vertical_offset : 10

  // =========================================================================
  // First-Class Typed Reactive Currency Accessors
  // =========================================================================
  readonly property bool currencyEnabled: (currency && currency.enabled !== undefined) ? currency.enabled : true
  readonly property int currencySyncIntervalMin: (currency && currency.sync_interval_min !== undefined) ? currency.sync_interval_min : 30
  readonly property string currencyDefaultTarget: (currency && currency.default_target) ? currency.default_target : "TRY"

  // =========================================================================
  // First-Class Typed Reactive Weather Accessors
  // =========================================================================
  readonly property bool weatherEnabled: (weather && weather.enabled !== undefined) ? weather.enabled : true
  readonly property string weatherUnit: (weather && weather.unit) ? weather.unit : "celsius"
  readonly property string weatherWindUnit: (weather && weather.wind_unit) ? weather.wind_unit : "kmh"
  readonly property int weatherSyncIntervalMin: (weather && weather.sync_interval_min !== undefined) ? weather.sync_interval_min : 30
  readonly property bool weatherAlertsEnabled: (weather && weather.alerts_enabled !== undefined) ? weather.alerts_enabled : false

  // =========================================================================
  // First-Class Typed Reactive Color Picker (hyprpicker) Accessors
  // =========================================================================
  readonly property string colorPickerDefaultFormat: (colorPicker && colorPicker.default_format) ? colorPicker.default_format : "hex"
  readonly property bool colorPickerLowercaseHex: (colorPicker && colorPicker.lowercase_hex !== undefined) ? colorPicker.lowercase_hex : false
  readonly property int colorPickerZoomScale: (colorPicker && colorPicker.zoom_scale !== undefined) ? Math.max(1, Math.min(10, Number(colorPicker.zoom_scale))) : 5
  readonly property int colorPickerLensRadius: (colorPicker && colorPicker.lens_radius !== undefined) ? Math.max(40, Math.min(240, Number(colorPicker.lens_radius))) : 100
  readonly property bool colorPickerRenderInactive: (colorPicker && colorPicker.render_inactive !== undefined) ? colorPicker.render_inactive : true
  readonly property int colorPickerMaxHistory: (colorPicker && colorPicker.max_history !== undefined) ? Math.max(10, Math.min(100, Number(colorPicker.max_history))) : 30

  // =========================================================================
  // First-Class Typed Reactive Lock Screen Accessors
  // =========================================================================
  readonly property int lockscreenBlurRadius: (lockscreen && lockscreen.blur_radius !== undefined) ? lockscreen.blur_radius : 64
  readonly property real lockscreenDimOpacity: (lockscreen && lockscreen.dim_opacity !== undefined) ? lockscreen.dim_opacity : 0.46
  readonly property string lockscreenClockFont: (lockscreen && lockscreen.clock_font) ? lockscreen.clock_font : "SF Pro Rounded"
  readonly property string lockscreenClockWeight: (lockscreen && lockscreen.clock_weight) ? lockscreen.clock_weight : "SemiBold"
  readonly property int lockscreenClockWeightInt: {
    let w = (lockscreenClockWeight || "SemiBold").toString().toLowerCase().trim()
    if (w === "thin" || w === "100") return Font.Thin
    if (w === "extralight" || w === "ultralight" || w === "200") return Font.ExtraLight
    if (w === "light" || w === "300") return Font.Light
    if (w === "normal" || w === "regular" || w === "400") return Font.Normal
    if (w === "medium" || w === "500") return Font.Medium
    if (w === "semibold" || w === "demibold" || w === "600") return Font.DemiBold
    if (w === "bold" || w === "700") return Font.Bold
    if (w === "extrabold" || w === "heavy" || w === "800") return Font.ExtraBold
    if (w === "black" || w === "900") return Font.Black
    return Font.DemiBold
  }
  readonly property string lockscreenDateFont: (lockscreen && lockscreen.date_font) ? lockscreen.date_font : "SF Pro Text"
  readonly property int lockscreenClockSize: (lockscreen && lockscreen.clock_size !== undefined) ? lockscreen.clock_size : 196
  readonly property int lockscreenDateSize: (lockscreen && lockscreen.date_size !== undefined) ? lockscreen.date_size : 18
  readonly property bool lockscreenShowWeather: (lockscreen && lockscreen.show_weather !== undefined) ? lockscreen.show_weather : true
  readonly property string lockscreenWeatherStyle: (lockscreen && lockscreen.weather_style === "compact") ? "compact" : "detailed"
  readonly property bool lockscreenShowMedia: (lockscreen && lockscreen.show_media !== undefined) ? lockscreen.show_media : true
  readonly property bool lockscreenShowPower: (lockscreen && lockscreen.show_power !== undefined) ? lockscreen.show_power : true
  readonly property string lockscreenPamConfig: (lockscreen && lockscreen.pam_config) ? lockscreen.pam_config : "login"

  // =========================================================================
  // First-Class Typed Reactive Settings App Accessors
  // =========================================================================
  readonly property real settingsAppFontScale: {
    let raw = (settingsApp && settingsApp.font_scale !== undefined) ? Number(settingsApp.font_scale) : 1.0
    if (isNaN(raw)) return 1.0
    return Math.max(0.85, Math.min(1.35, Math.round(raw * 100) / 100))
  }
  readonly property string settingsAppDensity: {
    let d = (settingsApp && settingsApp.density) ? ("" + settingsApp.density).toLowerCase().trim() : "comfortable"
    if (d === "compact" || d === "spacious") return d
    return "comfortable"
  }
  readonly property real settingsAppDensityScale: settingsAppDensity === "compact" ? 0.86 : (settingsAppDensity === "spacious" ? 1.16 : 1.0)
  readonly property int settingsAppSidebarWidth: Math.max(200, Math.min(320, (settingsApp && settingsApp.sidebar_width !== undefined) ? Math.round(Number(settingsApp.sidebar_width)) : 244))
  readonly property int settingsAppWindowRadius: Math.max(0, Math.min(24, (settingsApp && settingsApp.window_radius !== undefined) ? Math.round(Number(settingsApp.window_radius)) : 12))
  readonly property int settingsAppWindowWidth: Math.max(840, Math.min(1400, (settingsApp && settingsApp.window_width !== undefined) ? Math.round(Number(settingsApp.window_width)) : 980))
  readonly property int settingsAppWindowHeight: Math.max(560, Math.min(960, (settingsApp && settingsApp.window_height !== undefined) ? Math.round(Number(settingsApp.window_height)) : 680))
  readonly property bool settingsAppShowSearch: (settingsApp && settingsApp.show_search !== undefined) ? !!settingsApp.show_search : true
  readonly property bool settingsAppShowStatusCard: (settingsApp && settingsApp.show_status_card !== undefined) ? !!settingsApp.show_status_card : true
  readonly property bool settingsAppShowSubtitles: (settingsApp && settingsApp.show_subtitles !== undefined) ? !!settingsApp.show_subtitles : true
  readonly property bool settingsAppRememberLastPage: (settingsApp && settingsApp.remember_last_page !== undefined) ? !!settingsApp.remember_last_page : true
  readonly property string settingsAppLastPage: (settingsApp && settingsApp.last_page) ? ("" + settingsApp.last_page) : "appearance"
  readonly property string settingsAppWindowRulesApplyMode: (settingsApp && settingsApp.window_rules_apply_mode === "manual") ? "manual" : "auto"
  readonly property bool settingsAppWindowRulesAutoApply: settingsAppWindowRulesApplyMode === "auto"

  function appFontSize(basePx) {
    return Math.max(8, Math.round(basePx * settingsAppFontScale))
  }

  function appRowHeight(basePx) {
    return Math.max(28, Math.round(basePx * Math.max(1.0, settingsAppFontScale) * settingsAppDensityScale))
  }

  function appSpace(basePx) {
    return Math.max(2, Math.round(basePx * settingsAppDensityScale))
  }

  // =========================================================================
  // First-Class Typed Reactive Control Center Grid Accessors
  // =========================================================================
  readonly property var controlCenterNormalized: {
    let _rev = configRevision
    return CCCatalog.sanitizeConfig(controlCenter)
  }
  readonly property string ccPreset: controlCenterNormalized.preset
  readonly property string ccStyle: controlCenterNormalized.style
  readonly property int ccColumns: controlCenterNormalized.columns
  readonly property int ccRows: controlCenterNormalized.rows
  readonly property int ccCellWidth: controlCenterNormalized.cell_width
  readonly property int ccCellHeight: controlCenterNormalized.cell_height
  readonly property int ccGap: controlCenterNormalized.gap
  readonly property int ccRadius: controlCenterNormalized.radius
  readonly property bool ccShowEditButton: controlCenterNormalized.show_edit_button
  readonly property var ccWidgets: controlCenterNormalized.widgets

  // =========================================================================
  // First-Class Typed Reactive Night Light (hyprsunset) Accessors
  // =========================================================================
  readonly property bool nightLightEnabled: (nightLight && nightLight.enabled !== undefined) ? !!nightLight.enabled : false
  readonly property int nightLightTemperature: Math.max(2000, Math.min(6500, (nightLight && nightLight.temperature !== undefined) ? Math.round(Number(nightLight.temperature)) : 3800))

  // =========================================================================
  // First-Class Typed Reactive Game Mode Simple Bar Accessors
  // =========================================================================
  readonly property bool gameModeSimpleBar: (gameMode && gameMode.simple_bar !== undefined) ? !!gameMode.simple_bar : true
  readonly property int gameModeBarHeight: Math.max(26, Math.min(48, (gameMode && gameMode.bar_height !== undefined) ? Math.round(Number(gameMode.bar_height)) : 36))
  readonly property bool gameModeDisableScreenCorners: (gameMode && gameMode.disable_screen_corners !== undefined) ? !!gameMode.disable_screen_corners : true
  readonly property bool gameModeDisableShadows: (gameMode && gameMode.disable_shadows !== undefined) ? !!gameMode.disable_shadows : true
  readonly property bool gameModeSuppressNotifications: (gameMode && gameMode.suppress_notifications !== undefined) ? !!gameMode.suppress_notifications : true
  readonly property bool gameModeShowMetrics: (gameMode && gameMode.show_metrics !== undefined) ? !!gameMode.show_metrics : true
  readonly property bool gameModeShowTray: (gameMode && gameMode.show_tray !== undefined) ? !!gameMode.show_tray : true

  // Computed active geometry (reactive to formFactor and configRevision)
  readonly property var activeGeometry: {
    let _rev = configRevision
    return isNotch ? notch : island
  }

  // =========================================================================
  // Canonical Paths & Directories
  // =========================================================================
  readonly property string userConfigPath: Quickshell.env("XDG_CONFIG_HOME") ? (Quickshell.env("XDG_CONFIG_HOME") + "/ogsShell/config.json") : (Quickshell.env("HOME") ? (Quickshell.env("HOME") + "/.config/ogsShell/config.json") : "")
  readonly property string userConfigDir: {
    let p = userConfigPath
    if (!p) return ""
    let idx = p.lastIndexOf("/")
    return idx !== -1 ? p.substring(0, idx) : ""
  }

  readonly property string workspaceConfigPath: {
    let u = Qt.resolvedUrl("../config.json").toString()
    if (u.startsWith("file://")) {
      return u.substring(7)
    }
    let home = Quickshell.env("HOME") || "/home/excalibur"
    return home + "/Workspace/projects/OgsShell-qs/shell/config.json"
  }
  readonly property string workspaceConfigDir: {
    let p = workspaceConfigPath
    if (!p) return ""
    let idx = p.lastIndexOf("/")
    return idx !== -1 ? p.substring(0, idx) : ""
  }

  readonly property string sharedConfigPath: {
    let u = Qt.resolvedUrl("../../shared/app_configs/shell/config.json").toString()
    if (u.startsWith("file://")) {
      return u.substring(7)
    }
    let home = Quickshell.env("HOME") || "/home/excalibur"
    return home + "/Workspace/projects/OgsShell-qs/shared/app_configs/shell/config.json"
  }

  readonly property string shellConfigPath: {
    let u = Qt.resolvedUrl("../../shell/config.json").toString()
    if (u.startsWith("file://")) {
      return u.substring(7)
    }
    let home = Quickshell.env("HOME") || "/home/excalibur"
    return home + "/Workspace/projects/OgsShell-qs/shell/config.json"
  }

  readonly property string settingsConfigPath: {
    let u = Qt.resolvedUrl("../../settings_app/config.json").toString()
    if (u.startsWith("file://")) {
      return u.substring(7)
    }
    let home = Quickshell.env("HOME") || "/home/excalibur"
    return home + "/Workspace/projects/OgsShell-qs/settings_app/config.json"
  }

  property string _pendingWriteJson: ""
  property bool _pendingWriteAllPaths: true

  Process {
    id: syncProc
    onExited: {
      if (root._pendingWriteJson.length > 0) {
        let nextJson = root._pendingWriteJson
        let allPaths = root._pendingWriteAllPaths
        root._pendingWriteJson = ""
        root._launchWriteProc(nextJson, allPaths)
      }
    }
  }

  Timer {
    id: writeDebounceTimer
    interval: 120
    repeat: false
    onTriggered: {
      if (root._pendingWriteJson.length > 0 && !syncProc.running) {
        let nextJson = root._pendingWriteJson
        let allPaths = root._pendingWriteAllPaths
        root._pendingWriteJson = ""
        root._launchWriteProc(nextJson, allPaths)
      }
    }
  }

  function _launchWriteProc(jsonContent, writeAllPaths) {
    if (!jsonContent || jsonContent.trim().length === 0) return
    // Write mirrors first and canonical userConfigPath LAST via atomic os.replace
    let paths = writeAllPaths
      ? [
          root.sharedConfigPath,
          root.settingsConfigPath,
          root.shellConfigPath,
          root.workspaceConfigPath,
          root.userConfigPath
        ]
      : [
          root.sharedConfigPath,
          root.settingsConfigPath,
          root.userConfigPath
        ]

    let pyScript = "import os\n" +
      "content = " + JSON.stringify(jsonContent) + "\n" +
      "pid = os.getpid()\n" +
      "seen = set()\n" +
      "for path in " + JSON.stringify(paths) + ":\n" +
      "    if not path:\n" +
      "        continue\n" +
      "    real = os.path.realpath(path)\n" +
      "    if real in seen:\n" +
      "        continue\n" +
      "    seen.add(real)\n" +
      "    try:\n" +
      "        if os.path.exists(path):\n" +
      "            with open(path, 'r', encoding='utf-8') as rf:\n" +
      "                if rf.read() == content:\n" +
      "                    continue\n" +
      "        d = os.path.dirname(path)\n" +
      "        os.makedirs(d, exist_ok=True)\n" +
      "        tmp = f'{path}.tmp.{pid}'\n" +
      "        with open(tmp, 'w', encoding='utf-8') as f:\n" +
      "            f.write(content)\n" +
      "            f.flush()\n" +
      "            os.fsync(f.fileno())\n" +
      "        os.replace(tmp, path)\n" +
      "    except Exception:\n" +
      "        pass\n"

    syncProc.command = ["python3", "-c", pyScript]
    syncProc.running = true
  }

  function writeConfig(jsonContent, immediate) {
    if (!jsonContent || jsonContent.trim().length === 0) return
    if (!syncProc.running) {
      writeDebounceTimer.stop()
      root._pendingWriteJson = ""
      root._launchWriteProc(jsonContent, true)
      return
    }
    root._pendingWriteJson = jsonContent
    root._pendingWriteAllPaths = true
    if (immediate) {
      writeDebounceTimer.stop()
    } else {
      writeDebounceTimer.restart()
    }
  }

  function syncToUserConfig(jsonContent) {
    if (!jsonContent || jsonContent.trim().length === 0) return
    root._pendingWriteJson = jsonContent
    root._pendingWriteAllPaths = false
    if (!syncProc.running) {
      let nextJson = root._pendingWriteJson
      root._pendingWriteJson = ""
      root._launchWriteProc(nextJson, false)
    }
  }

  function _applyFields(cfg) {
    if (!cfg) return
    if (cfg.form_factor !== undefined) root.formFactor = cfg.form_factor
    if (cfg.theme !== undefined) {
      root.theme = cfg.theme
      Style.applyThemeById(cfg.theme)
    }
    if (cfg.show_pinned_system_metrics !== undefined) root.showPinnedSystemMetrics = cfg.show_pinned_system_metrics
    if (cfg.focus_mode !== undefined) root.focusMode = cfg.focus_mode
    if (cfg.island) root.island = Object.assign({}, root.island, cfg.island)
    if (cfg.notch) root.notch = Object.assign({}, root.notch, cfg.notch)
    if (cfg.notifications) root.notifications = Object.assign({}, root.notifications, cfg.notifications)
    if (cfg.typography) {
      root.typography = Object.assign({}, root.typography, cfg.typography)
      if (root.fontDisplay) Style.fontDisplay = root.fontDisplay
      if (root.fontText) Style.fontText = root.fontText
      if (root.fontWeightDisplayInt !== undefined) Style.fontWeightDisplay = root.fontWeightDisplayInt
      if (root.fontWeightDisplay) Style.fontWeightDisplayName = root.fontWeightDisplay
    }
    if (cfg.animation) root.animation = Object.assign({}, root.animation, cfg.animation)
    if (cfg.screen_corners) root.screenCorners = Object.assign({}, root.screenCorners, cfg.screen_corners)
    if (cfg.audio) root.audio = Object.assign({}, root.audio, cfg.audio)
    if (cfg.audio_feedback) root.audioFeedback = Object.assign({}, root.audioFeedback, cfg.audio_feedback)
    if (cfg.corner_hud) root.cornerHud = Object.assign({}, root.cornerHud, cfg.corner_hud)
    if (cfg.corner_tray) root.cornerTray = Object.assign({}, root.cornerTray, cfg.corner_tray)
    if (cfg.shadows) root.shadows = Object.assign({}, root.shadows, cfg.shadows)
    if (cfg.currency) root.currency = Object.assign({}, root.currency, cfg.currency)
    if (cfg.weather) root.weather = Object.assign({}, root.weather, cfg.weather)
    if (cfg.color_picker) root.colorPicker = Object.assign({}, root.colorPicker, cfg.color_picker)
    if (cfg.lockscreen) root.lockscreen = Object.assign({}, root.lockscreen, cfg.lockscreen)
    if (cfg.settings_app) root.settingsApp = Object.assign({}, root.settingsApp, cfg.settings_app)
    if (cfg.control_center) root.controlCenter = CCCatalog.sanitizeConfig(Object.assign({}, root.controlCenter, cfg.control_center))
    if (cfg.night_light) root.nightLight = Object.assign({}, root.nightLight, cfg.night_light)
    if (cfg.game_mode) root.gameMode = Object.assign({}, root.gameMode, cfg.game_mode)
  }

  function _buildFullObject() {
    return {
      "form_factor": root.formFactor,
      "theme": root.theme,
      "show_pinned_system_metrics": root.showPinnedSystemMetrics,
      "focus_mode": root.focusMode,
      "typography": root.typography,
      "island": root.island,
      "notch": root.notch,
      "notifications": root.notifications,
      "animation": root.animation,
      "screen_corners": root.screenCorners,
      "audio": root.audio,
      "audio_feedback": root.audioFeedback,
      "corner_hud": root.cornerHud,
      "corner_tray": root.cornerTray,
      "shadows": root.shadows,
      "currency": root.currency,
      "weather": root.weather,
      "color_picker": root.colorPicker,
      "lockscreen": root.lockscreen,
      "settings_app": root.settingsApp,
      "control_center": root.controlCenter,
      "night_light": root.nightLight,
      "game_mode": root.gameMode
    }
  }

  function saveConfig(cfg) {
    if (!cfg) return
    // Guarantee disk config is hydrated before persisting so cold-boot IPC events
    // can never clobber user settings with hardcoded defaults.
    if (!root.initialLoadDone) {
      root._hydrateSyncFromFileView()
    }
    root._applyFields(cfg)

    let full = root._buildFullObject()
    let jsonStr = JSON.stringify(full, null, 2)
    root.lastLoadedWorkspaceHash = jsonStr.trim()
    root.lastLoadedUserHash = jsonStr.trim()
    if (root.initialLoadDone) {
      root.writeConfig(jsonStr, false)
    }
    root.configRevision++
    root.configUpdated(full)
  }

  function updateTheme(themeId) {
    if (!themeId) return
    let norm = themeId.toLowerCase().trim()
    if (root.theme === norm && Style.activeThemeId === norm) return
    // On cold boot before config.json is loaded, only sync memory (never clobber disk!)
    if (!root.initialLoadDone) {
      root._hydrateSyncFromFileView()
    }
    if (!root.initialLoadDone) {
      root.theme = norm
      Style.applyThemeById(norm)
      return
    }
    root.theme = norm
    Style.applyThemeById(norm)
    saveConfig({ "theme": norm })
  }

  // Content change hash trackers to avoid infinite write cycles
  property string lastLoadedWorkspaceHash: ""
  property string lastLoadedUserHash: ""

  // Synchronous preload FileViews so Config is hydrated before any IPC message arrives
  FileView {
    id: preloadUserFile
    path: root.userConfigPath
    preload: true
    printErrors: false
  }

  FileView {
    id: preloadWorkspaceFile
    path: root.workspaceConfigPath
    preload: true
    printErrors: false
  }

  function _hydrateSyncFromFileView() {
    if (root.initialLoadDone) return
    let userTxt = preloadUserFile ? (preloadUserFile.text() || "").trim() : ""
    if (userTxt.length > 0) {
      root.lastLoadedUserHash = userTxt
      root.lastLoadedWorkspaceHash = userTxt
      root.loadConfigString(userTxt, false)
      return
    }
    let wsTxt = preloadWorkspaceFile ? (preloadWorkspaceFile.text() || "").trim() : ""
    if (wsTxt.length > 0) {
      root.lastLoadedWorkspaceHash = wsTxt
      root.loadConfigString(wsTxt, true)
    }
  }

  // =========================================================================
  // Real-Time inotify Watcher Process
  // Watches ONLY close_write and moved_to (atomic writes), never partial modify
  // =========================================================================
  Process {
    id: inotifyProc
    command: {
      let dirs = []
      if (root.userConfigDir && root.userConfigDir.length > 0) dirs.push(root.userConfigDir)
      if (root.workspaceConfigDir && root.workspaceConfigDir.length > 0 && dirs.indexOf(root.workspaceConfigDir) === -1) dirs.push(root.workspaceConfigDir)
      return ["inotifywait", "-m", "-e", "close_write,moved_to", "--format", "%w%f"].concat(dirs)
    }
    running: root.userConfigDir.length > 0 || root.workspaceConfigDir.length > 0
    stdout: SplitParser {
      onRead: path => {
        let clean = path ? path.trim() : ""
        if (clean.endsWith("/config.json") || clean === "config.json") {
          // Ignore inotify echoes while our own debounced write is pending
          if (writeDebounceTimer.running || syncProc.running) return
          if (clean === root.userConfigPath || clean.indexOf("ogsShell/config.json") !== -1) {
            triggerUserRead()
          } else if (clean === root.workspaceConfigPath || clean.indexOf("shell/config.json") !== -1) {
            triggerWorkspaceRead()
          }
        }
      }
    }
    onExited: {
      inotifyRestartTimer.restart()
    }
  }

  Timer {
    id: inotifyRestartTimer
    interval: 1000
    repeat: false
    onTriggered: {
      if (!inotifyProc.running && (root.userConfigDir.length > 0 || root.workspaceConfigDir.length > 0)) {
        inotifyProc.running = true
      }
    }
  }

  // =========================================================================
  // Fresh Disk Readers (Zero-Cache Process-driven Reads)
  // =========================================================================
  function triggerWorkspaceRead() {
    if (readWorkspaceConfigProc.running) {
      readWorkspaceConfigProc.running = false
    }
    readWorkspaceConfigProc.buffer = ""
    readWorkspaceConfigProc.running = true
  }

  function triggerUserRead() {
    if (readUserConfigProc.running) {
      readUserConfigProc.running = false
    }
    readUserConfigProc.buffer = ""
    readUserConfigProc.running = true
  }

  Process {
    id: readWorkspaceConfigProc
    command: ["cat", root.workspaceConfigPath]
    running: false
    property string buffer: ""
    stdout: SplitParser {
      onRead: data => {
        readWorkspaceConfigProc.buffer += data + "\n"
      }
    }
    onExited: {
      let content = readWorkspaceConfigProc.buffer.trim()
      readWorkspaceConfigProc.buffer = ""
      if (writeDebounceTimer.running || syncProc.running) return
      if (content.length > 0 && content !== root.lastLoadedWorkspaceHash && content !== root.lastLoadedUserHash) {
        root.lastLoadedWorkspaceHash = content
        root.loadConfigString(content, true)
      }
    }
  }

  Process {
    id: readUserConfigProc
    command: ["cat", root.userConfigPath]
    running: false
    property string buffer: ""
    stdout: SplitParser {
      onRead: data => {
        readUserConfigProc.buffer += data + "\n"
      }
    }
    onExited: {
      let content = readUserConfigProc.buffer.trim()
      readUserConfigProc.buffer = ""
      if (writeDebounceTimer.running || syncProc.running) return
      if (content.length > 0 && content !== root.lastLoadedUserHash) {
        root.lastLoadedUserHash = content
        root.lastLoadedWorkspaceHash = content
        root.loadConfigString(content, false)
      }
    }
  }

  // Fallback Polling Timer: Active ONLY if inotifywait is not running (0 forks/sec during normal operation)
  Timer {
    id: fallbackPollTimer
    interval: 2000
    repeat: true
    running: !inotifyProc.running
    onTriggered: {
      if (!writeDebounceTimer.running && !syncProc.running && !readUserConfigProc.running && root.userConfigPath.length > 0) {
        readUserConfigProc.buffer = ""
        readUserConfigProc.running = true
      }
    }
  }

  function loadConfigString(jsonStr, shouldSyncToUser) {
    if (!jsonStr || jsonStr.trim().length === 0) return
    try {
      let cfg = JSON.parse(jsonStr)
      if (cfg.form_factor !== undefined) root.formFactor = cfg.form_factor
      if (cfg.theme !== undefined) {
        if (!root.initialLoadDone && Style.themeConfigLoaded && Style.activeThemeId && Style.activeThemeId.length > 0) {
          root.theme = Style.activeThemeId
        } else {
          root.theme = cfg.theme
          Style.applyThemeById(cfg.theme)
        }
      } else if (Style.activeThemeId) {
        root.theme = Style.activeThemeId
      }
      root.initialLoadDone = true
      if (cfg.show_pinned_system_metrics !== undefined) root.showPinnedSystemMetrics = cfg.show_pinned_system_metrics
      if (cfg.focus_mode !== undefined) root.focusMode = cfg.focus_mode
      if (cfg.island) root.island = Object.assign({}, root.island, cfg.island)
      if (cfg.notch) root.notch = Object.assign({}, root.notch, cfg.notch)
      if (cfg.notifications) root.notifications = Object.assign({}, root.notifications, cfg.notifications)
      if (cfg.typography) {
        root.typography = Object.assign({}, root.typography, cfg.typography)
        if (root.fontDisplay) Style.fontDisplay = root.fontDisplay
        if (root.fontText) Style.fontText = root.fontText
        if (root.fontWeightDisplayInt !== undefined) Style.fontWeightDisplay = root.fontWeightDisplayInt
        if (root.fontWeightDisplay) Style.fontWeightDisplayName = root.fontWeightDisplay
      }
      if (cfg.animation) root.animation = Object.assign({}, root.animation, cfg.animation)
      if (cfg.screen_corners) root.screenCorners = Object.assign({}, root.screenCorners, cfg.screen_corners)
      if (cfg.audio) root.audio = Object.assign({}, root.audio, cfg.audio)
      if (cfg.audio_feedback) root.audioFeedback = Object.assign({}, root.audioFeedback, cfg.audio_feedback)
      if (cfg.corner_hud) root.cornerHud = Object.assign({}, root.cornerHud, cfg.corner_hud)
      if (cfg.corner_tray) root.cornerTray = Object.assign({}, root.cornerTray, cfg.corner_tray)
      if (cfg.shadows) root.shadows = Object.assign({}, root.shadows, cfg.shadows)
      if (cfg.currency) root.currency = Object.assign({}, root.currency, cfg.currency)
      if (cfg.weather) root.weather = Object.assign({}, root.weather, cfg.weather)
      if (cfg.color_picker) root.colorPicker = Object.assign({}, root.colorPicker, cfg.color_picker)
      if (cfg.lockscreen) root.lockscreen = Object.assign({}, root.lockscreen, cfg.lockscreen)
      if (cfg.settings_app) root.settingsApp = Object.assign({}, root.settingsApp, cfg.settings_app)
      if (cfg.control_center) root.controlCenter = CCCatalog.sanitizeConfig(Object.assign({}, root.controlCenter, cfg.control_center))
      if (cfg.night_light) root.nightLight = Object.assign({}, root.nightLight, cfg.night_light)
      if (cfg.game_mode) root.gameMode = Object.assign({}, root.gameMode, cfg.game_mode)

      root.configRevision++
      root.configUpdated(cfg)

      if (shouldSyncToUser) {
        root.lastLoadedUserHash = jsonStr.trim()
        root.syncToUserConfig(jsonStr)
      }

      console.log("[Config] Loaded configuration. Mode:", root.formFactor, "Theme:", root.theme, "Notch Height:", root.notchIdleHeight, "Clock Idle Size:", root.clockIdleSize, "Revision:", root.configRevision)
    } catch (e) {
      console.warn("[Config] Error parsing config.json:", e)
    }
  }

  Component.onCompleted: {
    // Hydrate synchronously from canonical ~/.config/ogsShell/config.json first
    root._hydrateSyncFromFileView()
    if (root.fontDisplay) Style.fontDisplay = root.fontDisplay
    if (root.fontText) Style.fontText = root.fontText
    if (root.fontWeightDisplayInt !== undefined) Style.fontWeightDisplay = root.fontWeightDisplayInt
    if (root.fontWeightDisplay) Style.fontWeightDisplayName = root.fontWeightDisplay
    if (!root.initialLoadDone) {
      triggerUserRead()
    }
  }

  Component.onDestruction: {
    if (root._pendingWriteJson.length > 0 && !syncProc.running) {
      writeDebounceTimer.stop()
      let nextJson = root._pendingWriteJson
      root._pendingWriteJson = ""
      root._launchWriteProc(nextJson, root._pendingWriteAllPaths)
    }
  }
}
