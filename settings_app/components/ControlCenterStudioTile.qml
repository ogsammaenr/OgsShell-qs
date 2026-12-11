import QtQuick
import QtQuick.Layouts
import "../theme"
import "../backend"
import "../backend/ControlCenterCatalog.js" as CCCatalog

Item {
  id: root

  required property var tileSpec       // { id, x, y, w, h }
  property string styleMode: "glass"   // "glass" | "pill" | "swiss"
  property int cornerRadius: 16
  property bool selected: false
  property bool dragging: false
  property bool resizing: false
  property real previewScale: 1.0

  readonly property string widgetId: tileSpec ? tileSpec.id : ""
  readonly property int gridW: tileSpec ? (tileSpec.w || 1) : 1
  readonly property int gridH: tileSpec ? (tileSpec.h || 1) : 1
  readonly property var meta: CCCatalog.getWidgetMeta(widgetId)
  readonly property bool isSwiss: styleMode === "swiss"
  readonly property bool isPill: styleMode === "pill"
  readonly property bool isVertical: gridH > gridW
  readonly property bool isCompact1x1: gridW === 1 && gridH === 1

  readonly property real effRadius: {
    if (isSwiss) return 0
    return Math.min(cornerRadius * previewScale, Math.min(width, height) / 2)
  }

  readonly property color tileAccent: {
    if (widgetId === "power") return Style.accentRed
    if (widgetId === "bluetooth") return Style.accentCyan
    if (widgetId === "gamemode" || widgetId === "night_light") return Style.accentOrange
    return Style.accent
  }

  readonly property bool showActiveTint: widgetId === "focus" || widgetId === "telemetry" || widgetId === "night_light" || (isPill && (widgetId === "wifi" || widgetId === "bluetooth"))

  // Main Card Body
  Rectangle {
    anchors.fill: parent
    radius: root.effRadius
    color: {
      if (root.widgetId === "power") {
        return root.isSwiss ? Qt.rgba(Style.accentRed.r, Style.accentRed.g, Style.accentRed.b, 0.08) : Qt.rgba(Style.accentRed.r, Style.accentRed.g, Style.accentRed.b, 0.14)
      }
      if (root.showActiveTint) {
        return Qt.rgba(root.tileAccent.r, root.tileAccent.g, root.tileAccent.b, root.isSwiss ? 0.10 : 0.18)
      }
      return root.isSwiss ? "transparent" : Style.surface
    }
    border.color: root.selected
      ? Style.accent
      : (root.widgetId === "power" && !root.isSwiss
        ? Qt.rgba(Style.accentRed.r, Style.accentRed.g, Style.accentRed.b, 0.32)
        : (root.showActiveTint && !root.isSwiss
          ? Qt.rgba(root.tileAccent.r, root.tileAccent.g, root.tileAccent.b, 0.36)
          : Style.borderSubtle))
    border.width: root.selected ? 2 : 1
    clip: true

    // Swiss top indicator for active widget
    Rectangle {
      visible: root.isSwiss && root.widgetId === "focus"
      anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
      height: 2; color: Style.accent
    }

    // -----------------------------------------------------------------------
    // A. CONNECTIVITY DUO PREVIEW
    // -----------------------------------------------------------------------
    Column {
      visible: root.widgetId === "connectivity_duo"
      anchors.fill: parent
      anchors.margins: Math.max(4, Math.round(6 * root.previewScale))
      spacing: Math.max(2, Math.round(4 * root.previewScale))

      Row {
        width: parent.width
        height: (parent.height - parent.spacing - 1) / 2
        spacing: Math.round(7 * root.previewScale)
        Rectangle {
          width: Math.min(28 * root.previewScale, parent.height - 6)
          height: width; radius: width / 2
          anchors.verticalCenter: parent.verticalCenter
          color: Style.accent
          Text { anchors.centerIn: parent; text: "󰤨"; font.pixelSize: Math.max(9, Math.round(parent.width * 0.5)); color: "#000000" }
        }
        Column {
          anchors.verticalCenter: parent.verticalCenter
          width: Math.max(16, parent.width - 36 * root.previewScale)
          Text { text: "Wi-Fi"; font.family: Style.fontDisplay; font.pixelSize: Math.max(9, Math.round(11 * root.previewScale)); font.weight: Font.DemiBold; color: Style.textPrimary; elide: Text.ElideRight; width: parent.width }
          Text { text: "Fiber_5G"; font.family: Style.fontText; font.pixelSize: Math.max(8, Math.round(9 * root.previewScale)); color: Style.textSecondary; elide: Text.ElideRight; width: parent.width }
        }
      }

      Rectangle { width: parent.width; height: 1; color: Style.borderSubtle }

      Row {
        width: parent.width
        height: (parent.height - parent.spacing - 1) / 2
        spacing: Math.round(7 * root.previewScale)
        Rectangle {
          width: Math.min(28 * root.previewScale, parent.height - 6)
          height: width; radius: width / 2
          anchors.verticalCenter: parent.verticalCenter
          color: Style.accentCyan
          Text { anchors.centerIn: parent; text: "󰂯"; font.pixelSize: Math.max(9, Math.round(parent.width * 0.5)); color: "#000000" }
        }
        Column {
          anchors.verticalCenter: parent.verticalCenter
          width: Math.max(16, parent.width - 36 * root.previewScale)
          Text { text: "Bluetooth"; font.family: Style.fontDisplay; font.pixelSize: Math.max(9, Math.round(11 * root.previewScale)); font.weight: Font.DemiBold; color: Style.textPrimary; elide: Text.ElideRight; width: parent.width }
          Text { text: "Sony XM4"; font.family: Style.fontText; font.pixelSize: Math.max(8, Math.round(9 * root.previewScale)); color: Style.textSecondary; elide: Text.ElideRight; width: parent.width }
        }
      }
    }

    // -----------------------------------------------------------------------
    // B. BRIGHTNESS / VOLUME SLIDER PREVIEW (Auto Vertical vs Horizontal)
    // -----------------------------------------------------------------------
    Item {
      visible: root.widgetId === "brightness" || root.widgetId === "volume"
      anchors.fill: parent
      readonly property bool isVol: root.widgetId === "volume"
      readonly property real demoRatio: isVol ? 0.68 : 0.74

      // Vertical fill
      Rectangle {
        visible: root.isVertical
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        height: Math.round(parent.height * parent.demoRatio)
        color: parent.isVol
          ? Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.24)
          : Qt.rgba(Style.textPrimary.r, Style.textPrimary.g, Style.textPrimary.b, 0.16)
      }
      // Horizontal fill
      Rectangle {
        visible: !root.isVertical && !root.isSwiss
        anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.left: parent.left
        width: Math.round(parent.width * parent.demoRatio)
        radius: root.effRadius
        color: parent.isVol
          ? Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.22)
          : Qt.rgba(Style.textPrimary.r, Style.textPrimary.g, Style.textPrimary.b, 0.15)
      }
      // Swiss track
      Rectangle {
        visible: !root.isVertical && root.isSwiss
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        anchors.leftMargin: 10; anchors.rightMargin: 10; anchors.bottomMargin: 8
        height: 3; radius: 1.5; color: Style.surfaceVariant
        Rectangle { width: Math.round(parent.width * 0.72); height: 3; radius: 1.5; color: parent.parent.isVol ? Style.accent : Style.textPrimary }
      }

      // Vertical labels
      Item {
        visible: root.isVertical
        anchors.fill: parent
        Text {
          anchors.top: parent.top; anchors.topMargin: 7; anchors.horizontalCenter: parent.horizontalCenter
          text: parent.parent.isVol ? "%85" : "%74"
          font.family: Style.fontDisplay; font.pixelSize: Math.max(8, Math.round(10 * root.previewScale)); font.weight: Font.Bold; color: Style.textPrimary
        }
        Column {
          anchors.bottom: parent.bottom; anchors.bottomMargin: 8; anchors.horizontalCenter: parent.horizontalCenter
          spacing: 1
          Text { anchors.horizontalCenter: parent.horizontalCenter; text: parent.parent.parent.isVol ? "󰕾" : "󰃟"; font.pixelSize: Math.max(12, Math.round(16 * root.previewScale)); color: Style.textPrimary }
          Text { anchors.horizontalCenter: parent.horizontalCenter; text: parent.parent.parent.isVol ? "Ses" : "Ekran"; font.family: Style.fontDisplay; font.pixelSize: Math.max(8, Math.round(8.5 * root.previewScale)); color: Style.textSecondary }
        }
      }

      // Horizontal labels
      Item {
        visible: !root.isVertical
        anchors.fill: parent
        Row {
          anchors.left: parent.left; anchors.leftMargin: 10; anchors.verticalCenter: parent.verticalCenter
          spacing: 6
          Text { text: parent.parent.parent.isVol ? "󰕾" : "󰃟"; font.pixelSize: Math.max(11, Math.round(14 * root.previewScale)); color: Style.textPrimary; anchors.verticalCenter: parent.verticalCenter }
          Text {
            visible: parent.parent.width >= 100
            text: parent.parent.parent.isVol ? "Ses Düzeyi" : "Parlaklık"
            font.family: Style.fontDisplay; font.pixelSize: Math.max(9, Math.round(11 * root.previewScale)); font.weight: Font.Medium; color: Style.textPrimary
            anchors.verticalCenter: parent.verticalCenter
          }
        }
        Text {
          anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
          text: parent.parent.isVol ? "%85" : "%74"
          font.family: Style.fontDisplay; font.pixelSize: Math.max(9, Math.round(10 * root.previewScale)); font.weight: Font.DemiBold; color: Style.textSecondary
        }
      }
    }

    // -----------------------------------------------------------------------
    // C. TELEMETRY PREVIEW (Tower / Radial / Strip)
    // -----------------------------------------------------------------------
    Item {
      visible: root.widgetId === "telemetry"
      anchors.fill: parent
      readonly property bool tower: root.gridH >= 2 && root.gridW <= 2

      Column {
        visible: parent.tower
        anchors.fill: parent; anchors.margins: 8; spacing: 5
        Text { text: "SİSTEM · 󰐃"; font.family: Style.fontDisplay; font.pixelSize: Math.max(8, Math.round(9 * root.previewScale)); font.weight: Font.Bold; color: Style.accent }
        Repeater {
          model: [
            { l: "CPU", p: 0.25, c: Style.accent },
            { l: "RAM", p: 0.48, c: Style.accentGreen },
            { l: "GPU", p: 0.16, c: Style.accentMagenta }
          ]
          delegate: Column {
            required property var modelData
            width: parent.width; spacing: 2
            Text { text: modelData.l; font.family: Style.fontDisplay; font.pixelSize: Math.max(8, Math.round(8.5 * root.previewScale)); color: Style.textSecondary }
            Rectangle { width: parent.width; height: 3.5; radius: 1.75; color: Style.surfaceVariant
              Rectangle { width: parent.width * modelData.p; height: 3.5; radius: 1.75; color: modelData.c }
            }
          }
        }
      }

      Row {
        visible: !parent.tower
        anchors.centerIn: parent
        spacing: 5
        Text { text: "󰐃"; font.pixelSize: Math.max(8, Math.round(9 * root.previewScale)); color: Style.accent; anchors.verticalCenter: parent.verticalCenter }
        Text {
          text: parent.parent.width >= 170 ? "CPU 14% · RAM 38% · GPU 9%" : "CPU 14% · RAM 38%"
          font.family: Style.fontDisplay; font.pixelSize: Math.max(8, Math.round(9.5 * root.previewScale)); font.weight: Font.DemiBold; color: Style.textPrimary
          anchors.verticalCenter: parent.verticalCenter
        }
      }
    }

    // -----------------------------------------------------------------------
    // C2. CAPTURE SUITE PREVIEW (SS | OCR | Kayıt)
    // -----------------------------------------------------------------------
    RowLayout {
      visible: root.widgetId === "capture_suite"
      anchors.fill: parent
      anchors.margins: 4
      spacing: 4

      Repeater {
        model: [
          { icon: "󰹑", label: "SS", col: Style.textPrimary },
          { icon: "󰍉", label: "OCR", col: Style.accent },
          { icon: "󰑋", label: "Kayıt", col: Style.accentRed }
        ]
        delegate: Rectangle {
          required property var modelData
          Layout.fillWidth: true
          Layout.fillHeight: true
          radius: root.isSwiss ? 0 : Math.max(6, root.effRadius - 4)
          color: Qt.rgba(Style.textPrimary.r, Style.textPrimary.g, Style.textPrimary.b, 0.05)
          Column {
            anchors.centerIn: parent
            spacing: 1
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.icon; font.pixelSize: Math.max(10, Math.round(13 * root.previewScale)); color: modelData.col }
            Text { visible: parent.parent.width >= 38; anchors.horizontalCenter: parent.horizontalCenter; text: modelData.label; font.family: Style.fontDisplay; font.pixelSize: Math.max(7, Math.round(8 * root.previewScale)); font.weight: Font.DemiBold; color: Style.textSecondary }
          }
        }
      }
    }

    // -----------------------------------------------------------------------
    // C3. LIVE CURRENCY PREVIEW
    // -----------------------------------------------------------------------
    Row {
      visible: root.widgetId === "currency"
      anchors.centerIn: parent
      spacing: 8
      Text { text: "USD ₺42.8"; font.family: Style.fontDisplay; font.pixelSize: Math.max(8, Math.round(10 * root.previewScale)); font.weight: Font.Bold; color: Style.accentGreen }
      Text { text: "EUR ₺46.9"; font.family: Style.fontDisplay; font.pixelSize: Math.max(8, Math.round(10 * root.previewScale)); font.weight: Font.Bold; color: Style.accent }
      Text { visible: parent.parent.width >= 180; text: "BTC $59K"; font.family: Style.fontDisplay; font.pixelSize: Math.max(8, Math.round(10 * root.previewScale)); font.weight: Font.Bold; color: Style.accentYellow }
    }

    // -----------------------------------------------------------------------
    // C4. WEATHER PREVIEW
    // -----------------------------------------------------------------------
    Item {
      visible: root.widgetId === "weather"
      anchors.fill: parent
      Rectangle {
        visible: !root.isSwiss
        anchors.fill: parent; radius: root.effRadius
        gradient: Gradient {
          orientation: Gradient.Horizontal
          GradientStop { position: 0.0; color: Qt.rgba(Style.accentCyan.r, Style.accentCyan.g, Style.accentCyan.b, 0.22) }
          GradientStop { position: 1.0; color: "transparent" }
        }
      }
      Row {
        visible: !root.isCompact1x1
        anchors.centerIn: parent
        spacing: 8
        Text { text: "󰖕"; font.pixelSize: Math.max(13, Math.round(18 * root.previewScale)); color: Style.accentYellow; anchors.verticalCenter: parent.verticalCenter }
        Column {
          anchors.verticalCenter: parent.verticalCenter
          Text { text: "İstanbul · 18°"; font.family: Style.fontDisplay; font.pixelSize: Math.max(9, Math.round(11 * root.previewScale)); font.weight: Font.Bold; color: Style.textPrimary }
          Text { text: "Parçalı Bulutlu"; font.family: Style.fontText; font.pixelSize: Math.max(8, Math.round(9 * root.previewScale)); color: Style.textSecondary }
        }
      }
      Column {
        visible: root.isCompact1x1
        anchors.centerIn: parent; spacing: 1
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: "󰖕"; font.pixelSize: Math.max(12, Math.round(15 * root.previewScale)); color: Style.accentYellow }
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: "18°"; font.family: Style.fontDisplay; font.pixelSize: Math.max(9, Math.round(11 * root.previewScale)); font.weight: Font.Bold; color: Style.textPrimary }
      }
    }

    // -----------------------------------------------------------------------
    // C5. COLOR PICKER PREVIEW
    // -----------------------------------------------------------------------
    Item {
      visible: root.widgetId === "color_picker"
      anchors.fill: parent
      Rectangle {
        visible: !root.isSwiss
        anchors.fill: parent; radius: root.effRadius
        gradient: Gradient {
          orientation: Gradient.Horizontal
          GradientStop { position: 0.0; color: Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.22) }
          GradientStop { position: 1.0; color: "transparent" }
        }
      }
      Row {
        visible: !root.isCompact1x1
        anchors.centerIn: parent; spacing: 6
        Rectangle {
          width: Math.max(16, Math.round(20 * root.previewScale))
          height: width; radius: 6; color: Style.accent
          anchors.verticalCenter: parent.verticalCenter
          Text { anchors.centerIn: parent; text: "󰈊"; font.pixelSize: Math.max(9, Math.round(11 * root.previewScale)); color: "#FFFFFF" }
        }
        Column {
          anchors.verticalCenter: parent.verticalCenter; spacing: 1
          Text { text: "#A7C080"; font.family: Style.fontDisplay; font.pixelSize: Math.max(8, Math.round(10 * root.previewScale)); font.weight: Font.Bold; color: Style.textPrimary }
          Text { text: "Renk Seçici"; font.family: Style.fontText; font.pixelSize: Math.max(7, Math.round(8 * root.previewScale)); color: Style.textMuted }
        }
      }
      Column {
        visible: root.isCompact1x1
        anchors.centerIn: parent; spacing: 1
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: "󰈊"; font.pixelSize: Math.max(12, Math.round(15 * root.previewScale)); color: Style.accent }
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Renk"; font.family: Style.fontDisplay; font.pixelSize: Math.max(8, Math.round(9 * root.previewScale)); font.weight: Font.DemiBold; color: Style.textSecondary }
      }
    }

    // -----------------------------------------------------------------------
    // D. STANDALONE WI-FI / BLUETOOTH / MEDIA / GENERIC COMPACT & WIDE TILES
    // -----------------------------------------------------------------------
    Item {
      visible: root.widgetId !== "connectivity_duo" && root.widgetId !== "brightness" && root.widgetId !== "volume" && root.widgetId !== "telemetry"
        && root.widgetId !== "capture_suite" && root.widgetId !== "currency" && root.widgetId !== "weather" && root.widgetId !== "color_picker"
      anchors.fill: parent

      // Atmospheric artwork-style gradient backdrop preview for Media tile
      Rectangle {
        visible: root.widgetId === "media"
        anchors.fill: parent
        radius: root.effRadius
        gradient: Gradient {
          orientation: Gradient.Horizontal
          GradientStop { position: 0.0; color: Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.34) }
          GradientStop { position: 0.55; color: Qt.rgba(Style.accentMagenta.r, Style.accentMagenta.g, Style.accentMagenta.b, 0.24) }
          GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.45) }
        }

        Rectangle {
          anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
          height: 2.5; color: Qt.rgba(1, 1, 1, 0.14)
          Rectangle { width: Math.round(parent.width * 0.62); height: 2.5; color: Style.accent }
        }
      }

      // Wide horizontal layout (w >= 2, h === 1)
      Row {
        visible: root.gridW >= 2 && root.gridH === 1
        anchors.fill: parent
        anchors.leftMargin: 9
        anchors.rightMargin: 9
        spacing: 7

        Rectangle {
          width: Math.min(28 * root.previewScale, parent.height - 10)
          height: width
          radius: width / 2
          anchors.verticalCenter: parent.verticalCenter
          color: (root.widgetId === "wifi" || root.widgetId === "bluetooth") ? root.tileAccent : Style.surfaceVariant
          Text {
            anchors.centerIn: parent
            text: root.meta ? root.meta.icon : "󰀻"
            font.pixelSize: Math.max(9, Math.round(parent.width * 0.48))
            color: (root.widgetId === "wifi" || root.widgetId === "bluetooth") ? "#000000" : (root.widgetId === "power" ? Style.accentRed : Style.textPrimary)
          }
        }

        Column {
          anchors.verticalCenter: parent.verticalCenter
          width: Math.max(16, parent.width - 40 * root.previewScale)
          Text {
            text: root.widgetId === "media" ? "Midnight City" : (root.meta ? root.meta.shortName : root.widgetId)
            font.family: Style.fontDisplay; font.pixelSize: Math.max(9, Math.round(11 * root.previewScale)); font.weight: Font.DemiBold
            color: root.widgetId === "power" ? Style.accentRed : Style.textPrimary
            elide: Text.ElideRight; width: parent.width
          }
          Text {
            text: root.widgetId === "wifi" ? "Fiber_5G" : (root.widgetId === "bluetooth" ? "Sony XM4" : (root.widgetId === "media" ? "M83 · 󰏤 󰒭" : (root.widgetId === "theme" ? "Nord · WP" : "Aktif")))
            font.family: Style.fontText; font.pixelSize: Math.max(8, Math.round(9 * root.previewScale))
            color: Style.textSecondary; elide: Text.ElideRight; width: parent.width
          }
        }
      }

      // Square or Tall layout
      Column {
        visible: !(root.gridW >= 2 && root.gridH === 1)
        anchors.centerIn: parent
        spacing: 2

        Row {
          visible: root.widgetId === "theme"
          anchors.horizontalCenter: parent.horizontalCenter
          spacing: 2.5
          Rectangle { width: 4.5; height: 4.5; radius: 2.25; color: Style.accent }
          Rectangle { width: 4.5; height: 4.5; radius: 2.25; color: Style.accentGreen }
          Rectangle { width: 4.5; height: 4.5; radius: 2.25; color: Style.accentYellow }
          Rectangle { width: 4.5; height: 4.5; radius: 2.25; color: Style.accentMagenta }
        }

        Text {
          visible: root.widgetId !== "theme" || root.gridH >= 2
          anchors.horizontalCenter: parent.horizontalCenter
          text: root.meta ? root.meta.icon : "󰀻"
          font.pixelSize: Math.max(11, Math.round(15 * root.previewScale))
          color: root.widgetId === "power" ? Style.accentRed : (root.showActiveTint ? root.tileAccent : Style.textPrimary)
        }

        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: root.widgetId === "keyboard" ? "TR" : (root.meta ? root.meta.shortName : root.widgetId)
          font.family: Style.fontDisplay
          font.pixelSize: Math.max(8, Math.round(9.5 * root.previewScale))
          font.weight: Font.DemiBold
          color: root.widgetId === "power" ? Style.accentRed : Style.textSecondary
        }
      }
    }

    // Selected Size Pill Badge (top-left)
    Rectangle {
      visible: root.selected || root.dragging || root.resizing
      anchors.top: parent.top
      anchors.left: parent.left
      anchors.margins: 4
      width: dimTxt.implicitWidth + 8
      height: 15
      radius: 5
      color: Style.accent
      Text {
        id: dimTxt
        anchors.centerIn: parent
        text: `${root.gridW}×${root.gridH}`
        font.family: Style.fontDisplay
        font.pixelSize: 9
        font.weight: Font.Bold
        color: "#000000"
      }
    }
  }
}
