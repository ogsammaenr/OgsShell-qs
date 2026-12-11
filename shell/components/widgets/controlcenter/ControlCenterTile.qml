import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import "../../.."

Item {
  id: root

  required property var tileSpec       // { id, x, y, w, h }
  required property var ctrl           // ControlCenterMain controller
  property string styleMode: "glass"   // "glass" | "pill" | "swiss"
  property int cornerRadius: 16

  readonly property string widgetId: tileSpec ? tileSpec.id : ""
  readonly property int gridW: tileSpec ? (tileSpec.w || 1) : 1
  readonly property int gridH: tileSpec ? (tileSpec.h || 1) : 1
  readonly property bool isSwiss: styleMode === "swiss"
  readonly property bool isPill: styleMode === "pill"
  readonly property bool isVertical: gridH > gridW
  readonly property bool isCompact1x1: gridW === 1 && gridH === 1

  readonly property real effectiveRadius: {
    if (isSwiss) return 0
    if (isPill) return Math.min(cornerRadius, Math.min(width, height) / 2)
    return Math.min(cornerRadius, Math.min(width, height) / 2)
  }

  // Helper: Active card surface & border per style mode
  function cardBg(isActive, activeColor, hovered) {
    if (isSwiss) {
      if (isActive) return Qt.rgba(activeColor.r, activeColor.g, activeColor.b, hovered ? 0.14 : 0.09)
      return hovered ? Qt.rgba(Style.textPrimary.r, Style.textPrimary.g, Style.textPrimary.b, 0.05) : "transparent"
    }
    if (isActive) {
      return Qt.rgba(activeColor.r, activeColor.g, activeColor.b, hovered ? 0.28 : 0.20)
    }
    return hovered ? Style.surfaceHover : Style.surface
  }

  function cardBorder(isActive, activeColor) {
    if (isSwiss) return Style.borderSubtle
    if (isActive) return Qt.rgba(activeColor.r, activeColor.g, activeColor.b, 0.38)
    return Style.borderSubtle
  }

  // =========================================================================
  // 1. CONNECTIVITY DUO (Wi-Fi / Ethernet + Bluetooth Grouped Card)
  // =========================================================================
  Loader {
    anchors.fill: parent
    active: root.widgetId === "connectivity_duo"
    sourceComponent: Rectangle {
      radius: root.effectiveRadius
      color: root.isSwiss ? "transparent" : Style.surface
      border.color: Style.borderSubtle
      border.width: 1
      clip: true

      Column {
        anchors.fill: parent
        anchors.margins: root.isSwiss ? 0 : 6
        spacing: root.isSwiss ? 0 : 2

        // Network Row
        Rectangle {
          width: parent.width
          height: Math.floor((parent.height - (root.isSwiss ? 1 : 3)) / 2)
          radius: root.isSwiss ? 0 : Math.max(8, root.effectiveRadius - 5)
          color: duoWifiMouse.containsMouse ? Style.surfaceHover : "transparent"
          Behavior on color { ColorAnimation { duration: 130 } }

          Row {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 10

            // Split Toggle Circle
            Rectangle {
              width: Math.min(34, parent.height - 10)
              height: width
              radius: width / 2
              anchors.verticalCenter: parent.verticalCenter
              color: ctrl.isNetworkConnected
                ? (ctrl.isEthernetConnected ? Style.accentGreen : Style.accent)
                : Style.surfaceVariant
              z: 5

              Behavior on color { ColorAnimation { duration: 150 } }

              Text {
                anchors.centerIn: parent
                text: ctrl.networkIconGlyph
                font.pixelSize: Math.max(12, Math.round(parent.width * 0.46))
                color: ctrl.isNetworkConnected ? "#000000" : Style.textMuted
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                  mouse.accepted = true
                  if (ctrl.isEthernetConnected) ctrl.openView("WIFI")
                  else ctrl.toggleWifi()
                }
              }
            }

            Column {
              anchors.verticalCenter: parent.verticalCenter
              width: Math.max(20, parent.width - Math.min(34, parent.height - 10) - 34)
              spacing: 1

              Text {
                text: ctrl.networkTitleText
                font.family: Style.fontDisplay
                font.pixelSize: 12
                font.weight: Font.DemiBold
                color: Style.textPrimary
                elide: Text.ElideRight
                width: parent.width
              }
              Text {
                text: ctrl.networkSubtitleText
                font.family: Style.fontText
                font.pixelSize: 10
                color: ctrl.isNetworkConnected ? Style.textSecondary : Style.textMuted
                elide: Text.ElideRight
                width: parent.width
              }
            }

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: "󰅂"
              font.pixelSize: 14
              color: duoWifiMouse.containsMouse ? Style.textSecondary : Style.textMuted
            }
          }

          MouseArea {
            id: duoWifiMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: ctrl.openView("WIFI")
          }
        }

        // Divider
        Rectangle {
          width: root.isSwiss ? parent.width : Math.max(10, parent.width - 48)
          x: root.isSwiss ? 0 : 42
          height: 1
          color: Style.borderSubtle
        }

        // Bluetooth Row
        Rectangle {
          width: parent.width
          height: Math.floor((parent.height - (root.isSwiss ? 1 : 3)) / 2)
          radius: root.isSwiss ? 0 : Math.max(8, root.effectiveRadius - 5)
          color: duoBtMouse.containsMouse ? Style.surfaceHover : "transparent"
          Behavior on color { ColorAnimation { duration: 130 } }

          Row {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 10

            Rectangle {
              width: Math.min(34, parent.height - 10)
              height: width
              radius: width / 2
              anchors.verticalCenter: parent.verticalCenter
              color: ctrl.isBtPowered ? Style.accentCyan : Style.surfaceVariant
              z: 5

              Behavior on color { ColorAnimation { duration: 150 } }

              Text {
                anchors.centerIn: parent
                text: ctrl.isBtPowered ? "󰂯" : "󰂲"
                font.pixelSize: Math.max(12, Math.round(parent.width * 0.48))
                color: ctrl.isBtPowered ? "#000000" : Style.textMuted
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                  mouse.accepted = true
                  ctrl.toggleBluetooth()
                }
              }
            }

            Column {
              anchors.verticalCenter: parent.verticalCenter
              width: Math.max(20, parent.width - Math.min(34, parent.height - 10) - 34)
              spacing: 1

              Text {
                text: "Bluetooth"
                font.family: Style.fontDisplay
                font.pixelSize: 12
                font.weight: Font.DemiBold
                color: Style.textPrimary
                elide: Text.ElideRight
                width: parent.width
              }
              Text {
                text: ctrl.btSubtitleText
                font.family: Style.fontText
                font.pixelSize: 10
                color: ctrl.isBtPowered ? Style.textSecondary : Style.textMuted
                elide: Text.ElideRight
                width: parent.width
              }
            }

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: "󰅂"
              font.pixelSize: 14
              color: duoBtMouse.containsMouse ? Style.textSecondary : Style.textMuted
            }
          }

          MouseArea {
            id: duoBtMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: ctrl.openView("BLUETOOTH")
          }
        }
      }
    }
  }

  // =========================================================================
  // 2. STANDALONE WI-FI / ETHERNET
  // =========================================================================
  Loader {
    anchors.fill: parent
    active: root.widgetId === "wifi"
    sourceComponent: Rectangle {
      readonly property color netColor: ctrl.isEthernetConnected ? Style.accentGreen : Style.accent
      radius: root.effectiveRadius
      color: root.cardBg(ctrl.isNetworkConnected && (root.isCompact1x1 || root.isPill), netColor, wifiSoloMouse.containsMouse)
      border.color: root.cardBorder(ctrl.isNetworkConnected && (root.isCompact1x1 || root.isPill), netColor)
      border.width: 1
      clip: true
      Behavior on color { ColorAnimation { duration: 140 } }

      // Swiss active top accent rule
      Rectangle {
        visible: root.isSwiss && ctrl.isNetworkConnected
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 2
        color: netColor
      }

      // 1x1 Compact Mode
      Column {
        visible: root.isCompact1x1
        anchors.centerIn: parent
        spacing: 2
        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: ctrl.networkIconGlyph
          font.pixelSize: 17
          color: ctrl.isNetworkConnected ? netColor : Style.textMuted
        }
        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: ctrl.isEthernetConnected ? "Ağ" : "Wi-Fi"
          font.family: Style.fontDisplay
          font.pixelSize: 10
          font.weight: Font.DemiBold
          color: ctrl.isNetworkConnected ? Style.textPrimary : Style.textSecondary
        }
      }

      // Expanded Row Mode (w >= 2)
      Row {
        visible: !root.isCompact1x1
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        spacing: 10

        Rectangle {
          width: Math.min(34, parent.height - 12)
          height: width
          radius: width / 2
          anchors.verticalCenter: parent.verticalCenter
          color: ctrl.isNetworkConnected ? netColor : Style.surfaceVariant
          z: 5

          Text {
            anchors.centerIn: parent
            text: ctrl.networkIconGlyph
            font.pixelSize: Math.max(12, Math.round(parent.width * 0.48))
            color: ctrl.isNetworkConnected ? "#000000" : Style.textMuted
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => {
              mouse.accepted = true
              if (ctrl.isEthernetConnected) ctrl.openView("WIFI")
              else ctrl.toggleWifi()
            }
          }
        }

        Column {
          anchors.verticalCenter: parent.verticalCenter
          width: Math.max(24, parent.width - Math.min(34, parent.height - 12) - (root.isSwiss ? 52 : 30))
          spacing: 1

          Text {
            text: ctrl.networkTitleText
            font.family: Style.fontDisplay
            font.pixelSize: 12
            font.weight: Font.DemiBold
            color: Style.textPrimary
            elide: Text.ElideRight
            width: parent.width
          }
          Text {
            text: ctrl.networkSubtitleText
            font.family: Style.fontText
            font.pixelSize: 10
            color: ctrl.isNetworkConnected ? Style.textSecondary : Style.textMuted
            elide: Text.ElideRight
            width: parent.width
          }
        }

        // Swiss hardware switch OR standard chevron
        Rectangle {
          visible: root.isSwiss
          width: 30
          height: 16
          radius: 8
          anchors.verticalCenter: parent.verticalCenter
          color: ctrl.isNetworkConnected ? netColor : Style.surfaceVariant
          Rectangle {
            width: 12
            height: 12
            radius: 6
            y: 2
            x: ctrl.isNetworkConnected ? 16 : 2
            color: ctrl.isNetworkConnected ? "#000000" : Style.textMuted
            Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
          }
        }

        Text {
          visible: !root.isSwiss
          anchors.verticalCenter: parent.verticalCenter
          text: "󰅂"
          font.pixelSize: 14
          color: wifiSoloMouse.containsMouse ? Style.textSecondary : Style.textMuted
        }
      }

      MouseArea {
        id: wifiSoloMouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
          if (mouse.button === Qt.RightButton) ctrl.toggleWifi()
          else ctrl.openView("WIFI")
        }
      }
    }
  }

  // =========================================================================
  // 3. STANDALONE BLUETOOTH
  // =========================================================================
  Loader {
    anchors.fill: parent
    active: root.widgetId === "bluetooth"
    sourceComponent: Rectangle {
      radius: root.effectiveRadius
      color: root.cardBg(ctrl.isBtPowered && (root.isCompact1x1 || root.isPill), Style.accentCyan, btSoloMouse.containsMouse)
      border.color: root.cardBorder(ctrl.isBtPowered && (root.isCompact1x1 || root.isPill), Style.accentCyan)
      border.width: 1
      clip: true
      Behavior on color { ColorAnimation { duration: 140 } }

      Rectangle {
        visible: root.isSwiss && ctrl.isBtPowered
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 2
        color: Style.accentCyan
      }

      Column {
        visible: root.isCompact1x1
        anchors.centerIn: parent
        spacing: 2
        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: ctrl.isBtPowered ? "󰂯" : "󰂲"
          font.pixelSize: 17
          color: ctrl.isBtPowered ? Style.accentCyan : Style.textMuted
        }
        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: "BT"
          font.family: Style.fontDisplay
          font.pixelSize: 10
          font.weight: Font.DemiBold
          color: ctrl.isBtPowered ? Style.textPrimary : Style.textSecondary
        }
      }

      Row {
        visible: !root.isCompact1x1
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        spacing: 10

        Rectangle {
          width: Math.min(34, parent.height - 12)
          height: width
          radius: width / 2
          anchors.verticalCenter: parent.verticalCenter
          color: ctrl.isBtPowered ? Style.accentCyan : Style.surfaceVariant
          z: 5

          Text {
            anchors.centerIn: parent
            text: ctrl.isBtPowered ? "󰂯" : "󰂲"
            font.pixelSize: Math.max(12, Math.round(parent.width * 0.48))
            color: ctrl.isBtPowered ? "#000000" : Style.textMuted
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => {
              mouse.accepted = true
              ctrl.toggleBluetooth()
            }
          }
        }

        Column {
          anchors.verticalCenter: parent.verticalCenter
          width: Math.max(24, parent.width - Math.min(34, parent.height - 12) - (root.isSwiss ? 52 : 30))
          spacing: 1

          Text {
            text: "Bluetooth"
            font.family: Style.fontDisplay
            font.pixelSize: 12
            font.weight: Font.DemiBold
            color: Style.textPrimary
            elide: Text.ElideRight
            width: parent.width
          }
          Text {
            text: ctrl.btSubtitleText
            font.family: Style.fontText
            font.pixelSize: 10
            color: ctrl.isBtPowered ? Style.textSecondary : Style.textMuted
            elide: Text.ElideRight
            width: parent.width
          }
        }

        Rectangle {
          visible: root.isSwiss
          width: 30
          height: 16
          radius: 8
          anchors.verticalCenter: parent.verticalCenter
          color: ctrl.isBtPowered ? Style.accentCyan : Style.surfaceVariant
          Rectangle {
            width: 12
            height: 12
            radius: 6
            y: 2
            x: ctrl.isBtPowered ? 16 : 2
            color: ctrl.isBtPowered ? "#000000" : Style.textMuted
            Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
          }
        }

        Text {
          visible: !root.isSwiss
          anchors.verticalCenter: parent.verticalCenter
          text: "󰅂"
          font.pixelSize: 14
          color: btSoloMouse.containsMouse ? Style.textSecondary : Style.textMuted
        }
      }

      MouseArea {
        id: btSoloMouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
          if (mouse.button === Qt.RightButton) ctrl.toggleBluetooth()
          else ctrl.openView("BLUETOOTH")
        }
      }
    }
  }

  // =========================================================================
  // 4. DISPLAY BRIGHTNESS SLIDER (Auto Horizontal Capsule OR Vertical Pillar!)
  // =========================================================================
  Loader {
    anchors.fill: parent
    active: root.widgetId === "brightness"
    sourceComponent: Rectangle {
      id: brightBox
      readonly property real ratio: Math.max(0, Math.min(1, ctrl.brightnessLevel / 100.0))
      radius: root.effectiveRadius
      color: root.isSwiss ? "transparent" : Style.surface
      border.color: Style.borderSubtle
      border.width: 1
      clip: true

      // VERTICAL PILLAR FILL (when gridH > gridW)
      Rectangle {
        visible: root.isVertical
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: Math.round(parent.height * brightBox.ratio)
        color: Qt.rgba(Style.textPrimary.r, Style.textPrimary.g, Style.textPrimary.b, 0.17)
        Behavior on height {
          enabled: !ctrl.isDraggingBrightness
          NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
        }
        Rectangle {
          anchors.top: parent.top
          anchors.left: parent.left
          anchors.right: parent.right
          height: 1
          color: Qt.rgba(Style.textPrimary.r, Style.textPrimary.g, Style.textPrimary.b, 0.30)
        }
      }

      // HORIZONTAL CAPSULE FILL (when gridW >= gridH && !swiss)
      Rectangle {
        visible: !root.isVertical && !root.isSwiss
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        width: Math.round(parent.width * brightBox.ratio)
        radius: root.effectiveRadius
        color: Qt.rgba(Style.textPrimary.r, Style.textPrimary.g, Style.textPrimary.b, 0.15)
        Behavior on width {
          enabled: !ctrl.isDraggingBrightness
          NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
        }
      }

      // SWISS PRECISION TICK TRACK (horizontal swiss mode)
      Item {
        visible: !root.isVertical && root.isSwiss
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        anchors.bottomMargin: 10
        height: 12

        Rectangle {
          anchors.verticalCenter: parent.verticalCenter
          width: parent.width
          height: 4
          radius: 2
          color: Qt.rgba(Style.textPrimary.r, Style.textPrimary.g, Style.textPrimary.b, 0.12)
        }
        Rectangle {
          anchors.verticalCenter: parent.verticalCenter
          width: Math.round(parent.width * brightBox.ratio)
          height: 4
          radius: 2
          color: Style.textPrimary
          Behavior on width {
            enabled: !ctrl.isDraggingBrightness
            NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
          }
        }
        Rectangle {
          x: Math.max(0, Math.min(parent.width - width, Math.round(parent.width * brightBox.ratio) - 3))
          anchors.verticalCenter: parent.verticalCenter
          width: 6
          height: 12
          radius: 3
          color: Style.textPrimary
        }
      }

      // VERTICAL CONTENT
      Item {
        visible: root.isVertical
        anchors.fill: parent
        Text {
          anchors.top: parent.top
          anchors.topMargin: 10
          anchors.horizontalCenter: parent.horizontalCenter
          text: `%${ctrl.brightnessLevel}`
          font.family: Style.fontDisplay
          font.pixelSize: 11
          font.weight: Font.Bold
          color: Style.textPrimary
        }
        Column {
          anchors.bottom: parent.bottom
          anchors.bottomMargin: 10
          anchors.horizontalCenter: parent.horizontalCenter
          spacing: 2
          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "󰃟"
            font.pixelSize: 18
            color: Style.textPrimary
          }
          Text {
            visible: parent.parent.height >= 120
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Ekran"
            font.family: Style.fontDisplay
            font.pixelSize: 9
            font.weight: Font.DemiBold
            color: Style.textSecondary
          }
        }
      }

      // HORIZONTAL CONTENT
      Item {
        visible: !root.isVertical
        anchors.fill: parent

        Row {
          anchors.left: parent.left
          anchors.leftMargin: root.isCompact1x1 ? 8 : 12
          anchors.verticalCenter: root.isSwiss ? undefined : parent.verticalCenter
          anchors.top: root.isSwiss ? parent.top : undefined
          anchors.topMargin: root.isSwiss ? 8 : 0
          spacing: 8

          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "󰃟"
            font.pixelSize: 15
            color: Style.textPrimary
          }
          Text {
            visible: brightBox.width >= 135
            anchors.verticalCenter: parent.verticalCenter
            text: brightBox.width >= 190 ? "Ekran Parlaklığı" : "Parlaklık"
            font.family: Style.fontDisplay
            font.pixelSize: root.isSwiss ? 10 : 12
            font.weight: root.isSwiss ? Font.Bold : Font.Medium
            color: root.isSwiss ? Style.textSecondary : Style.textPrimary
          }
        }

        Text {
          anchors.right: parent.right
          anchors.rightMargin: root.isCompact1x1 ? 8 : 13
          anchors.verticalCenter: root.isSwiss ? undefined : parent.verticalCenter
          anchors.top: root.isSwiss ? parent.top : undefined
          anchors.topMargin: root.isSwiss ? 7 : 0
          text: `%${ctrl.brightnessLevel}`
          font.family: Style.fontDisplay
          font.pixelSize: 11
          font.weight: Font.DemiBold
          color: Style.textSecondary
        }
      }

      MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor

        function applyPos(mouse) {
          if (root.isVertical) {
            let pct = (1.0 - (mouse.y / Math.max(1, height))) * 100.0
            ctrl.setBrightness(pct)
          } else {
            let pct = (mouse.x / Math.max(1, width)) * 100.0
            ctrl.setBrightness(pct)
          }
        }

        onPressed: mouse => { ctrl.isDraggingBrightness = true; applyPos(mouse) }
        onPositionChanged: mouse => { if (pressed) applyPos(mouse) }
        onReleased: ctrl.isDraggingBrightness = false
        onCanceled: ctrl.isDraggingBrightness = false
        onWheel: wheel => ctrl.setBrightness(ctrl.brightnessLevel + (wheel.angleDelta.y > 0 ? 5 : -5))
      }
    }
  }

  // =========================================================================
  // 5. VOLUME SLIDER (Auto Horizontal Capsule OR Vertical Pillar + 150% Boost!)
  // =========================================================================
  Loader {
    anchors.fill: parent
    active: root.widgetId === "volume"
    sourceComponent: Rectangle {
      id: volBox
      readonly property real ratio: ctrl.isMuted ? 0 : Math.max(0, Math.min(1, ctrl.volumeLevel / Math.max(100, Config.audioMaxVolume)))
      readonly property real thresholdRatio: 100.0 / Math.max(100, Config.audioMaxVolume)
      readonly property bool isBoost: !ctrl.isMuted && ctrl.volumeLevel > 100
      readonly property bool isHighBoost: !ctrl.isMuted && ctrl.volumeLevel >= 135
      readonly property color stateAccent: ctrl.isMuted ? Style.accentRed : (isHighBoost ? Style.accentRed : (isBoost ? Style.accentOrange : Style.accent))
      readonly property string volGlyph: ctrl.isMuted ? "󰖁" : (ctrl.volumeLevel > 50 ? "󰕾" : (ctrl.volumeLevel > 0 ? "󰖀" : "󰕿"))

      radius: root.effectiveRadius
      color: root.isSwiss ? "transparent" : Style.surface
      border.color: Style.borderSubtle
      border.width: 1
      clip: true

      // VERTICAL PILLAR FILL
      Rectangle {
        visible: root.isVertical
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: Math.round(parent.height * volBox.ratio)
        color: Qt.rgba(volBox.stateAccent.r, volBox.stateAccent.g, volBox.stateAccent.b, volBox.isBoost ? 0.32 : 0.24)
        Behavior on height {
          enabled: !ctrl.isDraggingVolume
          NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
        }
        Rectangle {
          anchors.top: parent.top
          anchors.left: parent.left
          anchors.right: parent.right
          height: 1.5
          color: Qt.rgba(volBox.stateAccent.r, volBox.stateAccent.g, volBox.stateAccent.b, 0.72)
        }
      }

      // Vertical 100% Threshold Line
      Rectangle {
        visible: root.isVertical && Config.audioOverAmplification
        y: Math.round(parent.height * (1.0 - volBox.thresholdRatio))
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 8
        anchors.rightMargin: 8
        height: 1.5
        color: Style.textMuted
        opacity: 0.55
      }

      // HORIZONTAL CAPSULE FILL
      Rectangle {
        visible: !root.isVertical && !root.isSwiss
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        width: Math.round(parent.width * volBox.ratio)
        radius: root.effectiveRadius
        color: volBox.isBoost
          ? Qt.rgba(volBox.stateAccent.r, volBox.stateAccent.g, volBox.stateAccent.b, 0.28)
          : Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.22)
        Behavior on width {
          enabled: !ctrl.isDraggingVolume
          NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
        }
      }

      // Horizontal 100% Threshold Line
      Rectangle {
        visible: !root.isVertical && !root.isSwiss && Config.audioOverAmplification
        x: Math.round(parent.width * volBox.thresholdRatio)
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.topMargin: 8
        anchors.bottomMargin: 8
        width: 1.5
        radius: 1
        color: Style.textMuted
        opacity: 0.45
      }

      // SWISS PRECISION TRACK
      Item {
        visible: !root.isVertical && root.isSwiss
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        anchors.bottomMargin: 10
        height: 12

        Rectangle {
          anchors.verticalCenter: parent.verticalCenter
          width: parent.width
          height: 4
          radius: 2
          color: Qt.rgba(Style.textPrimary.r, Style.textPrimary.g, Style.textPrimary.b, 0.12)
        }
        Rectangle {
          anchors.verticalCenter: parent.verticalCenter
          width: Math.round(parent.width * volBox.ratio)
          height: 4
          radius: 2
          color: volBox.stateAccent
          Behavior on width {
            enabled: !ctrl.isDraggingVolume
            NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
          }
        }
        Rectangle {
          visible: Config.audioOverAmplification
          x: Math.round(parent.width * volBox.thresholdRatio)
          anchors.verticalCenter: parent.verticalCenter
          width: 1.5
          height: 10
          color: Style.textMuted
          opacity: 0.65
        }
        Rectangle {
          x: Math.max(0, Math.min(parent.width - width, Math.round(parent.width * volBox.ratio) - 3))
          anchors.verticalCenter: parent.verticalCenter
          width: 6
          height: 12
          radius: 3
          color: volBox.stateAccent
        }
      }

      // VERTICAL CONTENT
      Item {
        visible: root.isVertical
        anchors.fill: parent
        Column {
          anchors.top: parent.top
          anchors.topMargin: 9
          anchors.horizontalCenter: parent.horizontalCenter
          spacing: 1
          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: ctrl.isMuted ? "0%" : `%${ctrl.volumeLevel}`
            font.family: Style.fontDisplay
            font.pixelSize: 11
            font.weight: Font.Bold
            color: (ctrl.isMuted || volBox.isBoost) ? volBox.stateAccent : Style.textPrimary
          }
          Text {
            visible: volBox.isBoost
            anchors.horizontalCenter: parent.horizontalCenter
            text: "BOOST"
            font.family: Style.fontDisplay
            font.pixelSize: 8
            font.weight: Font.Bold
            color: volBox.stateAccent
          }
        }

        // Bottom Mute Toggle Button
        Rectangle {
          anchors.bottom: parent.bottom
          anchors.bottomMargin: 8
          anchors.horizontalCenter: parent.horizontalCenter
          width: 34
          height: 34
          radius: 17
          color: vMuteMouse.containsMouse ? Style.surfaceHover : "transparent"
          z: 10

          Column {
            anchors.centerIn: parent
            spacing: 1
            Text {
              anchors.horizontalCenter: parent.horizontalCenter
              text: volBox.volGlyph
              font.pixelSize: 17
              color: (ctrl.isMuted || volBox.isBoost) ? volBox.stateAccent : Style.textPrimary
            }
            Text {
              visible: volBox.height >= 120
              anchors.horizontalCenter: parent.horizontalCenter
              text: ctrl.isMuted ? "Sessiz" : "Ses"
              font.family: Style.fontDisplay
              font.pixelSize: 9
              font.weight: Font.DemiBold
              color: ctrl.isMuted ? Style.accentRed : Style.textSecondary
            }
          }

          MouseArea {
            id: vMuteMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => { mouse.accepted = true; ctrl.toggleMute() }
          }
        }
      }

      // HORIZONTAL CONTENT
      Item {
        visible: !root.isVertical
        anchors.fill: parent

        Row {
          anchors.left: parent.left
          anchors.leftMargin: root.isCompact1x1 ? 6 : 10
          anchors.verticalCenter: root.isSwiss ? undefined : parent.verticalCenter
          anchors.top: root.isSwiss ? parent.top : undefined
          anchors.topMargin: root.isSwiss ? 5 : 0
          spacing: 6

          Rectangle {
            width: 24
            height: 24
            radius: 12
            anchors.verticalCenter: parent.verticalCenter
            color: hMuteMouse.containsMouse ? Style.surfaceHover : "transparent"
            z: 10

            Text {
              anchors.centerIn: parent
              text: volBox.volGlyph
              font.pixelSize: 15
              color: (ctrl.isMuted || volBox.isBoost) ? volBox.stateAccent : Style.textPrimary
            }

            MouseArea {
              id: hMuteMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: mouse => { mouse.accepted = true; ctrl.toggleMute() }
            }
          }

          Text {
            visible: volBox.width >= 135
            anchors.verticalCenter: parent.verticalCenter
            text: ctrl.isMuted ? "Sessiz" : (volBox.isBoost ? "Ses · Boost" : (volBox.width >= 185 ? "Ses Düzeyi" : "Ses"))
            font.family: Style.fontDisplay
            font.pixelSize: root.isSwiss ? 10 : 12
            font.weight: root.isSwiss ? Font.Bold : Font.Medium
            color: (ctrl.isMuted || volBox.isBoost) ? volBox.stateAccent : (root.isSwiss ? Style.textSecondary : Style.textPrimary)
          }
        }

        Text {
          anchors.right: parent.right
          anchors.rightMargin: root.isCompact1x1 ? 8 : 13
          anchors.verticalCenter: root.isSwiss ? undefined : parent.verticalCenter
          anchors.top: root.isSwiss ? parent.top : undefined
          anchors.topMargin: root.isSwiss ? 7 : 0
          text: ctrl.isMuted ? "0%" : `%${ctrl.volumeLevel}`
          font.family: Style.fontDisplay
          font.pixelSize: 11
          font.weight: Font.DemiBold
          color: (ctrl.isMuted || volBox.isBoost) ? volBox.stateAccent : Style.textSecondary
        }
      }

      MouseArea {
        anchors.fill: parent
        anchors.leftMargin: root.isVertical ? 0 : 34
        anchors.bottomMargin: root.isVertical ? 42 : 0
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        preventStealing: true
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor

        function applyPos(mouse) {
          let maxV = Math.max(100, Config.audioMaxVolume)
          if (root.isVertical) {
            let pct = (1.0 - (mouse.y / Math.max(1, height))) * maxV
            ctrl.setVolume(pct)
          } else {
            let pct = (mouse.x / Math.max(1, width)) * maxV
            ctrl.setVolume(pct)
          }
        }

        onPressed: mouse => {
          if (mouse.button === Qt.LeftButton) { ctrl.isDraggingVolume = true; applyPos(mouse) }
        }
        onPositionChanged: mouse => {
          if (pressed && (mouse.buttons & Qt.LeftButton)) applyPos(mouse)
        }
        onReleased: ctrl.isDraggingVolume = false
        onCanceled: ctrl.isDraggingVolume = false
        onClicked: mouse => {
          if (mouse.button === Qt.RightButton) ctrl.openView("AUDIO_MIXER")
        }
        onWheel: wheel => ctrl.setVolume(ctrl.volumeLevel + (wheel.angleDelta.y > 0 ? 5 : -5))
      }
    }
  }

  // =========================================================================
  // 6. FOCUS MODE
  // =========================================================================
  Loader {
    anchors.fill: parent
    active: root.widgetId === "focus"
    sourceComponent: Rectangle {
      readonly property bool activeState: !!Config.focusMode
      radius: root.effectiveRadius
      color: root.cardBg(activeState, Style.accent, focusM.containsMouse)
      border.color: root.cardBorder(activeState, Style.accent)
      border.width: 1
      Behavior on color { ColorAnimation { duration: 140 } }

      Rectangle {
        visible: root.isSwiss && activeState
        anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
        height: 2; color: Style.accent
      }

      Rectangle {
        visible: activeState && !root.isSwiss
        anchors.top: parent.top; anchors.topMargin: 8; anchors.right: parent.right; anchors.rightMargin: 8
        width: 5; height: 5; radius: 2.5; color: Style.accent
      }

      Row {
        visible: root.gridW >= 2 && root.gridH === 1
        anchors.centerIn: parent
        spacing: 8
        Text {
          anchors.verticalCenter: parent.verticalCenter
          text: activeState ? "󰈈" : "󰈉"
          font.pixelSize: 17
          color: activeState ? Style.accent : Style.textPrimary
        }
        Column {
          anchors.verticalCenter: parent.verticalCenter
          Text {
            text: "Odak Modu"
            font.family: Style.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold
            color: Style.textPrimary
          }
          Text {
            text: activeState ? "Açık" : "Kapalı"
            font.family: Style.fontText; font.pixelSize: 10
            color: activeState ? Style.accent : Style.textMuted
          }
        }
      }

      Column {
        visible: !(root.gridW >= 2 && root.gridH === 1)
        anchors.centerIn: parent
        spacing: 2
        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: activeState ? "󰈈" : "󰈉"
          font.pixelSize: 18
          color: activeState ? Style.accent : Style.textPrimary
        }
        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: "Odak"
          font.family: Style.fontDisplay; font.pixelSize: 10; font.weight: Font.DemiBold
          color: activeState ? Style.textPrimary : Style.textSecondary
        }
      }

      MouseArea {
        id: focusM
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: ctrl.toggleFocus()
      }
    }
  }

  // =========================================================================
  // 7. NOTIFICATIONS & DND
  // =========================================================================
  Loader {
    anchors.fill: parent
    active: root.widgetId === "notifications"
    sourceComponent: Rectangle {
      readonly property bool dnd: ctrl.isDnd
      radius: root.effectiveRadius
      color: root.cardBg(dnd, Style.accentRed, notifM.containsMouse)
      border.color: root.cardBorder(dnd, Style.accentRed)
      border.width: 1
      Behavior on color { ColorAnimation { duration: 140 } }

      Rectangle {
        visible: root.isSwiss && dnd
        anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
        height: 2; color: Style.accentRed
      }

      // Unread count badge
      Rectangle {
        visible: !dnd && ctrl.unreadNotifCount > 0
        anchors.top: parent.top; anchors.topMargin: 7; anchors.right: parent.right; anchors.rightMargin: 7
        width: Math.max(16, badgeTxt.implicitWidth + 8)
        height: 15
        radius: 7.5
        color: Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.25)
        Text {
          id: badgeTxt
          anchors.centerIn: parent
          text: ctrl.unreadNotifCount > 9 ? "9+" : `${ctrl.unreadNotifCount}`
          font.family: Style.fontDisplay; font.pixelSize: 9; font.weight: Font.Bold
          color: Style.accent
        }
      }

      Row {
        visible: root.gridW >= 2 && root.gridH === 1
        anchors.centerIn: parent
        spacing: 8
        Text {
          anchors.verticalCenter: parent.verticalCenter
          text: dnd ? "󰂛" : "󰂚"
          font.pixelSize: 17
          color: dnd ? Style.accentRed : Style.textPrimary
        }
        Column {
          anchors.verticalCenter: parent.verticalCenter
          Text {
            text: dnd ? "Sessizde" : "Bildirimler"
            font.family: Style.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold
            color: dnd ? Style.accentRed : Style.textPrimary
          }
          Text {
            text: dnd ? "DND Açık" : (ctrl.unreadNotifCount > 0 ? `${ctrl.unreadNotifCount} okunmamış` : `${ctrl.notifCount} kayıt`)
            font.family: Style.fontText; font.pixelSize: 10
            color: Style.textMuted
          }
        }
      }

      Column {
        visible: !(root.gridW >= 2 && root.gridH === 1)
        anchors.centerIn: parent
        spacing: 2
        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: dnd ? "󰂛" : "󰂚"
          font.pixelSize: 18
          color: dnd ? Style.accentRed : Style.textPrimary
        }
        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: dnd ? "Sessizde" : "Bildirim"
          font.family: Style.fontDisplay; font.pixelSize: 10; font.weight: Font.DemiBold
          color: dnd ? Style.accentRed : Style.textSecondary
        }
      }

      MouseArea {
        id: notifM
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
          if (mouse.button === Qt.RightButton) ctrl.toggleDnd()
          else ctrl.openView("NOTIFICATIONS")
        }
      }
    }
  }

  // =========================================================================
  // 8. THEME & WALLPAPER (Left: Gallery, Right: Next Wallpaper)
  // =========================================================================
  Loader {
    anchors.fill: parent
    active: root.widgetId === "theme"
    sourceComponent: Rectangle {
      radius: root.effectiveRadius
      color: root.cardBg(false, Style.accent, themeM.containsMouse)
      border.color: Style.borderSubtle
      border.width: 1
      Behavior on color { ColorAnimation { duration: 140 } }

      // Wide horizontal layout (w >= 2, h === 1)
      Row {
        visible: root.gridW >= 2 && root.gridH === 1
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 10
        spacing: 8

        Row {
          anchors.verticalCenter: parent.verticalCenter
          spacing: 3
          Rectangle { width: 7; height: 7; radius: 3.5; color: Style.accent }
          Rectangle { width: 7; height: 7; radius: 3.5; color: Style.accentGreen }
          Rectangle { width: 7; height: 7; radius: 3.5; color: Style.accentYellow }
          Rectangle { width: 7; height: 7; radius: 3.5; color: Style.accentMagenta }
        }

        Column {
          anchors.verticalCenter: parent.verticalCenter
          width: Math.max(20, parent.width - 72)
          Text {
            text: ctrl.activeThemeShortName
            font.family: Style.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold
            color: Style.textPrimary; elide: Text.ElideRight; width: parent.width
          }
          Text {
            text: "Sağ tık: WP"
            font.family: Style.fontText; font.pixelSize: 9
            color: Style.textMuted
          }
        }

        Text {
          anchors.verticalCenter: parent.verticalCenter
          text: "󰒟"
          font.pixelSize: 13
          color: Style.textSecondary
        }
      }

      // Square or Tall layout
      Column {
        visible: !(root.gridW >= 2 && root.gridH === 1)
        anchors.centerIn: parent
        width: parent.width - 10
        spacing: root.gridH >= 2 ? 6 : 3

        Row {
          anchors.horizontalCenter: parent.horizontalCenter
          spacing: 3
          Rectangle { width: 5; height: 5; radius: 2.5; color: Style.accent }
          Rectangle { width: 5; height: 5; radius: 2.5; color: Style.accentGreen }
          Rectangle { width: 5; height: 5; radius: 2.5; color: Style.accentYellow }
          Rectangle { width: 5; height: 5; radius: 2.5; color: Style.accentMagenta }
        }

        Text {
          visible: root.gridH >= 2
          anchors.horizontalCenter: parent.horizontalCenter
          text: "󰔎"
          font.pixelSize: 18
          color: Style.textPrimary
        }

        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          width: parent.width
          horizontalAlignment: Text.AlignHCenter
          text: ctrl.activeThemeShortName
          font.family: Style.fontDisplay; font.pixelSize: 10; font.weight: Font.DemiBold
          color: Style.textSecondary; elide: Text.ElideRight
        }

        Text {
          visible: root.gridH >= 2
          anchors.horizontalCenter: parent.horizontalCenter
          text: "Sağ tık: WP"
          font.family: Style.fontText; font.pixelSize: 9
          color: Style.textMuted
        }
      }

      MouseArea {
        id: themeM
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
          if (mouse.button === Qt.RightButton) ctrl.nextWallpaper()
          else ctrl.openView("THEMES")
        }
      }
    }
  }

  // =========================================================================
  // 9. CLIPBOARD
  // =========================================================================
  Loader {
    anchors.fill: parent
    active: root.widgetId === "clipboard"
    sourceComponent: Rectangle {
      radius: root.effectiveRadius
      color: root.cardBg(false, Style.accent, clipM.containsMouse)
      border.color: Style.borderSubtle
      border.width: 1
      Behavior on color { ColorAnimation { duration: 140 } }

      Column {
        anchors.centerIn: parent
        spacing: root.gridH >= 2 ? 5 : 2
        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: "󰅍"
          font.pixelSize: root.gridH >= 2 ? 20 : 17
          color: Style.textPrimary
        }
        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: "Pano"
          font.family: Style.fontDisplay; font.pixelSize: 10; font.weight: Font.DemiBold
          color: Style.textSecondary
        }
        Text {
          visible: root.gridH >= 2
          anchors.horizontalCenter: parent.horizontalCenter
          text: `${ctrl.clipboardCount} öğe`
          font.family: Style.fontText; font.pixelSize: 9
          color: Style.textMuted
        }
      }

      MouseArea {
        id: clipM
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: ctrl.openView("CLIPBOARD")
      }
    }
  }

  // =========================================================================
  // 10. MINI MEDIA PLAYER (MPRIS — Full-Bleed Blurred Art + Theme Gradient)
  // =========================================================================
  Loader {
    anchors.fill: parent
    active: root.widgetId === "media"
    sourceComponent: Item {
      id: mediaCardRoot
      readonly property bool hasArt: bgArtImg.status === Image.Ready && ctrl.mediaArtUrl.length > 0
      readonly property bool isTallMedia: root.gridH >= 2

      // Rounded Clipped Background Layer (Artwork + Theme-Harmonized Gradient Scrim)
      Item {
        anchors.fill: parent
        layer.enabled: root.effectiveRadius > 0
        layer.effect: OpacityMask {
          maskSource: Rectangle {
            width: mediaCardRoot.width
            height: mediaCardRoot.height
            radius: root.effectiveRadius
          }
        }

        // Base surface fallback
        Rectangle {
          anchors.fill: parent
          color: root.isSwiss ? "transparent" : Style.surface
        }

        // Subtle fallback theme gradient when no album art is available
        Rectangle {
          anchors.fill: parent
          visible: !mediaCardRoot.hasArt && !root.isSwiss
          gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, ctrl.hasMedia ? 0.22 : 0.08) }
            GradientStop { position: 0.55; color: Qt.rgba(Style.accentSecondary.r, Style.accentSecondary.g, Style.accentSecondary.b, ctrl.hasMedia ? 0.10 : 0.03) }
            GradientStop { position: 1.0; color: "transparent" }
          }
        }

        // Source Album Art Image (96x96 is visually identical under FastBlur radius 26, uses 7x less FBO RAM)
        Image {
          id: bgArtImg
          anchors.fill: parent
          source: ctrl.mediaArtUrl
          fillMode: Image.PreserveAspectCrop
          asynchronous: true
          cache: false
          smooth: true
          sourceSize.width: 96
          sourceSize.height: 96
          visible: false
        }

        // Full-Bleed Atmospheric Blurred Album Art Backdrop
        FastBlur {
          anchors.fill: parent
          source: bgArtImg
          radius: 26
          transparentBorder: false
          visible: mediaCardRoot.hasArt
          opacity: mediaM.containsMouse ? 0.92 : 0.82
          Behavior on opacity { NumberAnimation { duration: 180 } }
        }

        // Theme-Harmonized Dark Scrim Gradient (Guarantees Legibility + Palette Cohesion)
        Rectangle {
          anchors.fill: parent
          visible: mediaCardRoot.hasArt
          gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.72) }
            GradientStop { position: 0.52; color: Qt.rgba(0, 0, 0, 0.56) }
            GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.78) }
          }
        }

        // Active Theme Tint Wash Gradient over Artwork
        Rectangle {
          anchors.fill: parent
          visible: mediaCardRoot.hasArt
          gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.24) }
            GradientStop { position: 0.6; color: Qt.rgba(Style.accentSecondary.r, Style.accentSecondary.g, Style.accentSecondary.b, 0.12) }
            GradientStop { position: 1.0; color: Qt.rgba(Style.bgPrimary.r, Style.bgPrimary.g, Style.bgPrimary.b, 0.25) }
          }
        }

        // Bottom Accent Progress Line (1-row compact mode)
        Rectangle {
          visible: !mediaCardRoot.isTallMedia && ctrl.hasMedia && ctrl.mediaLength > 0
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.bottom: parent.bottom
          height: 2.5
          color: Qt.rgba(Style.textPrimary.r, Style.textPrimary.g, Style.textPrimary.b, 0.14)

          Rectangle {
            width: Math.round(parent.width * ctrl.mediaProgress)
            height: parent.height
            color: Style.accent
            Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutQuad } }
          }
        }
      }

      // Crisp Outer Rim Border
      Rectangle {
        anchors.fill: parent
        radius: root.effectiveRadius
        color: "transparent"
        border.color: mediaCardRoot.hasArt
          ? Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, mediaM.containsMouse ? 0.45 : 0.26)
          : Style.borderSubtle
        border.width: 1
        Behavior on border.color { ColorAnimation { duration: 150 } }
      }

      // ---------------------------------------------------------------------
      // MODE A: COMPACT 1-ROW LAYOUT (gridH === 1)
      // ---------------------------------------------------------------------
      Row {
        visible: !mediaCardRoot.isTallMedia
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        spacing: 10

        // Crisp Rounded Album Cover Thumbnail
        Item {
          id: compactThumb
          readonly property int thumbSize: Math.min(40, Math.max(28, parent.height - 12))
          width: thumbSize
          height: thumbSize
          anchors.verticalCenter: parent.verticalCenter

          Item {
            anchors.fill: parent
            layer.enabled: true
            layer.effect: OpacityMask {
              maskSource: Rectangle {
                width: compactThumb.width
                height: compactThumb.height
                radius: root.isPill ? (compactThumb.width / 2) : 9
              }
            }

            Rectangle {
              anchors.fill: parent
              color: Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.22)
              Text {
                anchors.centerIn: parent
                text: ctrl.mediaPlaying ? "󰎆" : "󰝛"
                font.pixelSize: Math.max(13, Math.round(parent.width * 0.45))
                color: ctrl.hasMedia ? Style.accent : Style.textMuted
              }
            }

            Image {
              anchors.fill: parent
              source: ctrl.mediaArtUrl
              fillMode: Image.PreserveAspectCrop
              asynchronous: true
              smooth: true
              sourceSize.width: 96
              sourceSize.height: 96
              visible: status === Image.Ready && source !== ""
            }
          }

          Rectangle {
            anchors.fill: parent
            radius: root.isPill ? (width / 2) : 9
            color: "transparent"
            border.color: Qt.rgba(255, 255, 255, 0.16)
            border.width: 1
          }
        }

        // Title + Artist
        Column {
          anchors.verticalCenter: parent.verticalCenter
          readonly property bool showPrevBtn: mediaCardRoot.width >= 245
          width: Math.max(30, parent.width - Math.min(40, Math.max(28, parent.height - 12)) - (showPrevBtn ? 104 : 78))
          spacing: 1
          Text {
            text: ctrl.mediaTitle
            font.family: Style.fontDisplay; font.pixelSize: 12; font.weight: Font.DemiBold
            color: "#ffffff"
            elide: Text.ElideRight; width: parent.width
          }
          Text {
            text: ctrl.mediaArtist
            font.family: Style.fontText; font.pixelSize: 10
            color: mediaCardRoot.hasArt ? Qt.rgba(1, 1, 1, 0.72) : Style.textSecondary
            elide: Text.ElideRight; width: parent.width
          }
        }

        // Controls (Prev / Play-Pause / Next)
        Row {
          anchors.verticalCenter: parent.verticalCenter
          spacing: 3
          z: 5

          Rectangle {
            visible: mediaCardRoot.width >= 245
            width: 24; height: 28; radius: 12
            color: prevBtnM.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : "transparent"
            Text {
              anchors.centerIn: parent
              text: "󰒮"
              font.pixelSize: 13
              color: mediaCardRoot.hasArt ? Qt.rgba(1, 1, 1, 0.84) : Style.textSecondary
            }
            MouseArea {
              id: prevBtnM
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: mouse => { mouse.accepted = true; ctrl.prevMediaTrack() }
            }
          }

          Rectangle {
            width: 28; height: 28; radius: 14
            color: playBtnM.containsMouse
              ? Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.90)
              : (mediaCardRoot.hasArt ? Qt.rgba(1, 1, 1, 0.18) : Style.surfaceVariant)
            border.color: mediaCardRoot.hasArt ? Qt.rgba(1, 1, 1, 0.18) : "transparent"
            border.width: 1
            Behavior on color { ColorAnimation { duration: 120 } }

            Text {
              anchors.centerIn: parent
              text: ctrl.mediaPlaying ? "󰏤" : "󰐊"
              font.pixelSize: 13
              color: playBtnM.containsMouse ? "#000000" : "#ffffff"
            }
            MouseArea {
              id: playBtnM
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: mouse => { mouse.accepted = true; ctrl.toggleMediaPlay() }
            }
          }

          Rectangle {
            width: 24; height: 28; radius: 12
            color: nextBtnM.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : "transparent"
            Text {
              anchors.centerIn: parent
              text: "󰒭"
              font.pixelSize: 13
              color: mediaCardRoot.hasArt ? Qt.rgba(1, 1, 1, 0.84) : Style.textSecondary
            }
            MouseArea {
              id: nextBtnM
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: mouse => { mouse.accepted = true; ctrl.nextMediaTrack() }
            }
          }
        }
      }

      // ---------------------------------------------------------------------
      // MODE B: RICH 2-ROW LAYOUT (gridH >= 2)
      // ---------------------------------------------------------------------
      ColumnLayout {
        visible: mediaCardRoot.isTallMedia
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        RowLayout {
          Layout.fillWidth: true
          spacing: 10

          // Larger Crisp Cover Thumbnail
          Item {
            Layout.preferredWidth: 46
            Layout.preferredHeight: 46

            Item {
              anchors.fill: parent
              layer.enabled: true
              layer.effect: OpacityMask {
                maskSource: Rectangle { width: 46; height: 46; radius: root.isPill ? 23 : 10 }
              }

              Rectangle {
                anchors.fill: parent
                color: Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.22)
                Text {
                  anchors.centerIn: parent
                  text: ctrl.mediaPlaying ? "󰎆" : "󰝛"
                  font.pixelSize: 20
                  color: ctrl.hasMedia ? Style.accent : Style.textMuted
                }
              }

              Image {
                anchors.fill: parent
                source: ctrl.mediaArtUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                smooth: true
                sourceSize.width: 128
                sourceSize.height: 128
                visible: status === Image.Ready && source !== ""
              }
            }

            Rectangle {
              anchors.fill: parent
              radius: root.isPill ? 23 : 10
              color: "transparent"
              border.color: Qt.rgba(255, 255, 255, 0.18)
              border.width: 1
            }
          }

          ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Text {
              text: ctrl.mediaTitle
              font.family: Style.fontDisplay; font.pixelSize: 13; font.weight: Font.Bold
              color: "#ffffff"; elide: Text.ElideRight; Layout.fillWidth: true
            }
            Text {
              text: ctrl.mediaArtist
              font.family: Style.fontText; font.pixelSize: 11
              color: mediaCardRoot.hasArt ? Qt.rgba(1, 1, 1, 0.74) : Style.textSecondary
              elide: Text.ElideRight; Layout.fillWidth: true
            }
          }
        }

        // Progress Bar
        Rectangle {
          Layout.fillWidth: true
          implicitHeight: 3.5
          radius: 1.75
          color: Qt.rgba(1, 1, 1, 0.16)
          visible: ctrl.hasMedia && ctrl.mediaLength > 0

          Rectangle {
            width: Math.round(parent.width * ctrl.mediaProgress)
            height: parent.height
            radius: 1.75
            color: Style.accent
            Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutQuad } }
          }
        }

        // Centered Playback Controls
        Row {
          Layout.alignment: Qt.AlignHCenter
          spacing: 14
          z: 5

          Rectangle {
            width: 30; height: 30; radius: 15
            anchors.verticalCenter: parent.verticalCenter
            color: tPrevM.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : "transparent"
            Text { anchors.centerIn: parent; text: "󰒮"; font.pixelSize: 15; color: "#ffffff" }
            MouseArea {
              id: tPrevM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
              onClicked: mouse => { mouse.accepted = true; ctrl.prevMediaTrack() }
            }
          }

          Rectangle {
            width: 34; height: 34; radius: 17
            anchors.verticalCenter: parent.verticalCenter
            color: tPlayM.containsMouse ? Style.accentHover : Style.accent
            Text { anchors.centerIn: parent; text: ctrl.mediaPlaying ? "󰏤" : "󰐊"; font.pixelSize: 16; color: "#000000" }
            MouseArea {
              id: tPlayM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
              onClicked: mouse => { mouse.accepted = true; ctrl.toggleMediaPlay() }
            }
          }

          Rectangle {
            width: 30; height: 30; radius: 15
            anchors.verticalCenter: parent.verticalCenter
            color: tNextM.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : "transparent"
            Text { anchors.centerIn: parent; text: "󰒭"; font.pixelSize: 15; color: "#ffffff" }
            MouseArea {
              id: tNextM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
              onClicked: mouse => { mouse.accepted = true; ctrl.nextMediaTrack() }
            }
          }
        }
      }

      MouseArea {
        id: mediaM
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: ctrl.toggleMediaPlay()
      }
    }
  }

  // =========================================================================
  // 11. SYSTEM TELEMETRY (Horizontal Bar / Vertical Tower / Radial Arcs)
  // =========================================================================
  Loader {
    anchors.fill: parent
    active: root.widgetId === "telemetry"
    sourceComponent: Rectangle {
      id: telBox
      readonly property bool pinned: !!Config.showPinnedSystemMetrics
      readonly property bool isTower: root.gridH >= 2 && root.gridW <= 2
      readonly property bool isRadial: !isTower && (root.isPill || root.gridH >= 2) && width >= 200 && height >= 56

      radius: root.effectiveRadius
      color: root.cardBg(pinned, Style.accent, telM.containsMouse)
      border.color: root.cardBorder(pinned, Style.accent)
      border.width: 1
      clip: true
      Behavior on color { ColorAnimation { duration: 140 } }

      // MODE A: VERTICAL TELEMETRY TOWER (h >= 2 && w <= 2)
      Column {
        visible: telBox.isTower
        anchors.fill: parent
        anchors.margins: 10
        spacing: 8

        Row {
          width: parent.width
          Text {
            text: "SİSTEM"
            font.family: Style.fontDisplay; font.pixelSize: 10; font.weight: Font.Bold
            color: Style.textMuted
            width: parent.width - 42
          }
          Text {
            text: telBox.pinned ? "󰐃 Sabit" : "󰐄"
            font.family: Style.fontDisplay; font.pixelSize: 10; font.weight: Font.DemiBold
            color: telBox.pinned ? Style.accent : Style.textMuted
          }
        }

        // CPU
        Column {
          width: parent.width; spacing: 3
          Row {
            width: parent.width
            Text { text: "CPU"; font.family: Style.fontDisplay; font.pixelSize: 10; color: Style.textSecondary; width: 32 }
            Text {
              text: `${ctrl.cpuPercent}%${ctrl.cpuTemp > 0 ? " · " + ctrl.cpuTemp + "°" : ""}`
              font.family: Style.fontDisplay; font.pixelSize: 10; font.weight: Font.DemiBold; color: Style.textPrimary
              width: parent.width - 32; horizontalAlignment: Text.AlignRight
            }
          }
          Rectangle {
            width: parent.width; height: 4; radius: 2; color: Style.surfaceVariant
            Rectangle { width: Math.max(4, parent.width * Math.min(1, ctrl.cpuPercent / 100.0)); height: 4; radius: 2; color: Style.accent }
          }
        }

        // RAM
        Column {
          width: parent.width; spacing: 3
          Row {
            width: parent.width
            Text { text: "RAM"; font.family: Style.fontDisplay; font.pixelSize: 10; color: Style.textSecondary; width: 32 }
            Text {
              text: `${ctrl.ramPercent}%`
              font.family: Style.fontDisplay; font.pixelSize: 10; font.weight: Font.DemiBold; color: Style.textPrimary
              width: parent.width - 32; horizontalAlignment: Text.AlignRight
            }
          }
          Rectangle {
            width: parent.width; height: 4; radius: 2; color: Style.surfaceVariant
            Rectangle { width: Math.max(4, parent.width * Math.min(1, ctrl.ramPercent / 100.0)); height: 4; radius: 2; color: Style.accentGreen }
          }
        }

        // GPU
        Column {
          width: parent.width; spacing: 3
          Row {
            width: parent.width
            Text { text: "GPU"; font.family: Style.fontDisplay; font.pixelSize: 10; color: Style.textSecondary; width: 32 }
            Text {
              text: `${ctrl.gpuPercent}%`
              font.family: Style.fontDisplay; font.pixelSize: 10; font.weight: Font.DemiBold; color: Style.textPrimary
              width: parent.width - 32; horizontalAlignment: Text.AlignRight
            }
          }
          Rectangle {
            width: parent.width; height: 4; radius: 2; color: Style.surfaceVariant
            Rectangle { width: Math.max(4, parent.width * Math.min(1, ctrl.gpuPercent / 100.0)); height: 4; radius: 2; color: Style.accentMagenta }
          }
        }

        // Network
        Row {
          width: parent.width
          Text { text: "AĞ"; font.family: Style.fontDisplay; font.pixelSize: 10; color: Style.textMuted; width: 24 }
          Text {
            text: ctrl.netSpeedText
            font.family: Style.fontDisplay; font.pixelSize: 10; font.weight: Font.DemiBold; color: Style.accent
            width: parent.width - 24; horizontalAlignment: Text.AlignRight; elide: Text.ElideRight
          }
        }
      }

      // MODE B: RADIAL ARCS (Liquid Pill or 2-row wide card)
      Row {
        visible: telBox.isRadial
        anchors.centerIn: parent
        spacing: 12

        Repeater {
          model: [
            { label: "CPU", val: ctrl.cpuPercent, col: Style.accent },
            { label: "RAM", val: ctrl.ramPercent, col: Style.accentGreen },
            { label: "GPU", val: ctrl.gpuPercent, col: Style.accentMagenta }
          ]
          delegate: Item {
            required property var modelData
            width: 44
            height: 44

            Canvas {
              id: arcCanvas
              anchors.fill: parent
              property int pct: modelData.val
              property color strokeCol: modelData.col
              onPctChanged: requestPaint()
              onStrokeColChanged: requestPaint()
              onPaint: {
                var ctx = getContext("2d")
                ctx.reset()
                var cx = width / 2, cy = height / 2, r = 18
                ctx.lineWidth = 3.5
                ctx.strokeStyle = Qt.rgba(Style.textPrimary.r, Style.textPrimary.g, Style.textPrimary.b, 0.12)
                ctx.beginPath()
                ctx.arc(cx, cy, r, 0, Math.PI * 2)
                ctx.stroke()
                ctx.strokeStyle = strokeCol
                ctx.lineCap = "round"
                ctx.beginPath()
                var start = -Math.PI / 2
                var sweep = Math.max(0.15, (Math.min(100, pct) / 100.0) * Math.PI * 2)
                ctx.arc(cx, cy, r, start, start + sweep)
                ctx.stroke()
              }
            }

            Column {
              anchors.centerIn: parent
              spacing: -1
              Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: `${modelData.val}%`
                font.family: Style.fontDisplay; font.pixelSize: 10; font.weight: Font.Bold; color: Style.textPrimary
              }
              Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: modelData.label
                font.family: Style.fontText; font.pixelSize: 8; color: Style.textMuted
              }
            }
          }
        }

        Column {
          visible: telBox.width >= 235
          anchors.verticalCenter: parent.verticalCenter
          spacing: 1
          Text {
            text: telBox.pinned ? "󰐃 Sabit" : "Ağ"
            font.family: Style.fontDisplay; font.pixelSize: 9; font.weight: Font.DemiBold
            color: telBox.pinned ? Style.accent : Style.textMuted
          }
          Text {
            text: ctrl.netSpeedText
            font.family: Style.fontDisplay; font.pixelSize: 11; font.weight: Font.Bold
            color: Style.accent
          }
        }
      }

      // MODE C: HORIZONTAL COMPACT STRIP
      Row {
        visible: !telBox.isTower && !telBox.isRadial
        anchors.centerIn: parent
        spacing: 6

        Text {
          visible: telBox.pinned
          text: "󰐃"
          font.pixelSize: 10
          color: Style.accent
          anchors.verticalCenter: parent.verticalCenter
        }
        Text {
          text: `CPU ${ctrl.cpuPercent}%${ctrl.cpuTemp > 0 && telBox.width >= 210 ? " " + ctrl.cpuTemp + "°" : ""}`
          font.family: Style.fontDisplay; font.pixelSize: 10; font.weight: Font.Medium
          color: telBox.pinned ? Style.textPrimary : Style.textSecondary
          anchors.verticalCenter: parent.verticalCenter
        }
        Text { text: "·"; font.pixelSize: 10; color: Style.textMuted; anchors.verticalCenter: parent.verticalCenter }
        Text {
          text: `RAM ${ctrl.ramPercent}%`
          font.family: Style.fontDisplay; font.pixelSize: 10; font.weight: Font.Medium
          color: telBox.pinned ? Style.textPrimary : Style.textSecondary
          anchors.verticalCenter: parent.verticalCenter
        }
        Text { visible: telBox.width >= 185; text: "·"; font.pixelSize: 10; color: Style.textMuted; anchors.verticalCenter: parent.verticalCenter }
        Text {
          visible: telBox.width >= 185
          text: `GPU ${ctrl.gpuPercent}%`
          font.family: Style.fontDisplay; font.pixelSize: 10; font.weight: Font.Medium
          color: telBox.pinned ? Style.textPrimary : Style.textSecondary
          anchors.verticalCenter: parent.verticalCenter
        }
        Text { visible: telBox.width >= 240; text: "·"; font.pixelSize: 10; color: Style.textMuted; anchors.verticalCenter: parent.verticalCenter }
        Text {
          visible: telBox.width >= 240
          text: ctrl.netSpeedText
          font.family: Style.fontDisplay; font.pixelSize: 10; font.weight: Font.DemiBold
          color: telBox.pinned ? Style.accent : Style.textMuted
          anchors.verticalCenter: parent.verticalCenter
        }
      }

      MouseArea {
        id: telM
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: ctrl.togglePinnedMetrics()
      }
    }
  }

  // =========================================================================
  // 12. MICROPHONE (1x1 Mute Toggle OR Horizontal/Vertical Input Gain Slider)
  // =========================================================================
  Loader {
    anchors.fill: parent
    active: root.widgetId === "mic"
    sourceComponent: Rectangle {
      id: micBox
      readonly property bool muted: ctrl.isMicMuted
      readonly property real ratio: muted ? 0 : Math.max(0, Math.min(1, ctrl.micLevel / 100.0))
      readonly property color stateCol: muted ? Style.accentRed : Style.accentGreen
      readonly property string micGlyph: muted ? "󰍭" : "󰍬"
      readonly property bool isSliderMode: !root.isCompact1x1

      radius: root.effectiveRadius
      color: root.isCompact1x1
        ? root.cardBg(muted, Style.accentRed, micToggleM.containsMouse)
        : (root.isSwiss ? "transparent" : Style.surface)
      border.color: muted ? Qt.rgba(Style.accentRed.r, Style.accentRed.g, Style.accentRed.b, 0.38) : Style.borderSubtle
      border.width: 1
      clip: true
      Behavior on color { ColorAnimation { duration: 140 } }

      // Vertical Slider Fill (h > w)
      Rectangle {
        visible: micBox.isSliderMode && root.isVertical
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        height: Math.round(parent.height * micBox.ratio)
        color: Qt.rgba(micBox.stateCol.r, micBox.stateCol.g, micBox.stateCol.b, 0.24)
        Behavior on height { enabled: !ctrl.isDraggingMic; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
      }

      // Horizontal Slider Fill (w >= h && !swiss)
      Rectangle {
        visible: micBox.isSliderMode && !root.isVertical && !root.isSwiss
        anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.left: parent.left
        width: Math.round(parent.width * micBox.ratio)
        radius: root.effectiveRadius
        color: Qt.rgba(micBox.stateCol.r, micBox.stateCol.g, micBox.stateCol.b, 0.22)
        Behavior on width { enabled: !ctrl.isDraggingMic; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
      }

      // Swiss Track (horizontal swiss mode)
      Item {
        visible: micBox.isSliderMode && !root.isVertical && root.isSwiss
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        anchors.leftMargin: 12; anchors.rightMargin: 12; anchors.bottomMargin: 10
        height: 12
        Rectangle {
          anchors.verticalCenter: parent.verticalCenter
          width: parent.width; height: 4; radius: 2
          color: Qt.rgba(Style.textPrimary.r, Style.textPrimary.g, Style.textPrimary.b, 0.12)
        }
        Rectangle {
          anchors.verticalCenter: parent.verticalCenter
          width: Math.round(parent.width * micBox.ratio); height: 4; radius: 2
          color: micBox.stateCol
        }
      }

      // 1x1 Compact Toggle Content
      Column {
        visible: root.isCompact1x1
        anchors.centerIn: parent
        spacing: 2
        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: micBox.micGlyph
          font.pixelSize: 18
          color: micBox.muted ? Style.accentRed : Style.textPrimary
        }
        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: micBox.muted ? "Kapalı" : "Mikrofon"
          font.family: Style.fontDisplay; font.pixelSize: 9; font.weight: Font.DemiBold
          color: micBox.muted ? Style.accentRed : Style.textSecondary
        }
      }

      // Vertical Slider Content
      Item {
        visible: micBox.isSliderMode && root.isVertical
        anchors.fill: parent
        Text {
          anchors.top: parent.top; anchors.topMargin: 10; anchors.horizontalCenter: parent.horizontalCenter
          text: micBox.muted ? "0%" : `%${ctrl.micLevel}`
          font.family: Style.fontDisplay; font.pixelSize: 11; font.weight: Font.Bold
          color: micBox.muted ? Style.accentRed : Style.textPrimary
        }
        Rectangle {
          anchors.bottom: parent.bottom; anchors.bottomMargin: 8; anchors.horizontalCenter: parent.horizontalCenter
          width: 34; height: 34; radius: 17; z: 10
          color: vMicMuteM.containsMouse ? Style.surfaceHover : "transparent"
          Column {
            anchors.centerIn: parent; spacing: 1
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: micBox.micGlyph; font.pixelSize: 17; color: micBox.muted ? Style.accentRed : Style.textPrimary }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: micBox.muted ? "Sessiz" : "Mic"; font.family: Style.fontDisplay; font.pixelSize: 9; font.weight: Font.DemiBold; color: micBox.muted ? Style.accentRed : Style.textSecondary }
          }
          MouseArea {
            id: vMicMuteM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: mouse => { mouse.accepted = true; ctrl.toggleMicMute() }
          }
        }
      }

      // Horizontal Slider Content
      Item {
        visible: micBox.isSliderMode && !root.isVertical
        anchors.fill: parent
        Row {
          anchors.left: parent.left; anchors.leftMargin: 10
          anchors.verticalCenter: root.isSwiss ? undefined : parent.verticalCenter
          anchors.top: root.isSwiss ? parent.top : undefined
          anchors.topMargin: root.isSwiss ? 5 : 0
          spacing: 6
          Rectangle {
            width: 24; height: 24; radius: 12; z: 10
            anchors.verticalCenter: parent.verticalCenter
            color: hMicMuteM.containsMouse ? Style.surfaceHover : "transparent"
            Text { anchors.centerIn: parent; text: micBox.micGlyph; font.pixelSize: 15; color: micBox.muted ? Style.accentRed : Style.textPrimary }
            MouseArea {
              id: hMicMuteM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
              onClicked: mouse => { mouse.accepted = true; ctrl.toggleMicMute() }
            }
          }
          Text {
            visible: micBox.width >= 130
            anchors.verticalCenter: parent.verticalCenter
            text: micBox.muted ? "Mikrofon Sessiz" : "Mikrofon"
            font.family: Style.fontDisplay; font.pixelSize: root.isSwiss ? 10 : 12; font.weight: Font.Medium
            color: micBox.muted ? Style.accentRed : Style.textPrimary
          }
        }
        Text {
          anchors.right: parent.right; anchors.rightMargin: 12
          anchors.verticalCenter: root.isSwiss ? undefined : parent.verticalCenter
          anchors.top: root.isSwiss ? parent.top : undefined
          anchors.topMargin: root.isSwiss ? 7 : 0
          text: micBox.muted ? "0%" : `%${ctrl.micLevel}`
          font.family: Style.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold
          color: micBox.muted ? Style.accentRed : Style.textSecondary
        }
      }

      // 1x1 Click Toggle
      MouseArea {
        id: micToggleM
        visible: root.isCompact1x1
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: ctrl.toggleMicMute()
        onWheel: wheel => ctrl.setMicVolume(ctrl.micLevel + (wheel.angleDelta.y > 0 ? 5 : -5))
      }

      // Slider Drag Area
      MouseArea {
        visible: micBox.isSliderMode
        anchors.fill: parent
        anchors.leftMargin: root.isVertical ? 0 : 34
        anchors.bottomMargin: root.isVertical ? 42 : 0
        preventStealing: true
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        function applyPos(mouse) {
          if (root.isVertical) ctrl.setMicVolume((1.0 - (mouse.y / Math.max(1, height))) * 100.0)
          else ctrl.setMicVolume((mouse.x / Math.max(1, width)) * 100.0)
        }
        onPressed: mouse => { ctrl.isDraggingMic = true; applyPos(mouse) }
        onPositionChanged: mouse => { if (pressed) applyPos(mouse) }
        onReleased: ctrl.isDraggingMic = false
        onCanceled: ctrl.isDraggingMic = false
        onWheel: wheel => ctrl.setMicVolume(ctrl.micLevel + (wheel.angleDelta.y > 0 ? 5 : -5))
      }
    }
  }

  // =========================================================================
  // 12B. NIGHT LIGHT (hyprsunset — 1x1 Toggle OR Horizontal/Vertical 2000K-6500K Slider)
  // =========================================================================
  Loader {
    anchors.fill: parent
    active: root.widgetId === "night_light"
    sourceComponent: Rectangle {
      id: nlBox
      readonly property bool activeOn: ctrl.nightLightEnabled
      readonly property int kelvin: ctrl.nightLightTemp
      // Warmth ratio: 6500K (cool daylight) -> 0.0, 2000K (warmest amber) -> 1.0
      readonly property real warmthRatio: activeOn ? Math.max(0.05, Math.min(1.0, (6500.0 - kelvin) / 4500.0)) : 0.0
      readonly property bool isSliderMode: !root.isCompact1x1

      radius: root.effectiveRadius
      color: root.isCompact1x1
        ? root.cardBg(activeOn, Style.accentOrange, nlToggleM.containsMouse)
        : (root.isSwiss ? "transparent" : Style.surface)
      border.color: activeOn ? Qt.rgba(Style.accentOrange.r, Style.accentOrange.g, Style.accentOrange.b, 0.38) : Style.borderSubtle
      border.width: 1
      clip: true
      Behavior on color { ColorAnimation { duration: 140 } }

      // Swiss active top accent rule
      Rectangle {
        visible: root.isSwiss && nlBox.activeOn
        anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
        height: 2; color: Style.accentOrange
      }

      // Vertical Pillar Fill (h > w)
      Rectangle {
        visible: nlBox.isSliderMode && root.isVertical
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        height: Math.round(parent.height * nlBox.warmthRatio)
        color: Qt.rgba(Style.accentOrange.r, Style.accentOrange.g, Style.accentOrange.b, 0.28)
        Behavior on height { enabled: !ctrl.isDraggingNightLight; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        Rectangle {
          anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
          height: 1.5; color: Qt.rgba(Style.accentOrange.r, Style.accentOrange.g, Style.accentOrange.b, 0.72)
        }
      }

      // Horizontal Capsule Fill (w >= h && !swiss)
      Rectangle {
        visible: nlBox.isSliderMode && !root.isVertical && !root.isSwiss
        anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.left: parent.left
        width: Math.round(parent.width * nlBox.warmthRatio)
        radius: root.effectiveRadius
        color: Qt.rgba(Style.accentOrange.r, Style.accentOrange.g, Style.accentOrange.b, 0.25)
        Behavior on width { enabled: !ctrl.isDraggingNightLight; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
      }

      // Swiss Precision Track (horizontal swiss mode)
      Item {
        visible: nlBox.isSliderMode && !root.isVertical && root.isSwiss
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        anchors.leftMargin: 12; anchors.rightMargin: 12; anchors.bottomMargin: 10
        height: 12
        Rectangle {
          anchors.verticalCenter: parent.verticalCenter
          width: parent.width; height: 4; radius: 2
          color: Qt.rgba(Style.textPrimary.r, Style.textPrimary.g, Style.textPrimary.b, 0.12)
        }
        Rectangle {
          anchors.verticalCenter: parent.verticalCenter
          width: Math.round(parent.width * nlBox.warmthRatio); height: 4; radius: 2
          color: Style.accentOrange
          Behavior on width { enabled: !ctrl.isDraggingNightLight; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
        }
      }

      // 1x1 Compact Toggle Content
      Column {
        visible: root.isCompact1x1
        anchors.centerIn: parent
        spacing: 2
        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: nlBox.activeOn ? "󰖔" : "󰌵"
          font.pixelSize: 18
          color: nlBox.activeOn ? Style.accentOrange : Style.textPrimary
        }
        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: nlBox.activeOn ? `${nlBox.kelvin}K` : "Gece Işığı"
          font.family: Style.fontDisplay; font.pixelSize: 9; font.weight: Font.DemiBold
          color: nlBox.activeOn ? Style.accentOrange : Style.textSecondary
        }
      }

      // Vertical Slider Content
      Item {
        visible: nlBox.isSliderMode && root.isVertical
        anchors.fill: parent
        Text {
          anchors.top: parent.top; anchors.topMargin: 10; anchors.horizontalCenter: parent.horizontalCenter
          text: nlBox.activeOn ? `${nlBox.kelvin}K` : "Kapalı"
          font.family: Style.fontDisplay; font.pixelSize: 10; font.weight: Font.Bold
          color: nlBox.activeOn ? Style.accentOrange : Style.textMuted
        }
        Rectangle {
          anchors.bottom: parent.bottom; anchors.bottomMargin: 8; anchors.horizontalCenter: parent.horizontalCenter
          width: 34; height: 34; radius: 17; z: 10
          color: vNlToggleM.containsMouse ? Style.surfaceHover : "transparent"
          Column {
            anchors.centerIn: parent; spacing: 1
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: nlBox.activeOn ? "󰖔" : "󰌵"; font.pixelSize: 17; color: nlBox.activeOn ? Style.accentOrange : Style.textPrimary }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Gece"; font.family: Style.fontDisplay; font.pixelSize: 9; font.weight: Font.DemiBold; color: nlBox.activeOn ? Style.accentOrange : Style.textSecondary }
          }
          MouseArea {
            id: vNlToggleM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: mouse => { mouse.accepted = true; ctrl.toggleNightLight() }
          }
        }
      }

      // Horizontal Slider Content
      Item {
        visible: nlBox.isSliderMode && !root.isVertical
        anchors.fill: parent
        Row {
          anchors.left: parent.left; anchors.leftMargin: 10
          anchors.verticalCenter: root.isSwiss ? undefined : parent.verticalCenter
          anchors.top: root.isSwiss ? parent.top : undefined
          anchors.topMargin: root.isSwiss ? 5 : 0
          spacing: 6
          Rectangle {
            width: 24; height: 24; radius: 12; z: 10
            anchors.verticalCenter: parent.verticalCenter
            color: hNlToggleM.containsMouse ? Style.surfaceHover : "transparent"
            Text { anchors.centerIn: parent; text: nlBox.activeOn ? "󰖔" : "󰌵"; font.pixelSize: 15; color: nlBox.activeOn ? Style.accentOrange : Style.textPrimary }
            MouseArea {
              id: hNlToggleM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
              onClicked: mouse => { mouse.accepted = true; ctrl.toggleNightLight() }
            }
          }
          Text {
            visible: nlBox.width >= 130
            anchors.verticalCenter: parent.verticalCenter
            text: "Gece Işığı"
            font.family: Style.fontDisplay; font.pixelSize: root.isSwiss ? 10 : 12; font.weight: Font.Medium
            color: nlBox.activeOn ? Style.accentOrange : Style.textPrimary
          }
        }
        Text {
          anchors.right: parent.right; anchors.rightMargin: 12
          anchors.verticalCenter: root.isSwiss ? undefined : parent.verticalCenter
          anchors.top: root.isSwiss ? parent.top : undefined
          anchors.topMargin: root.isSwiss ? 7 : 0
          text: nlBox.activeOn ? `${nlBox.kelvin}K` : "Kapalı"
          font.family: Style.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold
          color: nlBox.activeOn ? Style.accentOrange : Style.textMuted
        }
      }

      // 1x1 Click Toggle + Wheel Temperature Adjust
      MouseArea {
        id: nlToggleM
        visible: root.isCompact1x1
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: ctrl.toggleNightLight()
        onWheel: wheel => {
          // Scroll up -> warmer (lower K), scroll down -> cooler (higher K)
          let delta = wheel.angleDelta.y > 0 ? -200 : 200
          ctrl.setNightLightTemp(ctrl.nightLightTemp + delta)
        }
      }

      // Slider Drag Area (Right/Up = warmer amber, Left/Down = cooler)
      MouseArea {
        visible: nlBox.isSliderMode
        anchors.fill: parent
        anchors.leftMargin: root.isVertical ? 0 : 34
        anchors.bottomMargin: root.isVertical ? 42 : 0
        preventStealing: true
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        function applyPos(mouse) {
          let ratio = root.isVertical
            ? (1.0 - (mouse.y / Math.max(1, height)))
            : (mouse.x / Math.max(1, width))
          ratio = Math.max(0.0, Math.min(1.0, ratio))
          let targetK = Math.round(6500.0 - ratio * 4500.0)
          ctrl.setNightLightTemp(targetK)
        }
        onPressed: mouse => { ctrl.isDraggingNightLight = true; applyPos(mouse) }
        onPositionChanged: mouse => { if (pressed) applyPos(mouse) }
        onReleased: ctrl.isDraggingNightLight = false
        onCanceled: ctrl.isDraggingNightLight = false
        onWheel: wheel => {
          let delta = wheel.angleDelta.y > 0 ? -200 : 200
          ctrl.setNightLightTemp(ctrl.nightLightTemp + delta)
        }
      }
    }
  }

  // =========================================================================
  // 13. UNIFIED CAPTURE SUITE (Screenshot + OCR + Screen Recording in 1 Widget)
  // =========================================================================
  Loader {
    anchors.fill: parent
    active: root.widgetId === "capture_suite"
    sourceComponent: Rectangle {
      id: suiteBox
      radius: root.effectiveRadius
      color: root.isSwiss ? "transparent" : Style.surface
      border.color: ctrl.isRecording ? Qt.rgba(Style.accentRed.r, Style.accentRed.g, Style.accentRed.b, 0.42) : Style.borderSubtle
      border.width: 1
      clip: true

      RowLayout {
        anchors.fill: parent
        anchors.margins: root.isSwiss ? 0 : 5
        spacing: root.isSwiss ? 0 : 5

        // Segment 1: Screenshot
        Rectangle {
          Layout.fillWidth: true
          Layout.fillHeight: true
          radius: root.isSwiss ? 0 : Math.max(8, root.effectiveRadius - 5)
          color: ssSegM.containsMouse ? Style.surfaceHover : (root.isSwiss ? "transparent" : Qt.rgba(Style.textPrimary.r, Style.textPrimary.g, Style.textPrimary.b, 0.04))
          Behavior on color { ColorAnimation { duration: 130 } }

          Column {
            anchors.centerIn: parent
            spacing: 2
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "󰹑"; font.pixelSize: 16; color: Style.textPrimary }
            Text {
              visible: parent.parent.width >= 48 && parent.parent.height >= 40
              anchors.horizontalCenter: parent.horizontalCenter
              text: "SS"
              font.family: Style.fontDisplay; font.pixelSize: 9; font.weight: Font.DemiBold; color: Style.textSecondary
            }
          }

          MouseArea {
            id: ssSegM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: ctrl.openCapture("SS")
          }
        }

        Rectangle { visible: root.isSwiss; Layout.preferredWidth: 1; Layout.fillHeight: true; color: Style.borderSubtle }

        // Segment 2: OCR
        Rectangle {
          Layout.fillWidth: true
          Layout.fillHeight: true
          radius: root.isSwiss ? 0 : Math.max(8, root.effectiveRadius - 5)
          color: ocrSegM.containsMouse ? Style.surfaceHover : (root.isSwiss ? "transparent" : Qt.rgba(Style.textPrimary.r, Style.textPrimary.g, Style.textPrimary.b, 0.04))
          Behavior on color { ColorAnimation { duration: 130 } }

          Column {
            anchors.centerIn: parent
            spacing: 2
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "󰍉"; font.pixelSize: 16; color: Style.accent }
            Text {
              visible: parent.parent.width >= 48 && parent.parent.height >= 40
              anchors.horizontalCenter: parent.horizontalCenter
              text: "OCR"
              font.family: Style.fontDisplay; font.pixelSize: 9; font.weight: Font.DemiBold; color: Style.textSecondary
            }
          }

          MouseArea {
            id: ocrSegM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: ctrl.openCapture("OCR")
          }
        }

        Rectangle { visible: root.isSwiss; Layout.preferredWidth: 1; Layout.fillHeight: true; color: Style.borderSubtle }

        // Segment 3: Screen Recording (Live pulsing state)
        Rectangle {
          Layout.fillWidth: true
          Layout.fillHeight: true
          radius: root.isSwiss ? 0 : Math.max(8, root.effectiveRadius - 5)
          color: ctrl.isRecording
            ? Qt.rgba(Style.accentRed.r, Style.accentRed.g, Style.accentRed.b, recSegM.containsMouse ? 0.34 : 0.24)
            : (recSegM.containsMouse ? Style.surfaceHover : (root.isSwiss ? "transparent" : Qt.rgba(Style.textPrimary.r, Style.textPrimary.g, Style.textPrimary.b, 0.04)))
          Behavior on color { ColorAnimation { duration: 130 } }

          Column {
            anchors.centerIn: parent
            spacing: 2
            Row {
              anchors.horizontalCenter: parent.horizontalCenter
              spacing: 4
              Rectangle {
                visible: ctrl.isRecording
                width: 7; height: 7; radius: 3.5; color: Style.accentRed
                anchors.verticalCenter: parent.verticalCenter
                SequentialAnimation on opacity {
                  running: ctrl.isRecording && root.visible
                  loops: Animation.Infinite
                  NumberAnimation { to: 0.25; duration: 600 }
                  NumberAnimation { to: 1.0; duration: 600 }
                }
              }
              Text {
                text: ctrl.isRecording ? "󰓛" : "󰑋"
                font.pixelSize: 16
                color: Style.accentRed
                anchors.verticalCenter: parent.verticalCenter
              }
            }
            Text {
              visible: parent.parent.width >= 48 && parent.parent.height >= 40
              anchors.horizontalCenter: parent.horizontalCenter
              text: ctrl.isRecording ? ctrl.recordingTimeText : "Kayıt"
              font.family: Style.fontDisplay; font.pixelSize: 9; font.weight: Font.Bold
              color: ctrl.isRecording ? Style.accentRed : Style.textSecondary
            }
          }

          MouseArea {
            id: recSegM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: ctrl.toggleRecording()
          }
        }
      }
    }
  }

  // =========================================================================
  // 14. LIVE CURRENCY RATES WIDGET (USD / EUR / BTC — Click to Sync)
  // =========================================================================
  Loader {
    anchors.fill: parent
    active: root.widgetId === "currency"
    sourceComponent: Rectangle {
      id: currBox
      radius: root.effectiveRadius
      color: root.cardBg(false, Style.accent, currM.containsMouse)
      border.color: Style.borderSubtle
      border.width: 1
      clip: true
      Behavior on color { ColorAnimation { duration: 140 } }

      // 2-row spacious card
      ColumnLayout {
        visible: root.gridH >= 2
        anchors.fill: parent
        anchors.margins: 10
        spacing: 6

        RowLayout {
          Layout.fillWidth: true
          Text {
            text: "CANLI KURLAR"
            font.family: Style.fontDisplay; font.pixelSize: 9; font.weight: Font.Bold
            color: Style.textMuted; Layout.fillWidth: true
          }
          Text {
            text: ctrl.currencySyncing ? "󰑐 Güncelleniyor" : (ctrl.currencyLastUpdated.length > 0 ? ctrl.currencyLastUpdated.slice(-5) : "󰑐")
            font.family: Style.fontText; font.pixelSize: 9
            color: ctrl.currencySyncing ? Style.accent : Style.textMuted
          }
        }

        RowLayout {
          Layout.fillWidth: true
          Layout.fillHeight: true
          spacing: 8

          Repeater {
            model: [
              { code: "USD", val: ctrl.currencyUsdTry, col: Style.accentGreen },
              { code: "EUR", val: ctrl.currencyEurTry, col: Style.accent },
              { code: "BTC", val: ctrl.currencyBtcUsd, col: Style.accentYellow }
            ]
            delegate: Rectangle {
              required property var modelData
              Layout.fillWidth: true
              Layout.fillHeight: true
              radius: 10
              color: Qt.rgba(Style.textPrimary.r, Style.textPrimary.g, Style.textPrimary.b, 0.04)

              Column {
                anchors.centerIn: parent
                spacing: 2
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.code; font.family: Style.fontDisplay; font.pixelSize: 9; font.weight: Font.Bold; color: modelData.col }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.val; font.family: Style.fontDisplay; font.pixelSize: 12; font.weight: Font.Bold; color: Style.textPrimary }
              }
            }
          }
        }
      }

      // 1-row sleek ticker strip
      RowLayout {
        visible: root.gridH === 1
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        spacing: 10

        Row {
          spacing: 4
          Layout.alignment: Qt.AlignVCenter
          Text { text: "USD"; font.family: Style.fontDisplay; font.pixelSize: 9; font.weight: Font.Bold; color: Style.accentGreen; anchors.verticalCenter: parent.verticalCenter }
          Text { text: ctrl.currencyUsdTry; font.family: Style.fontDisplay; font.pixelSize: 11; font.weight: Font.Bold; color: Style.textPrimary; anchors.verticalCenter: parent.verticalCenter }
        }

        Rectangle { width: 1; height: 16; color: Style.borderSubtle; Layout.alignment: Qt.AlignVCenter }

        Row {
          spacing: 4
          Layout.alignment: Qt.AlignVCenter
          Text { text: "EUR"; font.family: Style.fontDisplay; font.pixelSize: 9; font.weight: Font.Bold; color: Style.accent; anchors.verticalCenter: parent.verticalCenter }
          Text { text: ctrl.currencyEurTry; font.family: Style.fontDisplay; font.pixelSize: 11; font.weight: Font.Bold; color: Style.textPrimary; anchors.verticalCenter: parent.verticalCenter }
        }

        Rectangle { visible: currBox.width >= 215; width: 1; height: 16; color: Style.borderSubtle; Layout.alignment: Qt.AlignVCenter }

        Row {
          visible: currBox.width >= 215
          spacing: 4
          Layout.alignment: Qt.AlignVCenter
          Text { text: "BTC"; font.family: Style.fontDisplay; font.pixelSize: 9; font.weight: Font.Bold; color: Style.accentYellow; anchors.verticalCenter: parent.verticalCenter }
          Text { text: ctrl.currencyBtcUsd; font.family: Style.fontDisplay; font.pixelSize: 11; font.weight: Font.Bold; color: Style.textPrimary; anchors.verticalCenter: parent.verticalCenter }
        }

        Item { Layout.fillWidth: true }

        Text {
          text: "󰑐"
          font.pixelSize: 12
          color: ctrl.currencySyncing ? Style.accent : Style.textMuted
          Layout.alignment: Qt.AlignVCenter
        }
      }

      MouseArea {
        id: currM
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: ctrl.syncCurrency()
      }
    }
  }

  // =========================================================================
  // 15. WEATHER WIDGET (Live Go Weather Service + Click to Open WeatherView)
  // =========================================================================
  Loader {
    anchors.fill: parent
    active: root.widgetId === "weather"
    sourceComponent: Rectangle {
      id: weatherBox
      readonly property color weatherTint: {
        let cat = ctrl.weatherCategory || "partly_cloudy"
        if (cat === "clear_day") return Style.accentYellow
        if (cat === "clear_night" || cat === "rain") return Style.accent
        if (cat === "storm") return Style.accentOrange
        return Style.accentCyan
      }
      readonly property color weatherIconColor: {
        let cat = ctrl.weatherCategory || "partly_cloudy"
        if (cat === "clear_day" || cat === "partly_cloudy") return Style.accentYellow
        if (cat === "clear_night") return Style.accent
        if (cat === "rain" || cat === "snow") return Style.accentCyan
        if (cat === "storm") return Style.accentOrange
        return Style.textSecondary
      }

      radius: root.effectiveRadius
      color: root.isSwiss
        ? (weatherMouse.containsMouse ? Qt.rgba(Style.textPrimary.r, Style.textPrimary.g, Style.textPrimary.b, 0.05) : "transparent")
        : (weatherMouse.containsMouse ? Style.surfaceHover : Style.surface)
      border.color: weatherMouse.containsMouse ? Qt.rgba(weatherTint.r, weatherTint.g, weatherTint.b, 0.42) : Style.borderSubtle
      border.width: 1
      clip: true

      Behavior on color { ColorAnimation { duration: 140 } }
      Behavior on border.color { ColorAnimation { duration: 140 } }

      // Subtle Atmospheric Sky-Theme Gradient Backdrop
      Rectangle {
        visible: !root.isSwiss
        anchors.fill: parent
        radius: root.effectiveRadius
        gradient: Gradient {
          orientation: Gradient.Horizontal
          GradientStop { position: 0.0; color: Qt.rgba(weatherBox.weatherTint.r, weatherBox.weatherTint.g, weatherBox.weatherTint.b, weatherMouse.containsMouse ? 0.28 : 0.20) }
          GradientStop { position: 0.65; color: Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.10) }
          GradientStop { position: 1.0; color: "transparent" }
        }
      }

      // 1x1 Compact Mode
      Column {
        visible: root.isCompact1x1
        anchors.centerIn: parent
        spacing: 1
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: ctrl.weatherIcon; font.pixelSize: 18; color: weatherBox.weatherIconColor }
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: ctrl.weatherTempText; font.family: Style.fontDisplay; font.pixelSize: 12; font.weight: Font.Bold; color: Style.textPrimary }
      }

      // Wide 1-row Mode (w >= 2, h === 1)
      RowLayout {
        visible: !root.isCompact1x1 && root.gridH === 1
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        spacing: 10

        Text {
          text: ctrl.weatherIcon
          font.pixelSize: 22
          color: weatherBox.weatherIconColor
          Layout.alignment: Qt.AlignVCenter
        }

        ColumnLayout {
          Layout.fillWidth: true
          spacing: 0
          Text {
            text: ctrl.weatherCity
            font.family: Style.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold
            color: Style.textPrimary; elide: Text.ElideRight; Layout.fillWidth: true
          }
          Text {
            text: ctrl.weatherCondition
            font.family: Style.fontText; font.pixelSize: 10
            color: Style.textSecondary; elide: Text.ElideRight; Layout.fillWidth: true
          }
        }

        ColumnLayout {
          Layout.alignment: Qt.AlignVCenter
          spacing: 0
          Text {
            text: ctrl.weatherTempText
            font.family: Style.fontDisplay; font.pixelSize: 18; font.weight: Font.Bold
            color: Style.textPrimary; Layout.alignment: Qt.AlignRight
          }
          Text {
            visible: weatherBox.width >= 180
            text: "Y:" + ctrl.weatherHighText + " D:" + ctrl.weatherLowText
            font.family: Style.fontText; font.pixelSize: 9
            color: Style.textMuted; Layout.alignment: Qt.AlignRight
          }
        }
      }

      // Rich 2-row Card (h >= 2)
      ColumnLayout {
        visible: root.gridH >= 2
        anchors.fill: parent
        anchors.margins: 12
        spacing: 6

        RowLayout {
          Layout.fillWidth: true
          ColumnLayout {
            Layout.fillWidth: true
            spacing: 1
            Text { text: ctrl.weatherCity; font.family: Style.fontDisplay; font.pixelSize: 12; font.weight: Font.DemiBold; color: Style.textPrimary; elide: Text.ElideRight; Layout.fillWidth: true }
            Text { text: ctrl.weatherCondition; font.family: Style.fontText; font.pixelSize: 10; color: Style.textSecondary; elide: Text.ElideRight; Layout.fillWidth: true }
          }
          Text { text: ctrl.weatherIcon; font.pixelSize: 24; color: weatherBox.weatherIconColor }
        }

        Item { Layout.fillHeight: true }

        RowLayout {
          Layout.fillWidth: true
          Text { text: ctrl.weatherTempText; font.family: Style.fontDisplay; font.pixelSize: 26; font.weight: Font.Bold; color: Style.textPrimary }
          Item { Layout.fillWidth: true }
          ColumnLayout {
            spacing: 1
            Text { text: "Y:" + ctrl.weatherHighText + " · D:" + ctrl.weatherLowText; font.family: Style.fontDisplay; font.pixelSize: 10; font.weight: Font.Medium; color: Style.textSecondary; Layout.alignment: Qt.AlignRight }
            Text { text: ctrl.weatherHumidityText; font.family: Style.fontText; font.pixelSize: 9; color: Style.textMuted; Layout.alignment: Qt.AlignRight }
          }
        }
      }

      MouseArea {
        id: weatherMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: ctrl.openView("WEATHER")
      }
    }
  }

  // =========================================================================
  // 15.5. COLOR PICKER WIDGET (Left: Studio/History · Right: Launch hyprpicker)
  // =========================================================================
  Loader {
    anchors.fill: parent
    active: root.widgetId === "color_picker"
    sourceComponent: Rectangle {
      id: cpBox
      readonly property bool hasLastColor: !!(ctrl.lastPickedColorHex && ctrl.lastPickedColorHex.length > 0)
      readonly property color swatchCol: hasLastColor ? ctrl.lastPickedColorHex : Style.accent

      radius: root.effectiveRadius
      color: cpMouse.containsMouse ? Style.surfaceHover : (root.isSwiss ? "transparent" : Style.surface)
      border.color: cpMouse.containsMouse
        ? Qt.rgba(cpBox.swatchCol.r, cpBox.swatchCol.g, cpBox.swatchCol.b, 0.50)
        : Style.borderSubtle
      border.width: 1
      clip: true
      Behavior on color { ColorAnimation { duration: 140 } }

      // Subtle tint wash derived from last picked color
      Rectangle {
        visible: !root.isSwiss && cpBox.hasLastColor
        anchors.fill: parent
        radius: root.effectiveRadius
        gradient: Gradient {
          orientation: Gradient.Horizontal
          GradientStop { position: 0.0; color: Qt.rgba(cpBox.swatchCol.r, cpBox.swatchCol.g, cpBox.swatchCol.b, 0.20) }
          GradientStop { position: 1.0; color: "transparent" }
        }
      }

      // 1x1 Compact Layout
      Column {
        visible: root.isCompact
        anchors.centerIn: parent
        spacing: 2

        Item {
          width: 24
          height: 22
          anchors.horizontalCenter: parent.horizontalCenter

          Text {
            anchors.centerIn: parent
            text: "󰈊"
            font.pixelSize: 17
            color: cpBox.swatchCol
          }

          Rectangle {
            visible: cpBox.hasLastColor
            anchors.top: parent.top
            anchors.right: parent.right
            width: 8
            height: 8
            radius: 4
            color: cpBox.swatchCol
            border.color: "#FFFFFF"
            border.width: 1
          }
        }

        Text {
          visible: cpBox.height >= 44
          anchors.horizontalCenter: parent.horizontalCenter
          text: cpBox.hasLastColor && cpBox.width >= 66 ? ctrl.lastPickedColorHex : "Renk"
          font.family: Style.fontDisplay
          font.pixelSize: 9
          font.weight: Font.DemiBold
          color: Style.textSecondary
        }
      }

      // Wide (w >= 2, h == 1) Layout
      RowLayout {
        visible: !root.isCompact && !root.isTall
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        spacing: 9

        Rectangle {
          Layout.preferredWidth: 30
          Layout.preferredHeight: 30
          radius: 9
          color: cpBox.hasLastColor ? cpBox.swatchCol : Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.16)
          border.color: cpBox.hasLastColor ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.35)
          border.width: 1

          Text {
            anchors.centerIn: parent
            text: "󰈊"
            font.pixelSize: 14
            color: cpBox.hasLastColor ? "#FFFFFF" : Style.accent
            style: cpBox.hasLastColor ? Text.Outline : Text.Normal
            styleColor: Qt.rgba(0, 0, 0, 0.45)
          }
        }

        ColumnLayout {
          Layout.fillWidth: true
          spacing: 1

          Text {
            Layout.fillWidth: true
            text: cpBox.hasLastColor ? ctrl.lastPickedColorHex : "Renk Seçici"
            font.family: Style.fontDisplay
            font.pixelSize: 12
            font.weight: Font.Bold
            color: Style.textPrimary
            elide: Text.ElideRight
          }
          Text {
            Layout.fillWidth: true
            text: ctrl.colorHistoryCount > 0 ? (ctrl.colorHistoryCount + " renk · Sağ tık: Seç") : "Sol: Stüdyo · Sağ: Seç"
            font.family: Style.fontText
            font.pixelSize: 9
            color: Style.textMuted
            elide: Text.ElideRight
          }
        }
      }

      // Tall (h >= 2) Layout
      ColumnLayout {
        visible: root.isTall
        anchors.fill: parent
        anchors.margins: 10
        spacing: 6

        RowLayout {
          Layout.fillWidth: true
          Rectangle {
            Layout.preferredWidth: 28
            Layout.preferredHeight: 28
            radius: 9
            color: cpBox.hasLastColor ? cpBox.swatchCol : Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.16)
            border.color: Qt.rgba(1, 1, 1, 0.24)
            border.width: 1

            Text {
              anchors.centerIn: parent
              text: "󰈊"
              font.pixelSize: 14
              color: cpBox.hasLastColor ? "#FFFFFF" : Style.accent
            }
          }
          Item { Layout.fillWidth: true }
        }

        Item { Layout.fillHeight: true }

        Text {
          Layout.fillWidth: true
          text: cpBox.hasLastColor ? ctrl.lastPickedColorHex : "Renk Seçici"
          font.family: Style.fontDisplay
          font.pixelSize: 12
          font.weight: Font.Bold
          color: Style.textPrimary
          elide: Text.ElideRight
        }
        Text {
          Layout.fillWidth: true
          text: "Sağ tık: Seç"
          font.family: Style.fontText
          font.pixelSize: 9
          color: Style.textMuted
          elide: Text.ElideRight
        }
      }

      MouseArea {
        id: cpMouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
          if (mouse.button === Qt.RightButton) {
            ctrl.startColorPick("")
          } else {
            ctrl.openView("COLOR_PICKER")
          }
        }
      }
    }
  }

  // =========================================================================
  // 16. COMPACT ACTION TILES (Keyboard, Mixer, GameMode, Capture, OCR, Record, Settings, Power, Edit)
  // =========================================================================
  Loader {
    anchors.fill: parent
    active: root.widgetId === "keyboard" || root.widgetId === "mixer" || root.widgetId === "gamemode"
      || root.widgetId === "capture" || root.widgetId === "ocr" || root.widgetId === "record"
      || root.widgetId === "settings" || root.widgetId === "power" || root.widgetId === "edit_layout"
    sourceComponent: Rectangle {
      readonly property bool isPower: root.widgetId === "power"
      readonly property bool isRec: root.widgetId === "record"
      readonly property bool isActiveAction: (root.widgetId === "gamemode" && ctrl.gameModeActive) || (isRec && ctrl.isRecording)
      readonly property color accentCol: (isPower || isRec) ? Style.accentRed : (root.widgetId === "gamemode" ? Style.accentOrange : Style.accent)
      readonly property string glyph: {
        if (root.widgetId === "keyboard") return "󰌌"
        if (root.widgetId === "mixer") return "󰺢"
        if (root.widgetId === "gamemode") return "󰊗"
        if (root.widgetId === "capture") return "󰹑"
        if (root.widgetId === "ocr") return "󰍉"
        if (root.widgetId === "record") return ctrl.isRecording ? "󰓛" : "󰑋"
        if (root.widgetId === "settings") return "󰒓"
        if (root.widgetId === "power") return "󰐥"
        return "󰏫"
      }
      readonly property string labelTxt: {
        if (root.widgetId === "keyboard") return ctrl.keyboardShortCode
        if (root.widgetId === "mixer") return "Mikser"
        if (root.widgetId === "gamemode") return ctrl.gameModeActive ? "Oyun · Açık" : "Oyun"
        if (root.widgetId === "capture") return "SS"
        if (root.widgetId === "ocr") return "OCR"
        if (root.widgetId === "record") return ctrl.isRecording ? ctrl.recordingTimeText : "Kayıt"
        if (root.widgetId === "settings") return "Ayarlar"
        if (root.widgetId === "power") return "Güç"
        return "Düzenle"
      }

      radius: root.effectiveRadius
      color: isPower
        ? (actM.containsMouse ? Qt.rgba(Style.accentRed.r, Style.accentRed.g, Style.accentRed.b, 0.24) : (root.isSwiss ? "transparent" : Qt.rgba(Style.accentRed.r, Style.accentRed.g, Style.accentRed.b, 0.10)))
        : root.cardBg(isActiveAction, accentCol, actM.containsMouse)
      border.color: isPower
        ? (root.isSwiss ? Style.borderSubtle : Qt.rgba(Style.accentRed.r, Style.accentRed.g, Style.accentRed.b, 0.26))
        : root.cardBorder(isActiveAction, accentCol)
      border.width: 1
      Behavior on color { ColorAnimation { duration: 140 } }

      // Pulsing recording dot for active standalone record tile
      Rectangle {
        visible: isRec && ctrl.isRecording
        anchors.top: parent.top; anchors.topMargin: 7; anchors.right: parent.right; anchors.rightMargin: 7
        width: 7; height: 7; radius: 3.5; color: Style.accentRed
        SequentialAnimation on opacity {
          running: isRec && ctrl.isRecording && root.visible
          loops: Animation.Infinite
          NumberAnimation { to: 0.25; duration: 600 }
          NumberAnimation { to: 1.0; duration: 600 }
        }
      }

      // Wide 2x1 row layout
      Row {
        visible: root.gridW >= 2 && root.gridH === 1
        anchors.centerIn: parent
        spacing: 7
        Text {
          anchors.verticalCenter: parent.verticalCenter
          text: glyph
          font.pixelSize: 15
          color: (isPower || (isRec && ctrl.isRecording)) ? Style.accentRed : (isRec ? Style.accentRed : (isActiveAction ? accentCol : Style.textPrimary))
        }
        Text {
          anchors.verticalCenter: parent.verticalCenter
          text: labelTxt
          font.family: Style.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold
          color: (isPower || (isRec && ctrl.isRecording)) ? Style.accentRed : (isActiveAction ? accentCol : Style.textPrimary)
        }
      }

      // Square 1x1 layout
      Column {
        visible: !(root.gridW >= 2 && root.gridH === 1)
        anchors.centerIn: parent
        spacing: 1
        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: glyph
          font.pixelSize: root.widgetId === "keyboard" ? 13 : 16
          color: (isPower || isRec) ? Style.accentRed : (isActiveAction ? accentCol : Style.textPrimary)
        }
        Text {
          visible: root.widgetId === "keyboard" || parent.parent.height >= 46
          anchors.horizontalCenter: parent.horizontalCenter
          text: root.widgetId === "gamemode" ? "Oyun" : labelTxt
          font.family: Style.fontDisplay; font.pixelSize: root.widgetId === "keyboard" ? 11 : 9; font.weight: Font.DemiBold
          color: (isPower || (isRec && ctrl.isRecording)) ? Style.accentRed : (isActiveAction ? accentCol : Style.textSecondary)
        }
      }

      MouseArea {
        id: actM
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
          if (root.widgetId === "keyboard") ctrl.openView("KEYBOARD")
          else if (root.widgetId === "mixer") ctrl.openView("AUDIO_MIXER")
          else if (root.widgetId === "gamemode") ctrl.toggleGameMode()
          else if (root.widgetId === "capture") ctrl.openCapture("SS")
          else if (root.widgetId === "ocr") ctrl.openCapture("OCR")
          else if (root.widgetId === "record") ctrl.toggleRecording()
          else if (root.widgetId === "settings") ctrl.openSettings()
          else if (root.widgetId === "power") ctrl.openPower()
          else if (root.widgetId === "edit_layout") ctrl.openGridStudio()
        }
      }
    }
  }
}
