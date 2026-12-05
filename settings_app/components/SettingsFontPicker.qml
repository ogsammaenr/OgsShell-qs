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
  property var expandedGroups: ({})
  property int groupCount: 0

  signal fontSelected(string family)

  // Style/weight/NF tokens that stay merged under their 1-word family root
  readonly property var _nonSplitSecondWord: /^(thin|extralight|ultralight|light|regular|normal|medium|semibold|demibold|bold|extrabold|ultrabold|black|heavy|italic|oblique|condensed|narrow|wide|extended|nf|nfm|nfp|nerd|ui|lt|md|bk|th|blk|med)$/i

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

  // Dynamically clusters installed fonts into collapsible family groups
  // Intentionally independent of root.currentFont so selecting a font never resets ListView scroll
  readonly property var groupedData: {
    let fonts = root.filteredFonts || []
    let c1 = {}
    let c2 = {}

    for (let i = 0; i < fonts.length; i++) {
      let w = fonts[i].split(/\s+/)
      if (w.length === 0) continue
      let k1 = w[0].toLowerCase()
      c1[k1] = (c1[k1] || 0) + 1
      if (w.length >= 2) {
        let k2 = (w[0] + " " + w[1]).toLowerCase()
        c2[k2] = (c2[k2] || 0) + 1
      }
    }

    let buckets = {}
    let bucketOrder = []
    let displayNames = {}

    for (let i = 0; i < fonts.length; i++) {
      let f = fonts[i]
      let w = f.split(/\s+/)
      let k1 = w[0].toLowerCase()
      let groupKey = ""
      let groupLabel = ""

      if (w.length >= 2) {
        let k2 = (w[0] + " " + w[1]).toLowerCase()
        if ((c2[k2] || 0) >= 2 && !root._nonSplitSecondWord.test(w[1])) {
          groupKey = k2
          groupLabel = w[0] + " " + w[1]
        }
      }

      if (!groupKey) {
        if ((c1[k1] || 0) >= 2) {
          groupKey = k1
          groupLabel = w[0]
        } else {
          groupKey = "__single__:" + f.toLowerCase()
          groupLabel = f
        }
      }

      if (!buckets[groupKey]) {
        buckets[groupKey] = []
        bucketOrder.push(groupKey)
        displayNames[groupKey] = groupLabel
      }
      buckets[groupKey].push(f)
    }

    let entries = []
    let fontToGroup = {}

    for (let i = 0; i < bucketOrder.length; i++) {
      let key = bucketOrder[i]
      let members = buckets[key]
      if (members.length === 1) {
        let single = members[0]
        entries.push({
          "kind": "font",
          "key": single.toLowerCase(),
          "label": single,
          "family": single,
          "indented": false
        })
      } else {
        let label = displayNames[key]
        let labelLower = label.toLowerCase()
        let previewFont = members[0]

        for (let j = 0; j < members.length; j++) {
          let ml = members[j].toLowerCase()
          fontToGroup[ml] = key
          if (ml === labelLower) previewFont = members[j]
        }

        entries.push({
          "kind": "group",
          "key": key,
          "label": label,
          "previewFont": previewFont,
          "count": members.length,
          "members": members
        })
      }
    }

    // Keep alphabetical order when browsing; preserve search relevance order when searching
    if ((root.searchQuery || "").trim().length === 0) {
      entries.sort(function(a, b) {
        return a.label.localeCompare(b.label, undefined, { sensitivity: "base" })
      })
    }

    return {
      "entries": entries,
      "fontToGroup": fontToGroup
    }
  }

  // Lookup active font's parent group key reactively without rebuilding displayItems
  readonly property string activeGroupKey: {
    let cur = (root.currentFont || "").toLowerCase()
    if (!cur || !root.groupedData || !root.groupedData.fontToGroup) return ""
    return root.groupedData.fontToGroup[cur] || ""
  }

  // Flattened virtualized list model (groups + expanded group children)
  readonly property var displayItems: {
    let entries = (root.groupedData && root.groupedData.entries) ? root.groupedData.entries : []
    let q = (root.searchQuery || "").trim()
    let autoExpandSearch = q.length > 0 && root.filteredFonts.length <= 24
    let expMap = root.expandedGroups || {}
    let out = []

    for (let i = 0; i < entries.length; i++) {
      let e = entries[i]
      if (e.kind === "group") {
        let manualState = expMap[e.key]
        let isOpen = (manualState !== undefined) ? !!manualState : autoExpandSearch
        out.push({
          "kind": "group",
          "key": e.key,
          "label": e.label,
          "family": e.previewFont,
          "count": e.count,
          "isExpanded": isOpen,
          "indented": false
        })
        if (isOpen) {
          for (let j = 0; j < e.members.length; j++) {
            let fam = e.members[j]
            out.push({
              "kind": "font",
              "key": fam.toLowerCase(),
              "label": fam,
              "family": fam,
              "count": 0,
              "isExpanded": false,
              "indented": true
            })
          }
        }
      } else {
        out.push({
          "kind": "font",
          "key": e.key,
          "label": e.label,
          "family": e.family,
          "count": 0,
          "isExpanded": false,
          "indented": false
        })
      }
    }
    return out
  }

  readonly property bool hasAnyExpandedGroup: {
    let items = root.displayItems || []
    for (let i = 0; i < items.length; i++) {
      if (items[i].kind === "group" && items[i].isExpanded) return true
    }
    return false
  }

  function findGroupRowIndex(groupKey) {
    let items = root.displayItems || []
    for (let i = 0; i < items.length; i++) {
      if (items[i].kind === "group" && items[i].key === groupKey) return i
    }
    return -1
  }

  function toggleGroup(groupKey, currentlyOpen) {
    let willOpen = !currentlyOpen
    let next = Object.assign({}, root.expandedGroups || {})
    next[groupKey] = willOpen
    root.expandedGroups = next

    Qt.callLater(function() {
      let idx = root.findGroupRowIndex(groupKey)
      if (idx >= 0) {
        fontListView.positionViewAtIndex(idx, ListView.Beginning)
      }
    })
  }

  function collapseAllGroups() {
    let q = (root.searchQuery || "").trim()
    let autoExpandSearch = q.length > 0 && root.filteredFonts.length <= 24
    if (!autoExpandSearch) {
      root.expandedGroups = {}
      return
    }
    let next = {}
    let entries = (root.groupedData && root.groupedData.entries) ? root.groupedData.entries : []
    for (let i = 0; i < entries.length; i++) {
      if (entries[i].kind === "group") next[entries[i].key] = false
    }
    root.expandedGroups = next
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
    let grp = root.activeGroupKey
    let items = root.displayItems || []
    for (let i = 0; i < items.length; i++) {
      let it = items[i]
      if ((it.kind === "font" && it.family.toLowerCase() === cur)
          || (it.kind === "group" && grp !== "" && it.key === grp)) {
        fontListView.positionViewAtIndex(i, ListView.Center)
        return
      }
    }
  }

  Component.onCompleted: refreshFonts()

  onGroupedDataChanged: {
    if ((root.searchQuery || "").trim().length === 0) {
      let entries = (groupedData && groupedData.entries) ? groupedData.entries : []
      let g = 0
      for (let i = 0; i < entries.length; i++) {
        if (entries[i].kind === "group") g++
      }
      root.groupCount = g
    }
  }

  onSearchQueryChanged: {
    // Reset manual expand overrides when search query changes so auto-expand rules stay natural
    root.expandedGroups = {}
  }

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
      root.expandedGroups = {}
    }
  }

  Layout.fillWidth: true
  spacing: 8

  // =========================================================================
  // Header Row (Title + Dynamic Group / Font Count)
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
      text: (root.groupCount > 0 ? (root.groupCount + " grup · ") : "") + root.allFonts.length + " font"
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
  // Expandable Grouped & Searchable System Font Browser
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

      // Search & Collapse Bar
      RowLayout {
        Layout.fillWidth: true
        spacing: 6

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
                text: "Font veya grup ara... (örn. Noto, Geist, Inter)"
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

        // Collapse All Groups Button (shown when any group is open)
        Rectangle {
          visible: root.hasAnyExpandedGroup
          implicitHeight: Math.max(32, Config.appRowHeight(32))
          implicitWidth: collapseTxt.implicitWidth + 16
          radius: 7
          color: collapseMouse.containsMouse ? Style.surfaceHover : Style.appCard
          border.color: Style.appBorder
          border.width: 1

          Text {
            id: collapseTxt
            anchors.centerIn: parent
            text: "󰘕 Daralt"
            font.family: Style.fontText
            font.pixelSize: Config.appFontSize(11)
            font.weight: Font.Medium
            color: Style.textSecondary
          }

          MouseArea {
            id: collapseMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.collapseAllGroups()
          }
        }
      }

      // Virtualized Grouped System Fonts ListView
      ListView {
        id: fontListView
        Layout.fillWidth: true
        implicitHeight: Math.min(280, Math.max(48, count * 36))
        clip: true
        spacing: 2
        boundsBehavior: Flickable.StopAtBounds
        cacheBuffer: 180
        model: root.displayItems

        ScrollBar.vertical: ScrollBar {
          policy: ScrollBar.AsNeeded
          width: 6
        }

        delegate: Rectangle {
          required property var modelData
          readonly property bool isGroupRow: modelData.kind === "group"
          readonly property bool isSelected: !isGroupRow && (root.currentFont || "").toLowerCase() === (modelData.family || "").toLowerCase()
          readonly property bool groupHasActive: isGroupRow && root.activeGroupKey !== "" && root.activeGroupKey === modelData.key

          width: Math.max(0, fontListView.width - 10)
          height: 34
          radius: 6
          color: isSelected
            ? Qt.alpha(Style.accent, 0.14)
            : (groupHasActive
                ? Qt.alpha(Style.accent, 0.08)
                : (rowMouse.containsMouse
                    ? Style.surfaceHover
                    : (isGroupRow ? Qt.alpha(Style.appCard, 0.72) : "transparent")))
          border.color: isSelected
            ? Qt.alpha(Style.accent, 0.45)
            : (groupHasActive
                ? Qt.alpha(Style.accent, 0.30)
                : (isGroupRow ? Style.appBorder : "transparent"))
          border.width: (isSelected || groupHasActive || isGroupRow) ? 1 : 0

          // Subtle tree indentation guide for fonts inside an expanded group
          Rectangle {
            visible: !isGroupRow && !!modelData.indented
            anchors.left: parent.left
            anchors.leftMargin: 16
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.topMargin: 5
            anchors.bottomMargin: 5
            width: 2
            radius: 1
            color: isSelected ? Style.accent : Style.appBorder
          }

          RowLayout {
            anchors.fill: parent
            anchors.leftMargin: (!isGroupRow && modelData.indented) ? 26 : 10
            anchors.rightMargin: 10
            spacing: 8

            // Leading Icon: Group Chevron or Font Checkmark
            Text {
              text: isGroupRow ? "󰅂" : (isSelected ? "󰄬" : "")
              font.pixelSize: Config.appFontSize(isGroupRow ? 14 : 13)
              color: (isSelected || groupHasActive || (isGroupRow && modelData.isExpanded))
                ? Style.accent
                : Style.textMuted
              Layout.preferredWidth: 14
              horizontalAlignment: Text.AlignHCenter
              rotation: (isGroupRow && modelData.isExpanded) ? 90 : 0
              Behavior on rotation { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
            }

            // Label (Group Name or Font Family Name)
            Text {
              text: modelData.label || ""
              font.family: Style.fontText
              font.pixelSize: Config.appFontSize(12)
              font.weight: (isGroupRow || isSelected) ? Font.DemiBold : Font.Normal
              color: (isSelected || groupHasActive) ? Style.accent : Style.textPrimary
              elide: Text.ElideRight
              Layout.fillWidth: true
            }

            // Group Variant Count Badge
            Rectangle {
              visible: isGroupRow
              height: Math.max(18, Config.appFontSize(10) + 8)
              implicitWidth: countTxt.implicitWidth + 12
              radius: height / 2
              color: groupHasActive ? Qt.alpha(Style.accent, 0.18) : Style.appBackground
              border.color: groupHasActive ? Qt.alpha(Style.accent, 0.4) : Style.appBorder
              border.width: 1

              Text {
                id: countTxt
                anchors.centerIn: parent
                text: "" + (modelData.count || 0)
                font.family: Style.fontText
                font.pixelSize: Config.appFontSize(10)
                font.weight: Font.DemiBold
                color: groupHasActive ? Style.accent : Style.textMuted
              }
            }

            // Live Typeface Preview
            Text {
              text: root.previewText
              font.family: modelData.family || Style.fontText
              font.pixelSize: Config.appFontSize(13)
              color: (isSelected || groupHasActive) ? Style.accent : Style.textSecondary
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
            onClicked: {
              if (isGroupRow) {
                root.toggleGroup(modelData.key, !!modelData.isExpanded)
              } else {
                root.fontSelected(modelData.family)
              }
            }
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
