import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris
import "../../.."
import "../../../backend/ControlCenterCatalog.js" as CCCatalog

Item {
  id: root

  property var ipc
  signal openView(string viewName)

  property int volumeLevel: 50
  property bool isMuted: false
  property int micLevel: 80
  property bool isMicMuted: false
  property int brightnessLevel: 70
  property bool isDraggingBrightness: false
  property bool isDraggingVolume: false
  property bool isDraggingMic: false
  property bool isDraggingNightLight: false
  property bool currencySyncing: false

  // Night Light (hyprsunset) Reactive State
  readonly property bool nightLightEnabled: NightLightService.enabled
  readonly property int nightLightTemp: NightLightService.temperature

  // =========================================================================
  // Reactive Grid Configuration from Config.controlCenterNormalized
  // =========================================================================
  readonly property var gridConfig: Config.controlCenterNormalized
  readonly property string gridStyle: Config.ccStyle
  readonly property int gridColumns: Config.ccColumns
  readonly property int gridCellW: Config.ccCellWidth
  readonly property int gridCellH: Config.ccCellHeight
  readonly property int gridGap: Config.ccGap
  readonly property int gridRadius: Config.ccRadius
  readonly property var gridWidgets: Config.ccWidgets
  readonly property int gridUsedRows: CCCatalog.computeUsedRows(gridWidgets, 2)

  // Stable target dimensions derived from Config (never from animating parent width/height!)
  // Eliminates top-left tile clumping/scattering while DynamicIsland expands from IDLE -> EXPANDED.
  readonly property var gridTargetDims: CCCatalog.computeGridPixelSize(gridConfig)
  readonly property real targetGridW: Math.max(200, gridTargetDims.islandWidth - 28)
  readonly property real targetGridH: Math.max(120, gridTargetDims.islandHeight - 28)
  readonly property real stableCellW: gridColumns > 0 ? (targetGridW - Math.max(0, gridColumns - 1) * gridGap) / gridColumns : gridCellW
  readonly property real stableCellH: gridUsedRows > 0 ? (targetGridH - Math.max(0, gridUsedRows - 1) * gridGap) / gridUsedRows : gridCellH

  // Enable tile spring animations only after initial open settles (for live Settings hot-reload morphing)
  property bool allowTileSpring: false
  property bool revealReady: false

  Timer {
    id: settleSpringTimer
    interval: 80
    repeat: false
    onTriggered: root.allowTileSpring = true
  }

  readonly property bool hasExplicitEditWidget: {
    for (let i = 0; i < gridWidgets.length; i++) {
      if (gridWidgets[i].id === "edit_layout") return true
    }
    return false
  }

  // =========================================================================
  // Live Telemetry & Hardware State Properties
  // =========================================================================
  readonly property bool isWifiInterface: !!(ipc && ipc.net && ipc.net.interface && (ipc.net.interface.startsWith("wl") || ipc.net.interface.startsWith("wifi")))
  readonly property bool isEthInterface: !!(ipc && ipc.net && ipc.net.interface && (ipc.net.interface.startsWith("en") || ipc.net.interface.startsWith("eth")))
  readonly property bool isWifiConnected: !!(ipc && ipc.wifi && (ipc.wifi.connected || isWifiInterface || (ipc.net && ipc.net.is_connected && !isEthInterface)))
  readonly property bool isEthernetConnected: !!(ipc && ipc.net && ipc.net.is_connected && isEthInterface && !isWifiConnected)
  readonly property bool isNetworkConnected: isEthernetConnected || isWifiConnected
  readonly property string wifiSsidText: (ipc && ipc.wifi && ipc.wifi.ssid && ipc.wifi.ssid !== "Kapalı") ? ipc.wifi.ssid : (isWifiConnected ? "Bağlı" : "Kapalı")
  readonly property string networkTitleText: isEthernetConnected ? "Kablolu Ağ" : "Wi-Fi"
  readonly property string networkSubtitleText: {
    if (isEthernetConnected) {
      return (ipc && ipc.net && ipc.net.interface) ? `Bağlı · ${ipc.net.interface}` : "Bağlı"
    }
    return root.wifiSsidText
  }
  readonly property string networkIconGlyph: {
    if (isEthernetConnected) return "󰈀"
    if (isWifiConnected) return "󰤨"
    return "󰤮"
  }

  readonly property bool isBtPowered: !!(ipc && ipc.bluetooth && ipc.bluetooth.adapter_powered)
  readonly property string btSubtitleText: {
    if (!isBtPowered) return "Kapalı"
    if (ipc && ipc.bluetooth && ipc.bluetooth.devices) {
      for (let i = 0; i < ipc.bluetooth.devices.length; i++) {
        if (ipc.bluetooth.devices[i].connected) {
          return ipc.bluetooth.devices[i].name || "Bağlı"
        }
      }
    }
    return "Açık"
  }

  readonly property bool isDnd: !!(ipc && ipc.dndEnabled)
  readonly property int notifCount: (ipc && ipc.notifications) ? ipc.notifications.length : 0
  readonly property int unreadNotifCount: (ipc && ipc.unreadNotificationCount !== undefined) ? ipc.unreadNotificationCount : 0
  readonly property int clipboardCount: (ipc && ipc.clipboardHistory) ? ipc.clipboardHistory.length : 0
  readonly property bool gameModeActive: !!(ipc && ipc.hyprState && ipc.hyprState.config && ipc.hyprState.config.game_mode)

  readonly property string activeThemeShortName: {
    let raw = (ipc && ipc.currentTheme && ipc.currentTheme.name) ? ipc.currentTheme.name : (Style.activeThemeName || "Tema")
    if (raw.indexOf("Catppuccin") !== -1) return "Catppuccin"
    if (raw.indexOf("Everforest") !== -1) return "Everforest"
    if (raw.indexOf("Monochrome") !== -1) return "Monochrome"
    if (raw.indexOf("Gruvbox") !== -1) return "Gruvbox"
    return raw
  }

  readonly property string keyboardShortCode: (ipc && ipc.keyboardLayout && ipc.keyboardLayout.current_short_code) ? ipc.keyboardLayout.current_short_code : "TR"
  readonly property int cpuPercent: (ipc && ipc.cpu && ipc.cpu.cpu_percent !== undefined) ? Math.round(ipc.cpu.cpu_percent) : 0
  readonly property int cpuTemp: (ipc && ipc.cpu && ipc.cpu.cpu_temp !== undefined && ipc.cpu.cpu_temp > 0) ? Math.round(ipc.cpu.cpu_temp) : 0
  readonly property int ramPercent: (ipc && ipc.ram && ipc.ram.ram_percent !== undefined) ? Math.round(ipc.ram.ram_percent) : 0
  readonly property int gpuPercent: (ipc && ipc.gpu && ipc.gpu.gpu_percent !== undefined && ipc.gpu.gpu_percent >= 0) ? Math.round(ipc.gpu.gpu_percent) : 0
  readonly property string netSpeedText: {
    let rx = (ipc && ipc.net && ipc.net.rx_bytes_sec !== undefined) ? ipc.net.rx_bytes_sec : 0
    let tx = (ipc && ipc.net && ipc.net.tx_bytes_sec !== undefined) ? ipc.net.tx_bytes_sec : 0
    return root.formatSpeed(rx + tx)
  }

  // Recording State
  readonly property bool isRecording: !!(ipc && ipc.isRecording)
  readonly property int recordingDuration: (ipc && ipc.recordingDuration !== undefined) ? ipc.recordingDuration : 0
  readonly property string recordingTimeText: {
    let s = Math.max(0, recordingDuration)
    let m = Math.floor(s / 60)
    let rem = s % 60
    return (m < 10 ? "0" : "") + m + ":" + (rem < 10 ? "0" : "") + rem
  }

  // Live Currency Rates (from Go daemon ipc.currencyRates)
  readonly property var activeRatesMap: (ipc && ipc.currencyRates && ipc.currencyRates.rates) ? ipc.currencyRates.rates : null
  readonly property string currencyUsdTry: {
    if (!activeRatesMap || !activeRatesMap["TRY"]) return "—"
    return "₺" + Number(activeRatesMap["TRY"]).toFixed(2)
  }
  readonly property string currencyEurTry: {
    if (!activeRatesMap || !activeRatesMap["TRY"] || !activeRatesMap["EUR"] || activeRatesMap["EUR"] <= 0) return "—"
    return "₺" + (Number(activeRatesMap["TRY"]) / Number(activeRatesMap["EUR"])).toFixed(2)
  }
  readonly property string currencyBtcUsd: {
    if (!activeRatesMap || !activeRatesMap["BTC"]) return "—"
    let btc = Number(activeRatesMap["BTC"])
    if (btc >= 1000) return "$" + (btc / 1000.0).toFixed(1) + "K"
    return "$" + Math.round(btc)
  }
  readonly property string currencyLastUpdated: (ipc && ipc.currencyRates && ipc.currencyRates.last_updated) ? ipc.currencyRates.last_updated : ""

  // Live Weather State (from Go daemon ipc.weatherState)
  readonly property var weatherData: (ipc && ipc.weatherState) ? ipc.weatherState : null
  readonly property bool weatherHasData: !!(weatherData && weatherData.has_data)
  readonly property string weatherCity: (weatherData && weatherData.active_city && weatherData.active_city.name) ? weatherData.active_city.name : "İzmir"
  readonly property string weatherCondition: (weatherData && weatherData.current && weatherData.current.condition) ? weatherData.current.condition : "Yükleniyor..."
  readonly property string weatherIcon: (weatherData && weatherData.current && weatherData.current.icon) ? weatherData.current.icon : "󰖕"
  readonly property string weatherCategory: (weatherData && weatherData.current && weatherData.current.category) ? weatherData.current.category : "partly_cloudy"
  readonly property string weatherTempText: (weatherHasData && weatherData.current) ? (Math.round(Number(weatherData.current.temperature)) + "°") : "--°"
  readonly property string weatherHighText: (weatherHasData && weatherData.current) ? (Math.round(Number(weatherData.current.temp_max)) + "°") : "--°"
  readonly property string weatherLowText: (weatherHasData && weatherData.current) ? (Math.round(Number(weatherData.current.temp_min)) + "°") : "--°"
  readonly property string weatherHumidityText: (weatherHasData && weatherData.current) ? ("Nem %" + weatherData.current.humidity) : "Nem --"

  // Live Color Picker State (from Go daemon ipc.colorPickerState)
  signal pickColorRequested(string formatOverride)
  readonly property var colorPickerData: (ipc && ipc.colorPickerState) ? ipc.colorPickerState : null
  readonly property var colorPickerLastEntry: {
    if (ipc && ipc.lastPickedColor && ipc.lastPickedColor.hex) return ipc.lastPickedColor
    if (colorPickerData && Array.isArray(colorPickerData.history) && colorPickerData.history.length > 0) return colorPickerData.history[0]
    if (colorPickerData && Array.isArray(colorPickerData.favorites) && colorPickerData.favorites.length > 0) return colorPickerData.favorites[0]
    return null
  }
  readonly property string lastPickedColorHex: (colorPickerLastEntry && colorPickerLastEntry.hex) ? colorPickerLastEntry.hex : ""
  readonly property int colorHistoryCount: (colorPickerData && Array.isArray(colorPickerData.history)) ? colorPickerData.history.length : 0
  readonly property bool isColorPicking: !!(ipc && ipc.isColorPicking)

  // MPRIS Media State
  readonly property var activeMediaPlayer: {
    if (!Mpris || !Mpris.players || !Mpris.players.values || Mpris.players.values.length === 0) return null
    for (let i = 0; i < Mpris.players.values.length; i++) {
      let p = Mpris.players.values[i]
      if (p && (p.playbackState === MprisPlaybackState.Playing || p.isPlaying)) return p
    }
    return Mpris.players.values[0]
  }
  readonly property bool hasMedia: activeMediaPlayer !== null && ((activeMediaPlayer.trackTitle && activeMediaPlayer.trackTitle.length > 0) || activeMediaPlayer.isPlaying)
  readonly property bool mediaPlaying: activeMediaPlayer ? (activeMediaPlayer.playbackState === MprisPlaybackState.Playing || activeMediaPlayer.isPlaying) : false
  readonly property string mediaTitle: activeMediaPlayer && activeMediaPlayer.trackTitle && activeMediaPlayer.trackTitle.length > 0 ? activeMediaPlayer.trackTitle : (hasMedia ? "Bilinmeyen Parça" : "Medya Yok")
  readonly property string mediaArtist: activeMediaPlayer && activeMediaPlayer.trackArtist && activeMediaPlayer.trackArtist.length > 0 ? activeMediaPlayer.trackArtist : (activeMediaPlayer && activeMediaPlayer.identity ? activeMediaPlayer.identity : "Çalınmıyor")
  readonly property string mediaArtUrl: activeMediaPlayer ? (activeMediaPlayer.trackArtUrl || activeMediaPlayer.artUrl || "") : ""
  readonly property real mediaPosition: (activeMediaPlayer && activeMediaPlayer.position !== undefined) ? activeMediaPlayer.position : 0
  readonly property real mediaLength: (activeMediaPlayer && (activeMediaPlayer.trackLength || activeMediaPlayer.length)) ? (activeMediaPlayer.trackLength || activeMediaPlayer.length) : 0
  readonly property real mediaProgress: (mediaLength > 0) ? Math.min(1.0, Math.max(0.0, mediaPosition / mediaLength)) : 0

  // =========================================================================
  // Native PipeWire Volume, Microphone & Mute Tracking
  // =========================================================================
  PwObjectTracker {
    objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource]
  }

  Connections {
    target: Config
    function onAudioMaxVolumeChanged() { root.syncTelemetry() }
  }

  Connections {
    target: Pipewire.defaultAudioSink ? Pipewire.defaultAudioSink.audio : null
    function onVolumeChanged() {
      if (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.audio) {
        root.volumeLevel = Math.max(0, Math.min(Config.audioMaxVolume, Math.round(Pipewire.defaultAudioSink.audio.volume * 100)))
      }
    }
    function onMutedChanged() {
      if (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.audio) {
        root.isMuted = Pipewire.defaultAudioSink.audio.muted
      }
    }
  }

  Connections {
    target: Pipewire.defaultAudioSource ? Pipewire.defaultAudioSource.audio : null
    function onVolumeChanged() {
      if (Pipewire.defaultAudioSource && Pipewire.defaultAudioSource.audio) {
        root.micLevel = Math.max(0, Math.min(100, Math.round(Pipewire.defaultAudioSource.audio.volume * 100)))
      }
    }
    function onMutedChanged() {
      if (Pipewire.defaultAudioSource && Pipewire.defaultAudioSource.audio) {
        root.isMicMuted = Pipewire.defaultAudioSource.audio.muted
      }
    }
  }

  Connections {
    target: Pipewire
    function onDefaultAudioSinkChanged() {
      if (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.audio) {
        root.volumeLevel = Math.max(0, Math.min(Config.audioMaxVolume, Math.round(Pipewire.defaultAudioSink.audio.volume * 100)))
        root.isMuted = Pipewire.defaultAudioSink.audio.muted
      }
    }
    function onDefaultAudioSourceChanged() {
      if (Pipewire.defaultAudioSource && Pipewire.defaultAudioSource.audio) {
        root.micLevel = Math.max(0, Math.min(100, Math.round(Pipewire.defaultAudioSource.audio.volume * 100)))
        root.isMicMuted = Pipewire.defaultAudioSource.audio.muted
      }
    }
  }

  Connections {
    target: root.ipc ? root.ipc : null
    function onCurrencyRatesUpdated() {
      root.currencySyncing = false
    }
  }

  Process {
    id: volGetProc
    command: ["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"]
    stdout: SplitParser {
      onRead: data => {
        let m = data.match(/Volume:\s*([0-9.]+)/)
        if (m && m[1]) {
          let v = Math.round(parseFloat(m[1]) * 100)
          if (!isNaN(v)) root.volumeLevel = Math.max(0, Math.min(Config.audioMaxVolume, v))
        }
        root.isMuted = data.indexOf("[MUTED]") !== -1
      }
    }
  }

  Process {
    id: micGetProc
    command: ["wpctl", "get-volume", "@DEFAULT_AUDIO_SOURCE@"]
    stdout: SplitParser {
      onRead: data => {
        let m = data.match(/Volume:\s*([0-9.]+)/)
        if (m && m[1]) {
          let v = Math.round(parseFloat(m[1]) * 100)
          if (!isNaN(v)) root.micLevel = Math.max(0, Math.min(100, v))
        }
        root.isMicMuted = data.indexOf("[MUTED]") !== -1
      }
    }
  }

  Process {
    id: brightGetProc
    command: ["brightnessctl", "-m"]
    stdout: SplitParser {
      onRead: data => {
        let parts = data.split(",")
        if (parts.length >= 4) {
          let p = parseInt(parts[3].replace("%", "").trim())
          if (!isNaN(p)) root.brightnessLevel = Math.max(0, Math.min(100, p))
        }
      }
    }
  }

  Process { id: setVolProc }
  Process { id: toggleMuteProc }
  Process { id: setMicProc }
  Process { id: toggleMicMuteProc }
  Process { id: setBrightProc }

  Timer {
    id: currencySyncFallbackTimer
    interval: 4000
    repeat: false
    onTriggered: root.currencySyncing = false
  }

  // =========================================================================
  // Action Methods Exposed to ControlCenterTile
  // =========================================================================
  function syncTelemetry() {
    if (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.audio) {
      root.volumeLevel = Math.max(0, Math.min(Config.audioMaxVolume, Math.round(Pipewire.defaultAudioSink.audio.volume * 100)))
      root.isMuted = Pipewire.defaultAudioSink.audio.muted
    } else {
      volGetProc.running = true
    }
    if (Pipewire.defaultAudioSource && Pipewire.defaultAudioSource.audio) {
      root.micLevel = Math.max(0, Math.min(100, Math.round(Pipewire.defaultAudioSource.audio.volume * 100)))
      root.isMicMuted = Pipewire.defaultAudioSource.audio.muted
    } else {
      micGetProc.running = true
    }
    brightGetProc.running = true
    if (ipc && !ipc.hyprState) ipc.getHyprState()
    if (ipc && !ipc.currencyRates) ipc.requestCurrencyRates()
  }

  function setMicVolume(val) {
    let target = Math.max(0, Math.min(100, Math.round(val)))
    root.micLevel = target
    root.isMicMuted = false
    if (Pipewire.defaultAudioSource && Pipewire.defaultAudioSource.audio) {
      Pipewire.defaultAudioSource.audio.volume = target / 100.0
      Pipewire.defaultAudioSource.audio.muted = false
    } else {
      setMicProc.running = false
      setMicProc.command = ["wpctl", "set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SOURCE@", target + "%"]
      setMicProc.running = true
    }
  }

  function toggleMicMute() {
    root.isMicMuted = !root.isMicMuted
    if (Pipewire.defaultAudioSource && Pipewire.defaultAudioSource.audio) {
      Pipewire.defaultAudioSource.audio.muted = root.isMicMuted
    } else {
      toggleMicMuteProc.running = false
      toggleMicMuteProc.command = ["wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", "toggle"]
      toggleMicMuteProc.running = true
    }
  }

  function setVolume(val) {
    let maxVol = Config.audioMaxVolume
    let target = Math.max(0, Math.min(maxVol, Math.round(val)))
    root.volumeLevel = target
    root.isMuted = false
    if (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.audio) {
      Pipewire.defaultAudioSink.audio.volume = target / 100.0
      Pipewire.defaultAudioSink.audio.muted = false
    }
    if (target > 100 || !Pipewire.defaultAudioSink || !Pipewire.defaultAudioSink.audio) {
      let maxRatio = (maxVol / 100.0).toFixed(1)
      setVolProc.running = false
      setVolProc.command = ["wpctl", "set-volume", "-l", maxRatio, "@DEFAULT_AUDIO_SINK@", target + "%"]
      setVolProc.running = true
    }
  }

  function toggleMute() {
    root.isMuted = !root.isMuted
    if (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.audio) {
      Pipewire.defaultAudioSink.audio.muted = root.isMuted
    } else {
      toggleMuteProc.running = false
      toggleMuteProc.command = ["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]
      toggleMuteProc.running = true
    }
  }

  function setBrightness(val) {
    let target = Math.max(5, Math.min(100, Math.round(val)))
    root.brightnessLevel = target
    setBrightProc.command = ["brightnessctl", "set", target + "%"]
    setBrightProc.running = true
  }

  function toggleWifi() {
    if (ipc) ipc.sendAction("set_wifi_enabled", { "enabled": !root.isWifiConnected })
  }

  function toggleBluetooth() {
    if (ipc) ipc.sendAction("toggle_bluetooth", { "enabled": !root.isBtPowered })
  }

  function toggleFocus() {
    Config.focusMode = !Config.focusMode
    Config.saveConfig({ "focus_mode": Config.focusMode })
  }

  function toggleNightLight() {
    NightLightService.toggle()
  }

  function setNightLightTemp(kelvin) {
    NightLightService.setTemperature(kelvin, true)
  }

  function toggleDnd() {
    if (ipc) ipc.toggleDND(!root.isDnd)
  }

  function nextWallpaper() {
    if (ipc) ipc.nextWallpaper("")
  }

  function toggleGameMode() {
    if (ipc) ipc.setHyprGameMode(!root.gameModeActive)
  }

  function openCapture(mode) {
    let m = mode || "SS"
    if (ipc) ipc.freezeScreen(m)
    else SnippingService.open(m)
  }

  function startColorPick(formatOverride) {
    root.pickColorRequested(formatOverride || "")
  }

  function toggleRecording() {
    if (root.isRecording) {
      if (ipc) ipc.stopRecording()
    } else {
      openCapture("RECORD")
    }
  }

  function syncCurrency() {
    if (!ipc) return
    root.currencySyncing = true
    currencySyncFallbackTimer.restart()
    ipc.syncCurrencyRates()
  }

  function togglePinnedMetrics() {
    Config.showPinnedSystemMetrics = !Config.showPinnedSystemMetrics
    Config.saveConfig({ "show_pinned_system_metrics": Config.showPinnedSystemMetrics })
  }

  function toggleMediaPlay() {
    if (root.activeMediaPlayer) root.activeMediaPlayer.togglePlaying()
  }

  function prevMediaTrack() {
    if (root.activeMediaPlayer && root.activeMediaPlayer.canGoPrevious) root.activeMediaPlayer.previous()
  }

  function nextMediaTrack() {
    if (root.activeMediaPlayer && root.activeMediaPlayer.canGoNext) root.activeMediaPlayer.next()
  }

  function openSettings() {
    SettingsService.open()
  }

  function openGridStudio() {
    Config.saveConfig({ "settings_app": { "last_page": "control_center" } })
    SettingsService.open("control_center")
  }

  function openPower() {
    PowerService.open()
  }

  function formatSpeed(bytes) {
    if (!bytes || bytes <= 0) return "0 B/s"
    if (bytes < 1024) return `${Math.round(bytes)} B/s`
    if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(bytes >= 100 * 1024 ? 0 : 1)} KB/s`
    if (bytes < 1024 * 1024 * 1024) return `${(bytes / (1024 * 1024)).toFixed(1)} MB/s`
    return `${(bytes / (1024 * 1024 * 1024)).toFixed(1)} GB/s`
  }

  Component.onCompleted: {
    syncTelemetry()
    revealReady = true
    settleSpringTimer.restart()
  }
  onVisibleChanged: {
    if (visible) {
      syncTelemetry()
      revealReady = true
      settleSpringTimer.restart()
    } else {
      allowTileSpring = false
      revealReady = false
    }
  }

  Timer {
    interval: 2000
    repeat: true
    running: root.visible
    onTriggered: {
      brightGetProc.running = true
      if (!Pipewire.defaultAudioSink || !Pipewire.defaultAudioSink.audio) {
        volGetProc.running = true
      }
    }
  }

  // =========================================================================
  // Dynamic Reactive Bento Grid Surface (Zero-Clump Stable Geometry)
  // =========================================================================
  clip: true

  Item {
    id: gridHost
    width: root.targetGridW
    height: root.targetGridH
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.top: parent.top
    opacity: root.revealReady ? 1.0 : 0.0
    scale: root.revealReady ? 1.0 : 0.96
    transformOrigin: Item.Top

    Behavior on opacity { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

    // Swiss outer hairline frame when style === "swiss"
    Rectangle {
      visible: root.gridStyle === "swiss"
      anchors.fill: parent
      radius: 12
      color: "transparent"
      border.color: Style.borderSubtle
      border.width: 1
      clip: true
    }

    Repeater {
      model: root.gridWidgets

      delegate: ControlCenterTile {
        required property var modelData
        tileSpec: modelData
        ctrl: root
        styleMode: root.gridStyle
        cornerRadius: root.gridRadius

        x: Math.round(modelData.x * (root.stableCellW + root.gridGap))
        y: Math.round(modelData.y * (root.stableCellH + root.gridGap))
        width: Math.round(modelData.w * root.stableCellW + Math.max(0, modelData.w - 1) * root.gridGap)
        height: Math.round(modelData.h * root.stableCellH + Math.max(0, modelData.h - 1) * root.gridGap)

        Behavior on x { enabled: root.allowTileSpring; SpringAnimation { spring: 28.0; damping: 0.78; epsilon: 0.01 } }
        Behavior on y { enabled: root.allowTileSpring; SpringAnimation { spring: 28.0; damping: 0.78; epsilon: 0.01 } }
        Behavior on width { enabled: root.allowTileSpring; SpringAnimation { spring: 28.0; damping: 0.78; epsilon: 0.01 } }
        Behavior on height { enabled: root.allowTileSpring; SpringAnimation { spring: 28.0; damping: 0.78; epsilon: 0.01 } }
      }
    }

    // Hover-revealed subtle floating "Düzeni Özelleştir" button (top-right corner)
    HoverHandler {
      id: rootHover
    }

    Rectangle {
      visible: Config.ccShowEditButton && !root.hasExplicitEditWidget
      anchors.top: parent.top
      anchors.right: parent.right
      anchors.topMargin: -4
      anchors.rightMargin: -4
      width: 24
      height: 24
      radius: 12
      z: 30
      opacity: (rootHover.hovered || editBtnMouse.containsMouse) ? 0.92 : 0.0
      color: editBtnMouse.containsMouse ? Style.accent : Style.bgPrimary
      border.color: editBtnMouse.containsMouse ? Style.accent : Style.border
      border.width: 1

      Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
      Behavior on color { ColorAnimation { duration: 120 } }

      Text {
        anchors.centerIn: parent
        text: "󰏫"
        font.pixelSize: 11
        color: editBtnMouse.containsMouse ? "#000000" : Style.textSecondary
      }

      MouseArea {
        id: editBtnMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.openGridStudio()
      }
    }
  }
}
