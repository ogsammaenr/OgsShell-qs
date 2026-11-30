import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../theme"
import "../backend"
import "../components"
import "../backend/ControlCenterCatalog.js" as CCCatalog

Flickable {
  id: root

  property var ipc: null
  signal notifyToast(string msg, bool isErr)

  // Local reactive copy synchronized with Config.controlCenterNormalized
  property var cfg: CCCatalog.cloneObj(Config.controlCenterNormalized)
  property string selectedWidgetId: ""

  // Active Drag / Resize Transient State
  property string dragWidgetId: ""
  property string dragMode: ""      // "" | "move" | "resize"
  property int ghostX: 0
  property int ghostY: 0
  property int ghostW: 1
  property int ghostH: 1
  property bool ghostValid: true
  property string swapTargetId: ""

  readonly property var selectedWidget: {
    if (!selectedWidgetId || !cfg || !cfg.widgets) return null
    for (let i = 0; i < cfg.widgets.length; i++) {
      if (cfg.widgets[i].id === selectedWidgetId) return cfg.widgets[i]
    }
    return null
  }

  readonly property var selectedMeta: selectedWidget ? CCCatalog.getWidgetMeta(selectedWidget.id) : null
  readonly property var liveDims: CCCatalog.computeGridPixelSize(cfg)

  Connections {
    target: Config
    function onConfigUpdated() {
      if (root.dragMode === "") {
        root.cfg = CCCatalog.cloneObj(Config.controlCenterNormalized)
      }
    }
  }

  function commitConfig(nextCfg, toastMsg) {
    let clean = CCCatalog.sanitizeConfig(nextCfg)
    root.cfg = clean
    Config.saveConfig({ "control_center": clean })
    if (toastMsg && toastMsg.length > 0) {
      root.notifyToast(toastMsg, false)
    }
  }

  function applyPreset(presetId) {
    let p = CCCatalog.getPreset(presetId)
    let next = {
      preset: p.id,
      style: p.style,
      columns: p.columns,
      rows: p.rows,
      cell_width: p.cell_width,
      cell_height: p.cell_height,
      gap: p.gap,
      radius: p.radius,
      show_edit_button: root.cfg.show_edit_button !== undefined ? root.cfg.show_edit_button : true,
      widgets: p.widgets
    }
    root.selectedWidgetId = ""
    commitConfig(next, `"${p.name}" şablonu uygulandı.`)
  }

  function setStyleMode(styleId) {
    let next = CCCatalog.cloneObj(root.cfg)
    next.style = styleId
    next.preset = "custom"
    if (styleId === "swiss") {
      next.gap = 0
      next.radius = 0
    } else if (styleId === "pill") {
      next.gap = Math.max(8, next.gap)
      next.radius = 26
    } else {
      next.gap = Math.max(6, next.gap === 0 ? 8 : next.gap)
      next.radius = (next.radius === 0 || next.radius >= 24) ? 16 : next.radius
    }
    commitConfig(next, "")
  }

  function updateGridProp(key, val) {
    let next = CCCatalog.cloneObj(root.cfg)
    next[key] = val
    next.preset = "custom"
    commitConfig(next, "")
  }

  function isWidgetPlaced(widgetId) {
    if (!cfg || !cfg.widgets) return false
    for (let i = 0; i < cfg.widgets.length; i++) {
      if (cfg.widgets[i].id === widgetId) return true
    }
    return false
  }

  function addWidget(widgetId) {
    if (isWidgetPlaced(widgetId)) {
      root.selectedWidgetId = widgetId
      return
    }
    let meta = CCCatalog.getWidgetMeta(widgetId)
    if (!meta) return
    let next = CCCatalog.cloneObj(root.cfg)
    let w = Math.min(meta.defaultW, next.columns)
    let h = meta.defaultH
    let slot = CCCatalog.findFirstFreeSlot(next.widgets, w, h, next.columns, next.rows)
    if (!slot && next.rows < 6) {
      let expandedRows = Math.min(6, Math.max(next.rows + 1, CCCatalog.computeUsedRows(next.widgets, next.rows) + h))
      slot = CCCatalog.findFirstFreeSlot(next.widgets, w, h, next.columns, expandedRows)
      if (slot) next.rows = Math.max(next.rows, slot.y + h)
    }
    if (!slot) {
      // Try minimum size if default didn't fit
      w = Math.min(meta.minW, next.columns)
      h = meta.minH
      slot = CCCatalog.findFirstFreeSlot(next.widgets, w, h, next.columns, 6)
      if (slot) next.rows = Math.max(next.rows, slot.y + h)
    }
    if (!slot) {
      root.notifyToast("Izgarada boş yer kalmadı. Önce bir bileşeni küçültün veya kaldırın.", true)
      return
    }
    next.widgets.push({ id: widgetId, x: slot.x, y: slot.y, w: w, h: h })
    next.preset = "custom"
    root.selectedWidgetId = widgetId
    commitConfig(next, `"${meta.name}" eklendi.`)
  }

  function removeWidget(widgetId) {
    if (!cfg || !cfg.widgets || cfg.widgets.length <= 1) {
      root.notifyToast("Kontrol Merkezinde en az 1 bileşen kalmalıdır.", true)
      return
    }
    let next = CCCatalog.cloneObj(root.cfg)
    next.widgets = next.widgets.filter(w => w.id !== widgetId)
    next.preset = "custom"
    if (root.selectedWidgetId === widgetId) root.selectedWidgetId = ""
    commitConfig(next, "Bileşen kaldırıldı.")
  }

  function adjustSelectedSize(dw, dh) {
    if (!selectedWidget || !selectedMeta) return
    let next = CCCatalog.cloneObj(root.cfg)
    let idx = -1
    for (let i = 0; i < next.widgets.length; i++) {
      if (next.widgets[i].id === selectedWidget.id) { idx = i; break }
    }
    if (idx === -1) return
    let it = next.widgets[idx]
    let nw = CCCatalog.clamp(it.w + dw, selectedMeta.minW, Math.min(selectedMeta.maxW, next.columns))
    let nh = CCCatalog.clamp(it.h + dh, selectedMeta.minH, Math.min(selectedMeta.maxH, 6))
    if (nw === it.w && nh === it.h) return
    let nx = Math.min(it.x, next.columns - nw)
    let ny = Math.min(it.y, 6 - nh)
    let targetRows = Math.max(next.rows, ny + nh)
    if (!CCCatalog.canPlace(next.widgets, it.id, nx, ny, nw, nh, next.columns, targetRows)) {
      root.notifyToast("Bu boyut başka bir bileşenle çakışıyor.", true)
      return
    }
    it.x = nx; it.y = ny; it.w = nw; it.h = nh
    next.rows = Math.max(next.rows, ny + nh)
    next.preset = "custom"
    commitConfig(next, "")
  }

  function finishDragOrResize() {
    if (root.dragMode === "" || !root.dragWidgetId) return
    let wid = root.dragWidgetId
    let mode = root.dragMode
    let gx = root.ghostX
    let gy = root.ghostY
    let gw = root.ghostW
    let gh = root.ghostH
    let valid = root.ghostValid
    let swapId = root.swapTargetId

    root.dragMode = ""
    root.dragWidgetId = ""
    root.swapTargetId = ""

    if (!valid) return

    let next = CCCatalog.cloneObj(root.cfg)
    let item = null
    for (let i = 0; i < next.widgets.length; i++) {
      if (next.widgets[i].id === wid) { item = next.widgets[i]; break }
    }
    if (!item) return

    if (mode === "move" && swapId && swapId.length > 0) {
      let other = null
      for (let j = 0; j < next.widgets.length; j++) {
        if (next.widgets[j].id === swapId) { other = next.widgets[j]; break }
      }
      if (other) {
        let oldX = item.x
        let oldY = item.y
        item.x = gx; item.y = gy
        other.x = oldX; other.y = oldY
        next.preset = "custom"
        commitConfig(next, "")
        return
      }
    }

    if (item.x === gx && item.y === gy && item.w === gw && item.h === gh) return
    item.x = gx; item.y = gy; item.w = gw; item.h = gh
    next.rows = Math.max(next.rows, gy + gh)
    next.preset = "custom"
    commitConfig(next, "")
  }

  contentWidth: width
  contentHeight: mainCol.implicitHeight + 48
  boundsBehavior: Flickable.StopAtBounds
  acceptedButtons: Qt.NoButton
  clip: true

  ScrollBar.vertical: ScrollBar {
    policy: ScrollBar.AsNeeded
    width: 6
  }

  ColumnLayout {
    id: mainCol
    width: parent.width - 48
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.top: parent.top
    anchors.topMargin: 22
    spacing: 18

    // =========================================================================
    // 1. BUILT-IN PRESETS & VISUAL SURFACE STYLE
    // =========================================================================
    ColumnLayout {
      Layout.fillWidth: true
      spacing: 10

      RowLayout {
        Layout.fillWidth: true

        SettingsSectionHeader {
          titleText: "Hazır Şablonlar & Yüzey Stili"
          Layout.fillWidth: true
        }

        SettingsButton {
          text: "Varsayılana Sıfırla"
          iconText: "󰑐"
          onClicked: root.applyPreset("bento_cockpit")
        }
      }

      // 5 Preset Selector Cards
      GridLayout {
        Layout.fillWidth: true
        columns: 5
        columnSpacing: 8
        rowSpacing: 8

        Repeater {
          model: CCCatalog.PRESETS

          delegate: Rectangle {
            required property var modelData
            readonly property bool isCurrent: root.cfg.preset === modelData.id

            Layout.fillWidth: true
            implicitHeight: Config.appRowHeight(56)
            radius: 10
            color: isCurrent ? Qt.alpha(Style.accent, 0.14) : (presetM.containsMouse ? Style.surfaceHover : Style.appCard)
            border.color: isCurrent ? Qt.alpha(Style.accent, 0.45) : Style.appBorder
            border.width: 1
            Behavior on color { ColorAnimation { duration: 120 } }

            ColumnLayout {
              anchors.fill: parent
              anchors.margins: 9
              spacing: 2

              RowLayout {
                Layout.fillWidth: true
                spacing: 5
                Text {
                  text: modelData.name
                  font.family: Style.fontDisplay
                  font.pixelSize: Config.appFontSize(11.5)
                  font.weight: Font.DemiBold
                  color: isCurrent ? Style.accent : Style.textPrimary
                  Layout.fillWidth: true
                  elide: Text.ElideRight
                }
                Rectangle {
                  visible: isCurrent
                  width: 6; height: 6; radius: 3; color: Style.accent
                }
              }

              Text {
                text: `${modelData.columns}×${modelData.rows} · ${modelData.style}`
                font.family: Style.fontText
                font.pixelSize: Config.appFontSize(9.5)
                color: Style.textMuted
                elide: Text.ElideRight
                Layout.fillWidth: true
              }
            }

            MouseArea {
              id: presetM
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: root.applyPreset(modelData.id)
            }
          }
        }
      }

      // Surface Style Segmented Control
      SettingsSegmentedTabs {
        activeId: root.cfg.style
        tabs: [
          { "id": "glass", "label": "Glass Bento", "icon": "󰕮" },
          { "id": "pill",  "label": "Liquid Pill", "icon": "󰝤" },
          { "id": "swiss", "label": "Swiss Hairline", "icon": "󰋁" }
        ]
        onTabSelected: tabId => root.setStyleMode(tabId)
      }
    }

    // =========================================================================
    // 2. INTERACTIVE DYNAMIC NOTCH GRID CANVAS (DRAG & RESIZE STUDIO)
    // =========================================================================
    ColumnLayout {
      Layout.fillWidth: true
      spacing: 8

      RowLayout {
        Layout.fillWidth: true
        spacing: 8

        SettingsSectionHeader {
          titleText: "Canlı Izgara Stüdyosu"
          Layout.fillWidth: true
        }

        // Row count quick controls
        Rectangle {
          implicitWidth: rowCtrlRow.implicitWidth + 14
          implicitHeight: 28
          radius: 8
          color: Style.appCard
          border.color: Style.appBorder
          border.width: 1

          Row {
            id: rowCtrlRow
            anchors.centerIn: parent
            spacing: 8

            Text {
              text: `${root.cfg.columns}×${root.cfg.rows}`
              font.family: Style.fontDisplay; font.pixelSize: Config.appFontSize(11); font.weight: Font.Bold
              color: Style.accent
              anchors.verticalCenter: parent.verticalCenter
            }
            Text {
              text: "·"
              font.pixelSize: 11; color: Style.textMuted; anchors.verticalCenter: parent.verticalCenter
            }
            Text {
              text: `${root.liveDims.islandWidth}×${root.liveDims.islandHeight} px`
              font.family: Style.fontText; font.pixelSize: Config.appFontSize(10.5)
              color: Style.textSecondary
              anchors.verticalCenter: parent.verticalCenter
            }
          }
        }

        SettingsButton {
          text: "+ Satır"
          enabled: root.cfg.rows < 6
          onClicked: root.updateGridProp("rows", Math.min(6, root.cfg.rows + 1))
        }

        SettingsButton {
          text: "- Satır"
          enabled: root.cfg.rows > CCCatalog.computeUsedRows(root.cfg.widgets, 2)
          onClicked: root.updateGridProp("rows", Math.max(CCCatalog.computeUsedRows(root.cfg.widgets, 2), root.cfg.rows - 1))
        }
      }

      // Authentic Dynamic Notch Preview Stage
      Rectangle {
        id: stageFrame
        Layout.fillWidth: true
        implicitHeight: notchPreview.height + 46
        radius: 14
        color: Style.appSidebar
        border.color: Style.appBorder
        border.width: 1
        clip: true

        // Subtle atmospheric wallpaper glow behind notch
        Rectangle {
          anchors.fill: parent
          gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.alpha(Style.accent, 0.11) }
            GradientStop { position: 1.0; color: Qt.alpha("#000000", 0.35) }
          }
        }

        // Click empty backdrop to deselect
        MouseArea {
          anchors.fill: parent
          onClicked: root.selectedWidgetId = ""
        }

        // Dynamic auto-scaling factor so even 8-column panoramic grids fit cleanly
        readonly property real availableW: Math.max(320, width - 56)
        readonly property real rawGridW: root.cfg.columns * root.cfg.cell_width + Math.max(0, root.cfg.columns - 1) * root.cfg.gap
        readonly property real rawGridH: root.cfg.rows * root.cfg.cell_height + Math.max(0, root.cfg.rows - 1) * root.cfg.gap
        readonly property real gridScale: Math.min(1.0, (availableW - 28) / Math.max(1, rawGridW))
        readonly property real sCellW: root.cfg.cell_width * gridScale
        readonly property real sCellH: root.cfg.cell_height * gridScale
        readonly property real sGap: root.cfg.gap * gridScale
        readonly property real sGridW: root.cfg.columns * sCellW + Math.max(0, root.cfg.columns - 1) * sGap
        readonly property real sGridH: root.cfg.rows * sCellH + Math.max(0, root.cfg.rows - 1) * sGap

        // Pure OLED Black Dynamic Notch Silhouette
        Rectangle {
          id: notchPreview
          anchors.horizontalCenter: parent.horizontalCenter
          anchors.top: parent.top
          width: stageFrame.sGridW + 28
          height: stageFrame.sGridH + 28
          radius: 22
          color: "#000000"
          border.color: Qt.rgba(Style.textPrimary.r, Style.textPrimary.g, Style.textPrimary.b, 0.12)
          border.width: 1

          // Flatten top corners to look like attached Dynamic Notch
          Rectangle {
            visible: Config.isNotch
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 22
            color: "#000000"
          }

          // Interactive Grid Workspace inside Notch
          Item {
            id: gridCanvas
            anchors.fill: parent
            anchors.margins: 14

            // 1. Background Grid Slot Guides
            Repeater {
              model: root.cfg.columns * root.cfg.rows

              delegate: Rectangle {
                required property int index
                readonly property int gx: index % root.cfg.columns
                readonly property int gy: Math.floor(index / root.cfg.columns)
                x: gx * (stageFrame.sCellW + stageFrame.sGap)
                y: gy * (stageFrame.sCellH + stageFrame.sGap)
                width: stageFrame.sCellW
                height: stageFrame.sCellH
                radius: root.cfg.style === "swiss" ? 0 : Math.min(10, root.cfg.radius * stageFrame.gridScale * 0.65)
                color: Qt.rgba(Style.textPrimary.r, Style.textPrimary.g, Style.textPrimary.b, 0.025)
                border.color: Qt.rgba(Style.textPrimary.r, Style.textPrimary.g, Style.textPrimary.b, 0.07)
                border.width: 1
              }
            }

            // 2. Live Drop / Resize Ghost Indicator
            Rectangle {
              visible: root.dragMode !== ""
              z: 15
              x: root.ghostX * (stageFrame.sCellW + stageFrame.sGap)
              y: root.ghostY * (stageFrame.sCellH + stageFrame.sGap)
              width: root.ghostW * stageFrame.sCellW + Math.max(0, root.ghostW - 1) * stageFrame.sGap
              height: root.ghostH * stageFrame.sCellH + Math.max(0, root.ghostH - 1) * stageFrame.sGap
              radius: root.cfg.style === "swiss" ? 0 : Math.min(root.cfg.radius * stageFrame.gridScale, Math.min(width, height) / 2)
              color: root.ghostValid
                ? Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.20)
                : Qt.rgba(Style.accentRed.r, Style.accentRed.g, Style.accentRed.b, 0.22)
              border.color: root.ghostValid ? Style.accent : Style.accentRed
              border.width: 2

              Behavior on x { NumberAnimation { duration: 75; easing.type: Easing.OutCubic } }
              Behavior on y { NumberAnimation { duration: 75; easing.type: Easing.OutCubic } }
              Behavior on width { NumberAnimation { duration: 75; easing.type: Easing.OutCubic } }
              Behavior on height { NumberAnimation { duration: 75; easing.type: Easing.OutCubic } }
            }

            // 3. Draggable & Resizable Placed Widgets
            Repeater {
              model: root.cfg.widgets

              delegate: Item {
                id: tileWrapper
                required property var modelData
                readonly property bool isThisSelected: root.selectedWidgetId === modelData.id
                readonly property bool isThisDragging: root.dragWidgetId === modelData.id && root.dragMode === "move"
                readonly property bool isThisResizing: root.dragWidgetId === modelData.id && root.dragMode === "resize"

                property real dragOffX: 0
                property real dragOffY: 0

                z: (isThisDragging || isThisResizing) ? 40 : (isThisSelected ? 20 : 10)
                x: modelData.x * (stageFrame.sCellW + stageFrame.sGap) + (isThisDragging ? dragOffX : 0)
                y: modelData.y * (stageFrame.sCellH + stageFrame.sGap) + (isThisDragging ? dragOffY : 0)
                width: modelData.w * stageFrame.sCellW + Math.max(0, modelData.w - 1) * stageFrame.sGap
                height: modelData.h * stageFrame.sCellH + Math.max(0, modelData.h - 1) * stageFrame.sGap
                opacity: isThisDragging ? 0.84 : 1.0
                scale: isThisDragging ? 1.03 : 1.0

                Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

                ControlCenterStudioTile {
                  anchors.fill: parent
                  tileSpec: modelData
                  styleMode: root.cfg.style
                  cornerRadius: root.cfg.radius
                  selected: tileWrapper.isThisSelected
                  dragging: tileWrapper.isThisDragging
                  resizing: tileWrapper.isThisResizing
                  previewScale: stageFrame.gridScale
                }

                // Move Drag MouseArea
                MouseArea {
                  id: moveMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  preventStealing: true
                  cursorShape: tileWrapper.isThisDragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                  property real pressGlobalX: 0
                  property real pressGlobalY: 0
                  property bool movedEnough: false

                  onPressed: mouse => {
                    root.selectedWidgetId = modelData.id
                    let pt = mapToItem(gridCanvas, mouse.x, mouse.y)
                    pressGlobalX = pt.x
                    pressGlobalY = pt.y
                    movedEnough = false
                    tileWrapper.dragOffX = 0
                    tileWrapper.dragOffY = 0
                  }

                  onPositionChanged: mouse => {
                    if (!pressed) return
                    let pt = mapToItem(gridCanvas, mouse.x, mouse.y)
                    let dx = pt.x - pressGlobalX
                    let dy = pt.y - pressGlobalY
                    if (!movedEnough && (Math.abs(dx) > 4 || Math.abs(dy) > 4)) {
                      movedEnough = true
                      root.dragWidgetId = modelData.id
                      root.dragMode = "move"
                      root.ghostW = modelData.w
                      root.ghostH = modelData.h
                    }
                    if (!movedEnough) return

                    tileWrapper.dragOffX = dx
                    tileWrapper.dragOffY = dy

                    let stepX = stageFrame.sCellW + stageFrame.sGap
                    let stepY = stageFrame.sCellH + stageFrame.sGap
                    let baseX = modelData.x * stepX + dx
                    let baseY = modelData.y * stepY + dy
                    let targetX = CCCatalog.clamp(Math.round(baseX / Math.max(1, stepX)), 0, root.cfg.columns - modelData.w)
                    let targetY = CCCatalog.clamp(Math.round(baseY / Math.max(1, stepY)), 0, root.cfg.rows - modelData.h)

                    root.ghostX = targetX
                    root.ghostY = targetY
                    root.ghostW = modelData.w
                    root.ghostH = modelData.h

                    if (CCCatalog.canPlace(root.cfg.widgets, modelData.id, targetX, targetY, modelData.w, modelData.h, root.cfg.columns, root.cfg.rows)) {
                      root.ghostValid = true
                      root.swapTargetId = ""
                    } else {
                      // Smart Swap Check: if overlapping exactly 1 widget that fits in our original slot
                      let hits = CCCatalog.getOverlappingWidgets(root.cfg.widgets, modelData.id, targetX, targetY, modelData.w, modelData.h)
                      if (hits.length === 1) {
                        let other = hits[0]
                        let otherList = root.cfg.widgets.filter(w => w.id !== modelData.id && w.id !== other.id)
                        let canSwap = CCCatalog.canPlace(otherList, "", targetX, targetY, modelData.w, modelData.h, root.cfg.columns, root.cfg.rows)
                          && CCCatalog.canPlace(otherList, "", modelData.x, modelData.y, other.w, other.h, root.cfg.columns, root.cfg.rows)
                          && !CCCatalog.rectsOverlap(targetX, targetY, modelData.w, modelData.h, modelData.x, modelData.y, other.w, other.h)
                        root.ghostValid = canSwap
                        root.swapTargetId = canSwap ? other.id : ""
                      } else {
                        root.ghostValid = false
                        root.swapTargetId = ""
                      }
                    }
                  }

                  onReleased: {
                    tileWrapper.dragOffX = 0
                    tileWrapper.dragOffY = 0
                    if (movedEnough) root.finishDragOrResize()
                  }
                  onCanceled: {
                    tileWrapper.dragOffX = 0
                    tileWrapper.dragOffY = 0
                    root.dragMode = ""
                    root.dragWidgetId = ""
                    root.swapTargetId = ""
                  }
                }

                // Top-Right Quick Remove ("×") Badge
                Rectangle {
                  visible: tileWrapper.isThisSelected || moveMouse.containsMouse || removeBtnM.containsMouse
                  anchors.top: parent.top
                  anchors.right: parent.right
                  anchors.margins: 3
                  width: 18
                  height: 18
                  radius: 9
                  z: 50
                  color: removeBtnM.containsMouse ? Style.accentRed : Qt.rgba(0, 0, 0, 0.78)
                  border.color: removeBtnM.containsMouse ? Style.accentRed : Style.border
                  border.width: 1

                  Text {
                    anchors.centerIn: parent
                    text: "󰅖"
                    font.pixelSize: 9
                    color: removeBtnM.containsMouse ? "#000000" : Style.textPrimary
                  }

                  MouseArea {
                    id: removeBtnM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                      mouse.accepted = true
                      root.removeWidget(modelData.id)
                    }
                  }
                }

                // Bottom-Right Corner Resize Handle (Drag to change w × h)
                Rectangle {
                  visible: tileWrapper.isThisSelected || moveMouse.containsMouse || resizeMouse.containsMouse
                  anchors.right: parent.right
                  anchors.bottom: parent.bottom
                  anchors.margins: 2
                  width: 18
                  height: 18
                  radius: 6
                  z: 50
                  color: resizeMouse.containsMouse || tileWrapper.isThisResizing ? Style.accent : Qt.rgba(0, 0, 0, 0.78)
                  border.color: Style.accent
                  border.width: 1

                  Text {
                    anchors.centerIn: parent
                    text: "󰁌"
                    font.pixelSize: 10
                    color: (resizeMouse.containsMouse || tileWrapper.isThisResizing) ? "#000000" : Style.accent
                  }

                  MouseArea {
                    id: resizeMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    preventStealing: true
                    cursorShape: Qt.SizeFDiagCursor

                    onPressed: mouse => {
                      mouse.accepted = true
                      root.selectedWidgetId = modelData.id
                      root.dragWidgetId = modelData.id
                      root.dragMode = "resize"
                      root.ghostX = modelData.x
                      root.ghostY = modelData.y
                      root.ghostW = modelData.w
                      root.ghostH = modelData.h
                      root.ghostValid = true
                      root.swapTargetId = ""
                    }

                    onPositionChanged: mouse => {
                      if (!pressed) return
                      let meta = CCCatalog.getWidgetMeta(modelData.id)
                      if (!meta) return
                      let pt = mapToItem(gridCanvas, mouse.x, mouse.y)
                      let stepX = stageFrame.sCellW + stageFrame.sGap
                      let stepY = stageFrame.sCellH + stageFrame.sGap
                      let originX = modelData.x * stepX
                      let originY = modelData.y * stepY

                      let rawW = Math.round((pt.x - originX) / Math.max(1, stepX))
                      let rawH = Math.round((pt.y - originY) / Math.max(1, stepY))

                      let maxAllowedW = Math.min(meta.maxW, root.cfg.columns - modelData.x)
                      let maxAllowedH = Math.min(meta.maxH, root.cfg.rows - modelData.y)
                      let nw = CCCatalog.clamp(rawW, meta.minW, Math.max(meta.minW, maxAllowedW))
                      let nh = CCCatalog.clamp(rawH, meta.minH, Math.max(meta.minH, maxAllowedH))

                      root.ghostX = modelData.x
                      root.ghostY = modelData.y
                      root.ghostW = nw
                      root.ghostH = nh
                      root.ghostValid = CCCatalog.canPlace(root.cfg.widgets, modelData.id, modelData.x, modelData.y, nw, nh, root.cfg.columns, root.cfg.rows)
                    }

                    onReleased: root.finishDragOrResize()
                    onCanceled: {
                      root.dragMode = ""
                      root.dragWidgetId = ""
                    }
                  }
                }
              }
            }
          }
        }

        // Bottom Helper Hint inside Preview Stage
        Text {
          anchors.bottom: parent.bottom
          anchors.bottomMargin: 10
          anchors.horizontalCenter: parent.horizontalCenter
          text: "Taşımak için bileşeni sürükleyin · Boyutlandırmak için sağ-alt köşeden çekin · Yer değiştirmek için üstüne bırakın"
          font.family: Style.fontText
          font.pixelSize: Config.appFontSize(10)
          color: Style.textMuted
        }
      }

      // Contextual Selected Widget Inspector Strip
      Rectangle {
        visible: root.selectedWidget !== null && root.selectedMeta !== null
        Layout.fillWidth: true
        implicitHeight: Config.appRowHeight(54)
        radius: 10
        color: Style.appCard
        border.color: Qt.alpha(Style.accent, 0.35)
        border.width: 1

        RowLayout {
          anchors.fill: parent
          anchors.leftMargin: 14
          anchors.rightMargin: 14
          spacing: 12

          Text {
            text: root.selectedMeta ? root.selectedMeta.icon : ""
            font.pixelSize: Config.appFontSize(16)
            color: Style.accent
          }

          ColumnLayout {
            Layout.fillWidth: true
            spacing: 1
            Text {
              text: root.selectedMeta ? root.selectedMeta.name : ""
              font.family: Style.fontDisplay; font.pixelSize: Config.appFontSize(12.5); font.weight: Font.DemiBold
              color: Style.textPrimary
            }
            Text {
              text: root.selectedMeta ? `${root.selectedMeta.description}  (Konum: ${root.selectedWidget.x},${root.selectedWidget.y})` : ""
              font.family: Style.fontText; font.pixelSize: Config.appFontSize(10)
              color: Style.textMuted; elide: Text.ElideRight; Layout.fillWidth: true
            }
          }

          // Precision Width Stepper
          Row {
            spacing: 4
            Text { text: "G:"; font.family: Style.fontText; font.pixelSize: Config.appFontSize(11); color: Style.textMuted; anchors.verticalCenter: parent.verticalCenter }
            SettingsButton { text: "−"; onClicked: root.adjustSelectedSize(-1, 0) }
            Text {
              text: root.selectedWidget ? `${root.selectedWidget.w}` : "1"
              font.family: Style.fontDisplay; font.pixelSize: Config.appFontSize(12); font.weight: Font.Bold; color: Style.textPrimary
              width: 18; horizontalAlignment: Text.AlignHCenter; anchors.verticalCenter: parent.verticalCenter
            }
            SettingsButton { text: "+"; onClicked: root.adjustSelectedSize(1, 0) }
          }

          // Precision Height Stepper
          Row {
            spacing: 4
            Text { text: "Y:"; font.family: Style.fontText; font.pixelSize: Config.appFontSize(11); color: Style.textMuted; anchors.verticalCenter: parent.verticalCenter }
            SettingsButton { text: "−"; onClicked: root.adjustSelectedSize(0, -1) }
            Text {
              text: root.selectedWidget ? `${root.selectedWidget.h}` : "1"
              font.family: Style.fontDisplay; font.pixelSize: Config.appFontSize(12); font.weight: Font.Bold; color: Style.textPrimary
              width: 18; horizontalAlignment: Text.AlignHCenter; anchors.verticalCenter: parent.verticalCenter
            }
            SettingsButton { text: "+"; onClicked: root.adjustSelectedSize(0, 1) }
          }

          SettingsButton {
            text: "Kaldır"
            iconText: "󰆴"
            isDanger: true
            onClicked: { if (root.selectedWidget) root.removeWidget(root.selectedWidget.id) }
          }
        }
      }
    }

    // =========================================================================
    // 3. WIDGET LIBRARY / PALETTE
    // =========================================================================
    ColumnLayout {
      Layout.fillWidth: true
      spacing: 8

      SettingsSectionHeader {
        titleText: "Bileşen Kütüphanesi (Eklemek veya Seçmek İçin Tıklayın)"
      }

      SettingsCard {
        Item {
          Layout.fillWidth: true
          implicitHeight: paletteFlow.implicitHeight + 24

          Flow {
            id: paletteFlow
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8

            Repeater {
              model: CCCatalog.WIDGETS

              delegate: Rectangle {
                required property var modelData
                readonly property bool placed: root.isWidgetPlaced(modelData.id)
                readonly property bool isSel: root.selectedWidgetId === modelData.id

                width: chipRow.implicitWidth + 20
                height: 34
                radius: 9
                color: isSel
                  ? Qt.alpha(Style.accent, 0.22)
                  : (placed ? Qt.alpha(Style.accent, 0.08) : (chipM.containsMouse ? Style.surfaceHover : Style.appBackground))
                border.color: isSel
                  ? Style.accent
                  : (placed ? Qt.alpha(Style.accent, 0.28) : Style.appBorder)
                border.width: 1
                Behavior on color { ColorAnimation { duration: 110 } }

                Row {
                  id: chipRow
                  anchors.centerIn: parent
                  spacing: 6

                  Text {
                    text: modelData.icon
                    font.pixelSize: Config.appFontSize(13)
                    color: placed ? Style.accent : Style.textSecondary
                    anchors.verticalCenter: parent.verticalCenter
                  }
                  Text {
                    text: modelData.name
                    font.family: Style.fontText
                    font.pixelSize: Config.appFontSize(11.5)
                    font.weight: placed ? Font.DemiBold : Font.Medium
                    color: placed ? Style.textPrimary : Style.textSecondary
                    anchors.verticalCenter: parent.verticalCenter
                  }
                  Text {
                    text: placed ? "󰄬" : "+"
                    font.pixelSize: Config.appFontSize(11)
                    font.weight: Font.Bold
                    color: placed ? Style.accentGreen : Style.accent
                    anchors.verticalCenter: parent.verticalCenter
                  }
                }

                MouseArea {
                  id: chipM
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: root.addWidget(modelData.id)
                }
              }
            }
          }
        }
      }
    }

    // =========================================================================
    // 4. COLLAPSIBLE GRID GEOMETRY & BEHAVIOR FINE-TUNING
    // =========================================================================
    SettingsCollapsibleSection {
      title: "Izgara Geometrisi & Gelişmiş Ayarlar"
      subtitle: "Sütun sayısı, hücre boyutları, boşluklar, köşe yuvarlaklığı ve hızlı düzenleme tuşu"
      iconText: "󰙵"
      expanded: false

      SettingsSliderRow {
        title: "Sütun Sayısı"
        subtitle: "Kontrol Merkezinin yatay ızgara bölünmesi (4–8 sütun)"
        iconText: "󰓍"
        value: root.cfg.columns
        minValue: 4
        maxValue: 8
        step: 1
        unit: "sütun"
        onValueModified: v => root.updateGridProp("columns", Math.round(v))
      }

      SettingsSliderRow {
        title: "Hücre Genişliği"
        subtitle: "Her bir ızgara sütununun piksel genişliği"
        iconText: "󰡎"
        value: root.cfg.cell_width
        minValue: 56
        maxValue: 96
        step: 2
        unit: "px"
        onValueModified: v => root.updateGridProp("cell_width", Math.round(v))
      }

      SettingsSliderRow {
        title: "Hücre Yüksekliği"
        subtitle: "Her bir ızgara satırının piksel yüksekliği"
        iconText: "󰡏"
        value: root.cfg.cell_height
        minValue: 44
        maxValue: 82
        step: 2
        unit: "px"
        onValueModified: v => root.updateGridProp("cell_height", Math.round(v))
      }

      SettingsSliderRow {
        title: "Bileşen Boşluğu (Gap)"
        subtitle: "Widget kartları arasındaki boşluk"
        iconText: "󰹳"
        value: root.cfg.gap
        minValue: 0
        maxValue: 16
        step: 1
        unit: "px"
        onValueModified: v => root.updateGridProp("gap", Math.round(v))
      }

      SettingsSliderRow {
        title: "Köşe Yarıçapı"
        subtitle: "Kartların ve sürgülerin köşe yuvarlatma değeri"
        iconText: "󰘖"
        value: root.cfg.radius
        minValue: 0
        maxValue: 30
        step: 1
        unit: "px"
        onValueModified: v => root.updateGridProp("radius", Math.round(v))
      }

      SettingsRow {
        title: "Hızlı Düzenle Tuşu (󰏫)"
        subtitle: "Kontrol Merkezi üzerine gelindiğinde sağ üstte stüdyo kısayolunu göster"
        iconText: "󰏫"
        showDivider: false

        SettingsToggle {
          checked: root.cfg.show_edit_button !== undefined ? root.cfg.show_edit_button : true
          onToggled: isChecked => root.updateGridProp("show_edit_button", isChecked)
        }
      }
    }
  }
}
