import QtQuick
import QtQuick.Layouts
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
  // 10. MINI MEDIA PLAYER (MPRIS)
  // =========================================================================
  Loader {
    anchors.fill: parent
    active: root.widgetId === "media"
    sourceComponent: Rectangle {
      radius: root.effectiveRadius
      color: root.cardBg(ctrl.mediaPlaying && root.isPill, Style.accent, mediaM.containsMouse)
      border.color: Style.borderSubtle
      border.width: 1
      clip: true
      Behavior on color { ColorAnimation { duration: 140 } }

      Row {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        spacing: 10

        // Album / Equalizer Badge
        Rectangle {
          width: Math.min(42, parent.height - 12)
          height: width
          radius: root.isPill ? width / 2 : 10
          anchors.verticalCenter: parent.verticalCenter
          color: Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.20)
          border.color: Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.32)
          border.width: 1

          Text {
            anchors.centerIn: parent
            text: ctrl.mediaPlaying ? "󰎆" : "󰝛"
            font.pixelSize: Math.max(13, Math.round(parent.width * 0.45))
            color: ctrl.hasMedia ? Style.accent : Style.textMuted
          }
        }

        // Title + Artist
        Column {
          anchors.verticalCenter: parent.verticalCenter
          width: Math.max(30, parent.width - Math.min(42, parent.height - 12) - 76)
          spacing: 1
          Text {
            text: ctrl.mediaTitle
            font.family: Style.fontDisplay; font.pixelSize: 12; font.weight: Font.DemiBold
            color: Style.textPrimary; elide: Text.ElideRight; width: parent.width
          }
          Text {
            text: ctrl.mediaArtist
            font.family: Style.fontText; font.pixelSize: 10
            color: Style.textSecondary; elide: Text.ElideRight; width: parent.width
          }
        }

        // Play/Pause + Next Controls
        Row {
          anchors.verticalCenter: parent.verticalCenter
          spacing: 4
          z: 5

          Rectangle {
            width: 28; height: 28; radius: 14
            color: playBtnM.containsMouse ? Style.surfaceHover : Style.surfaceVariant
            Text {
              anchors.centerIn: parent
              text: ctrl.mediaPlaying ? "󰏤" : "󰐊"
              font.pixelSize: 13
              color: Style.textPrimary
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
            color: nextBtnM.containsMouse ? Style.surfaceHover : "transparent"
            Text {
              anchors.centerIn: parent
              text: "󰒭"
              font.pixelSize: 13
              color: Style.textSecondary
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
  // 12. COMPACT ACTION TILES (Keyboard, Mixer, GameMode, Capture, Settings, Power, Edit)
  // =========================================================================
  Loader {
    anchors.fill: parent
    active: root.widgetId === "keyboard" || root.widgetId === "mixer" || root.widgetId === "gamemode"
      || root.widgetId === "capture" || root.widgetId === "settings" || root.widgetId === "power"
      || root.widgetId === "edit_layout"
    sourceComponent: Rectangle {
      readonly property bool isPower: root.widgetId === "power"
      readonly property bool isActiveAction: (root.widgetId === "gamemode" && ctrl.gameModeActive)
      readonly property color accentCol: isPower ? Style.accentRed : (root.widgetId === "gamemode" ? Style.accentOrange : Style.accent)
      readonly property string glyph: {
        if (root.widgetId === "keyboard") return "󰌌"
        if (root.widgetId === "mixer") return "󰺢"
        if (root.widgetId === "gamemode") return "󰊗"
        if (root.widgetId === "capture") return "󰹑"
        if (root.widgetId === "settings") return "󰒓"
        if (root.widgetId === "power") return "󰐥"
        return "󰏫"
      }
      readonly property string labelTxt: {
        if (root.widgetId === "keyboard") return ctrl.keyboardShortCode
        if (root.widgetId === "mixer") return "Mikser"
        if (root.widgetId === "gamemode") return ctrl.gameModeActive ? "Oyun · Açık" : "Oyun"
        if (root.widgetId === "capture") return "Yakala"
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

      // Wide 2x1 row layout
      Row {
        visible: root.gridW >= 2 && root.gridH === 1
        anchors.centerIn: parent
        spacing: 7
        Text {
          anchors.verticalCenter: parent.verticalCenter
          text: glyph
          font.pixelSize: 15
          color: isPower ? Style.accentRed : (isActiveAction ? accentCol : Style.textPrimary)
        }
        Text {
          anchors.verticalCenter: parent.verticalCenter
          text: labelTxt
          font.family: Style.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold
          color: isPower ? Style.accentRed : (isActiveAction ? accentCol : Style.textPrimary)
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
          color: isPower ? Style.accentRed : (isActiveAction ? accentCol : Style.textPrimary)
        }
        Text {
          visible: root.widgetId === "keyboard" || parent.parent.height >= 46
          anchors.horizontalCenter: parent.horizontalCenter
          text: root.widgetId === "gamemode" ? "Oyun" : labelTxt
          font.family: Style.fontDisplay; font.pixelSize: root.widgetId === "keyboard" ? 11 : 9; font.weight: Font.DemiBold
          color: isPower ? Style.accentRed : (isActiveAction ? accentCol : Style.textSecondary)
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
          else if (root.widgetId === "capture") ctrl.openCapture()
          else if (root.widgetId === "settings") ctrl.openSettings()
          else if (root.widgetId === "power") ctrl.openPower()
          else if (root.widgetId === "edit_layout") ctrl.openGridStudio()
        }
      }
    }
  }
}
