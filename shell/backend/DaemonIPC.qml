import QtQuick
import Quickshell
import Quickshell.Io
import ".."

Item {
  id: root

  // Telemetry & Metrics
  property var cpu: ({ "cpu_percent": 0, "cpu_temp": 0 })
  property var ram: ({ "ram_used_mb": 0, "ram_total_mb": 0, "ram_percent": 0 })
  property var gpu: ({ "gpu_temp": 0, "gpu_percent": 0 })
  property var net: ({ "rx_bytes_sec": 0, "tx_bytes_sec": 0, "interface": "", "is_connected": false })

  // Wi-Fi, Network & Bluetooth
  property var wifi: ({ "connected": false, "ssid": "", "signal": 0 })
  property bool isScanningWifi: false
  property var networkDetails: null
  property var savedWifiProfiles: []
  property var wiredConnections: []
  property var bluetooth: ({ "adapter_powered": false, "discovering": false, "devices": [] })

  // Alarms
  property var alarms: []

  // Calendar & Holidays
  property var calendarEvents: []
  property var currentMonthData: ({ "year": new Date().getFullYear(), "month": new Date().getMonth() + 1, "holidays": [], "events": [] })
  property var holidays: []
  property bool isSyncingHolidays: false

  readonly property string calendarEventsFilePath: {
    let xdg = Quickshell.env("XDG_CONFIG_HOME");
    if (xdg && xdg.trim().length > 0) return xdg.trim() + "/ogsShell/calendar_events.json";
    let home = Quickshell.env("HOME") || "/home/excalibur";
    return home + "/.config/ogsShell/calendar_events.json";
  }

  FileView {
    id: calendarEventsFile
    path: root.calendarEventsFilePath
    preload: true
    printErrors: false
    onTextChanged: root.loadCalendarEventsFromDisk(text())
  }

  function loadCalendarEventsFromDisk(jsonStr) {
    if (!jsonStr || jsonStr.trim().length === 0) return;
    try {
      let parsed = JSON.parse(jsonStr);
      if (Array.isArray(parsed)) {
        root.calendarEvents = parsed;
      }
    } catch (e) {
      console.warn("[DaemonIPC] Failed to parse calendar_events.json:", e);
    }
  }

  // Notifications, DND & Rules
  property var notifications: []
  property bool dndEnabled: false
  property var notificationRules: []
  property int unreadNotificationCount: 0

  // Clipboard & Pinned Favorites
  property var clipboardHistory: []
  property var pinnedClipboardItems: []

  // Keyboard Layout
  property var keyboardLayout: ({
    "device_name": "",
    "current_layout_index": 0,
    "current_keymap": "Turkish",
    "current_short_code": "TR",
    "current_layout_code": "tr",
    "configured_layouts": ["tr"],
    "configured_variants": ["alt"]
  })
  property var availableKeyboardLayouts: []

  // Theme Management & Multi-App Dispatcher
  property var currentTheme: ({ "id": (Style.activeThemeId || "everforest"), "name": (Style.activeThemeName || "Everforest Dark"), "colors": {} })
  property var availableThemes: []
  property var enabledThemeAdapters: ({})
  property var themeWallpapers: []
  property string activeWallpaper: ""

  // App Launcher Subsystem
  property var launcherApps: []
  property var launcherSearchResults: []
  property string launcherLastQuery: ""

  // Currency Converter Subsystem
  property var currencyRates: null

  // Weather Forecast & Geocoding Subsystem
  property var weatherState: null
  property var weatherCitySearchResults: []
  property string weatherCitySearchQuery: ""
  property string _lastWeatherCfgSig: ""

  // Color Picker (hyprpicker) Subsystem
  property var colorPickerState: ({
    "active_format": "hex",
    "lowercase_hex": false,
    "is_picking": false,
    "config": {
      "default_format": "hex",
      "lowercase_hex": false,
      "zoom_scale": 5,
      "lens_radius": 100,
      "render_inactive": true,
      "max_history": 30
    },
    "history": [],
    "favorites": []
  })
  property var lastPickedColor: null
  property bool isColorPicking: false
  property string _lastColorPickerCfgSig: ""

  Connections {
    target: Config
    function onConfigUpdated(cfg) {
      if (!root.isConnected) return;
      let sig = Config.weatherEnabled + "|" + Config.weatherUnit + "|" + Config.weatherWindUnit + "|" + Config.weatherSyncIntervalMin + "|" + Config.weatherAlertsEnabled;
      if (root._lastWeatherCfgSig.length > 0 && root._lastWeatherCfgSig !== sig) {
        root.reloadWeatherConfig();
      }
      root._lastWeatherCfgSig = sig;

      let cpSig = Config.colorPickerDefaultFormat + "|" + Config.colorPickerLowercaseHex + "|" + Config.colorPickerZoomScale + "|" + Config.colorPickerLensRadius + "|" + Config.colorPickerRenderInactive + "|" + Config.colorPickerMaxHistory;
      if (root._lastColorPickerCfgSig.length > 0 && root._lastColorPickerCfgSig !== cpSig) {
        root.reloadColorPickerConfig();
      }
      root._lastColorPickerCfgSig = cpSig;
    }
  }

  // Screen Capture, OCR & Recording Subsystem
  property bool isRecording: false
  property int recordingDuration: 0
  property string lastScreenshotPath: ""
  property string lastOcrText: ""
  property string frozenScreenPath: ""

  // Hyprland Subsystem (Profiles, Borders, Bezier Physics & Window Rules)
  property var hyprState: null
  property string hyprPreviewOutput: ""
  property var windowRulesState: null
  property var activeWindows: []

  // Keyring Subsystem (Prompt requests & security modals)
  property var activeKeyringPrompt: null

  // High-Priority Signals
  signal alarmTriggered(var payload)
  signal calendarReminderTriggered(var payload)
  signal notificationReceived(var payload)
  signal clipboardItemCopied(var payload)
  signal capsLockChanged(var payload)
  signal keyboardLayoutUpdated(var payload)
  signal themeChanged(var payload)
  signal wallpapersUpdated(var payload)
  signal launcherResultsUpdated(var payload)
  signal appLaunched(var payload)
  signal currencyRatesUpdated(var payload)
  signal weatherUpdated(var payload)
  signal weatherCitySearchUpdated(var payload)
  signal colorPicked(var payload)
  signal colorHistoryUpdated(var payload)
  signal networkDetailsUpdated(var payload)
  signal wiredConnectionsUpdated(var payload)
  signal cleanupDuplicatesCompleted(var payload)
  signal wifiScanStarted()
  signal wifiScanCompleted(var payload)
  signal launcherToggled()
  signal launcherOpened()
  signal launcherClosed()
  signal appToggleRequested(var payload)
  signal appOpenRequested(var payload)
  signal appCloseRequested(var payload)
  signal screenFrozen(var payload)
  signal screenshotCaptured(var payload)
  signal ocrCompleted(var payload)
  signal recordingStateUpdated(var payload)
  signal recordingFinished(var payload)
  signal hyprStateReceived(var payload)
  signal hyprPreviewResult(var payload)
  signal windowRulesUpdated(var payload)
  signal windowRulesError(string message)
  signal activeWindowsReceived(var payload)
  signal windowPickStarted()
  signal windowPicked(var payload)
  signal keyringPromptRequested(var payload)
  signal keyringPromptDismissed(var payload)

  // Network & DNS Helpers
  function requestNetworkDetails(ssidOrUUID) {
    sendAction("get_network_details", { "ssid_or_uuid": ssidOrUUID || "" });
  }

  function requestWiredConnections() {
    sendAction("get_wired_connections", {});
  }

  function setConnectionDNS(ssidOrUUID, dnsArray, ignoreAuto) {
    sendAction("set_connection_dns", {
      "ssid_or_uuid": ssidOrUUID || "",
      "dns": dnsArray || [],
      "ignore_auto_dns": !!ignoreAuto
    });
  }

  function setConnectionIPv6(ssidOrUUID, disabled) {
    sendAction("set_connection_ipv6", {
      "ssid_or_uuid": ssidOrUUID || "",
      "disabled": !!disabled
    });
  }

  function cleanupDuplicateProfiles(ssid) {
    sendAction("cleanup_duplicate_profiles", {
      "ssid": ssid || ""
    });
  }

  // Hyprland Subsystem Helpers
  function getHyprState() {
    sendAction("get_hypr_state", {});
  }

  function setHyprProfile(category, name) {
    sendAction("set_hypr_profile", {
      "category": category || "",
      "name": name || ""
    });
  }

  function previewHyprEval(luaCode) {
    sendAction("preview_hypr_eval", {
      "lua": luaCode || ""
    });
  }

  function saveCustomCurve(name, points) {
    sendAction("save_custom_curve", {
      "name": name || "",
      "points": points || []
    });
  }

  function saveCustomBorder(config) {
    sendAction("save_custom_border", config || {});
  }

  function applyHyprAppearance(appearanceObj, presetId) {
    sendAction("apply_hypr_appearance", {
      "appearance": appearanceObj || {},
      "preset_id": presetId || ""
    });
  }

  function applyHyprAnimations(animationsObj, presetId) {
    sendAction("apply_hypr_animations", {
      "animations": animationsObj || {},
      "preset_id": presetId || ""
    });
  }

  function applyHyprPreset(kind, presetId) {
    sendAction("apply_hypr_preset", {
      "kind": kind || "",
      "preset_id": presetId || ""
    });
  }

  function saveHyprPreset(kind, name, description) {
    sendAction("save_hypr_preset", {
      "kind": kind || "",
      "name": name || "",
      "description": description || ""
    });
  }

  function deleteHyprPreset(kind, presetId) {
    sendAction("delete_hypr_preset", {
      "kind": kind || "",
      "preset_id": presetId || ""
    });
  }

  function setHyprGameMode(enabled) {
    sendAction("set_hypr_gamemode", {
      "enabled": !!enabled
    });
  }

  // Hyprland Window Rules Helpers
  function getWindowRules() {
    sendAction("get_window_rules", {});
  }

  function saveWindowRule(ruleObj, autoApply) {
    sendAction("save_window_rule", {
      "rule": ruleObj || {},
      "auto_apply": autoApply !== undefined ? !!autoApply : true
    });
  }

  function deleteWindowRule(id, autoApply) {
    sendAction("delete_window_rule", {
      "id": id || "",
      "auto_apply": autoApply !== undefined ? !!autoApply : true
    });
  }

  function toggleWindowRule(id, enabled, autoApply) {
    sendAction("toggle_window_rule", {
      "id": id || "",
      "enabled": !!enabled,
      "auto_apply": autoApply !== undefined ? !!autoApply : true
    });
  }

  function reorderWindowRules(ids, autoApply) {
    sendAction("reorder_window_rules", {
      "ids": ids || [],
      "auto_apply": autoApply !== undefined ? !!autoApply : true
    });
  }

  function duplicateWindowRule(id, autoApply) {
    sendAction("duplicate_window_rule", {
      "id": id || "",
      "auto_apply": autoApply !== undefined ? !!autoApply : true
    });
  }

  function applyWindowRules() {
    sendAction("apply_window_rules", {});
  }

  function getActiveWindows() {
    sendAction("get_active_windows", {});
  }

  function startWindowPick() {
    sendAction("start_window_pick", {});
  }

  function submitWindowPick(payload) {
    sendAction("window_picked", payload || {});
  }

  // Keyring Prompt Helpers
  function submitKeyringPassword(id, password, remember) {
    sendAction("keyring_submit_response", {
      "id": id || "",
      "password": password || "",
      "remember": remember !== undefined ? remember : true
    });
  }

  function confirmKeyringAction(id, confirmed, remember) {
    sendAction("keyring_confirm_response", {
      "id": id || "",
      "confirmed": confirmed !== undefined ? confirmed : true,
      "remember": remember !== undefined ? remember : true
    });
  }

  function cancelKeyringPrompt(id) {
    sendAction("keyring_cancel_response", {
      "id": id || ""
    });
  }

  function requestSavedWifiProfiles() {
    sendAction("get_saved_wifi_profiles", {});
  }

  function scanWifi() {
    root.isScanningWifi = true;
    root.wifiScanStarted();
    sendAction("scan_wifi", {});
    sendAction("get_active_wifi", {});
    wifiScanSafetyTimer.restart();
  }

  Timer {
    id: wifiScanSafetyTimer
    interval: 8000
    repeat: false
    onTriggered: {
      root.isScanningWifi = false;
    }
  }

  // Send JSON RPC Action to daemon
  function sendAction(name, args) {
    if (!socket || !socket.connected) {
      console.log("[DaemonIPC] Warning: Socket not connected. Cannot send action:", name);
      return;
    }
    if (name === "scan_wifi") {
      root.isScanningWifi = true;
      root.wifiScanStarted();
      wifiScanSafetyTimer.restart();
    }
    let packet = JSON.stringify({
      "name": name,
      "args": args || {}
    }) + "\n";
    console.log("[DaemonIPC] Sending action:", name, JSON.stringify(args || {}));
    socket.write(packet);
  }

  // Keyboard Layout Helpers
  function switchKeyboardLayout(target) {
    sendAction("switch_keyboard_layout", {
      "target": target || "next",
      "device": "all"
    });
  }

  function setConfiguredKeyboardLayouts(layouts, variants) {
    sendAction("set_configured_layouts", {
      "layouts": layouts || ["tr"],
      "variants": variants || []
    });
  }

  function requestKeyboardLayout() {
    sendAction("get_keyboard_layout", {});
  }

  function requestAvailableKeyboardLayouts() {
    sendAction("get_available_system_layouts", {});
  }

  // Clipboard Helpers
  function requestClipboardHistory(limit, query) {
    sendAction("get_clipboard_history", {
      "limit": limit || 50,
      "query": query || ""
    });
  }

  function copyClipboardItem(id, text) {
    sendAction("copy_clipboard_item", {
      "id": id || "",
      "text": text || ""
    });
  }

  function deleteClipboardItem(id) {
    sendAction("delete_clipboard_item", { "id": id });
  }

  function clearClipboardHistory() {
    sendAction("clear_clipboard_history", {});
  }

  function pinClipboardItem(id, text, label) {
    sendAction("pin_clipboard_item", {
      "id": id || "",
      "text": text || "",
      "label": label || ""
    });
  }

  function unpinClipboardItem(id) {
    sendAction("unpin_clipboard_item", { "id": id });
  }

  function requestPinnedClipboardItems() {
    sendAction("get_pinned_clipboard_items", {});
  }

  // Notification Helpers
  function addNotification(appName, summary, body, icon, urgency) {
    let urgStr = "normal";
    if (typeof urgency === "number") {
      if (urgency === 0) urgStr = "low";
      else if (urgency === 2) urgStr = "critical";
      else urgStr = "normal";
    } else if (typeof urgency === "string" && urgency.trim().length > 0) {
      urgStr = urgency.trim().toLowerCase();
    }

    sendAction("add_notification", {
      "app_name": appName || "System",
      "summary": summary || "Notification",
      "body": body || "",
      "icon": icon || "",
      "urgency": urgStr
    });
  }

  function requestNotifications() {
    sendAction("get_notifications", {});
  }

  function deleteNotification(id) {
    sendAction("delete_notification", { "id": id });
  }

  function clearNotifications() {
    sendAction("clear_notifications", {});
  }

  function markNotificationRead(id) {
    sendAction("mark_notification_read", { "id": id });
  }

  function markAllNotificationsRead() {
    sendAction("mark_notification_read", { "all": true });
  }

  function toggleDND(enabled) {
    if (enabled !== undefined) {
      sendAction("toggle_dnd", { "enabled": enabled });
    } else {
      sendAction("toggle_dnd", {});
    }
  }

  function setNotificationRule(appName, mode, soundEnabled) {
    sendAction("set_notification_rule", {
      "app_name": appName,
      "mode": mode || "normal",
      "sound_enabled": soundEnabled !== undefined ? soundEnabled : false
    });
  }

  function deleteNotificationRule(appName) {
    sendAction("delete_notification_rule", { "app_name": appName });
  }

  function requestNotificationRules() {
    sendAction("get_notification_rules", {});
  }

  function updateUnreadCount() {
    let count = 0;
    if (root.notifications && root.notifications.length) {
      for (let i = 0; i < root.notifications.length; i++) {
        if (!root.notifications[i].read) {
          count++;
        }
      }
    }
    root.unreadNotificationCount = count;
  }

  // Calendar Helpers
  function requestCalendarMonth(year, month) {
    sendAction("get_calendar_month", { "year": year, "month": month });
  }

  function addCalendarEvent(title, date, timeStr, notifyBefore, description, allDay, color) {
    let args = {
      "title": title,
      "date": date,
      "time": allDay ? "" : (timeStr || ""),
      "all_day": !!allDay,
      "notify_before_minutes": (notifyBefore !== undefined && notifyBefore !== null) ? notifyBefore : 15
    };
    if (description !== undefined && description !== null && ("" + description).trim().length > 0) {
      args["description"] = ("" + description).trim();
    }
    if (color !== undefined && color !== null && ("" + color).trim().length > 0) {
      args["color"] = ("" + color).trim();
    }
    sendAction("add_calendar_event", args);
  }

  function updateCalendarEvent(id, fields) {
    if (!id) return;
    let args = { "id": id };
    if (fields) {
      if (fields.title !== undefined) args["title"] = fields.title;
      if (fields.description !== undefined) args["description"] = fields.description;
      if (fields.date !== undefined) args["date"] = fields.date;
      if (fields.time !== undefined) args["time"] = fields.time;
      if (fields.all_day !== undefined) args["all_day"] = !!fields.all_day;
      if (fields.color !== undefined) args["color"] = fields.color;
      if (fields.completed !== undefined) args["completed"] = !!fields.completed;
      if (fields.notify_before_minutes !== undefined) args["notify_before_minutes"] = fields.notify_before_minutes;
    }
    sendAction("update_calendar_event", args);
  }

  function deleteCalendarEvent(id) {
    sendAction("delete_calendar_event", { "id": id });
  }

  function toggleCalendarEvent(id, completed) {
    sendAction("toggle_calendar_event", { "id": id, "completed": completed });
  }

  function requestHolidays(year) {
    sendAction("get_holidays", { "year": year || new Date().getFullYear() });
  }

  function syncHolidays(year) {
    root.isSyncingHolidays = true;
    sendAction("sync_holidays", { "year": year || new Date().getFullYear() });
  }

  // Alarm Helpers
  function addAlarm(timeStr, label, days, soundPath) {
    sendAction("add_alarm", {
      "time": timeStr,
      "label": label || "Alarm",
      "days": days || [],
      "sound_path": soundPath || ""
    });
  }

  function toggleAlarm(id, enabled) {
    sendAction("toggle_alarm", { "id": id, "enabled": enabled });
  }

  function deleteAlarm(id) {
    sendAction("delete_alarm", { "id": id });
  }

  function dismissAlarm(id) {
    sendAction("dismiss_alarm", { "id": id || "" });
  }

  function snoozeAlarm(id, minutes) {
    sendAction("snooze_alarm", { "id": id || "", "minutes": minutes || 5 });
  }

  // Theme Helpers
  function requestThemeState() {
    sendAction("get_theme_state", {});
  }

  function requestAvailableThemes() {
    sendAction("get_available_themes", {});
  }

  function setActiveTheme(themeId) {
    if (!themeId) return;
    let normId = themeId.toLowerCase().trim();
    if (availableThemes && availableThemes.length > 0) {
      for (let i = 0; i < availableThemes.length; i++) {
        if (availableThemes[i].id === normId) {
          root.currentTheme = availableThemes[i];
          Style.applyTheme(availableThemes[i]);
          break;
        }
      }
    } else {
      Style.applyThemeById(normId);
    }
    if (Config.theme !== normId) {
      Config.updateTheme(normId);
    }
    sendAction("set_active_theme", { "theme_id": normId });
  }

  function saveCustomTheme(palette) {
    sendAction("save_custom_theme", { "theme": palette });
  }

  function deleteCustomTheme(themeId) {
    sendAction("delete_custom_theme", { "theme_id": themeId });
  }

  function toggleThemeAdapter(adapterId, enabled) {
    sendAction("toggle_theme_adapter", { "adapter_id": adapterId, "enabled": enabled });
  }

  // Wallpaper Helpers
  function requestThemeWallpapers(themeId) {
    sendAction("get_theme_wallpapers", { "theme_id": themeId || (root.currentTheme ? root.currentTheme.id : "") });
  }

  function setWallpaper(themeId, wallpaperPath) {
    sendAction("set_wallpaper", {
      "theme_id": themeId || (root.currentTheme ? root.currentTheme.id : ""),
      "wallpaper_path": wallpaperPath
    });
  }

  function nextWallpaper(themeId) {
    sendAction("next_wallpaper", { "theme_id": themeId || (root.currentTheme ? root.currentTheme.id : "") });
  }

  // App Launcher Helpers
  function searchApps(query, limit) {
    root.launcherLastQuery = query || "";
    sendAction("search_apps", {
      "query": query || "",
      "limit": limit || 25
    });
  }

  function requestAppsList(limit) {
    sendAction("list_apps", {
      "limit": limit || 50
    });
  }

  function launchApp(id, exec) {
    sendAction("launch_app", {
      "id": id || "",
      "exec": exec || ""
    });
  }

  function reindexApps() {
    sendAction("reindex_apps", {});
  }

  function toggleLauncher() {
    sendAction("toggle_launcher", {});
  }

  function openLauncher() {
    sendAction("open_launcher", {});
  }

  function closeLauncher() {
    sendAction("close_launcher", {});
  }

  // Currency Converter Helpers
  function requestCurrencyRates() {
    sendAction("get_currency_rates", {});
  }

  function syncCurrencyRates() {
    sendAction("sync_currency_rates", {});
  }

  function reloadCurrencyConfig() {
    sendAction("reload_currency_config", {});
  }

  // Weather Forecast & Geocoding Helpers
  function requestWeather() {
    sendAction("get_weather", {});
  }

  function refreshWeather() {
    sendAction("refresh_weather", {});
  }

  function searchWeatherCities(query) {
    root.weatherCitySearchQuery = query || "";
    sendAction("search_weather_cities", { "query": query || "" });
  }

  function setWeatherCity(cityOrId) {
    if (typeof cityOrId === "string") {
      sendAction("set_weather_city", { "id": cityOrId });
    } else if (cityOrId && typeof cityOrId === "object") {
      sendAction("set_weather_city", cityOrId);
    }
  }

  function addWeatherCity(city, activate) {
    if (!city || typeof city !== "object") return;
    let payload = Object.assign({}, city, { "activate": activate !== undefined ? !!activate : true });
    sendAction("add_weather_city", payload);
  }

  function removeWeatherCity(id) {
    if (!id) return;
    sendAction("remove_weather_city", { "id": id });
  }

  function detectWeatherLocation() {
    sendAction("detect_weather_location", {});
  }

  function reloadWeatherConfig() {
    sendAction("reload_weather_config", {});
  }

  // Color Picker (hyprpicker) Helpers
  function pickColor(formatOverride) {
    let args = {};
    if (formatOverride && formatOverride.length > 0) {
      args.format = formatOverride;
    }
    sendAction("pick_color", args);
  }

  function requestColorHistory() {
    sendAction("get_color_history", {});
  }

  function copyColor(hex, format, rawValue) {
    let args = {};
    if (rawValue && rawValue.length > 0) {
      args.value = rawValue;
    } else {
      args.hex = hex || "";
      if (format && format.length > 0) args.format = format;
    }
    sendAction("copy_color", args);
  }

  function toggleFavoriteColor(hex) {
    sendAction("toggle_favorite_color", { "hex": hex || "" });
  }

  function deleteColorItem(hex, fromFavorites) {
    sendAction("delete_color_item", { "hex": hex || "", "from_favorites": !!fromFavorites });
  }

  function clearColorHistory() {
    sendAction("clear_color_history", {});
  }

  function setColorFormat(format) {
    sendAction("set_color_format", { "format": format || "hex" });
  }

  function reloadColorPickerConfig() {
    sendAction("reload_color_picker_config", {});
  }

  // Screen Capture, OCR & Screen Recording Helpers
  function freezeScreen(mode) {
    sendAction("freeze_screen", { "mode": mode || "SS" });
  }

  function captureScreenshot(param) {
    if (typeof param === "object" && param !== null) {
      sendAction("capture_screenshot", param);
    } else {
      sendAction("capture_screenshot", { "geometry": param || "" });
    }
  }

  function captureOCR(param) {
    if (typeof param === "object" && param !== null) {
      sendAction("capture_ocr", param);
    } else {
      sendAction("capture_ocr", { "geometry": param || "" });
    }
  }

  function startRecording(geometry) {
    sendAction("start_recording", { "geometry": geometry || "" });
  }

  function stopRecording() {
    sendAction("stop_recording", {});
  }

  function toggleRecording(geometry) {
    sendAction("toggle_recording", { "geometry": geometry || "" });
  }

  function openAnnotator(filePath) {
    sendAction("open_annotator", { "file_path": filePath || "" });
  }

  function triggerInitialSync() {
    console.log("[DaemonIPC] Triggering initial state sync from Go daemon...");
    let now = new Date();
    requestCalendarMonth(now.getFullYear(), now.getMonth() + 1);
    requestHolidays(now.getFullYear());
    if (calendarEventsFile && calendarEventsFile.text().length > 0) {
      loadCalendarEventsFromDisk(calendarEventsFile.text());
    }
    sendAction("get_alarms", {});
    requestNotifications();
    sendAction("get_dnd_state", {});
    requestNotificationRules();
    requestClipboardHistory(50, "");
    requestPinnedClipboardItems();
    requestKeyboardLayout();
    requestAvailableKeyboardLayouts();
    requestThemeState();
    requestAvailableThemes();
    requestThemeWallpapers("");
    requestAppsList(50);
    requestCurrencyRates();
    requestWeather();
    requestColorHistory();
    sendAction("get_active_wifi", {});
    sendAction("scan_wifi", {});
    sendAction("get_active_wifi", {});
    sendAction("scan_wifi", {});
    sendAction("get_network_details", {});
    sendAction("get_wired_connections", {});
    sendAction("get_saved_wifi_profiles", {});
    sendAction("get_bluetooth_state", {});
    sendAction("get_hypr_state", {});
  }

  readonly property var socket: socketLoader.item
  readonly property bool isConnected: socket ? socket.connected : false

  // Initial fetch when loaded
  Component.onCompleted: {
    if (root.isConnected) {
      triggerInitialSync();
    }
  }

  Timer {
    id: reconnectTimer
    interval: 1500
    repeat: true
    running: !root.isConnected
    onTriggered: {
      if (!root.isConnected) {
        // C++ QLocalSocket ServerNotFoundError aldığında aynı nesne üzerinden
        // tekrar bağlanamadığı için Loader ile soket nesnesi sıfırdan oluşturulur.
        socketLoader.active = false;
        socketLoader.active = true;
      }
    }
  }

  Loader {
    id: socketLoader
    active: true
    sourceComponent: Component {
      Socket {
        id: socketInstance
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/ogs_shell.sock"
        connected: true

    onConnectedChanged: {
      if (connected) {
        console.log("[DaemonIPC] Socket connected to daemon! Sending initial sync requests...");
        root.triggerInitialSync();
      } else {
        console.log("[DaemonIPC] Socket disconnected from daemon.");
      }
    }

    parser: SplitParser {
      onRead: data => {
        try {
          if (!data || data.trim().length === 0) return;
          let msg = JSON.parse(data);

          if (msg.type === "sys_metrics") {
            root.cpu = msg.payload.cpu || ({ "cpu_percent": 0 });
            root.ram = msg.payload.ram || ({ "ram_percent": 0 });
            root.gpu = msg.payload.gpu || ({ "gpu_percent": 0 });
            root.net = msg.payload.net || ({ "is_connected": false });
            if (root.net && root.net.is_connected && !root.wifi.connected) {
              root.wifi = {
                "connected": true,
                "ssid": (root.wifi && root.wifi.ssid) ? root.wifi.ssid : "Bağlı",
                "signal": (root.wifi && root.wifi.signal) ? root.wifi.signal : 80,
                "access_points": (root.wifi && root.wifi.access_points) ? root.wifi.access_points : []
              };
            }
          } else if (msg.type === "wifi_update" || msg.type === "wifi_scan_results") {
            root.isScanningWifi = false;
            wifiScanSafetyTimer.stop();
            let aps = Array.isArray(msg.payload) ? msg.payload : [];
            let activeAp = aps.find(a => a.is_active || a.is_connected);
            let isConn = !!activeAp || !!(root.net && root.net.is_connected);
            root.wifi = {
              "connected": isConn,
              "ssid": activeAp ? activeAp.ssid : (isConn ? ((root.wifi && root.wifi.ssid && root.wifi.ssid !== "Kapalı") ? root.wifi.ssid : "Bağlı") : "Kapalı"),
              "signal": activeAp ? activeAp.signal : ((root.wifi && root.wifi.signal) ? root.wifi.signal : 70),
              "access_points": aps,
              "scan_results": aps
            };
            root.wifiScanCompleted(msg.payload);
          } else if (msg.type === "active_wifi_info") {
            let existingAps = (root.wifi && (root.wifi.access_points || root.wifi.scan_results)) ? (root.wifi.access_points || root.wifi.scan_results) : [];
            root.wifi = {
              "connected": true,
              "ssid": msg.payload.ssid || ((root.wifi && root.wifi.ssid) ? root.wifi.ssid : "Bağlı"),
              "signal": msg.payload.signal || 80,
              "ip": msg.payload.ip || "",
              "access_points": existingAps,
              "scan_results": existingAps
            };
          } else if (msg.type === "network_details") {
            root.networkDetails = msg.payload;
            root.networkDetailsUpdated(msg.payload);
          } else if (msg.type === "wired_connections_update" || msg.type === "wired_connections_data") {
            root.wiredConnections = msg.payload || [];
            root.wiredConnectionsUpdated(msg.payload);
          } else if (msg.type === "saved_wifi_profiles") {
            root.savedWifiProfiles = msg.payload || [];
          } else if (msg.type === "cleanup_duplicates_result") {
            root.cleanupDuplicatesCompleted(msg.payload);
          } else if (msg.type === "bluetooth_update") {
            root.bluetooth = msg.payload || ({ "adapter_powered": false, "devices": [] });
          } else if (msg.type === "alarms_update") {
            root.alarms = msg.payload;
          } else if (msg.type === "alarm_triggered") {
            root.alarmTriggered(msg.payload);
          } else if (msg.type === "calendar_events_update") {
            root.calendarEvents = msg.payload;
            let now = new Date();
            root.requestCalendarMonth(root.currentMonthData.year || now.getFullYear(), root.currentMonthData.month || (now.getMonth() + 1));
          } else if (msg.type === "calendar_month_data") {
            root.currentMonthData = msg.payload;
          } else if (msg.type === "calendar_reminder_triggered") {
            root.calendarReminderTriggered(msg.payload);
          } else if (msg.type === "holidays_data") {
            root.holidays = msg.payload || [];
            root.isSyncingHolidays = false;
          } else if (msg.type === "notifications_update") {
            root.notifications = msg.payload || [];
            root.updateUnreadCount();
          } else if (msg.type === "notification_received") {
            root.notificationReceived(msg.payload);
          } else if (msg.type === "dnd_update") {
            root.dndEnabled = !!msg.payload.dnd_enabled;
          } else if (msg.type === "notification_rules_update") {
            root.notificationRules = msg.payload || [];
          } else if (msg.type === "clipboard_update") {
            root.clipboardHistory = msg.payload || [];
          } else if (msg.type === "clipboard_item_copied") {
            root.clipboardItemCopied(msg.payload);
          } else if (msg.type === "caps_lock_changed") {
            root.capsLockChanged(msg.payload);
          } else if (msg.type === "pinned_clipboard_update") {
            root.pinnedClipboardItems = msg.payload || [];
          } else if (msg.type === "keyboard_layout_update") {
            root.keyboardLayout = msg.payload;
            root.keyboardLayoutUpdated(msg.payload);
          } else if (msg.type === "available_layouts_data") {
            root.availableKeyboardLayouts = msg.payload || [];
          } else if (msg.type === "theme_update") {
            if (msg.payload.active_theme) {
              root.currentTheme = msg.payload.active_theme;
              Style.applyTheme(msg.payload.active_theme);
              root.requestThemeWallpapers(msg.payload.active_theme.id);
              if (Config.theme !== msg.payload.active_theme.id) {
                Config.updateTheme(msg.payload.active_theme.id);
              }
            }
            if (msg.payload.available_themes) {
              root.availableThemes = msg.payload.available_themes;
            }
            if (msg.payload.enabled_adapters) {
              root.enabledThemeAdapters = msg.payload.enabled_adapters;
            }
            root.themeChanged(msg.payload);
          } else if (msg.type === "available_themes_data") {
            root.availableThemes = msg.payload || [];
          } else if (msg.type === "theme_wallpapers_data") {
            root.themeWallpapers = msg.payload.wallpapers || [];
            root.activeWallpaper = msg.payload.active_wallpaper || "";
            root.wallpapersUpdated(msg.payload);
          } else if (msg.type === "app_search_results") {
            root.launcherSearchResults = (msg.payload && msg.payload.results) ? msg.payload.results : [];
            root.launcherResultsUpdated(msg.payload);
          } else if (msg.type === "app_list_data") {
            root.launcherApps = msg.payload || [];
          } else if (msg.type === "app_launched") {
            root.appLaunched(msg.payload);
          } else if (msg.type === "currency_rates_update") {
            root.currencyRates = msg.payload;
            root.currencyRatesUpdated(msg.payload);
          } else if (msg.type === "weather_update") {
            root.weatherState = msg.payload;
            root.weatherUpdated(msg.payload);
          } else if (msg.type === "weather_city_search_results") {
            root.weatherCitySearchResults = (msg.payload && msg.payload.results) ? msg.payload.results : [];
            root.weatherCitySearchUpdated(msg.payload);
          } else if (msg.type === "color_history_update") {
            if (msg.payload) {
              root.colorPickerState = msg.payload;
              root.isColorPicking = !!msg.payload.is_picking;
              if (msg.payload.history && msg.payload.history.length > 0) {
                root.lastPickedColor = msg.payload.history[0];
              }
              root.colorHistoryUpdated(msg.payload);
            }
          } else if (msg.type === "color_picked") {
            if (msg.payload) {
              if (msg.payload.entry) {
                root.lastPickedColor = msg.payload.entry;
              }
              root.colorPicked(msg.payload);
            }
          } else if (msg.type === "screen_frozen") {
            if (msg.payload) {
              if (msg.payload.file_path) {
                root.frozenScreenPath = msg.payload.file_path;
              }
              root.screenFrozen(msg.payload);
            }
          } else if (msg.type === "screenshot_captured") {
            if (msg.payload) {
              if (msg.payload.file_path) {
                root.lastScreenshotPath = msg.payload.file_path;
              }
              root.screenshotCaptured(msg.payload);
            }
          } else if (msg.type === "ocr_completed") {
            if (msg.payload) {
              if (msg.payload.text !== undefined && msg.payload.text !== null) {
                root.lastOcrText = msg.payload.text;
              }
              root.ocrCompleted(msg.payload);
            }
          } else if (msg.type === "recording_state_update") {
            if (msg.payload) {
              root.isRecording = !!msg.payload.is_recording;
              root.recordingDuration = msg.payload.duration_seconds || 0;
              root.recordingStateUpdated(msg.payload);
            }
          } else if (msg.type === "recording_finished") {
            if (msg.payload) {
              root.isRecording = false;
              root.recordingDuration = 0;
              root.recordingFinished(msg.payload);
            }
          } else if (msg.type === "hypr_state_update") {
            root.hyprState = msg.payload || null;
            root.hyprStateReceived(msg.payload || {});
          } else if (msg.type === "hypr_preview_result") {
            root.hyprPreviewOutput = (msg.payload && msg.payload.output) ? msg.payload.output : "";
            root.hyprPreviewResult(msg.payload || {});
          } else if (msg.type === "window_rules_update") {
            root.windowRulesState = msg.payload || null;
            root.windowRulesUpdated(msg.payload || {});
          } else if (msg.type === "window_rules_error") {
            let errMsg = (msg.payload && msg.payload.message) ? msg.payload.message : "Pencere kuralı hatası";
            root.windowRulesError(errMsg);
          } else if (msg.type === "active_windows_data") {
            root.activeWindows = Array.isArray(msg.payload) ? msg.payload : [];
            root.activeWindowsReceived(root.activeWindows);
          } else if (msg.type === "window_pick_started") {
            root.windowPickStarted();
          } else if (msg.type === "window_picked") {
            root.windowPicked(msg.payload || {});
          } else if (msg.type === "keyring_prompt_requested") {
            root.activeKeyringPrompt = msg.payload || null;
            root.keyringPromptRequested(msg.payload || {});
          } else if (msg.type === "keyring_prompt_dismissed") {
            if (root.activeKeyringPrompt && (!msg.payload || !msg.payload.id || root.activeKeyringPrompt.id === msg.payload.id)) {
              root.activeKeyringPrompt = null;
            }
            root.keyringPromptDismissed(msg.payload || {});
          } else if (msg.type === "toggle_launcher") {
            root.launcherToggled();
          } else if (msg.type === "open_launcher") {
            root.launcherOpened();
          } else if (msg.type === "close_launcher") {
            root.launcherClosed();
          } else if (msg.type === "open_app") {
            root.appOpenRequested(msg.payload || {});
          } else if (msg.type === "close_app") {
            root.appCloseRequested(msg.payload || {});
          } else if (msg.type === "toggle_app") {
            root.appToggleRequested(msg.payload || {});
          } else if (msg.type === "toggle_control_center") {
            root.appToggleRequested({ "app": "control_center" });
          } else if (msg.type === "open_control_center") {
            root.appOpenRequested({ "app": "control_center" });
          } else if (msg.type === "close_control_center") {
            root.appCloseRequested({ "app": "control_center" });
          } else if (msg.type === "toggle_themes") {
            root.appToggleRequested({ "app": "themes" });
          } else if (msg.type === "open_themes") {
            root.appOpenRequested({ "app": "themes" });
          } else if (msg.type === "toggle_notifications") {
            root.appToggleRequested({ "app": "notifications" });
          } else if (msg.type === "open_notifications") {
            root.appOpenRequested({ "app": "notifications" });
          } else if (msg.type === "toggle_power_menu") {
            root.appToggleRequested({ "app": "power" });
          } else if (msg.type === "open_power_menu") {
            root.appOpenRequested({ "app": "power" });
          } else if (msg.type === "toggle_media_player") {
            root.appToggleRequested({ "app": "media" });
          } else if (msg.type === "open_media_player") {
            root.appOpenRequested({ "app": "media" });
          } else if (msg.type === "toggle_calendar") {
            root.appToggleRequested({ "app": "calendar" });
          } else if (msg.type === "open_calendar") {
            root.appOpenRequested({ "app": "calendar" });
          } else if (msg.type === "toggle_clipboard") {
            root.appToggleRequested({ "app": "clipboard" });
          } else if (msg.type === "open_clipboard") {
            root.appOpenRequested({ "app": "clipboard" });
          } else if (msg.type === "toggle_clock") {
            root.appToggleRequested({ "app": "clock" });
          } else if (msg.type === "open_clock") {
            root.appOpenRequested({ "app": "clock" });
          } else if (msg.type === "toggle_wifi_view") {
            root.appToggleRequested({ "app": "wifi" });
          } else if (msg.type === "open_wifi") {
            root.appOpenRequested({ "app": "wifi" });
          } else if (msg.type === "toggle_bluetooth_view") {
            root.appToggleRequested({ "app": "bluetooth" });
          } else if (msg.type === "open_bluetooth") {
            root.appOpenRequested({ "app": "bluetooth" });
          } else if (msg.type === "toggle_audio_mixer" || msg.type === "toggle_mixer") {
            root.appToggleRequested({ "app": "audio_mixer" });
          } else if (msg.type === "open_audio_mixer" || msg.type === "open_mixer") {
            root.appOpenRequested({ "app": "audio_mixer" });
          } else if (msg.type === "toggle_weather") {
            root.appToggleRequested({ "app": "weather" });
          } else if (msg.type === "open_weather") {
            root.appOpenRequested({ "app": "weather" });
          } else if (msg.type === "toggle_color_picker") {
            root.appToggleRequested({ "app": "color_picker" });
          } else if (msg.type === "open_color_picker") {
            root.appOpenRequested({ "app": "color_picker" });
          } else if (msg.type === "toggle_settings") {
            SettingsService.toggle(msg.payload ? msg.payload.category : "");
          } else if (msg.type === "open_settings") {
            SettingsService.open(msg.payload ? msg.payload.category : "");
          } else if (msg.type === "close_settings") {
            SettingsService.close();
          }
        } catch (e) {
          console.warn("[DaemonIPC] JSON parse hatası: ", e, "Gelen ham veri:", data);
        }
      }
    }
      }
    }
  }
}
