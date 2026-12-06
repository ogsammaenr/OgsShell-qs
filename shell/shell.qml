import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Notifications
import "components/island"
import "components/bar"
import "components/widgets"
import "components/widgets/controlcenter"
import "components/corners"
import "components/bottomnotch"
import "components/capture"
import "components/inspector"
import "components/lockscreen"

Scope {
  id: rootScope
  // ogsammaenr
  // Global Typography Fonts (Load secondary display fonts only when actively selected in Config)
  FontLoader {
    id: fontNotoSansDisplay
    source: Qt.resolvedUrl("assets/fonts/NotoSansDisplay.ttf")
    onStatusChanged: {
      if (status === FontLoader.Ready) console.log("[Typography] Loaded font:", name, "from assets/fonts/NotoSansDisplay.ttf")
      else if (status === FontLoader.Error) console.warn("[Typography] Failed to load assets/fonts/NotoSansDisplay.ttf")
    }
  }
  FontLoader { id: fontInter; source: Qt.resolvedUrl("assets/fonts/Inter.ttf") }
  FontLoader {
    id: fontOutfit
    readonly property bool needed: Config.fontDisplay === "Outfit" || Config.fontText === "Outfit" || Config.lockscreenClockFont === "Outfit" || Config.lockscreenDateFont === "Outfit"
    source: needed ? Qt.resolvedUrl("assets/fonts/Outfit.ttf") : ""
  }
  FontLoader {
    id: fontPlusJakarta
    readonly property bool needed: Config.fontDisplay === "Plus Jakarta Sans" || Config.fontText === "Plus Jakarta Sans" || Config.lockscreenClockFont === "Plus Jakarta Sans" || Config.lockscreenDateFont === "Plus Jakarta Sans"
    source: needed ? Qt.resolvedUrl("assets/fonts/PlusJakartaSans.ttf") : ""
  }

  // IPC Service instance
  DaemonIPC {
    id: ipcService
  }

  // Ensure NightLightService singleton initializes on cold boot to restore saved hyprsunset state
  readonly property bool _nightLightHydrated: NightLightService.enabled

  // Bottom Notch, Snipping, Window Inspector & App IPC Signals Listener
  Connections {
    target: ipcService
    function onAppToggleRequested(payload) {
      if (payload && (payload.app === "bottom_notch" || payload.app === "command_runner" || payload.app === "runner")) {
        BottomNotchService.toggle(payload.subview || "");
      } else if (payload && (payload.app === "snipping" || payload.app === "snip" || payload.app === "capture")) {
        if (SnippingService.isOpen) {
          SnippingService.close();
        } else {
          ipcService.freezeScreen(payload.subview || "SS");
        }
      } else if (payload && (payload.app === "inspector" || payload.app === "window_inspector")) {
        WindowInspectorService.toggle();
      } else if (payload && (payload.app === "lock" || payload.app === "lockscreen")) {
        LockScreenService.lock();
      }
    }
    function onAppOpenRequested(payload) {
      if (payload && (payload.app === "bottom_notch" || payload.app === "command_runner" || payload.app === "runner")) {
        BottomNotchService.open(payload.subview || "");
      } else if (payload && (payload.app === "snipping" || payload.app === "snip" || payload.app === "capture")) {
        ipcService.freezeScreen(payload.subview || "SS");
      } else if (payload && (payload.app === "inspector" || payload.app === "window_inspector")) {
        WindowInspectorService.open();
      } else if (payload && (payload.app === "lock" || payload.app === "lockscreen")) {
        LockScreenService.lock();
      }
    }
    function onAppCloseRequested(payload) {
      if (payload && (payload.app === "bottom_notch" || payload.app === "command_runner" || payload.app === "runner")) {
        BottomNotchService.close();
      } else if (payload && (payload.app === "snipping" || payload.app === "snip" || payload.app === "capture")) {
        SnippingService.close();
      } else if (payload && (payload.app === "inspector" || payload.app === "window_inspector")) {
        WindowInspectorService.close();
      }
    }
    function onScreenFrozen(payload) {
      SnippingService.openWithPayload(payload);
    }
    function onWindowPickStarted() {
      WindowInspectorService.openPickMode();
    }
  }

  // Global Audio Feedback Service (Volume Change Sound Pop)
  AudioFeedbackService {
    id: audioFeedbackService
  }

  // Global Corner Island HUD Service (Volume, Workspace, CapsLock, Mic, Clipboard OSD)
  CornerHUDService {
    id: cornerHudService
    ipc: ipcService
  }

  // Sync Hyprland toplevel & workspace fullscreen metadata on socket2 fullscreen events
  Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (!event) return
      if (event.name === "fullscreen" || event.name === "fullscreenv2") {
        Hyprland.refreshToplevels()
        Hyprland.refreshWorkspaces()
      }
    }
  }

  // =========================================================================
  // D-Bus Notification Listener (notify-send / freedesktop notifications)
  // =========================================================================
  NotificationServer {
    id: notifServer
    bodySupported: true
    actionsSupported: true
    imageSupported: true

    onNotification: notif => {
      let urgStr = "normal";
      if (typeof notif.urgency === "number") {
        if (notif.urgency === 0) urgStr = "low";
        else if (notif.urgency === 2) urgStr = "critical";
        else urgStr = "normal";
      } else if (typeof notif.urgency === "string" && notif.urgency.trim().length > 0) {
        urgStr = notif.urgency.trim().toLowerCase();
      }

      ipcService.addNotification(
        notif.appName || "System",
        notif.summary || "Notification",
        notif.body || "",
        notif.appIcon || "",
        urgStr
      )
    }
  }

  // =========================================================================
  // Multi-Monitor Variants: Instances of Island & Backdrop per Screen
  // =========================================================================
  Variants {
    model: Quickshell.screens

    Scope {
      id: screenScope
      required property var modelData

      // 1. Per-Monitor Hyprland State & Tiling Window Inspection
      readonly property var hyprMonitor: {
        let mon = Hyprland.monitorFor(screenScope.modelData)
        if (mon) return mon
        let mons = (Hyprland.monitors && Hyprland.monitors.values) ? Hyprland.monitors.values : []
        for (let i = 0; i < mons.length; i++) {
          if (mons[i].name === screenScope.modelData.name) {
            return mons[i]
          }
        }
        return null
      }

      readonly property var activeWorkspace: hyprMonitor ? hyprMonitor.activeWorkspace : null

      readonly property bool isFocusedMonitor: {
        if (Hyprland.focusedMonitor && Hyprland.focusedMonitor.name) {
          return Hyprland.focusedMonitor.name === screenScope.modelData.name
        }
        if (screenScope.hyprMonitor && screenScope.hyprMonitor.focused) {
          return true
        }
        return Quickshell.screens.length > 0 && Quickshell.screens[0].name === screenScope.modelData.name
      }

      readonly property bool hasTilingWindows: {
        if (!activeWorkspace) return false
        let curWsId = activeWorkspace.id

        // Check 1: Inspect toplevels on this active workspace directly
        if (activeWorkspace.toplevels && activeWorkspace.toplevels.values) {
          let wsWins = activeWorkspace.toplevels.values
          for (let i = 0; i < wsWins.length; i++) {
            let win = wsWins[i]
            let isFloating = (win.floating === true) || (win.lastIpcObject && win.lastIpcObject.floating === true)
            let isHidden = (win.hidden === true) || (win.lastIpcObject && win.lastIpcObject.hidden === true)
            if (!isFloating && !isHidden) {
              return true
            }
          }
        }

        // Check 2: Inspect all toplevels matching current workspace ID
        let toplevels = (Hyprland.toplevels && Hyprland.toplevels.values) ? Hyprland.toplevels.values : []
        for (let i = 0; i < toplevels.length; i++) {
          let win = toplevels[i]
          let winWsId = win.workspace ? win.workspace.id : (win.lastIpcObject && win.lastIpcObject.workspace ? win.lastIpcObject.workspace.id : null)
          if (winWsId === curWsId) {
            let isFloating = (win.floating === true) || (win.lastIpcObject && win.lastIpcObject.floating === true)
            let isHidden = (win.hidden === true) || (win.lastIpcObject && win.lastIpcObject.hidden === true)
            if (!isFloating && !isHidden) {
              return true
            }
          }
        }
        return false
      }

      // True only when this monitor's active (or special) workspace has a covering fullscreen window (FSMODE_FULLSCREEN >= 2).
      // Explicitly excludes FSMODE_MAXIMIZED (1), where the notch remains visible.
      readonly property bool hasFullscreenWindow: {
        if (!activeWorkspace) return false
        let curWsId = activeWorkspace.id
        let specialWsId = (hyprMonitor && hyprMonitor.lastIpcObject && hyprMonitor.lastIpcObject.specialWorkspace && hyprMonitor.lastIpcObject.specialWorkspace.id)
          ? hyprMonitor.lastIpcObject.specialWorkspace.id : 0

        function isCoveringFullscreen(win) {
          if (!win) return false
          let isHidden = (win.lastIpcObject && win.lastIpcObject.hidden === true)
          if (isHidden) return false
          let ipcFs = win.lastIpcObject ? win.lastIpcObject.fullscreen : undefined
          if (ipcFs === true || (ipcFs !== undefined && ipcFs !== null && Number(ipcFs) >= 2)) {
            return true
          }
          return !!(win.wayland && win.wayland.fullscreen === true)
        }

        // Check 1: Inspect toplevels on this active workspace directly
        if (activeWorkspace.toplevels && activeWorkspace.toplevels.values) {
          let wsWins = activeWorkspace.toplevels.values
          for (let i = 0; i < wsWins.length; i++) {
            if (isCoveringFullscreen(wsWins[i])) {
              return true
            }
          }
        }

        // Check 2: Inspect all toplevels matching current (or active special) workspace ID
        let toplevels = (Hyprland.toplevels && Hyprland.toplevels.values) ? Hyprland.toplevels.values : []
        for (let i = 0; i < toplevels.length; i++) {
          let win = toplevels[i]
          let winWsId = win.workspace ? win.workspace.id : (win.lastIpcObject && win.lastIpcObject.workspace ? win.lastIpcObject.workspace.id : null)
          if (winWsId === curWsId || (specialWsId !== 0 && winWsId === specialWsId)) {
            if (isCoveringFullscreen(win)) {
              return true
            }
          }
        }
        return false
      }

      // Hyprland Game Mode Simple Bar state (reactive to DaemonIPC hypr_state_update)
      readonly property bool isHyprGameMode: !!(ipcService.hyprState && ipcService.hyprState.config && ipcService.hyprState.config.game_mode)
      readonly property bool isGameModeBar: isHyprGameMode && Config.gameModeSimpleBar
      readonly property bool hideCornersForGameMode: isGameModeBar && Config.gameModeDisableScreenCorners
      readonly property bool gameModePopoverOpen: !!(isGameModeBar && !hasFullscreenWindow && !SnippingService.isOpen && gameModeBarLoader.item && gameModeBarLoader.item.hasOpenPopover)

      onHasFullscreenWindowChanged: {
        if (hasFullscreenWindow && gameModeBarLoader.item && gameModeBarLoader.item.closePopovers) {
          gameModeBarLoader.item.closePopovers()
        }
      }

      // Suppress Notch/Island in fullscreen unless the user explicitly expanded it (Launcher, Control Center, Keyring, etc.)
      readonly property bool hideIslandForFullscreen: hasFullscreenWindow && island.stateMode !== "EXPANDED"

      // Auto-hide condition: Focus mode is ON, there are tiling windows, and island is not interacting (EXPANDED/TRANSIENT)
      readonly property bool shouldAutoHide: !isGameModeBar && Config.focusMode && hasTilingWindows && (island.stateMode !== "EXPANDED" && island.stateMode !== "TRANSIENT")

      // Precision Hover State (Slim 12px Top Hotspot + Island's exact visual body)
      readonly property bool isHoveredOverall: (topHotspotMouseArea && topHotspotMouseArea.containsMouse) || island.isIslandHovered
      property bool isRevealed: !shouldAutoHide

      onIsHoveredOverallChanged: {
        if (isHoveredOverall) {
          autoHideTimer.stop()
          revealLatchTimer.restart()
          isRevealed = true
        } else {
          if (shouldAutoHide && island.stateMode !== "EXPANDED" && island.stateMode !== "TRANSIENT") {
            if (!revealLatchTimer.running) {
              autoHideTimer.restart()
            }
          }
        }
      }

      onShouldAutoHideChanged: {
        if (!shouldAutoHide) {
          autoHideTimer.stop()
          revealLatchTimer.stop()
          isRevealed = true
        } else if (!isHoveredOverall && island.stateMode !== "EXPANDED" && island.stateMode !== "TRANSIENT") {
          isRevealed = false
        }
      }



      // =========================================================================
      // Backdrop Window (Lazy Loaded): Covers screen only when EXPANDED to catch outside clicks
      // =========================================================================
      LazyLoader {
        id: backdropLoader
        active: (island.stateMode === "EXPANDED") || (!screenScope.isGameModeBar && topRightTrayHud && topRightTrayHud.isExpanded) || screenScope.gameModePopoverOpen || (BottomNotchService.isOpen && screenScope.isFocusedMonitor)

        PanelWindow {
          id: backdropWindow
          screen: screenScope.modelData
          color: "transparent"
          WlrLayershell.layer: WlrLayer.Top

          anchors {
            top: true
            bottom: true
            left: true
            right: true
          }

          exclusionMode: ExclusionMode.Ignore

          MouseArea {
            anchors.fill: parent
            onClicked: {
              island.collapse()
              if (gameModeBarLoader.item && gameModeBarLoader.item.closePopovers) {
                gameModeBarLoader.item.closePopovers()
              }
              if (topRightTrayHud && topRightTrayHud.isExpanded) {
                if (topRightTrayHud.isMenuOpen) {
                  topRightTrayHud.closeMenu()
                } else {
                  topRightTrayHud.collapse()
                }
              }
              if (BottomNotchService.isOpen) {
                BottomNotchService.close()
              }
            }
          }
        }
      }

      // =========================================================================
      // Unified Top Overlay Window: Hosts DynamicIsland, PinnedMetrics, Top-Left
      // CornerIslandHUD, and Top-Right Tray/Corner in ONE EGL surface per monitor
      // (Eliminates 4 redundant NVIDIA EGL PanelWindow contexts across 2 monitors)
      // =========================================================================
      PanelWindow {
        id: islandWindow
        screen: screenScope.modelData
        color: "transparent"
        WlrLayershell.layer: (island.stateMode === "EXPANDED"
          || screenScope.gameModePopoverOpen
          || (!screenScope.isGameModeBar && ((topLeftCornerHud && topLeftCornerHud.isExpanded)
          || (topRightTrayHud && topRightTrayHud.isExpanded)))) ? WlrLayer.Overlay : WlrLayer.Top
        WlrLayershell.keyboardFocus: {
          if (island.stateMode === "EXPANDED" && (island.expandedActiveTab === "LAUNCHER" || island.expandedActiveTab === "KEYRING")) {
            return WlrKeyboardFocus.Exclusive
          }
          if (island.stateMode === "EXPANDED") {
            return WlrKeyboardFocus.OnDemand
          }
          return WlrKeyboardFocus.None
        }

        anchors {
          top: true
          left: true
          right: true
        }

        // Explicit top exclusive zone merged directly into islandWindow (eliminates separate reservedSpacerWindow EGL surface)
        exclusionMode: (!screenScope.isGameModeBar && Config.focusMode) ? ExclusionMode.Ignore : ExclusionMode.Normal
        exclusiveZone: screenScope.isGameModeBar
          ? Config.gameModeBarHeight
          : (Config.focusMode ? 0 : (Config.isNotch ? (Config.notchIdleHeight + 5) : (Config.islandTopMargin + Config.islandIdleHeight + 5)))

        // Fixed GPU canvas covering max expanded island (440px) + top bar/corners/tray
        implicitHeight: screenScope.isGameModeBar ? Math.max(484, Config.gameModeBarHeight + 456) : 470

        // Precision Multi-Region Wayland Input Mask: GameModeBar, Popover, Island & Top-Right Tray receive clicks
        mask: Region {
          Region {
            item: activeBarInputEnvelope
          }
          Region {
            item: activeGameModePopoverEnvelope
          }
          Region {
            item: activeInputEnvelope
          }
          Region {
            item: activeTrayInputEnvelope
          }
        }

        // Precision Wayland Input Envelope for Game Mode Simple Bar
        Item {
          id: activeBarInputEnvelope
          anchors.top: parent.top
          anchors.left: parent.left
          anchors.right: parent.right
          height: (screenScope.isGameModeBar && !screenScope.hasFullscreenWindow && !SnippingService.isOpen) ? Config.gameModeBarHeight : 0
        }

        // Precision Wayland Input Envelope for Game Mode Bar System Tray Popovers
        Item {
          id: activeGameModePopoverEnvelope
          x: screenScope.gameModePopoverOpen ? Math.round(gameModeBarLoader.item.popoverX) : 0
          y: screenScope.gameModePopoverOpen ? Math.round(gameModeBarLoader.item.popoverY) : 0
          width: screenScope.gameModePopoverOpen ? Math.round(gameModeBarLoader.item.popoverWidth) : 0
          height: screenScope.gameModePopoverOpen ? Math.round(gameModeBarLoader.item.popoverHeight) : 0
        }

        // Precision Wayland Input Envelope for Dynamic Island
        Rectangle {
          id: activeInputEnvelope
          anchors.top: parent.top
          anchors.horizontalCenter: parent.horizontalCenter
          width: {
            if (screenScope.isGameModeBar) {
              return island.stateMode === "EXPANDED" ? island.width : 0
            }
            if (screenScope.hideIslandForFullscreen) {
              return 0
            }
            if (SnippingService.isOpen || !screenScope.isRevealed) {
              return topHotspot.width
            }
            return island.width + (Config.isNotch ? 10 : 0)
          }
          height: {
            if (screenScope.isGameModeBar) {
              return island.stateMode === "EXPANDED" ? Math.round(island.y + island.height) : 0
            }
            if (screenScope.hideIslandForFullscreen) {
              return 0
            }
            if (SnippingService.isOpen || !screenScope.isRevealed) {
              return screenScope.shouldAutoHide ? 12 : 0
            }
            return Math.max(screenScope.shouldAutoHide ? 12 : 0, Math.round(island.y + island.height + (island.extraStackHeight || 0)))
          }
          color: "transparent"
        }

        // Precision Wayland Input Envelope for Top-Right Tray HUD
        Item {
          id: activeTrayInputEnvelope
          anchors.top: parent.top
          anchors.right: parent.right
          readonly property bool trayActive: !screenScope.isGameModeBar && Config.screenCornersEnabled && (Config.screenCornersRadius > 0) && Config.cornerTrayEnabled && !SnippingService.isOpen && (!screenScope.hasFullscreenWindow || (topRightTrayHud && topRightTrayHud.isExpanded))
          width: trayActive && topRightTrayHud
            ? (topRightTrayHud.isExpanded ? (topRightTrayHud.isMenuOpen ? Math.max(topRightTrayHud.width, 155) : topRightTrayHud.width) : Math.max(topRightTrayHud.radius + 12, 28))
            : 0
          height: trayActive && topRightTrayHud
            ? (topRightTrayHud.isExpanded ? (topRightTrayHud.isMenuOpen ? (topRightTrayHud.height + 72) : topRightTrayHud.height) : Math.max(topRightTrayHud.radius + 12, 28))
            : 0
        }

        // Top-Left Corner Cutout & Dynamic OSD HUD (Click-through)
        ScreenCorners {
          id: topLeftCornerHud
          anchors.top: parent.top
          anchors.left: parent.left
          width: 380
          height: 90
          visible: !screenScope.isGameModeBar && Config.screenCornersEnabled && (Config.screenCornersRadius > 0) && Config.screenCornerTopLeft && (!screenScope.hasFullscreenWindow || topLeftCornerHud.isExpanded)
          screen: screenScope.modelData
          hyprMonitor: screenScope.hyprMonitor
          radius: Config.screenCornersRadius
          cornerColor: Config.screenCornersColor
          cornerMode: "TOP_LEFT"
          hudService: cornerHudService
        }

        // Top-Right Static Corner Cutout (Only when Tray HUD is disabled)
        ScreenCorners {
          anchors.top: parent.top
          anchors.right: parent.right
          width: Config.screenCornersRadius
          height: Config.screenCornersRadius
          visible: !screenScope.hideCornersForGameMode && Config.screenCornersEnabled && (Config.screenCornersRadius > 0) && Config.screenCornerTopRight && !Config.cornerTrayEnabled && !screenScope.hasFullscreenWindow
          radius: Config.screenCornersRadius
          cornerColor: Config.screenCornersColor
          cornerMode: "TOP_RIGHT"
        }

        // Top-Right Interactive System Tray HUD
        TopRightTrayHUD {
          id: topRightTrayHud
          parentWindow: islandWindow
          anchors.top: parent.top
          anchors.right: parent.right
          visible: !screenScope.isGameModeBar && Config.screenCornersEnabled && (Config.screenCornersRadius > 0) && Config.cornerTrayEnabled && (!screenScope.hasFullscreenWindow || topRightTrayHud.isExpanded)
          radius: Config.screenCornersRadius
          cornerColor: Config.screenCornersColor
        }

        // Game Mode Ultra-Lightweight Static Top Bar (Lazy Loaded: 0 MB RAM outside Game Mode)
        Loader {
          id: gameModeBarLoader
          anchors.top: parent.top
          anchors.left: parent.left
          anchors.right: parent.right
          height: Config.gameModeBarHeight
          active: screenScope.isGameModeBar
          visible: active && !screenScope.hasFullscreenWindow && !SnippingService.isOpen
          z: 20

          sourceComponent: GameModeBar {
            ipc: ipcService
            screen: screenScope.modelData
            hyprMonitor: screenScope.hyprMonitor
            onOpenAppRequested: (appName, subview) => {
              island.toggleApp(appName, subview, true)
            }
            onPopoverOpened: {
              if (island.stateMode === "EXPANDED") {
                island.collapse()
              }
            }
          }
        }

        // Slim 12px Top Edge Reveal Trigger Hotspot (Active only when auto-hide is armed)
        Rectangle {
          id: topHotspot
          anchors.top: parent.top
          anchors.horizontalCenter: parent.horizontalCenter
          width: Math.max(island.width + 40, 320)
          height: screenScope.shouldAutoHide ? 12 : 0
          color: "transparent"
          visible: screenScope.shouldAutoHide && !SnippingService.isOpen && !screenScope.hideIslandForFullscreen

          MouseArea {
            id: topHotspotMouseArea
            anchors.fill: parent
            hoverEnabled: true
          }
        }

        DynamicIsland {
          id: island
          ipc: ipcService
          audioFeedback: audioFeedbackService
          screen: screenScope.modelData
          hyprMonitor: screenScope.hyprMonitor
          isScreenFocused: screenScope.isFocusedMonitor
          gameModeActive: screenScope.isGameModeBar
          visible: !screenScope.hideIslandForFullscreen && (!screenScope.isGameModeBar || island.stateMode === "EXPANDED")
          anchors.horizontalCenter: parent.horizontalCenter
          y: screenScope.isGameModeBar
            ? (Config.gameModeBarHeight + 6)
            : (SnippingService.isOpen ? (-island.implicitHeight - 24) : (screenScope.isRevealed ? (Config.isNotch ? 0 : Config.islandTopMargin) : (-island.implicitHeight - 12)))
          opacity: screenScope.isGameModeBar
            ? (island.stateMode === "EXPANDED" ? 1.0 : 0.0)
            : (SnippingService.isOpen ? 0.0 : (screenScope.isRevealed ? 1.0 : 0.0))
          scale: screenScope.isGameModeBar ? 1.0 : (screenScope.isRevealed ? 1.0 : 0.92)

          Behavior on y {
            enabled: !screenScope.isGameModeBar
            NumberAnimation {
              duration: screenScope.isRevealed ? 240 : 180
              easing.type: screenScope.isRevealed ? Easing.OutCubic : Easing.InCubic
            }
          }

          Behavior on opacity {
            enabled: !screenScope.isGameModeBar
            NumberAnimation {
              duration: screenScope.isRevealed ? 220 : 160
              easing.type: Easing.OutQuad
            }
          }

          Behavior on scale {
            enabled: !screenScope.isGameModeBar
            NumberAnimation {
              duration: screenScope.isRevealed ? 240 : 180
              easing.type: Easing.OutCubic
            }
          }
        }

        Connections {
          target: island
          function onStateModeChanged() {
            if (island.stateMode === "EXPANDED") {
              screenScope.isRevealed = true
              if (gameModeBarLoader.item && gameModeBarLoader.item.closePopovers) {
                gameModeBarLoader.item.closePopovers()
              }
            } else if (island.stateMode === "IDLE" && screenScope.shouldAutoHide && !screenScope.isHoveredOverall) {
              autoHideTimer.restart()
            }
          }
        }

        PinnedMetricsWidget {
          id: pinnedMetrics
          ipc: ipcService
          islandStateMode: island.stateMode
          anchors.left: island.right
          anchors.leftMargin: 12
          visible: !screenScope.isGameModeBar && opacity > 0.0 && screenScope.isRevealed && !SnippingService.isOpen && !screenScope.hideIslandForFullscreen
          y: island.y + (Config.isNotch ? Math.round((Config.notchIdleHeight - height) / 2) : Math.round((Config.islandTopMargin + (Config.islandIdleHeight - height) / 2)))
        }

        // Reveal Latch Timer: Prevents early dismiss while island is animating down
        Timer {
          id: revealLatchTimer
          interval: 180
          repeat: false
          onTriggered: {
            if (!screenScope.isHoveredOverall && screenScope.shouldAutoHide && island.stateMode !== "EXPANDED" && island.stateMode !== "TRANSIENT") {
              autoHideTimer.restart()
            }
          }
        }

        // Auto-Hide Debounce Timer: Smooth 350ms dismissal after user leaves the island
        Timer {
          id: autoHideTimer
          interval: 350
          repeat: false
          onTriggered: {
            if (!screenScope.isHoveredOverall && screenScope.shouldAutoHide && island.stateMode !== "EXPANDED" && island.stateMode !== "TRANSIENT") {
              screenScope.isRevealed = false
            }
          }
        }
      }

      // =========================================================================
      // Bottom Corners Strip Window: Single thin 14px window for both bottom corners
      // (Replaces fullscreen 1920x1080 window AND avoids separate BL/BR EGL contexts)
      // =========================================================================
      LazyLoader {
        active: !screenScope.hideCornersForGameMode && Config.screenCornersEnabled && (Config.screenCornersRadius > 0) && (Config.screenCornerBottomLeft || Config.screenCornerBottomRight)

        PanelWindow {
          id: bottomCornersWindow
          screen: screenScope.modelData
          color: "transparent"
          WlrLayershell.layer: WlrLayer.Top
          WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

          anchors {
            bottom: true
            left: true
            right: true
          }

          implicitHeight: Config.screenCornersRadius
          exclusionMode: ExclusionMode.Ignore
          mask: Region {}

          ScreenCorners {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            width: Config.screenCornersRadius
            height: Config.screenCornersRadius
            visible: Config.screenCornerBottomLeft
            radius: Config.screenCornersRadius
            cornerColor: Config.screenCornersColor
            cornerMode: "BOTTOM_LEFT"
          }

          ScreenCorners {
            anchors.bottom: parent.bottom
            anchors.right: parent.right
            width: Config.screenCornersRadius
            height: Config.screenCornersRadius
            visible: Config.screenCornerBottomRight
            radius: Config.screenCornersRadius
            cornerColor: Config.screenCornersColor
            cornerMode: "BOTTOM_RIGHT"
          }
        }
      }

      // =========================================================================
      // Power Overlay Window (Lazy Loaded): Fullscreen Dark Glass Session Modal
      // =========================================================================
      LazyLoader {
        active: PowerService.isPowerMenuOpen

        PanelWindow {
          id: powerOverlayWindow
          screen: screenScope.modelData
          color: "transparent"
          WlrLayershell.layer: WlrLayer.Overlay
          WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

          anchors {
            top: true
            bottom: true
            left: true
            right: true
          }

          exclusionMode: ExclusionMode.Ignore

          PowerOverlay {
            anchors.fill: parent
          }
        }
      }

      // =========================================================================
      // Bottom Command Notch Window (Lazy Loaded & Compact Centered Surface)
      // =========================================================================
      LazyLoader {
        active: BottomNotchService.isOpen && screenScope.isFocusedMonitor

        PanelWindow {
          id: bottomNotchWindow
          screen: screenScope.modelData
          color: "transparent"
          WlrLayershell.layer: WlrLayer.Overlay
          WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

          anchors {
            bottom: true
          }

          exclusionMode: ExclusionMode.Ignore

          implicitWidth: 640
          implicitHeight: 400

          mask: Region {
            item: activeBottomInputEnvelope
          }

          Rectangle {
            id: activeBottomInputEnvelope
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            width: bottomNotch.width + 16
            height: bottomNotch.height + 10
            color: "transparent"
          }

          BottomCommandNotch {
            id: bottomNotch
            ipc: ipcService
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
          }
        }
      }

      // =========================================================================
      // Snipping & Freeze Overlay Window (Lazy Loaded): 0 MB RAM when idle
      // =========================================================================
      LazyLoader {
        active: SnippingService.isOpen

        SnippingOverlay {
          id: snippingOverlayWindow
          screen: screenScope.modelData
          monitorName: screenScope.modelData.name
          hyprMonitor: screenScope.hyprMonitor
          ipc: ipcService
          isFocusedScreen: screenScope.isFocusedMonitor
        }
      }

      // =========================================================================
      // Window Inspector Overlay (Lazy Loaded): 0 MB RAM when idle
      // =========================================================================
      LazyLoader {
        active: WindowInspectorService.isOpen

        WindowInspectorOverlay {
          id: inspectorOverlayWindow
          screen: screenScope.modelData
          monitorName: screenScope.modelData.name
          hyprMonitor: screenScope.hyprMonitor
          ipc: ipcService
          isFocusedScreen: screenScope.isFocusedMonitor
        }
      }
    }
  }

  // =========================================================================
  // Native Wayland Session Lock (ext-session-lock-v1 via WlSessionLock)
  // Creates zero surfaces (0 MB RAM) while unlocked; locks all screens atomically
  // =========================================================================
  WlSessionLock {
    id: sessionLock
    locked: LockScreenService.locked

    WlSessionLockSurface {
      id: lockSurface
      color: "#000000"

      LockScreenSurface {
        anchors.fill: parent
        screen: lockSurface.screen
        ipc: ipcService
      }
    }
  }
}
