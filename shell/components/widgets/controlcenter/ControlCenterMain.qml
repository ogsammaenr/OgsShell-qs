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
  property int brightnessLevel: 70
  property bool isDraggingBrightness: false
  property bool isDraggingVolume: false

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

  readonly property real liveCellW: gridColumns > 0 ? (width - Math.max(0, gridColumns - 1) * gridGap) / gridColumns : gridCellW
  readonly property real liveCellH: gridUsedRows > 0 ? (height - Math.max(0, gridUsedRows - 1) * gridGap) / gridUsedRows : gridCellH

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

  // =========================================================================
  // Native PipeWire Volume & Mute Tracking
  // =========================================================================
  PwObjectTracker {
    objects: [Pipewire.defaultAudioSink]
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
    target: Pipewire
    function onDefaultAudioSinkChanged() {
      if (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.audio) {
        root.volumeLevel = Math.max(0, Math.min(Config.audioMaxVolume, Math.round(Pipewire.defaultAudioSink.audio.volume * 100)))
        root.isMuted = Pipewire.defaultAudioSink.audio.muted
      }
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
  Process { id: setBrightProc }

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
    brightGetProc.running = true
    if (ipc && !ipc.hyprState) ipc.getHyprState()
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

  function toggleDnd() {
    if (ipc) ipc.toggleDND(!root.isDnd)
  }

  function nextWallpaper() {
    if (ipc) ipc.nextWallpaper("")
  }

  function toggleGameMode() {
    if (ipc) ipc.setHyprGameMode(!root.gameModeActive)
  }

  function openCapture() {
    if (ipc) ipc.freezeScreen("SS")
    else SnippingService.open("SS")
  }

  function togglePinnedMetrics() {
    Config.showPinnedSystemMetrics = !Config.showPinnedSystemMetrics
    Config.saveConfig({ "show_pinned_system_metrics": Config.showPinnedSystemMetrics })
  }

  function toggleMediaPlay() {
    if (root.activeMediaPlayer) root.activeMediaPlayer.togglePlaying()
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

  Component.onCompleted: syncTelemetry()
  onVisibleChanged: { if (visible) syncTelemetry() }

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
  // Dynamic Reactive Bento Grid Surface
  // =========================================================================
  Item {
    id: gridHost
    anchors.fill: parent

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

        x: Math.round(modelData.x * (root.liveCellW + root.gridGap))
        y: Math.round(modelData.y * (root.liveCellH + root.gridGap))
        width: Math.round(modelData.w * root.liveCellW + Math.max(0, modelData.w - 1) * root.gridGap)
        height: Math.round(modelData.h * root.liveCellH + Math.max(0, modelData.h - 1) * root.gridGap)

        Behavior on x { SpringAnimation { spring: 28.0; damping: 0.78; epsilon: 0.01 } }
        Behavior on y { SpringAnimation { spring: 28.0; damping: 0.78; epsilon: 0.01 } }
        Behavior on width { SpringAnimation { spring: 28.0; damping: 0.78; epsilon: 0.01 } }
        Behavior on height { SpringAnimation { spring: 28.0; damping: 0.78; epsilon: 0.01 } }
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
