import QtQuick
import QtQuick.Layouts
import "../../../.."

Item {
  id: root

  property var ipc
  signal backRequested()
  signal pickRequested(string formatOverride)

  property int activeTab: 0 // 0 = Geçmiş, 1 = Favoriler
  property var selectedColor: null
  property string copiedBannerText: ""
  property string copiedFormatKey: ""

  readonly property var cpState: (ipc && ipc.colorPickerState) ? ipc.colorPickerState : null
  readonly property string activeFormat: (cpState && cpState.active_format) ? cpState.active_format : (Config.colorPickerDefaultFormat || "hex")
  readonly property bool lowercaseHex: (cpState && cpState.lowercase_hex !== undefined) ? !!cpState.lowercase_hex : Config.colorPickerLowercaseHex
  readonly property var historyList: (cpState && Array.isArray(cpState.history)) ? cpState.history : []
  readonly property var favoritesList: (cpState && Array.isArray(cpState.favorites)) ? cpState.favorites : []
  readonly property var currentGridList: activeTab === 0 ? historyList : favoritesList

  readonly property var displayColor: {
    if (selectedColor && selectedColor.hex) return selectedColor
    if (historyList.length > 0) return historyList[0]
    if (favoritesList.length > 0) return favoritesList[0]
    return null
  }

  readonly property bool isDisplayFavorite: {
    if (!displayColor || !displayColor.hex) return false
    let target = displayColor.hex.toUpperCase()
    for (let i = 0; i < favoritesList.length; i++) {
      if (favoritesList[i] && favoritesList[i].hex && favoritesList[i].hex.toUpperCase() === target) {
        return true
      }
    }
    return false
  }

  readonly property var shadeStops: {
    if (!displayColor) return []
    return computeShades(displayColor.r, displayColor.g, displayColor.b)
  }

  Component.onCompleted: {
    if (ipc && ipc.requestColorHistory) {
      ipc.requestColorHistory()
    }
  }

  Connections {
    target: root.ipc || null
    function onColorPicked(payload) {
      if (payload && payload.entry) {
        root.selectedColor = payload.entry
      }
    }
    function onColorHistoryUpdated(payload) {
      if (!payload) return
      // Keep selectedColor synced with updated casing/favorite flags
      if (root.selectedColor && root.selectedColor.hex) {
        let target = root.selectedColor.hex.toUpperCase()
        let lists = [payload.history || [], payload.favorites || []]
        for (let l = 0; l < lists.length; l++) {
          for (let i = 0; i < lists[l].length; i++) {
            if (lists[l][i] && lists[l][i].hex && lists[l][i].hex.toUpperCase() === target) {
              root.selectedColor = lists[l][i]
              return
            }
          }
        }
      } else if (payload.history && payload.history.length > 0) {
        root.selectedColor = payload.history[0]
      }
    }
  }

  Timer {
    id: copiedFeedbackTimer
    interval: 1500
    repeat: false
    onTriggered: {
      root.copiedBannerText = ""
      root.copiedFormatKey = ""
    }
  }

  function showCopied(text, fmtKey) {
    root.copiedBannerText = text
    root.copiedFormatKey = fmtKey || ""
    copiedFeedbackTimer.restart()
  }

  function toHexByte(n) {
    let clamped = Math.max(0, Math.min(255, Math.round(n)))
    let s = clamped.toString(16)
    return s.length === 1 ? ("0" + s) : s
  }

  function formatHexFromRgb(r, g, b) {
    let h = "#" + toHexByte(r) + toHexByte(g) + toHexByte(b)
    return root.lowercaseHex ? h.toLowerCase() : h.toUpperCase()
  }

  function computeShades(r, g, b) {
    // 7 stops: 3 lighter tints, base, 3 darker shades
    let steps = [0.56, 0.36, 0.18, 0.0, -0.18, -0.36, -0.54]
    let out = []
    for (let i = 0; i < steps.length; i++) {
      let f = steps[i]
      let nr, ng, nb
      if (f > 0) {
        nr = Math.round(r + (255 - r) * f)
        ng = Math.round(g + (255 - g) * f)
        nb = Math.round(b + (255 - b) * f)
      } else if (f < 0) {
        let k = 1.0 + f
        nr = Math.round(r * k)
        ng = Math.round(g * k)
        nb = Math.round(b * k)
      } else {
        nr = r; ng = g; nb = b
      }
      out.push({
        hex: formatHexFromRgb(nr, ng, nb),
        r: nr, g: ng, b: nb,
        isBase: f === 0.0
      })
    }
    return out
  }

  function relativeLuminance(r, g, b) {
    function lin(c) {
      let v = c / 255.0
      return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)
    }
    return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
  }

  function contrastAgainst(r, g, b, tr, tg, tb) {
    let l1 = relativeLuminance(r, g, b)
    let l2 = relativeLuminance(tr, tg, tb)
    let hi = Math.max(l1, l2)
    let lo = Math.min(l1, l2)
    return (hi + 0.05) / (lo + 0.05)
  }

  function contrastInkOn(col) {
    let r = Math.round(col.r * 255)
    let g = Math.round(col.g * 255)
    let b = Math.round(col.b * 255)
    return relativeLuminance(r, g, b) > 0.36 ? "#11111B" : "#FFFFFF"
  }

  function formatEntryValue(entry, fmt) {
    if (!entry) return ""
    let f = (fmt || root.activeFormat || "hex").toLowerCase()
    if (f === "rgb") return entry.rgb || ""
    if (f === "hsl") return entry.hsl || ""
    if (f === "oklch") return entry.oklch || ""
    return entry.hex || ""
  }

  function copyEntryFormat(entry, fmt) {
    if (!entry || !root.ipc) return
    let targetFmt = fmt || root.activeFormat || "hex"
    root.ipc.copyColor(entry.hex, targetFmt, "")
    showCopied(formatEntryValue(entry, targetFmt), targetFmt)
  }

  ColumnLayout {
    anchors.fill: parent
    spacing: 10

    // =========================================================================
    // 1. Header: Back + Title + Format Selector + Pick Button
    // =========================================================================
    CCViewHeader {
      title: "Renk Seçici"
      subtitle: root.copiedBannerText.length > 0
        ? ("Kopyalandı: " + root.copiedBannerText)
        : (root.historyList.length + " geçmiş · " + root.favoritesList.length + " favori")
      onBackRequested: root.backRequested()

      RowLayout {
        spacing: 6

        // Compact Active Format Pills
        Rectangle {
          Layout.preferredHeight: 26
          Layout.preferredWidth: fmtPillRow.implicitWidth + 6
          radius: 13
          color: Style.surface
          border.color: Style.borderSubtle
          border.width: 1

          Row {
            id: fmtPillRow
            anchors.centerIn: parent
            spacing: 2

            Repeater {
              model: [
                { id: "hex", label: "HEX" },
                { id: "rgb", label: "RGB" },
                { id: "hsl", label: "HSL" },
                { id: "oklch", label: "OKLCH" }
              ]
              delegate: Rectangle {
                required property var modelData
                readonly property bool isSel: root.activeFormat === modelData.id
                width: fmtLbl.implicitWidth + 10
                height: 20
                radius: 10
                color: isSel ? Style.accent : (fmtM.containsMouse ? Style.surfaceHover : "transparent")
                Behavior on color { ColorAnimation { duration: 120 } }

                Text {
                  id: fmtLbl
                  anchors.centerIn: parent
                  text: modelData.label
                  font.family: Style.fontDisplay
                  font.pixelSize: 9
                  font.weight: isSel ? Font.Bold : Font.Medium
                  color: isSel ? root.contrastInkOn(Style.accent) : (fmtM.containsMouse ? Style.textPrimary : Style.textMuted)
                }

                MouseArea {
                  id: fmtM
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    if (root.ipc) root.ipc.setColorFormat(modelData.id)
                  }
                }
              }
            }
          }
        }

        // Primary Pick Color Button
        Rectangle {
          Layout.preferredHeight: 26
          Layout.preferredWidth: pickBtnRow.implicitWidth + 16
          radius: 13
          color: pickBtnMouse.containsMouse ? Qt.lighter(Style.accent, 1.08) : Style.accent
          Behavior on color { ColorAnimation { duration: 120 } }

          Row {
            id: pickBtnRow
            anchors.centerIn: parent
            spacing: 5

            Text {
              text: "󰈊"
              font.pixelSize: 12
              color: root.contrastInkOn(Style.accent)
              anchors.verticalCenter: parent.verticalCenter
            }
            Text {
              text: "Seç"
              font.family: Style.fontDisplay
              font.pixelSize: 10
              font.weight: Font.Bold
              color: root.contrastInkOn(Style.accent)
              anchors.verticalCenter: parent.verticalCenter
            }
          }

          MouseArea {
            id: pickBtnMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.pickRequested("")
          }
        }
      }
    }

    // =========================================================================
    // 2. Hero Selected Color Studio Bento Card
    // =========================================================================
    Rectangle {
      Layout.fillWidth: true
      Layout.preferredHeight: root.displayColor ? 132 : 96
      radius: 14
      color: Style.surface
      border.color: Style.borderSubtle
      border.width: 1
      clip: true

      // Empty State when no colors have been picked yet
      RowLayout {
        visible: !root.displayColor
        anchors.fill: parent
        anchors.margins: 14
        spacing: 14

        Rectangle {
          Layout.preferredWidth: 48
          Layout.preferredHeight: 48
          radius: 14
          color: Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.14)
          border.color: Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.35)
          border.width: 1

          Text {
            anchors.centerIn: parent
            text: "󰈊"
            font.pixelSize: 22
            color: Style.accent
          }
        }

        ColumnLayout {
          Layout.fillWidth: true
          spacing: 3

          Text {
            text: "Henüz renk seçilmedi"
            font.family: Style.fontDisplay
            font.pixelSize: 13
            font.weight: Font.DemiBold
            color: Style.textPrimary
          }
          Text {
            Layout.fillWidth: true
            text: "Ekrandan herhangi bir pikseli yakalamak için 'Seç' butonuna basın veya 'ogsshell color' komutunu kullanın."
            font.family: Style.fontText
            font.pixelSize: 10
            color: Style.textMuted
            wrapMode: Text.WordWrap
          }
        }
      }

      // Active Color Studio Card
      RowLayout {
        visible: !!root.displayColor
        anchors.fill: parent
        anchors.margins: 10
        spacing: 10

        // Left: Large Swatch + Favorite Star + WCAG Contrast Pills
        Rectangle {
          id: heroSwatch
          Layout.preferredWidth: 112
          Layout.fillHeight: true
          radius: 11
          color: root.displayColor ? root.displayColor.hex : Style.accent
          border.color: Qt.rgba(1, 1, 1, 0.22)
          border.width: 1

          readonly property real darkContrast: root.displayColor ? root.contrastAgainst(root.displayColor.r, root.displayColor.g, root.displayColor.b, 17, 17, 27) : 1.0
          readonly property real lightContrast: root.displayColor ? root.contrastAgainst(root.displayColor.r, root.displayColor.g, root.displayColor.b, 255, 255, 255) : 1.0
          readonly property bool preferDarkInk: darkContrast >= lightContrast

          // Click swatch to copy in active format
          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.copyEntryFormat(root.displayColor, root.activeFormat)
          }

          // Top-left active HEX label
          Text {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.margins: 7
            text: root.displayColor ? root.displayColor.hex : ""
            font.family: Style.fontDisplay
            font.pixelSize: 11
            font.weight: Font.Bold
            color: heroSwatch.preferDarkInk ? "#11111B" : "#FFFFFF"
          }

          // Top-right Favorite Star Button
          Rectangle {
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: 6
            width: 24
            height: 24
            radius: 12
            color: favBtnM.containsMouse ? Qt.rgba(0, 0, 0, 0.45) : Qt.rgba(0, 0, 0, 0.26)

            Text {
              anchors.centerIn: parent
              text: root.isDisplayFavorite ? "󰓎" : "󰓒"
              font.pixelSize: 13
              color: root.isDisplayFavorite ? "#F9E2AF" : "#FFFFFF"
            }

            MouseArea {
              id: favBtnM
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                if (root.ipc && root.displayColor) {
                  root.ipc.toggleFavoriteColor(root.displayColor.hex)
                }
              }
            }
          }

          // Bottom WCAG 2.1 Contrast Badges (Dark & Light Ink)
          Row {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 6
            spacing: 4

            Rectangle {
              width: (parent.width - 4) / 2
              height: 19
              radius: 6
              color: "#11111B"
              opacity: 0.88

              Text {
                anchors.centerIn: parent
                text: "D " + heroSwatch.darkContrast.toFixed(1)
                font.family: Style.fontDisplay
                font.pixelSize: 9
                font.weight: Font.DemiBold
                color: heroSwatch.darkContrast >= 4.5 ? "#A6E3A1" : "#CDD6F4"
              }
            }

            Rectangle {
              width: (parent.width - 4) / 2
              height: 19
              radius: 6
              color: "#FFFFFF"
              opacity: 0.90

              Text {
                anchors.centerIn: parent
                text: "L " + heroSwatch.lightContrast.toFixed(1)
                font.family: Style.fontDisplay
                font.pixelSize: 9
                font.weight: Font.DemiBold
                color: heroSwatch.lightContrast >= 4.5 ? "#1E66F5" : "#313244"
              }
            }
          }
        }

        // Right: 2x2 One-Click Format Tiles + 7-Step Shades Strip
        ColumnLayout {
          Layout.fillWidth: true
          Layout.fillHeight: true
          spacing: 6

          GridLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            columns: 2
            rowSpacing: 5
            columnSpacing: 5

            Repeater {
              model: [
                { key: "hex",   label: "HEX",   val: root.displayColor ? root.displayColor.hex : "" },
                { key: "rgb",   label: "RGB",   val: root.displayColor ? root.displayColor.rgb : "" },
                { key: "hsl",   label: "HSL",   val: root.displayColor ? root.displayColor.hsl : "" },
                { key: "oklch", label: "OKLCH", val: root.displayColor ? root.displayColor.oklch : "" }
              ]

              delegate: Rectangle {
                required property var modelData
                readonly property bool isActiveFmt: root.activeFormat === modelData.key
                readonly property bool justCopied: root.copiedFormatKey === modelData.key

                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 8
                color: justCopied
                  ? Qt.rgba(Style.accentGreen.r, Style.accentGreen.g, Style.accentGreen.b, 0.18)
                  : (fmtCardM.containsMouse ? Style.surfaceHover : Qt.rgba(Style.textPrimary.r, Style.textPrimary.g, Style.textPrimary.b, 0.04))
                border.color: justCopied
                  ? Style.accentGreen
                  : (isActiveFmt ? Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.55) : Style.borderSubtle)
                border.width: 1
                Behavior on color { ColorAnimation { duration: 120 } }

                ColumnLayout {
                  anchors.fill: parent
                  anchors.leftMargin: 8
                  anchors.rightMargin: 8
                  anchors.topMargin: 4
                  anchors.bottomMargin: 4
                  spacing: 1

                  RowLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Text {
                      text: modelData.label
                      font.family: Style.fontDisplay
                      font.pixelSize: 8
                      font.weight: Font.Bold
                      color: justCopied ? Style.accentGreen : (isActiveFmt ? Style.accent : Style.textMuted)
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                      text: justCopied ? "✓" : "󰆏"
                      font.pixelSize: 9
                      color: justCopied ? Style.accentGreen : (fmtCardM.containsMouse ? Style.textPrimary : Style.textMuted)
                    }
                  }

                  Text {
                    Layout.fillWidth: true
                    text: modelData.val
                    font.family: Style.fontText
                    font.pixelSize: 10
                    font.weight: Font.Medium
                    color: Style.textPrimary
                    elide: Text.ElideRight
                  }
                }

                MouseArea {
                  id: fmtCardM
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: root.copyEntryFormat(root.displayColor, modelData.key)
                }
              }
            }
          }

          // 7-Step Tints & Shades Strip
          RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 22
            spacing: 4

            Repeater {
              model: root.shadeStops
              delegate: Rectangle {
                required property var modelData
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 6
                color: modelData.hex
                border.color: modelData.isBase ? Style.textPrimary : (shadeM.containsMouse ? "#FFFFFF" : Qt.rgba(1, 1, 1, 0.16))
                border.width: modelData.isBase ? 1.5 : 1
                scale: shadeM.containsMouse ? 1.07 : 1.0
                Behavior on scale { NumberAnimation { duration: 100 } }

                MouseArea {
                  id: shadeM
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    if (root.ipc) {
                      root.ipc.copyColor(modelData.hex, root.activeFormat, "")
                      root.showCopied(modelData.hex + " (ton)", "shade")
                    }
                  }
                }
              }
            }
          }
        }
      }
    }

    // =========================================================================
    // 3. History / Favorites Segmented Switcher + Clear Button
    // =========================================================================
    RowLayout {
      Layout.fillWidth: true
      spacing: 8

      CCSegmentedControl {
        Layout.fillWidth: true
        items: [
          { label: "Geçmiş", icon: "󰋚", badge: root.historyList.length > 0 ? String(root.historyList.length) : "" },
          { label: "Favoriler", icon: "󰓎", iconColor: Style.accentYellow, badge: root.favoritesList.length > 0 ? String(root.favoritesList.length) : "" }
        ]
        currentIndex: root.activeTab
        onSelected: idx => { root.activeTab = idx }
      }

      Rectangle {
        visible: root.activeTab === 0 && root.historyList.length > 0
        Layout.preferredHeight: 28
        Layout.preferredWidth: clearLbl.implicitWidth + 16
        radius: 10
        color: clearM.containsMouse ? Qt.rgba(Style.accentRed.r, Style.accentRed.g, Style.accentRed.b, 0.18) : Style.surface
        border.color: clearM.containsMouse ? Style.accentRed : Style.borderSubtle
        border.width: 1

        Text {
          id: clearLbl
          anchors.centerIn: parent
          text: "Temizle"
          font.family: Style.fontDisplay
          font.pixelSize: 10
          font.weight: Font.Medium
          color: clearM.containsMouse ? Style.accentRed : Style.textMuted
        }

        MouseArea {
          id: clearM
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            if (root.ipc) {
              root.ipc.clearColorHistory()
              root.selectedColor = null
            }
          }
        }
      }
    }

    // =========================================================================
    // 4. Responsive Swatch Grid (Left: Select & Copy · Right: Favorite / Remove)
    // =========================================================================
    Item {
      Layout.fillWidth: true
      Layout.fillHeight: true
      clip: true

      Text {
        visible: root.currentGridList.length === 0
        anchors.centerIn: parent
        text: root.activeTab === 0
          ? "Renk geçmişi boş · 'Seç' ile renk yakalayın"
          : "Favori renk yok · Bir renge sağ tıklayarak favorileyin"
        font.family: Style.fontText
        font.pixelSize: 11
        color: Style.textMuted
      }

      GridView {
        id: swatchGrid
        anchors.fill: parent
        visible: root.currentGridList.length > 0
        model: root.currentGridList
        cellWidth: Math.floor(width / 4)
        cellHeight: 44
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        delegate: Item {
          required property var modelData
          width: swatchGrid.cellWidth
          height: swatchGrid.cellHeight

          readonly property bool isSel: !!(root.displayColor && root.displayColor.hex && modelData && modelData.hex && root.displayColor.hex.toUpperCase() === modelData.hex.toUpperCase())
          readonly property bool isFav: !!(modelData && modelData.favorite) || root.activeTab === 1

          Rectangle {
            anchors.fill: parent
            anchors.margins: 3
            radius: 10
            color: isSel ? Style.surfaceHover : (tileM.containsMouse ? Style.surfaceHover : Style.surface)
            border.color: isSel ? Style.accent : Style.borderSubtle
            border.width: isSel ? 1.5 : 1
            Behavior on border.color { ColorAnimation { duration: 120 } }

            RowLayout {
              anchors.fill: parent
              anchors.leftMargin: 6
              anchors.rightMargin: 6
              spacing: 6

              Rectangle {
                Layout.preferredWidth: 24
                Layout.preferredHeight: 24
                radius: 7
                color: modelData ? modelData.hex : Style.accent
                border.color: Qt.rgba(1, 1, 1, 0.22)
                border.width: 1

                Text {
                  visible: isFav
                  anchors.centerIn: parent
                  text: "󰓎"
                  font.pixelSize: 10
                  color: "#FFFFFF"
                  style: Text.Outline
                  styleColor: Qt.rgba(0, 0, 0, 0.5)
                }
              }

              Text {
                Layout.fillWidth: true
                text: modelData ? modelData.hex : ""
                font.family: Style.fontDisplay
                font.pixelSize: 10
                font.weight: isSel ? Font.Bold : Font.Medium
                color: Style.textPrimary
                elide: Text.ElideRight
              }
            }

            MouseArea {
              id: tileM
              anchors.fill: parent
              hoverEnabled: true
              acceptedButtons: Qt.LeftButton | Qt.RightButton
              cursorShape: Qt.PointingHandCursor
              onClicked: mouse => {
                if (!modelData) return
                if (mouse.button === Qt.RightButton) {
                  if (root.ipc) root.ipc.toggleFavoriteColor(modelData.hex)
                } else {
                  root.selectedColor = modelData
                  root.copyEntryFormat(modelData, root.activeFormat)
                }
              }
            }

            // Subtle hover delete button
            Rectangle {
              visible: tileM.containsMouse || delM.containsMouse
              anchors.top: parent.top
              anchors.right: parent.right
              anchors.margins: 2
              width: 15
              height: 15
              radius: 7.5
              color: delM.containsMouse ? Style.accentRed : Qt.rgba(0, 0, 0, 0.55)

              Text {
                anchors.centerIn: parent
                text: "×"
                font.pixelSize: 10
                font.weight: Font.Bold
                color: "#FFFFFF"
              }

              MouseArea {
                id: delM
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                  if (root.ipc && modelData) {
                    root.ipc.deleteColorItem(modelData.hex, root.activeTab === 1)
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
