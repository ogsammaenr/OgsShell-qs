import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import "../.."

// =============================================================================
// GameModeBar: Ultra-lightweight, zero-animation refined top bar for Game Mode
// Zero QtQuick.Shapes, zero RectangularGlow/FastBlur, zero Behavior animations.
// Layout:
//   [LEFT]            Gamepad exit icon button + Pill/Dot per-monitor workspaces
//   [LEFT-OF-CENTER]  Active MPRIS media info capsule (when media is active)
//   [CENTER]          Clock + Date capsule (+ Static Recording indicator when active)
//   [RIGHT-OF-CENTER] Compact CPU / GPU / RAM / Network speed telemetry capsule
//   [RIGHT]           Internet (Eth/Wi-Fi) + Bluetooth capsule + Unread notif badge
// =============================================================================
Rectangle {
  id: root

  required property var ipc
  property var screen: null
  property var hyprMonitor: null

  signal openAppRequested(string appName, string subview)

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
    onTapped: root.openAppRequested("CONTROL_CENTER", "MAIN")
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
      onTapped: root.openAppRequested("MEDIA", "")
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
            onTapped: root.openAppRequested("CLOCK", "WORLD")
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
            onTapped: root.openAppRequested("CALENDAR", "")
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
  // 4. RIGHT SECTION: Connectivity (Internet + Bluetooth) & Unread Notif Pill
  // ===========================================================================
  Row {
    id: rightCluster
    anchors.right: parent.right
    anchors.rightMargin: 12
    anchors.verticalCenter: parent.verticalCenter
    spacing: 8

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
            onTapped: root.openAppRequested("WIFI", "")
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
            onTapped: root.openAppRequested("BLUETOOTH", "")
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
        onTapped: root.openAppRequested("NOTIFICATIONS", "")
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
}
