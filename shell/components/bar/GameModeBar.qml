import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import Quickshell.Services.SystemTray
import "../.."

// =============================================================================
// GameModeBar: Ultra-lightweight, zero-animation refined top bar for Game Mode
// Zero QtQuick.Shapes, zero RectangularGlow/FastBlur, zero Behavior animations.
// Layout:
//   [LEFT]            Gamepad exit icon button + Pill/Dot per-monitor workspaces
//   [LEFT-OF-CENTER]  Active MPRIS media info capsule (when media is active)
//   [CENTER]          Clock + Date capsule (+ Static Recording indicator when active)
//   [RIGHT-OF-CENTER] Compact CPU / GPU / RAM / Network speed telemetry capsule
//   [RIGHT]           System Tray capsule + Internet/Bluetooth capsule + Unread notif badge
// =============================================================================
Rectangle {
  id: root

  required property var ipc
  property var screen: null
  property var hyprMonitor: null

  signal openAppRequested(string appName, string subview)
  signal popoverOpened()

  property bool isTrayDrawerOpen: false
  property var activeContextMenuApp: null
  readonly property bool hasOpenPopover: isTrayDrawerOpen || activeContextMenuApp !== null
  readonly property real popoverX: isTrayDrawerOpen ? trayDrawerCard.x : (activeContextMenuApp !== null ? closeMenuCard.x : 0)
  readonly property real popoverY: root.height + 6
  readonly property real popoverWidth: isTrayDrawerOpen ? trayDrawerCard.width : (activeContextMenuApp !== null ? closeMenuCard.width : 0)
  readonly property real popoverHeight: isTrayDrawerOpen ? trayDrawerCard.height : (activeContextMenuApp !== null ? closeMenuCard.height : 0)

  function closePopovers() {
    isTrayDrawerOpen = false
    activeContextMenuApp = null
  }

  function requestOpenApp(appName, subview) {
    closePopovers()
    root.openAppRequested(appName, subview)
  }

  height: Config.gameModeBarHeight
  color: Style.bgPrimary
  radius: 0
  border.width: 0

  readonly property int pillHeight: Math.max(22, root.height - 10)
  readonly property int pillRadius: Math.round(pillHeight / 2)

  // Subtle 1px bottom hairline separating bar from desktop
  Rectangle {
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    height: 1
    color: Style.borderSubtle
  }

  // Right-click on empty bar opens Control Center directly
  TapHandler {
    acceptedButtons: Qt.RightButton
    onTapped: root.requestOpenApp("CONTROL_CENTER", "MAIN")
  }

  // ===========================================================================
  // Telemetry Bindings (DaemonIPC)
  // ===========================================================================
  readonly property real cpuVal: (ipc && ipc.cpu && ipc.cpu.cpu_percent !== undefined) ? ipc.cpu.cpu_percent : 0
  readonly property real cpuTemp: (ipc && ipc.cpu && ipc.cpu.cpu_temp !== undefined) ? ipc.cpu.cpu_temp : -1
  readonly property real ramVal: (ipc && ipc.ram && ipc.ram.ram_percent !== undefined) ? ipc.ram.ram_percent : 0
  readonly property real gpuVal: (ipc && ipc.gpu && ipc.gpu.gpu_percent !== undefined) ? ipc.gpu.gpu_percent : -1
  readonly property real gpuTemp: (ipc && ipc.gpu && ipc.gpu.gpu_temp !== undefined) ? ipc.gpu.gpu_temp : -1
  readonly property bool hasGpuMetrics: gpuVal >= 0 || gpuTemp > 0
  readonly property real netRx: (ipc && ipc.net && ipc.net.rx_bytes_sec !== undefined) ? ipc.net.rx_bytes_sec : 0
  readonly property real netTx: (ipc && ipc.net && ipc.net.tx_bytes_sec !== undefined) ? ipc.net.tx_bytes_sec : 0
  readonly property real netTotal: netRx + netTx

  function formatSpeed(bytes) {
    if (!bytes || bytes <= 0) return "0 B/s"
    if (bytes < 1024) return `${Math.round(bytes)} B/s`
    if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(bytes >= 100 * 1024 ? 0 : 1)} KB/s`
    if (bytes < 1024 * 1024 * 1024) return `${(bytes / (1024 * 1024)).toFixed(1)} MB/s`
    return `${(bytes / (1024 * 1024 * 1024)).toFixed(1)} GB/s`
  }

  function formatRecDuration(sec) {
    let s = Math.max(0, Math.floor(sec || 0))
    let m = Math.floor(s / 60)
    let r = s % 60
    return (m < 10 ? "0" + m : "" + m) + ":" + (r < 10 ? "0" + r : "" + r)
  }

  // ===========================================================================
  // Connectivity Bindings (Network & Bluetooth)
  // ===========================================================================
  readonly property var wifi: ipc ? ipc.wifi : null
  readonly property bool isWifiInterface: !!(ipc && ipc.net && ipc.net.interface && (ipc.net.interface.startsWith("wl") || ipc.net.interface.startsWith("wifi")))
  readonly property bool isEthInterface: !!(ipc && ipc.net && ipc.net.interface && (ipc.net.interface.startsWith("en") || ipc.net.interface.startsWith("eth")))
  readonly property bool wifiConnected: !!(wifi && (wifi.connected || isWifiInterface))
  readonly property bool isEthernetConnected: !!(ipc && ipc.net && ipc.net.is_connected && isEthInterface && !wifiConnected)
  readonly property bool isNetworkConnected: isEthernetConnected || wifiConnected
  readonly property int wifiSignal: (wifi && wifi.signal) ? wifi.signal : 0

  readonly property string networkIcon: {
    if (isEthernetConnected) return "󰈀"
    if (!wifiConnected) return "󰤮"
    if (wifiSignal >= 75) return "󰤨"
    if (wifiSignal >= 50) return "󰤥"
    if (wifiSignal >= 25) return "󰤢"
    return "󰤟"
  }

  readonly property string networkLabel: {
    if (isEthernetConnected) return "Kablolu"
    if (wifiConnected) {
      let ssid = (wifi && wifi.ssid && wifi.ssid.length > 0 && wifi.ssid !== "Kapalı") ? wifi.ssid : "Wi-Fi"
      return ssid
    }
    return "Kapalı"
  }

  readonly property var bt: ipc ? ipc.bluetooth : null
  readonly property bool btPowered: !!(bt && bt.adapter_powered)
  readonly property var btDevices: (bt && bt.devices) ? bt.devices : []
  readonly property int btConnectedCount: {
    if (!btDevices || btDevices.length === 0) return 0
    let count = 0
    for (let i = 0; i < btDevices.length; i++) {
      if (btDevices[i].connected) count++
    }
    return count
  }
  readonly property bool btConnected: btConnectedCount > 0
  readonly property string btIcon: !btPowered ? "󰂲" : (btConnected ? "󰂱" : "󰂯")

  // Notifications unread counter
  readonly property int unreadCount: (ipc && ipc.unreadNotificationCount !== undefined) ? ipc.unreadNotificationCount : 0
  readonly property bool dndActive: !!(ipc && ipc.dndEnabled)

  // ===========================================================================
  // System Tray Bindings & Safe Process Closer (Zero Animations)
  // ===========================================================================
  readonly property var trayItems: (SystemTray.items && SystemTray.items.values) ? SystemTray.items.values : []
  readonly property int trayCount: Math.max(inlineTrayRepeater.count, trayItems.length)
  readonly property int maxInlineTrayItems: root.width >= 1600 ? 4 : (root.width >= 1280 ? 3 : 0)
  readonly property int inlineTrayCount: Math.min(trayCount, maxInlineTrayItems)
  readonly property int overflowTrayCount: Math.max(0, trayCount - inlineTrayCount)

  function resolveTrayIcon(trayItem) {
    if (!trayItem || !trayItem.icon) return ""
    let s = "" + trayItem.icon
    if (s.length === 0) return ""
    if (s.startsWith("/") || s.startsWith("file://") || s.startsWith("image://")) return s
    return Quickshell.iconPath(s)
  }

  function resolveTrayTitle(trayItem) {
    if (!trayItem) return "Uygulama"
    if (trayItem.title && ("" + trayItem.title).length > 0) return "" + trayItem.title
    if (trayItem.tooltipTitle && ("" + trayItem.tooltipTitle).length > 0) return "" + trayItem.tooltipTitle
    if (trayItem.id && ("" + trayItem.id).length > 0) return "" + trayItem.id
    return "Uygulama"
  }

  function resolveTrayTooltip(trayItem) {
    if (!trayItem) return ""
    if (trayItem.tooltipTitle && ("" + trayItem.tooltipTitle).length > 0) return "" + trayItem.tooltipTitle
    return resolveTrayTitle(trayItem)
  }

  function resolveTrayId(trayItem) {
    if (!trayItem) return ""
    if (trayItem.id && ("" + trayItem.id).length > 0) return "" + trayItem.id
    return resolveTrayTitle(trayItem)
  }

  function toggleTrayDrawer() {
    activeContextMenuApp = null
    isTrayDrawerOpen = !isTrayDrawerOpen
    if (isTrayDrawerOpen) {
      root.popoverOpened()
    }
  }

  function openTrayContextMenu(appInfo) {
    isTrayDrawerOpen = false
    if (activeContextMenuApp && activeContextMenuApp.id === appInfo.id) {
      activeContextMenuApp = null
      return
    }
    activeContextMenuApp = appInfo
    root.popoverOpened()
  }

  Process {
    id: trayCloseProc
  }

  function closeTrayApp(target) {
    if (!target) return
    let id = target.id || ""
    let title = target.title || ""
    let tooltip = target.tooltip || ""
    let home = Quickshell.env("HOME") || "/home/excalibur"
    let scriptPath = home + "/Workspace/projects/OgsShell-qs/scripts/close_tray_app.sh"
    let userScriptPath = home + "/.config/ogsShell/scripts/close_tray_app.sh"

    trayCloseProc.running = false
    trayCloseProc.command = [
      "bash", "-c",
      "if [ -x \"$1\" ]; then exec \"$1\" \"$3\" \"$4\" \"$5\"; elif [ -x \"$2\" ]; then exec \"$2\" \"$3\" \"$4\" \"$5\"; fi",
      "_", scriptPath, userScriptPath, id, title, tooltip
    ]
    trayCloseProc.running = true
  }

  // ===========================================================================
  // Active MPRIS Media Bindings (Zero Animations)
  // ===========================================================================
  readonly property var activeMediaPlayer: {
    if (!Mpris || !Mpris.players || !Mpris.players.values || Mpris.players.values.length === 0) return null
    for (let i = 0; i < Mpris.players.values.length; i++) {
      let p = Mpris.players.values[i]
      if (p && (p.playbackState === MprisPlaybackState.Playing || p.isPlaying)) {
        return p
      }
    }
    return Mpris.players.values[0]
  }
  readonly property bool hasActiveMedia: activeMediaPlayer !== null && ((activeMediaPlayer.trackTitle && activeMediaPlayer.trackTitle.length > 0) || activeMediaPlayer.isPlaying)
  readonly property bool isMediaPlaying: activeMediaPlayer ? (activeMediaPlayer.playbackState === MprisPlaybackState.Playing || activeMediaPlayer.isPlaying) : false
  readonly property string mediaTitle: (activeMediaPlayer && activeMediaPlayer.trackTitle && activeMediaPlayer.trackTitle.length > 0) ? activeMediaPlayer.trackTitle : ""
  readonly property string mediaArtist: (activeMediaPlayer && activeMediaPlayer.trackArtist && activeMediaPlayer.trackArtist.length > 0) ? activeMediaPlayer.trackArtist : ""
  readonly property string mediaDisplayText: {
    if (mediaTitle.length > 0 && mediaArtist.length > 0) return mediaTitle + " · " + mediaArtist
    if (mediaTitle.length > 0) return mediaTitle
    return (activeMediaPlayer && activeMediaPlayer.identity) ? activeMediaPlayer.identity : "Medya"
  }

  // ===========================================================================
  // Per-Monitor Workspace State & Switcher (Pill & Dots, Zero Animations)
  // ===========================================================================
  readonly property int activeWsId: (hyprMonitor && hyprMonitor.activeWorkspace) ? hyprMonitor.activeWorkspace.id : -1

  readonly property var occupiedWorkspaceMap: {
    let map = ({})
    if (Hyprland.workspaces && Hyprland.workspaces.values) {
      let allWs = Hyprland.workspaces.values
      for (let i = 0; i < allWs.length; i++) {
        let ws = allWs[i]
        if (ws && ws.id > 0 && ws.toplevels && ws.toplevels.values && ws.toplevels.values.length > 0) {
          map[ws.id] = true
        }
      }
    }
    if (Hyprland.toplevels && Hyprland.toplevels.values) {
      let toplevels = Hyprland.toplevels.values
      for (let j = 0; j < toplevels.length; j++) {
        let win = toplevels[j]
        let wsId = win.workspace ? win.workspace.id : (win.lastIpcObject && win.lastIpcObject.workspace ? win.lastIpcObject.workspace.id : -1)
        if (wsId > 0) map[wsId] = true
      }
    }
    return map
  }

  readonly property var monitorWorkspaces: {
    let list = []
    if (Hyprland.workspaces && Hyprland.workspaces.values) {
      let allWs = Hyprland.workspaces.values
      for (let i = 0; i < allWs.length; i++) {
        let ws = allWs[i]
        let matches = false
        if (ws.monitor && root.screen && ws.monitor.name === root.screen.name) {
          matches = true
        } else if (ws.monitor && root.hyprMonitor && ws.monitor.id === root.hyprMonitor.id) {
          matches = true
        }
        if (matches && ws.id > 0) {
          list.push(ws.id)
        }
      }
    }
    list.sort((a, b) => a - b)

    if (list.length > 0) {
      if (root.activeWsId > 0 && !list.includes(root.activeWsId)) {
        list.push(root.activeWsId)
        list.sort((a, b) => a - b)
      }
      return list
    }

    if (root.activeWsId > 0) {
      let base = Math.floor((root.activeWsId - 1) / 5) * 5 + 1
      return [base, base + 1, base + 2, base + 3, base + 4]
    }
    return [1, 2, 3, 4, 5]
  }

  Process {
    id: wsSwitchProc
    property int pendingWsId: -1
    property bool triedLegacy: false

    onExited: (code, status) => {
      if (code !== 0 && !triedLegacy && pendingWsId > 0) {
        triedLegacy = true
        command = ["hyprctl", "dispatch", "workspace", "" + pendingWsId]
        running = true
      }
    }
  }

  function switchToWorkspace(wsId) {
    if (!wsId || wsId <= 0 || wsId === root.activeWsId) return
    wsSwitchProc.running = false
    wsSwitchProc.pendingWsId = wsId
    wsSwitchProc.triedLegacy = false
    wsSwitchProc.command = ["hyprctl", "dispatch", "hl.dsp.focus({ workspace = " + wsId + " })"]
    wsSwitchProc.running = true
  }

  function stepWorkspace(delta) {
    let list = root.monitorWorkspaces
    if (!list || list.length === 0) return
    let idx = list.indexOf(root.activeWsId)
    if (idx === -1) idx = 0
    let targetIdx = Math.max(0, Math.min(list.length - 1, idx + delta))
    if (targetIdx !== idx) switchToWorkspace(list[targetIdx])
  }

  // ===========================================================================
  // 1. LEFT SECTION: Gamepad Exit Icon Button + Pill/Dot Workspace Capsule
  // ===========================================================================
  Row {
    id: leftCluster
    anchors.left: parent.left
    anchors.leftMargin: 12
    anchors.verticalCenter: parent.verticalCenter
    spacing: 8

    // Game Mode Exit Button (Gamepad icon only)
    Rectangle {
      id: exitGameModeBtn
      width: root.pillHeight + 6
      height: root.pillHeight
      anchors.verticalCenter: parent.verticalCenter
      radius: root.pillRadius
      color: exitHover.hovered
        ? Qt.rgba(Style.accentOrange.r, Style.accentOrange.g, Style.accentOrange.b, 0.28)
        : Qt.rgba(Style.accentOrange.r, Style.accentOrange.g, Style.accentOrange.b, 0.14)
      border.width: 1
      border.color: exitHover.hovered
        ? Style.accentOrange
        : Qt.rgba(Style.accentOrange.r, Style.accentOrange.g, Style.accentOrange.b, 0.45)

      Text {
        anchors.centerIn: parent
        text: "󰊗"
        color: Style.accentOrange
        font.pixelSize: 15
      }

      HoverHandler {
        id: exitHover
        cursorShape: Qt.PointingHandCursor
      }

      TapHandler {
        acceptedButtons: Qt.LeftButton
        onTapped: {
          if (root.ipc && root.ipc.setHyprGameMode) {
            root.ipc.setHyprGameMode(false)
          }
        }
      }
    }

    // Per-Monitor Workspace Capsule (Active Pill + Passive Dots, Zero Animation)
    Rectangle {
      id: wsPill
      width: wsRow.implicitWidth + 16
      height: root.pillHeight
      anchors.verticalCenter: parent.verticalCenter
      radius: root.pillRadius
      color: Style.surface
      border.width: 1
      border.color: Style.borderSubtle

      WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
          if (event.angleDelta.y > 0) root.stepWorkspace(-1)
          else if (event.angleDelta.y < 0) root.stepWorkspace(1)
        }
      }

      Row {
        id: wsRow
        anchors.centerIn: parent
        spacing: 2

        Repeater {
          model: root.monitorWorkspaces

          delegate: Item {
            id: wsSlot
            required property var modelData
            readonly property int wsId: Number(modelData)
            readonly property bool isActive: wsId === root.activeWsId
            readonly property bool isOccupied: !!root.occupiedWorkspaceMap[wsId]

            width: wsDot.width + 8
            height: root.pillHeight

            Rectangle {
              id: wsDot
              anchors.centerIn: parent
              width: wsSlot.isActive ? 22 : (wsSlot.isOccupied ? 7 : 6)
              height: wsSlot.isActive ? 7 : (wsSlot.isOccupied ? 7 : 6)
              radius: height / 2
              color: {
                if (wsSlot.isActive) return Style.accent
                if (wsHover.hovered) return wsSlot.isOccupied ? Style.accent : Qt.alpha(Style.accent, 0.78)
                return wsSlot.isOccupied ? Qt.alpha(Style.textPrimary, 0.56) : Qt.alpha(Style.textPrimary, 0.22)
              }
            }

            HoverHandler {
              id: wsHover
              cursorShape: Qt.PointingHandCursor
            }

            TapHandler {
              acceptedButtons: Qt.LeftButton
              onTapped: root.switchToWorkspace(wsId)
            }
          }
        }
      }
    }
  }

  // ===========================================================================
  // 1.5. LEFT-OF-CENTER SECTION: Active MPRIS Media Info Capsule
  // ===========================================================================
  Rectangle {
    id: mediaCluster
    readonly property real maxAllowedWidth: Math.max(0, Math.min(240, centerCluster.x - (leftCluster.x + leftCluster.width) - 22))
    anchors.right: centerCluster.left
    anchors.rightMargin: 10
    anchors.verticalCenter: parent.verticalCenter
    width: Math.min(maxAllowedWidth, mediaRow.implicitWidth + 18)
    height: root.pillHeight
    radius: root.pillRadius
    color: mediaHover.hovered ? Style.surfaceVariant : Style.surface
    border.width: 1
    border.color: mediaHover.hovered ? Style.border : Style.borderSubtle
    visible: root.hasActiveMedia && maxAllowedWidth >= 84

    Row {
      id: mediaRow
      anchors.centerIn: parent
      spacing: 6

      Text {
        text: root.isMediaPlaying ? "󰎈" : "󰏤"
        color: root.isMediaPlaying ? Style.accent : Style.textMuted
        font.pixelSize: 13
        anchors.verticalCenter: parent.verticalCenter
      }

      Text {
        id: mediaLabel
        text: root.mediaDisplayText
        color: root.isMediaPlaying ? Style.textPrimary : Style.textSecondary
        font.family: Config.fontDisplay || Style.fontDisplay
        font.pixelSize: 11
        font.weight: Font.Medium
        elide: Text.ElideRight
        maximumLineCount: 1
        width: Math.min(implicitWidth, Math.max(40, mediaCluster.maxAllowedWidth - 38))
        anchors.verticalCenter: parent.verticalCenter
      }
    }

    HoverHandler {
      id: mediaHover
      cursorShape: Qt.PointingHandCursor
    }

    TapHandler {
      acceptedButtons: Qt.LeftButton
      onTapped: {
        if (root.activeMediaPlayer) {
          root.activeMediaPlayer.togglePlaying()
        }
      }
    }

    TapHandler {
      acceptedButtons: Qt.RightButton
      onTapped: root.requestOpenApp("MEDIA", "")
    }
  }

  // ===========================================================================
  // 2. CENTER SECTION: Clock + Date Capsule (+ Static Recording Badge)
  // ===========================================================================
  Row {
    id: centerCluster
    anchors.centerIn: parent
    spacing: 8

    Rectangle {
      width: clockDateRow.implicitWidth + 20
      height: root.pillHeight
      anchors.verticalCenter: parent.verticalCenter
      radius: root.pillRadius
      color: (timeHover.hovered || dateHover.hovered) ? Style.surfaceVariant : Style.surface
      border.width: 1
      border.color: (timeHover.hovered || dateHover.hovered) ? Style.border : Style.borderSubtle

      Row {
        id: clockDateRow
        anchors.centerIn: parent
        spacing: 9

        // Time (Click -> Clock Suite)
        Item {
          width: timeLabel.implicitWidth
          height: root.pillHeight
          anchors.verticalCenter: parent.verticalCenter

          Text {
            id: timeLabel
            anchors.centerIn: parent
            text: ClockManager.currentDisplayTime
            color: Style.textPrimary
            font.family: Config.fontDisplay || Style.fontDisplay
            font.pixelSize: 13
            font.weight: Style.fontWeightDisplay
          }

          HoverHandler {
            id: timeHover
            cursorShape: Qt.PointingHandCursor
          }

          TapHandler {
            acceptedButtons: Qt.LeftButton
            onTapped: root.requestOpenApp("CLOCK", "WORLD")
          }
        }

        // Subtle vertical divider
        Rectangle {
          width: 1
          height: 11
          anchors.verticalCenter: parent.verticalCenter
          color: Style.border
        }

        // Date (Click -> Calendar)
        Item {
          width: dateLabel.implicitWidth
          height: root.pillHeight
          anchors.verticalCenter: parent.verticalCenter

          Text {
            id: dateLabel
            anchors.centerIn: parent
            text: ClockManager.currentDisplayDate
            color: Style.textSecondary
            font.family: Config.fontText || Style.fontText
            font.pixelSize: 12
            font.weight: Font.Medium
          }

          HoverHandler {
            id: dateHover
            cursorShape: Qt.PointingHandCursor
          }

          TapHandler {
            acceptedButtons: Qt.LeftButton
            onTapped: root.requestOpenApp("CALENDAR", "")
          }
        }
      }
    }

    // Static Recording Indicator (Zero pulsing animation)
    Rectangle {
      visible: !!(root.ipc && root.ipc.isRecording)
      width: recRow.implicitWidth + 16
      height: root.pillHeight
      anchors.verticalCenter: parent.verticalCenter
      radius: root.pillRadius
      color: Qt.rgba(Style.accentRed.r, Style.accentRed.g, Style.accentRed.b, 0.18)
      border.width: 1
      border.color: Style.accentRed

      Row {
        id: recRow
        anchors.centerIn: parent
        spacing: 5

        Rectangle {
          width: 7
          height: 7
          radius: 3.5
          color: Style.accentRed
          anchors.verticalCenter: parent.verticalCenter
        }

        Text {
          text: "REC " + root.formatRecDuration(root.ipc ? root.ipc.recordingDuration : 0)
          color: Style.accentRed
          font.family: Config.fontDisplay || Style.fontDisplay
          font.pixelSize: 12
          font.weight: Font.Bold
          anchors.verticalCenter: parent.verticalCenter
        }
      }

      HoverHandler {
        cursorShape: Qt.PointingHandCursor
      }

      TapHandler {
        acceptedButtons: Qt.LeftButton
        onTapped: {
          if (root.ipc && root.ipc.stopRecording) root.ipc.stopRecording()
        }
      }
    }
  }

  // ===========================================================================
  // 3. RIGHT-OF-CENTER SECTION: Compact CPU / GPU / RAM / Network Telemetry Pill
  // ===========================================================================
  Rectangle {
    id: metricsCluster
    anchors.left: centerCluster.right
    anchors.leftMargin: 10
    anchors.verticalCenter: parent.verticalCenter
    width: metricsRow.implicitWidth + 18
    height: root.pillHeight
    radius: root.pillRadius
    color: Style.surface
    border.width: 1
    border.color: Style.borderSubtle
    visible: Config.gameModeShowMetrics && ((centerCluster.x + centerCluster.width + 10 + width + 12) < rightCluster.x)

    Row {
      id: metricsRow
      anchors.centerIn: parent
      spacing: 11

      // CPU
      Row {
        spacing: 4
        anchors.verticalCenter: parent.verticalCenter

        Text {
          text: "󰻠"
          color: Style.accentCyan
          font.pixelSize: 13
          anchors.verticalCenter: parent.verticalCenter
        }

        Text {
          text: root.cpuTemp > 0 ? `${Math.round(root.cpuVal)}% ${Math.round(root.cpuTemp)}°` : `${Math.round(root.cpuVal)}%`
          color: Style.textPrimary
          font.family: Config.fontDisplay || Style.fontDisplay
          font.pixelSize: 11
          font.weight: Font.Medium
          anchors.verticalCenter: parent.verticalCenter
        }
      }

      // GPU
      Row {
        spacing: 4
        visible: root.hasGpuMetrics
        anchors.verticalCenter: parent.verticalCenter

        Text {
          text: "󰢮"
          color: Style.accentGreen
          font.pixelSize: 13
          anchors.verticalCenter: parent.verticalCenter
        }

        Text {
          text: {
            let pct = root.gpuVal >= 0 ? `${Math.round(root.gpuVal)}%` : ""
            let tmp = root.gpuTemp > 0 ? `${Math.round(root.gpuTemp)}°` : ""
            if (pct && tmp) return `${pct} ${tmp}`
            return pct || tmp
          }
          color: Style.textPrimary
          font.family: Config.fontDisplay || Style.fontDisplay
          font.pixelSize: 11
          font.weight: Font.Medium
          anchors.verticalCenter: parent.verticalCenter
        }
      }

      // RAM
      Row {
        spacing: 4
        anchors.verticalCenter: parent.verticalCenter

        Text {
          text: "󰍛"
          color: Style.accentMagenta
          font.pixelSize: 13
          anchors.verticalCenter: parent.verticalCenter
        }

        Text {
          text: `${Math.round(root.ramVal)}%`
          color: Style.textPrimary
          font.family: Config.fontDisplay || Style.fontDisplay
          font.pixelSize: 11
          font.weight: Font.Medium
          anchors.verticalCenter: parent.verticalCenter
        }
      }

      // Network Speed
      Row {
        spacing: 4
        anchors.verticalCenter: parent.verticalCenter

        Text {
          text: "󰓅"
          color: Style.accentYellow
          font.pixelSize: 13
          anchors.verticalCenter: parent.verticalCenter
        }

        Text {
          text: root.formatSpeed(root.netTotal)
          color: Style.textPrimary
          font.family: Config.fontDisplay || Style.fontDisplay
          font.pixelSize: 11
          font.weight: Font.Medium
          anchors.verticalCenter: parent.verticalCenter
        }
      }
    }
  }

  // ===========================================================================
  // 4. RIGHT SECTION: System Tray, Connectivity (Internet + BT) & Unread Notif
  // ===========================================================================
  Row {
    id: rightCluster
    anchors.right: parent.right
    anchors.rightMargin: 12
    anchors.verticalCenter: parent.verticalCenter
    spacing: 8

    // System Tray Capsule (Inline icons + Full Drawer toggle, Zero Animation)
    Rectangle {
      id: trayPill
      visible: Config.gameModeShowTray
      width: Math.max(root.pillHeight + 6, trayPillRow.implicitWidth + 14)
      height: root.pillHeight
      anchors.verticalCenter: parent.verticalCenter
      radius: root.pillRadius
      color: (root.isTrayDrawerOpen || trayEmptyHover.hovered || trayToggleHover.hovered) ? Style.surfaceVariant : Style.surface
      border.width: 1
      border.color: root.isTrayDrawerOpen ? Style.accent : ((trayEmptyHover.hovered || trayToggleHover.hovered) ? Style.border : Style.borderSubtle)

      Row {
        id: trayPillRow
        anchors.centerIn: parent
        spacing: 4

        // Compact Trigger when Tray is Empty or Screen is Narrow
        Item {
          id: trayEmptyTrigger
          visible: root.trayCount === 0 || root.maxInlineTrayItems === 0
          width: emptyTriggerRow.implicitWidth + 4
          height: root.pillHeight
          anchors.verticalCenter: parent.verticalCenter

          Row {
            id: emptyTriggerRow
            anchors.centerIn: parent
            spacing: 4

            Text {
              text: "󰣖"
              color: root.isTrayDrawerOpen ? Style.accent : (root.trayCount > 0 ? Style.textPrimary : Style.textMuted)
              font.pixelSize: 13
              anchors.verticalCenter: parent.verticalCenter
            }

            Text {
              visible: root.trayCount > 0
              text: "" + root.trayCount
              color: root.isTrayDrawerOpen ? Style.accent : Style.textSecondary
              font.family: Config.fontDisplay || Style.fontDisplay
              font.pixelSize: 11
              font.weight: Font.Medium
              anchors.verticalCenter: parent.verticalCenter
            }
          }

          HoverHandler {
            id: trayEmptyHover
            cursorShape: Qt.PointingHandCursor
          }

          TapHandler {
            acceptedButtons: Qt.LeftButton
            onTapped: root.toggleTrayDrawer()
          }
        }

        // Inline Tray App Icons (Up to maxInlineTrayItems)
        Repeater {
          id: inlineTrayRepeater
          model: SystemTray.items

          delegate: Rectangle {
            id: inlineTraySlot
            required property var modelData
            required property int index
            readonly property var trayItem: modelData
            readonly property string itemId: root.resolveTrayId(trayItem)
            readonly property string itemTitle: root.resolveTrayTitle(trayItem)
            readonly property string itemTooltip: root.resolveTrayTooltip(trayItem)
            readonly property string iconSource: root.resolveTrayIcon(trayItem)
            readonly property bool isSelectedForMenu: root.activeContextMenuApp !== null && root.activeContextMenuApp.id === itemId

            visible: root.maxInlineTrayItems > 0 && index < root.maxInlineTrayItems
            width: 22
            height: 22
            anchors.verticalCenter: parent.verticalCenter
            radius: 6
            color: isSelectedForMenu
              ? Qt.rgba(Style.accentRed.r, Style.accentRed.g, Style.accentRed.b, 0.24)
              : (inlineIconHover.hovered ? Style.surfaceHover : "transparent")
            border.width: isSelectedForMenu ? 1 : 0
            border.color: isSelectedForMenu ? Style.accentRed : "transparent"

            Image {
              id: inlineTrayImg
              anchors.centerIn: parent
              width: 15
              height: 15
              source: inlineTraySlot.iconSource
              fillMode: Image.PreserveAspectFit
              smooth: true
              asynchronous: true
              visible: status === Image.Ready && source !== ""
            }

            // Fallback Monogram when icon fails to load
            Rectangle {
              anchors.centerIn: parent
              width: 16
              height: 16
              radius: 4
              color: Style.surfaceVariant
              visible: !inlineTrayImg.visible

              Text {
                anchors.centerIn: parent
                text: inlineTraySlot.itemTitle.length > 0 ? inlineTraySlot.itemTitle.charAt(0).toUpperCase() : "󰣖"
                font.family: Config.fontDisplay || Style.fontDisplay
                font.pixelSize: 10
                font.weight: Font.Bold
                color: Style.accent
              }
            }

            HoverHandler {
              id: inlineIconHover
              cursorShape: Qt.PointingHandCursor
            }

            TapHandler {
              acceptedButtons: Qt.LeftButton
              onTapped: {
                root.closePopovers()
                if (inlineTraySlot.trayItem && typeof inlineTraySlot.trayItem.activate === "function") {
                  inlineTraySlot.trayItem.activate()
                }
              }
            }

            TapHandler {
              acceptedButtons: Qt.RightButton
              onTapped: {
                let pos = inlineTraySlot.mapToItem(root, inlineTraySlot.width / 2, inlineTraySlot.height)
                root.openTrayContextMenu({
                  id: inlineTraySlot.itemId,
                  title: inlineTraySlot.itemTitle,
                  tooltip: inlineTraySlot.itemTooltip,
                  iconSource: inlineTraySlot.iconSource,
                  centerX: pos.x
                })
              }
            }

            TapHandler {
              acceptedButtons: Qt.MiddleButton
              onTapped: {
                if (inlineTraySlot.trayItem && typeof inlineTraySlot.trayItem.secondaryActivate === "function") {
                  inlineTraySlot.trayItem.secondaryActivate()
                }
              }
            }
          }
        }

        // Drawer Toggle / Overflow Counter (+N or Chevron) when Inline Icons are Shown
        Item {
          id: trayDrawerToggle
          visible: root.trayCount > 0 && root.maxInlineTrayItems > 0
          width: trayToggleRow.implicitWidth + 4
          height: root.pillHeight
          anchors.verticalCenter: parent.verticalCenter

          Row {
            id: trayToggleRow
            anchors.centerIn: parent
            spacing: 3

            Rectangle {
              visible: root.overflowTrayCount > 0
              width: overflowText.implicitWidth + 8
              height: 16
              radius: 8
              anchors.verticalCenter: parent.verticalCenter
              color: Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.2)

              Text {
                id: overflowText
                anchors.centerIn: parent
                text: "+" + root.overflowTrayCount
                color: Style.accent
                font.family: Config.fontDisplay || Style.fontDisplay
                font.pixelSize: 10
                font.weight: Font.Bold
              }
            }

            Text {
              text: root.isTrayDrawerOpen ? "󰅃" : "󰅀"
              color: root.isTrayDrawerOpen ? Style.accent : (trayToggleHover.hovered ? Style.textPrimary : Style.textMuted)
              font.pixelSize: 13
              anchors.verticalCenter: parent.verticalCenter
            }
          }

          HoverHandler {
            id: trayToggleHover
            cursorShape: Qt.PointingHandCursor
          }

          TapHandler {
            acceptedButtons: Qt.LeftButton
            onTapped: root.toggleTrayDrawer()
          }
        }
      }
    }

    // Unified Connectivity Pill (Internet + Bluetooth)
    Rectangle {
      width: connRow.implicitWidth + 18
      height: root.pillHeight
      anchors.verticalCenter: parent.verticalCenter
      radius: root.pillRadius
      color: (netHover.hovered || btHover.hovered) ? Style.surfaceVariant : Style.surface
      border.width: 1
      border.color: (netHover.hovered || btHover.hovered) ? Style.border : Style.borderSubtle

      Row {
        id: connRow
        anchors.centerIn: parent
        spacing: 8

        // Network Status (Ethernet / Wi-Fi)
        Item {
          width: netRow.implicitWidth
          height: root.pillHeight
          anchors.verticalCenter: parent.verticalCenter

          Row {
            id: netRow
            anchors.centerIn: parent
            spacing: 5

            Text {
              text: root.networkIcon
              color: root.isNetworkConnected ? (root.isEthernetConnected ? Style.accentGreen : Style.accent) : Style.textMuted
              font.pixelSize: 14
              anchors.verticalCenter: parent.verticalCenter
            }

            Text {
              text: root.networkLabel
              color: root.isNetworkConnected ? Style.textPrimary : Style.textMuted
              font.family: Config.fontDisplay || Style.fontDisplay
              font.pixelSize: 12
              font.weight: Font.Medium
              elide: Text.ElideRight
              maximumLineCount: 1
              width: Math.min(implicitWidth, 76)
              anchors.verticalCenter: parent.verticalCenter
            }
          }

          HoverHandler {
            id: netHover
            cursorShape: Qt.PointingHandCursor
          }

          TapHandler {
            acceptedButtons: Qt.LeftButton
            onTapped: root.requestOpenApp("WIFI", "")
          }
        }

        // Divider
        Rectangle {
          width: 1
          height: 11
          anchors.verticalCenter: parent.verticalCenter
          color: Style.border
        }

        // Bluetooth Status
        Item {
          width: btRow.implicitWidth
          height: root.pillHeight
          anchors.verticalCenter: parent.verticalCenter

          Row {
            id: btRow
            anchors.centerIn: parent
            spacing: 4

            Text {
              text: root.btIcon
              color: root.btConnected ? Style.accent : (root.btPowered ? Style.textPrimary : Style.textMuted)
              font.pixelSize: 14
              anchors.verticalCenter: parent.verticalCenter
            }

            Rectangle {
              width: 5
              height: 5
              radius: 2.5
              color: Style.accent
              visible: root.btConnected
              anchors.verticalCenter: parent.verticalCenter
            }

            Text {
              visible: root.btConnectedCount > 1
              text: "" + root.btConnectedCount
              color: Style.accent
              font.family: Config.fontDisplay || Style.fontDisplay
              font.pixelSize: 11
              font.weight: Font.Bold
              anchors.verticalCenter: parent.verticalCenter
            }
          }

          HoverHandler {
            id: btHover
            cursorShape: Qt.PointingHandCursor
          }

          TapHandler {
            acceptedButtons: Qt.LeftButton
            onTapped: root.requestOpenApp("BLUETOOTH", "")
          }
        }
      }
    }

    // Unread Notification Counter Capsule
    Rectangle {
      id: notifBadge
      readonly property bool hasUnread: root.unreadCount > 0
      width: notifRow.implicitWidth + 16
      height: root.pillHeight
      anchors.verticalCenter: parent.verticalCenter
      radius: root.pillRadius
      color: hasUnread
        ? (notifHover.hovered ? Qt.rgba(Style.accentOrange.r, Style.accentOrange.g, Style.accentOrange.b, 0.28) : Qt.rgba(Style.accentOrange.r, Style.accentOrange.g, Style.accentOrange.b, 0.14))
        : (notifHover.hovered ? Style.surfaceVariant : Style.surface)
      border.width: 1
      border.color: hasUnread
        ? (notifHover.hovered ? Style.accentOrange : Qt.rgba(Style.accentOrange.r, Style.accentOrange.g, Style.accentOrange.b, 0.45))
        : (notifHover.hovered ? Style.border : Style.borderSubtle)

      Row {
        id: notifRow
        anchors.centerIn: parent
        spacing: 5

        Text {
          text: root.dndActive ? "󰂛" : "󰂚"
          color: notifBadge.hasUnread ? Style.accentOrange : (root.dndActive ? Style.textMuted : Style.textSecondary)
          font.pixelSize: 13
          anchors.verticalCenter: parent.verticalCenter
        }

        Text {
          text: "" + root.unreadCount
          color: notifBadge.hasUnread ? Style.accentOrange : Style.textMuted
          font.family: Config.fontDisplay || Style.fontDisplay
          font.pixelSize: 12
          font.weight: notifBadge.hasUnread ? Font.Bold : Font.Medium
          anchors.verticalCenter: parent.verticalCenter
        }
      }

      HoverHandler {
        id: notifHover
        cursorShape: Qt.PointingHandCursor
      }

      TapHandler {
        acceptedButtons: Qt.LeftButton
        onTapped: root.requestOpenApp("NOTIFICATIONS", "")
      }

      TapHandler {
        acceptedButtons: Qt.RightButton
        onTapped: {
          if (root.ipc && root.ipc.markAllNotificationsRead) {
            root.ipc.markAllNotificationsRead()
          }
        }
      }
    }
  }

  // ===========================================================================
  // 5. FULL SYSTEM TRAY DRAWER POPOVER (Flat, Zero Animation, Zero Shadow)
  // ===========================================================================
  Rectangle {
    id: trayDrawerCard
    visible: root.isTrayDrawerOpen
    z: 40
    width: 244
    readonly property int listContentHeight: root.trayCount === 0 ? 34 : Math.min(264, trayDrawerColumn.implicitHeight)
    height: 40 + listContentHeight + 10
    x: Math.max(12, Math.min(rightCluster.x + trayPill.x + trayPill.width - width, root.width - width - 12))
    y: root.height + 6
    radius: 8
    color: Style.bgPrimary
    border.width: 1
    border.color: Style.border

    ColumnLayout {
      anchors.fill: parent
      anchors.margins: 8
      spacing: 6

      // Header Row
      RowLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: 24
        spacing: 6

        Text {
          text: "󰣖"
          color: Style.accent
          font.pixelSize: 13
        }

        Text {
          Layout.fillWidth: true
          text: "Sistem Tepsisi"
          color: Style.textPrimary
          font.family: Config.fontDisplay || Style.fontDisplay
          font.pixelSize: 12
          font.weight: Font.DemiBold
        }

        Rectangle {
          Layout.preferredWidth: Math.max(20, trayCountBadge.implicitWidth + 10)
          Layout.preferredHeight: 18
          radius: 9
          color: root.trayCount > 0
            ? Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.18)
            : Style.surface

          Text {
            id: trayCountBadge
            anchors.centerIn: parent
            text: "" + root.trayCount
            color: root.trayCount > 0 ? Style.accent : Style.textMuted
            font.family: Config.fontDisplay || Style.fontDisplay
            font.pixelSize: 10
            font.weight: Font.Bold
          }
        }
      }

      // Subtle Header Divider
      Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: Style.borderSubtle
      }

      // Empty State
      Item {
        visible: root.trayCount === 0
        Layout.fillWidth: true
        Layout.preferredHeight: 34

        Text {
          anchors.centerIn: parent
          text: "Arka plan uygulaması yok"
          color: Style.textMuted
          font.family: Config.fontText || Style.fontText
          font.pixelSize: 11
        }
      }

      // Scrollable Tray Apps List
      Flickable {
        id: trayDrawerFlickable
        visible: root.trayCount > 0
        Layout.fillWidth: true
        Layout.fillHeight: true
        contentWidth: width
        contentHeight: trayDrawerColumn.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
          id: trayDrawerColumn
          width: trayDrawerFlickable.width
          spacing: 3

          Repeater {
            model: SystemTray.items

            delegate: Rectangle {
              id: drawerRow
              required property var modelData
              readonly property var trayItem: modelData
              readonly property string itemId: root.resolveTrayId(trayItem)
              readonly property string itemTitle: root.resolveTrayTitle(trayItem)
              readonly property string itemTooltip: root.resolveTrayTooltip(trayItem)
              readonly property string iconSource: root.resolveTrayIcon(trayItem)

              width: trayDrawerColumn.width
              height: 32
              radius: 6
              color: drawerRowHover.hovered ? Style.surfaceVariant : Style.surface
              border.width: 1
              border.color: drawerRowHover.hovered ? Style.border : "transparent"

              RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 5
                spacing: 8

                // Clickable App Body (Icon + Title)
                Item {
                  Layout.fillWidth: true
                  Layout.fillHeight: true

                  RowLayout {
                    anchors.fill: parent
                    spacing: 8

                    Item {
                      Layout.preferredWidth: 18
                      Layout.preferredHeight: 18

                      Image {
                        id: drawerItemImg
                        anchors.centerIn: parent
                        width: 16
                        height: 16
                        source: drawerRow.iconSource
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        asynchronous: true
                        visible: status === Image.Ready && source !== ""
                      }

                      Rectangle {
                        anchors.centerIn: parent
                        width: 18
                        height: 18
                        radius: 4
                        color: Style.surfaceVariant
                        visible: !drawerItemImg.visible

                        Text {
                          anchors.centerIn: parent
                          text: drawerRow.itemTitle.length > 0 ? drawerRow.itemTitle.charAt(0).toUpperCase() : "󰣖"
                          color: Style.accent
                          font.family: Config.fontDisplay || Style.fontDisplay
                          font.pixelSize: 10
                          font.weight: Font.Bold
                        }
                      }
                    }

                    Text {
                      Layout.fillWidth: true
                      text: drawerRow.itemTitle
                      color: Style.textPrimary
                      font.family: Config.fontText || Style.fontText
                      font.pixelSize: 12
                      font.weight: Font.Medium
                      elide: Text.ElideRight
                      maximumLineCount: 1
                    }
                  }

                  HoverHandler {
                    id: drawerRowHover
                    cursorShape: Qt.PointingHandCursor
                  }

                  TapHandler {
                    acceptedButtons: Qt.LeftButton
                    onTapped: {
                      root.closePopovers()
                      if (drawerRow.trayItem && typeof drawerRow.trayItem.activate === "function") {
                        drawerRow.trayItem.activate()
                      }
                    }
                  }

                  TapHandler {
                    acceptedButtons: Qt.MiddleButton
                    onTapped: {
                      if (drawerRow.trayItem && typeof drawerRow.trayItem.secondaryActivate === "function") {
                        drawerRow.trayItem.secondaryActivate()
                      }
                    }
                  }
                }

                // Inline Close App Button
                Rectangle {
                  Layout.preferredWidth: 22
                  Layout.preferredHeight: 22
                  radius: 5
                  color: drawerCloseHover.hovered
                    ? Qt.rgba(Style.accentRed.r, Style.accentRed.g, Style.accentRed.b, 0.25)
                    : "transparent"
                  border.width: drawerCloseHover.hovered ? 1 : 0
                  border.color: drawerCloseHover.hovered ? Style.accentRed : "transparent"

                  Text {
                    anchors.centerIn: parent
                    text: "󰅖"
                    color: drawerCloseHover.hovered ? Style.accentRed : Style.textMuted
                    font.pixelSize: 11
                  }

                  HoverHandler {
                    id: drawerCloseHover
                    cursorShape: Qt.PointingHandCursor
                  }

                  TapHandler {
                    acceptedButtons: Qt.LeftButton
                    onTapped: {
                      root.closeTrayApp({
                        id: drawerRow.itemId,
                        title: drawerRow.itemTitle,
                        tooltip: drawerRow.itemTooltip
                      })
                    }
                  }
                }
              }
            }
          }
        }
      }
    }
  }

  // ===========================================================================
  // 6. RIGHT-CLICK MINI CLOSE POPOVER (Flat, Zero Animation, Zero Shadow)
  // ===========================================================================
  Rectangle {
    id: closeMenuCard
    visible: !root.isTrayDrawerOpen && root.activeContextMenuApp !== null
    z: 40
    width: 152
    height: 66
    x: Math.max(12, Math.min((root.activeContextMenuApp ? (root.activeContextMenuApp.centerX - width / 2) : (root.width - width - 12)), root.width - width - 12))
    y: root.height + 6
    radius: 8
    color: Style.bgPrimary
    border.width: 1
    border.color: Style.border

    ColumnLayout {
      anchors.fill: parent
      anchors.margins: 7
      spacing: 6

      // App Title Header
      RowLayout {
        Layout.fillWidth: true
        spacing: 6

        Image {
          Layout.preferredWidth: 14
          Layout.preferredHeight: 14
          source: root.activeContextMenuApp ? (root.activeContextMenuApp.iconSource || "") : ""
          fillMode: Image.PreserveAspectFit
          smooth: true
          visible: status === Image.Ready && source !== ""
        }

        Text {
          Layout.fillWidth: true
          text: root.activeContextMenuApp ? (root.activeContextMenuApp.title || root.activeContextMenuApp.tooltip || "Uygulama") : ""
          color: Style.textSecondary
          font.family: Config.fontDisplay || Style.fontDisplay
          font.pixelSize: 11
          font.weight: Font.Medium
          elide: Text.ElideRight
          maximumLineCount: 1
        }
      }

      // Close Button
      Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 26
        radius: 6
        color: closeBtnHover.hovered
          ? Qt.rgba(Style.accentRed.r, Style.accentRed.g, Style.accentRed.b, 0.28)
          : Qt.rgba(Style.accentRed.r, Style.accentRed.g, Style.accentRed.b, 0.14)
        border.width: 1
        border.color: closeBtnHover.hovered
          ? Style.accentRed
          : Qt.rgba(Style.accentRed.r, Style.accentRed.g, Style.accentRed.b, 0.42)

        Row {
          anchors.centerIn: parent
          spacing: 5

          Text {
            text: "󰅖"
            color: Style.accentRed
            font.pixelSize: 12
            anchors.verticalCenter: parent.verticalCenter
          }

          Text {
            text: "Kapat"
            color: closeBtnHover.hovered ? Style.textPrimary : Style.accentRed
            font.family: Config.fontDisplay || Style.fontDisplay
            font.pixelSize: 11
            font.weight: Font.DemiBold
            anchors.verticalCenter: parent.verticalCenter
          }
        }

        HoverHandler {
          id: closeBtnHover
          cursorShape: Qt.PointingHandCursor
        }

        TapHandler {
          acceptedButtons: Qt.LeftButton
          onTapped: {
            if (root.activeContextMenuApp) {
              root.closeTrayApp(root.activeContextMenuApp)
              root.closePopovers()
            }
          }
        }
      }
    }
  }
}
