import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../.."
import "../../backend"
import "../../theme"

PanelWindow {
  id: root

  property string monitorName: ""
  property var hyprMonitor: null
  property var ipc: null
  property bool isFocusedScreen: true

  // Multi-Monitor Geometry Awareness
  readonly property real monitorGlobalX: hyprMonitor ? hyprMonitor.x : 0
  readonly property real monitorGlobalY: hyprMonitor ? hyprMonitor.y : 0

  // Tracked Hovered Window & Fresh Snapshot State
  property var hoveredWindow: null
  property bool isCopiedFeedback: false
  readonly property bool isPickMode: WindowInspectorService.mode === "pick"
  property var liveClientsSnapshot: []
  property bool hasLastMousePos: false
  property real lastLocalX: 0
  property real lastLocalY: 0

  visible: WindowInspectorService.isOpen
  color: "transparent"
  WlrLayershell.layer: WlrLayer.Overlay
  // Keep keyboard focus None in inspect mode so Super+Alt bindr is caught by Hyprland;
  // use OnDemand in pick mode so Escape cancels reliably.
  WlrLayershell.keyboardFocus: isPickMode ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }

  exclusionMode: ExclusionMode.Ignore

  function refreshWindowSnapshot() {
    if (typeof Hyprland.refreshToplevels === "function") {
      Hyprland.refreshToplevels();
    }
    if (typeof Hyprland.refreshMonitors === "function") {
      Hyprland.refreshMonitors();
    }
    if (root.ipc && typeof root.ipc.getActiveWindows === "function") {
      root.ipc.getActiveWindows();
    }
  }

  Component.onCompleted: {
    if (visible) {
      refreshWindowSnapshot();
    }
  }

  onVisibleChanged: {
    if (visible) {
      hoveredWindow = null;
      isCopiedFeedback = false;
      hasLastMousePos = false;
      refreshWindowSnapshot();
    } else {
      hoveredWindow = null;
      isCopiedFeedback = false;
      hasLastMousePos = false;
      liveClientsSnapshot = [];
    }
  }

  Connections {
    target: root.ipc
    function onActiveWindowsReceived(list) {
      if (!WindowInspectorService.isOpen) return;
      root.liveClientsSnapshot = Array.isArray(list) ? list : [];
      if (root.hasLastMousePos && !root.isCopiedFeedback) {
        root.updateHoveredWindow(root.lastLocalX, root.lastLocalY);
      }
    }
  }

  // Timer to dismiss overlay smoothly after copy feedback
  Timer {
    id: dismissTimer
    interval: 220
    repeat: false
    onTriggered: {
      WindowInspectorService.close();
      root.isCopiedFeedback = false;
    }
  }

  function cancelOverlay() {
    if (root.isPickMode && root.ipc && typeof root.ipc.submitWindowPick === "function") {
      root.ipc.submitWindowPick({ "cancelled": true });
    }
    WindowInspectorService.close();
  }

  // Dismiss on Escape key
  Shortcut {
    sequence: "Escape"
    enabled: WindowInspectorService.isOpen
    onActivated: root.cancelOverlay()
  }

  // 1. Fullscreen Hover & Click Detection Area
  MouseArea {
    id: hoverArea
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    cursorShape: (root.hoveredWindow !== null) ? Qt.PointingHandCursor : (root.isPickMode ? Qt.CrossCursor : Qt.ArrowCursor)

    onPositionChanged: mouse => {
      if (!WindowInspectorService.isOpen || root.isCopiedFeedback) return;
      root.hasLastMousePos = true;
      root.lastLocalX = mouse.x;
      root.lastLocalY = mouse.y;
      root.updateHoveredWindow(mouse.x, mouse.y);
    }

    onClicked: mouse => {
      if (mouse.button === Qt.RightButton) {
        root.cancelOverlay();
        return;
      }
      if (!root.isCopiedFeedback) {
        root.updateHoveredWindow(mouse.x, mouse.y);
      }
      let target = root.hoveredWindow;
      let hasIdentity = target && ((target.className || "").length > 0 || (root.isPickMode && (target.title || "").length > 0));
      if (hasIdentity && !root.isCopiedFeedback) {
        let cls = target.className || "";
        if (root.isPickMode) {
          if (root.ipc && typeof root.ipc.submitWindowPick === "function") {
            root.ipc.submitWindowPick({
              "class": cls,
              "initial_class": target.initialClass || cls,
              "title": target.title || "",
              "width": Math.round(target.width || 0),
              "height": Math.round(target.height || 0),
              "cancelled": false
            });
          }
        } else {
          if (root.ipc && typeof root.ipc.copyClipboardItem === "function") {
            root.ipc.copyClipboardItem("", cls);
          }
        }
        WindowInspectorService.notifyCopied(cls || target.title || "");
        root.isCopiedFeedback = true;
        dismissTimer.restart();
      }
    }
  }

  // 1.5. Subtle Pick-Mode Top Guide Banner
  Rectangle {
    visible: root.isPickMode && root.isFocusedScreen
    anchors.top: parent.top
    anchors.topMargin: 54
    anchors.horizontalCenter: parent.horizontalCenter
    width: pickGuideRow.implicitWidth + 28
    height: 34
    radius: 17
    color: "#e60d0f17"
    border.width: 1
    border.color: Qt.rgba(137/255, 180/255, 250/255, 0.45)
    z: 5

    RowLayout {
      id: pickGuideRow
      anchors.centerIn: parent
      spacing: 8

      Rectangle {
        width: 7
        height: 7
        radius: 3.5
        color: "#89b4fa"
      }

      Text {
        text: "Kural için bir pencereye tıklayın"
        font.family: "Noto Sans Display, Plus Jakarta Sans, Inter, Sans-Serif"
        font.pixelSize: 12
        font.weight: Font.DemiBold
        color: "#cdd6f4"
      }

      Text {
        text: "•  ESC / Sağ Tık iptal"
        font.family: "Noto Sans Display, Plus Jakarta Sans, Inter, Sans-Serif"
        font.pixelSize: 11
        color: "#a6adc8"
      }
    }
  }

  // 2. Active Window Subtle Accent Highlight (Gentle Tiling Border)
  Rectangle {
    id: windowHighlight
    visible: root.hoveredWindow !== null
    x: root.hoveredWindow ? root.hoveredWindow.localX : 0
    y: root.hoveredWindow ? root.hoveredWindow.localY : 0
    width: root.hoveredWindow ? root.hoveredWindow.width : 0
    height: root.hoveredWindow ? root.hoveredWindow.height : 0
    color: root.isCopiedFeedback ? Qt.rgba(166/255, 227/255, 161/255, 0.04) : Qt.rgba(137/255, 180/255, 250/255, 0.02)
    radius: 12
    border.width: 1.5
    border.color: root.isCopiedFeedback ? "#a6e3a1" : Qt.rgba(137/255, 180/255, 250/255, 0.40)

    Behavior on border.color {
      ColorAnimation { duration: 150 }
    }
    Behavior on color {
      ColorAnimation { duration: 150 }
    }
  }

  // 3. Apple HIG Style Floating Capsule Badge (Positioned directly ABOVE window top-left)
  Item {
    id: badgeContainer
    readonly property string badgeLabel: root.hoveredWindow
      ? ((root.hoveredWindow.className || "").length > 0 ? root.hoveredWindow.className : (root.hoveredWindow.title || ""))
      : ""
    visible: root.hoveredWindow !== null && badgeLabel.length > 0

    readonly property real badgeHeight: 30
    readonly property real gap: 8
    readonly property real idealY: root.hoveredWindow ? (root.hoveredWindow.localY - badgeHeight - gap) : 0

    // Position directly above the window. If window is touching the screen ceiling, fallback gracefully inside.
    readonly property real targetX: {
      if (!root.hoveredWindow) return 0;
      return Math.max(8, Math.min(root.width - width - 8, root.hoveredWindow.localX + 8));
    }

    readonly property real targetY: {
      if (!root.hoveredWindow) return 0;
      if (idealY >= 8) {
        return idealY;
      }
      return Math.max(8, Math.min(root.height - badgeHeight - 8, root.hoveredWindow.localY + gap));
    }

    x: targetX
    y: targetY

    Behavior on x {
      SpringAnimation { spring: 28.0; damping: 0.78; epsilon: 0.01 }
    }
    Behavior on y {
      SpringAnimation { spring: 28.0; damping: 0.78; epsilon: 0.01 }
    }

    width: badgePill.width
    height: badgeHeight

    opacity: visible ? 1.0 : 0.0
    scale: visible ? 1.0 : 0.90

    Behavior on opacity {
      NumberAnimation { duration: 140 }
    }
    Behavior on scale {
      SpringAnimation { spring: 28.0; damping: 0.78; epsilon: 0.01 }
    }

    // Soft Ambient Glow Drop Shadow
    RectangularGlow {
      anchors.fill: badgePill
      glowRadius: 10
      spread: 0.18
      color: root.isCopiedFeedback ? Qt.rgba(166/255, 227/255, 161/255, 0.28) : Qt.rgba(0, 0, 0, 0.60)
      cornerRadius: badgePill.radius + glowRadius
      z: -1
    }

    // Modern Capsule Pill
    Rectangle {
      id: badgePill
      width: badgeLayout.implicitWidth + 24
      height: 30
      radius: height * 0.5 // Complete Pill Shape

      color: root.isCopiedFeedback ? "#183226" : "#0d0f17"
      border.width: 1
      border.color: root.isCopiedFeedback ? "#a6e3a1" : Qt.rgba(255/255, 255/255, 255/255, 0.18)

      Behavior on color {
        ColorAnimation { duration: 140 }
      }
      Behavior on border.color {
        ColorAnimation { duration: 140 }
      }

      RowLayout {
        id: badgeLayout
        anchors.centerIn: parent
        spacing: 7

        // Status Indicator Dot
        Rectangle {
          width: 6
          height: 6
          radius: 3
          color: root.isCopiedFeedback ? "#a6e3a1" : "#89b4fa"

          Behavior on color {
            ColorAnimation { duration: 140 }
          }
        }

        // App Class Text
        Text {
          text: root.isCopiedFeedback
            ? ((root.isPickMode ? "Seçildi: " : "Kopyalandı: ") + badgeContainer.badgeLabel)
            : badgeContainer.badgeLabel
          font.family: "Noto Sans Display, Plus Jakarta Sans, Inter, Sans-Serif"
          font.pixelSize: 11
          font.weight: Font.DemiBold
          font.letterSpacing: 0.35
          color: root.isCopiedFeedback ? "#a6e3a1" : "#cdd6f4"

          Behavior on color {
            ColorAnimation { duration: 140 }
          }
        }

        // Mini Copy / Pick Hint Indicator
        Text {
          visible: !root.isCopiedFeedback
          text: root.isPickMode ? "◎" : "📋"
          font.pixelSize: 10
          color: "#89b4fa"
          opacity: 0.85
        }
      }
    }
  }

  // 4. Z-Order Aware Window Detection (Live hyprctl clients -j + Hyprland.toplevels fallback)
  function _rankCandidate(win, isSpecialWs) {
    // True Hyprland visual stacking tiers (higher tier = closer to user):
    // Special Workspace (500) > Pinned (400) > Floating (300) > Fullscreen (200) > Tiled (100)
    let tier = 100;
    if (isSpecialWs) {
      tier = 500 + (win.floating ? 50 : 0);
    } else if (win.pinned) {
      tier = 400;
    } else if (win.floating) {
      tier = 300;
    } else if (win.fullscreen) {
      tier = 200;
    }
    // Within the same tier, lower focusHistoryID means more recently focused (visually on top)
    let fhid = (win.focusHistoryID !== undefined && win.focusHistoryID !== null && !isNaN(win.focusHistoryID))
      ? Number(win.focusHistoryID)
      : 999999;
    return { "tier": tier, "fhid": fhid };
  }

  function _normalizeClients() {
    let out = [];
    // Prefer fresh live `hyprctl clients -j` snapshot (accurate for moved/resized/floating/new apps)
    if (root.liveClientsSnapshot && root.liveClientsSnapshot.length > 0) {
      for (let i = 0; i < root.liveClientsSnapshot.length; i++) {
        let c = root.liveClientsSnapshot[i];
        if (!c || !c.at || !c.size) continue;
        let cls = (c["class"] || c.initial_class || "").trim();
        let initCls = (c.initial_class || cls).trim();
        out.push({
          wx: Number(c.at[0]),
          wy: Number(c.at[1]),
          ww: Number(c.size[0]),
          wh: Number(c.size[1]),
          wsId: (c.workspace_id !== undefined && c.workspace_id !== null) ? Number(c.workspace_id) : null,
          hidden: !!c.hidden,
          visible: (c.visible !== undefined) ? !!c.visible : !c.hidden,
          floating: !!c.floating,
          pinned: !!c.pinned,
          fullscreen: !!c.fullscreen,
          focusHistoryID: (c.focus_history_id !== undefined && c.focus_history_id !== null) ? Number(c.focus_history_id) : 999999,
          className: cls,
          initialClass: initCls,
          title: (c.title || c.initial_title || "").trim()
        });
      }
      return out;
    }

    // Fallback to Quickshell Hyprland.toplevels while live snapshot is in flight
    let toplevels = (Hyprland.toplevels && Hyprland.toplevels.values) ? Hyprland.toplevels.values : [];
    for (let j = 0; j < toplevels.length; j++) {
      let win = toplevels[j];
      if (!win) continue;
      let ipcObj = win.lastIpcObject || null;
      let at = (ipcObj && ipcObj.at) ? ipcObj.at : (win.at || null);
      let size = (ipcObj && ipcObj.size) ? ipcObj.size : (win.size || null);
      if (!at || !size || at[0] === undefined || size[0] === undefined) continue;

      let wsId = win.workspace ? win.workspace.id : (ipcObj && ipcObj.workspace ? ipcObj.workspace.id : null);
      let rawCls = (ipcObj && ipcObj["class"]) ? ipcObj["class"] : (win["class"] || "");
      let rawInit = (ipcObj && ipcObj.initialClass) ? ipcObj.initialClass : (win.initialClass || rawCls);
      let cls = (rawCls || rawInit || "").trim();
      let isHidden = (win.hidden === true) || (ipcObj && ipcObj.hidden === true);
      let isVisible = (ipcObj && ipcObj.visible !== undefined) ? !!ipcObj.visible : !isHidden;

      out.push({
        wx: Number(at[0]),
        wy: Number(at[1]),
        ww: Number(size[0]),
        wh: Number(size[1]),
        wsId: wsId !== null ? Number(wsId) : null,
        hidden: isHidden,
        visible: isVisible,
        floating: !!(ipcObj && ipcObj.floating),
        pinned: !!(ipcObj && ipcObj.pinned),
        fullscreen: !!(ipcObj && ipcObj.fullscreen && ipcObj.fullscreen > 0),
        focusHistoryID: (ipcObj && ipcObj.focusHistoryID !== undefined) ? Number(ipcObj.focusHistoryID) : (toplevels.length - j),
        className: cls,
        initialClass: (rawInit || cls).trim(),
        title: ((ipcObj && ipcObj.title) ? ipcObj.title : (win.title || "")).trim()
      });
    }
    return out;
  }

  function updateHoveredWindow(localX, localY) {
    let globalX = Math.round(root.monitorGlobalX + localX);
    let globalY = Math.round(root.monitorGlobalY + localY);

    let monIpc = (root.hyprMonitor && root.hyprMonitor.lastIpcObject) ? root.hyprMonitor.lastIpcObject : null;
    let currentWsId = (root.hyprMonitor && root.hyprMonitor.activeWorkspace)
      ? Number(root.hyprMonitor.activeWorkspace.id)
      : (monIpc && monIpc.activeWorkspace ? Number(monIpc.activeWorkspace.id) : null);

    let specialWsId = (monIpc && monIpc.specialWorkspace && monIpc.specialWorkspace.id)
      ? Number(monIpc.specialWorkspace.id)
      : 0;

    let clients = _normalizeClients();
    let best = null;
    let bestRank = null;

    for (let i = 0; i < clients.length; i++) {
      let c = clients[i];
      if (c.hidden || !c.visible) continue;
      if (c.ww <= 0 || c.wh <= 0) continue;

      let isSpecialWs = (specialWsId !== 0 && c.wsId !== null && c.wsId === specialWsId);
      let isOnActiveWs = (currentWsId === null || c.wsId === null || c.wsId === currentWsId);

      // Include active workspace, pinned floating windows, and open special workspace windows
      if (!isOnActiveWs && !c.pinned && !isSpecialWs) {
        continue;
      }

      if (globalX >= c.wx && globalX <= c.wx + c.ww && globalY >= c.wy && globalY <= c.wy + c.wh) {
        let hasId = c.className.length > 0 || (root.isPickMode && c.title.length > 0);
        if (!hasId) continue;

        let rank = _rankCandidate(c, isSpecialWs);
        let isBetter = false;
        if (!bestRank) {
          isBetter = true;
        } else if (rank.tier > bestRank.tier) {
          isBetter = true;
        } else if (rank.tier === bestRank.tier && rank.fhid < bestRank.fhid) {
          isBetter = true;
        }

        if (isBetter) {
          bestRank = rank;
          best = {
            globalX: c.wx,
            globalY: c.wy,
            width: c.ww,
            height: c.wh,
            localX: c.wx - root.monitorGlobalX,
            localY: c.wy - root.monitorGlobalY,
            className: c.className,
            initialClass: c.initialClass,
            title: c.title
          };
        }
      }
    }

    root.hoveredWindow = best;
  }
}
