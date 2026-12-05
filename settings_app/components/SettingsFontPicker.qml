import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../theme"
import "../backend"

ColumnLayout {
  id: root

  property string title: ""
  property string currentFont: ""
  property string previewText: "Aa 12:34"
  property bool expanded: false
  property string searchQuery: ""
  property var allFonts: []

  signal fontSelected(string family)

  readonly property var filteredFonts: {
    let q = (root.searchQuery || "").trim().toLowerCase()
    if (q.length === 0) return root.allFonts
    let prefix = []
    let contains = []
    for (let i = 0; i < root.allFonts.length; i++) {
      let f = root.allFonts[i]
      let fl = f.toLowerCase()
      let idx = fl.indexOf(q)
      if (idx === 0) prefix.push(f)
      else if (idx > 0) contains.push(f)
    }
    return prefix.concat(contains)
  }

  function refreshFonts() {
    let raw = Qt.fontFamilies()
    let seen = {}
    let list = []
    if (raw && raw.length) {
      for (let i = 0; i < raw.length; i++) {
        let f = ("" + raw[i]).trim()
        if (!f) continue
        let key = f.toLowerCase()
        if (!seen[key]) {
          seen[key] = true
          list.push(f)
        }
      }
    }
    list.sort(function(a, b) {
      return a.localeCompare(b, undefined, { sensitivity: "base" })
    })
    root.allFonts = list
  }

  function scrollToSelected() {
    if (!root.expanded || !root.currentFont) return
    let cur = root.currentFont.toLowerCase()
    let list = root.filteredFonts
    for (let i = 0; i < list.length; i++) {
      if (list[i].toLowerCase() === cur) {
        fontListView.positionViewAtIndex(i, ListView.Center)
        return
      }
    }
  }

  Component.onCompleted: refreshFonts()

  onExpandedChanged: {
    if (expanded) {
      if (root.allFonts.length === 0) root.refreshFonts()
      Qt.callLater(function() {
        root.scrollToSelected()
        searchInput.forceActiveFocus()
      })
    } else {
      searchInput.text = ""
      root.searchQuery = ""
    }
  }

  Layout.fillWidth: true
  spacing: 8

  // =========================================================================
  // Header Row (Title + Installed System Font Count)
  // =========================================================================
  RowLayout {
    visible: root.title !== ""
    Layout.fillWidth: true
    spacing: 8

    Text {
      text: root.title
      font.family: Style.fontText
      font.pixelSize: Config.appFontSize(12)
      font.weight: Font.Medium
      color: Style.textSecondary
      Layout.fillWidth: true
    }

    Text {
      text: root.allFonts.length + " yüklü font"
      font.family: Style.fontText
      font.pixelSize: Config.appFontSize(10)
      color: Style.textMuted
    }
  }

  // =========================================================================
  // Active Font Trigger Bar
  // =========================================================================
  Rectangle {
    Layout.fillWidth: true
    implicitHeight: Math.max(40, Config.appRowHeight(40))
    radius: 8
    color: root.expanded
      ? Qt.alpha(Style.accent, 0.08)
      : (triggerMouse.containsMouse ? Style.surfaceHover : Style.appBackground)
    border.color: root.expanded
      ? Style.accent
      : (triggerMouse.containsMouse ? Style.borderHover : Style.appBorder)
    border.width: 1

    Behavior on color { ColorAnimation { duration: 120 } }
    Behavior on border.color { ColorAnimation { duration: 120 } }

    RowLayout {
      anchors.fill: parent
      anchors.leftMargin: 12
      anchors.rightMargin: 12
      spacing: 10

      Text {
        text: "󰛖"
        font.pixelSize: Config.appFontSize(15)
        color: root.expanded ? Style.accent : Style.textSecondary
      }

      Text {
        text: root.currentFont || "Font seçin..."
        font.family: Style.fontText
        font.pixelSize: Config.appFontSize(12)
        font.weight: Font.DemiBold
        color: Style.textPrimary
        elide: Text.ElideRight
        Layout.fillWidth: true
      }

      Rectangle {
        visible: root.currentFont !== ""
        height: Math.max(24, Config.appFontSize(12) + 12)
        implicitWidth: Math.min(130, activePreviewTxt.implicitWidth + 16)
        radius: 6
        color: Style.appCard
        border.color: Style.appBorder
        border.width: 1
        clip: true

        Text {
          id: activePreviewTxt
          anchors.centerIn: parent
          text: root.previewText
          font.family: root.currentFont
          font.pixelSize: Config.appFontSize(12)
          color: Style.textPrimary
        }
      }

      Text {
        text: "󰅀"
        font.pixelSize: Config.appFontSize(15)
        color: root.expanded ? Style.accent : Style.textMuted
        rotation: root.expanded ? 180 : 0
        Behavior on rotation { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
      }
    }

    MouseArea {
      id: triggerMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: root.expanded = !root.expanded
    }
  }

  // =========================================================================
  // Expandable Searchable System Font Browser
  // =========================================================================
  Rectangle {
    visible: root.expanded
    Layout.fillWidth: true
    implicitHeight: panelCol.implicitHeight + 16
    radius: 8
    color: Style.appBackground
    border.color: Style.appBorder
    border.width: 1
    clip: true

    ColumnLayout {
      id: panelCol
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.top: parent.top
      anchors.margins: 8
      spacing: 8

      // Search Input Box
      Rectangle {
        Layout.fillWidth: true
        implicitHeight: Math.max(32, Config.appRowHeight(32))
        radius: 7
        color: Style.appCard
        border.color: searchInput.activeFocus ? Style.accent : Style.appBorder
        border.width: 1

        Behavior on border.color { ColorAnimation { duration: 120 } }

        RowLayout {
          anchors.fill: parent
          anchors.leftMargin: 10
          anchors.rightMargin: 8
          spacing: 7

          Text {
            text: "󰍉"
            font.pixelSize: Config.appFontSize(13)
            color: searchInput.activeFocus ? Style.accent : Style.textMuted
          }

          TextInput {
            id: searchInput
            Layout.fillWidth: true
            Layout.fillHeight: true
            verticalAlignment: TextInput.AlignVCenter
            color: Style.textPrimary
            font.family: Style.fontText
            font.pixelSize: Config.appFontSize(12)
            clip: true
            selectByMouse: true
            onTextChanged: root.searchQuery = text

            Keys.onEscapePressed: {
              if (searchInput.text.length > 0) {
                searchInput.text = ""
              } else {
                root.expanded = false
              }
            }

            Keys.onReturnPressed: {
              if (root.filteredFonts.length > 0) {
                root.fontSelected(root.filteredFonts[0])
              }
            }

            Keys.onEnterPressed: {
              if (root.filteredFonts.length > 0) {
                root.fontSelected(root.filteredFonts[0])
              }
            }

            Text {
              anchors.fill: parent
              verticalAlignment: Text.AlignVCenter
              text: "Sistem fontlarında ara..."
              font.family: Style.fontText
              font.pixelSize: Config.appFontSize(12)
              color: Style.textMuted
              visible: searchInput.text.length === 0
            }
          }

          Text {
            visible: root.searchQuery.length > 0
            text: root.filteredFonts.length + " / " + root.allFonts.length
            font.family: Style.fontText
            font.pixelSize: Config.appFontSize(10)
            color: Style.textMuted
          }

          Text {
            visible: root.searchQuery.length > 0
            text: "󰅖"
            font.pixelSize: Config.appFontSize(11)
            color: Style.textMuted

            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                searchInput.text = ""
                searchInput.forceActiveFocus()
              }
            }
          }
        }
      }

      // Virtualized System Fonts ListView
      ListView {
        id: fontListView
        Layout.fillWidth: true
        implicitHeight: Math.min(252, Math.max(48, count * 36))
        clip: true
        spacing: 2
        boundsBehavior: Flickable.StopAtBounds
        cacheBuffer: 144
        model: root.filteredFonts

        ScrollBar.vertical: ScrollBar {
          policy: ScrollBar.AsNeeded
          width: 6
        }

        delegate: Rectangle {
          required property string modelData
          readonly property bool isSelected: (root.currentFont || "").toLowerCase() === modelData.toLowerCase()

          width: Math.max(0, fontListView.width - 10)
          height: 34
          radius: 6
          color: isSelected
            ? Qt.alpha(Style.accent, 0.14)
            : (rowMouse.containsMouse ? Style.surfaceHover : "transparent")
          border.color: isSelected ? Qt.alpha(Style.accent, 0.45) : "transparent"
          border.width: 1

          RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 8

            Text {
              text: isSelected ? "󰄬" : ""
              font.pixelSize: Config.appFontSize(13)
              color: Style.accent
              Layout.preferredWidth: 14
              horizontalAlignment: Text.AlignHCenter
            }

            Text {
              text: modelData
              font.family: Style.fontText
              font.pixelSize: Config.appFontSize(12)
              font.weight: isSelected ? Font.DemiBold : Font.Normal
              color: isSelected ? Style.accent : Style.textPrimary
              elide: Text.ElideRight
              Layout.fillWidth: true
            }

            Text {
              text: root.previewText
              font.family: modelData
              font.pixelSize: Config.appFontSize(13)
              color: isSelected ? Style.accent : Style.textSecondary
              elide: Text.ElideRight
              horizontalAlignment: Text.AlignRight
              Layout.maximumWidth: 120
            }
          }

          MouseArea {
            id: rowMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.fontSelected(modelData)
          }
        }

        Text {
          anchors.centerIn: parent
          visible: fontListView.count === 0
          text: root.allFonts.length === 0 ? "Yüklü font bulunamadı." : "Eşleşen font bulunamadı."
          font.family: Style.fontText
          font.pixelSize: Config.appFontSize(12)
          color: Style.textMuted
        }
      }
    }
  }
}
