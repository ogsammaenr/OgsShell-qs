import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../theme"
import "../backend"

Item {
  id: root

  property var ipc: null
  property var initialRule: null
  property bool isNewRule: true

  signal saveRequested(var ruleObj)
  signal cancelRequested()
  signal notifyToast(string msg, bool isErr)

  implicitHeight: editorCol.implicitHeight + 24

  // =========================================================================
  // Working Form State
  // =========================================================================
  property string ruleId: ""
  property string ruleName: ""
  property string ruleDesc: ""
  property bool ruleEnabled: true

  // Match inputs + smart mode ("exact" | "contains" | "regex")
  property string matchClassRaw: ""
  property string matchClassMode: "exact"
  property string matchTitleRaw: ""
  property string matchTitleMode: "exact"
  property string matchInitClassRaw: ""
  property string matchInitClassMode: "exact"
  property string matchInitTitleRaw: ""
  property string matchInitTitleMode: "exact"
  property string matchWorkspace: ""
  property string matchTag: ""
  // Tri-state booleans: "any" | "true" | "false"
  property string matchXWayland: "any"
  property string matchFloat: "any"
  property string matchFullscreen: "any"
  property string matchPin: "any"

  // Core Effects
  property bool effFloat: false
  property bool effTile: false
  property bool effCenter: false
  property bool effPin: false
  property bool effSizeEnabled: false
  property string effSizeW: "880"
  property string effSizeH: "580"
  property bool effMoveEnabled: false
  property string effMoveX: ""
  property string effMoveY: ""
  property string effWorkspace: ""

  property bool effOpacityEnabled: false
  property real effOpacityActive: 0.95
  property real effOpacityInactive: 0.85
  property bool effOpacityOverride: false
  property bool effNoBlur: false
  property bool effNoShadow: false
  property bool effBorderSizeEnabled: false
  property int effBorderSize: 0
  property bool effRoundingEnabled: false
  property int effRounding: 0

  // Advanced Effects
  property bool effNoAnim: false
  property string effAnimation: ""
  property string effSuppressEvent: ""
  property bool effKeepAspectRatio: false
  property bool effStayFocused: false
  property bool effNoFocus: false
  property string effIdleInhibit: ""
  property bool effFullscreen: false
  property bool effMaximize: false

  // Raw Effects list: [{ key: "", value: "" }]
  property var rawEffectsList: []
  property string newRawKey: ""
  property string newRawVal: ""

  // Window Picker State
  property bool showActiveWindows: false
  property string activeWinFilter: ""
  property bool waitingScreenPick: false
  property var pickedSuggestion: null // { class, initial_class, title, width, height }

  readonly property var matchModeOptions: [
    { "id": "exact", "label": "Tam Eşleş" },
    { "id": "contains", "label": "İçerir" },
    { "id": "regex", "label": "Regex" }
  ]

  readonly property var triStateOptions: [
    { "id": "any", "label": "Herhangi" },
    { "id": "true", "label": "Evet" },
    { "id": "false", "label": "Hayır" }
  ]

  readonly property var idleInhibitOptions: [
    { "id": "", "label": "Yok" },
    { "id": "focus", "label": "Odaktayken" },
    { "id": "fullscreen", "label": "Tam Ekranda" },
    { "id": "always", "label": "Her Zaman" }
  ]

  readonly property var filteredActiveWindows: {
    let list = (ipc && ipc.activeWindows) ? ipc.activeWindows : []
    let q = (activeWinFilter || "").trim().toLowerCase()
    if (q.length === 0) return list
    let out = []
    for (let i = 0; i < list.length; i++) {
      let w = list[i]
      let hay = ((w.class || "") + " " + (w.title || "") + " " + (w.initial_class || "")).toLowerCase()
      if (hay.indexOf(q) !== -1) out.push(w)
    }
    return out
  }

  // =========================================================================
  // Regex Helpers (Smart Mode <-> Hyprland Regex)
  // =========================================================================
  function escapeRegexLiteral(s) {
    return (s || "").replace(/[.*+?^${}()|[\]\\]/g, "\\$&")
  }

  function unescapeRegexLiteral(s) {
    return (s || "").replace(/\\([.*+?^${}()|[\]\\])/g, "$1")
  }

  function compileMatchRegex(rawText, mode) {
    let v = (rawText || "").trim()
    if (v.length === 0) return ""
    if (mode === "exact") {
      return "^(" + escapeRegexLiteral(v) + ")$"
    }
    if (mode === "contains") {
      return escapeRegexLiteral(v)
    }
    return v
  }

  function parseMatchRegex(regexStr, savedMode) {
    let s = (regexStr || "").trim()
    if (s.length === 0) {
      return { "raw": "", "mode": savedMode || "exact" }
    }
    if (savedMode === "exact") {
      let m = s.match(/^\^\((.*)\)\$$/)
      if (m) return { "raw": unescapeRegexLiteral(m[1]), "mode": "exact" }
      let m2 = s.match(/^\^(.*)\$$/)
      if (m2) return { "raw": unescapeRegexLiteral(m2[1]), "mode": "exact" }
      return { "raw": s, "mode": "regex" }
    }
    if (savedMode === "contains") {
      return { "raw": unescapeRegexLiteral(s), "mode": "contains" }
    }
    if (savedMode === "regex") {
      return { "raw": s, "mode": "regex" }
    }
    // Auto-detect if no saved mode
    let autoM = s.match(/^\^\(([^|()]+)\)\$$/)
    if (autoM) return { "raw": unescapeRegexLiteral(autoM[1]), "mode": "exact" }
    return { "raw": s, "mode": "regex" }
  }

  function boolPtrToTri(val) {
    if (val === true) return "true"
    if (val === false) return "false"
    return "any"
  }

  function triToBoolPtr(tri) {
    if (tri === "true") return true
    if (tri === "false") return false
    return undefined
  }

  // =========================================================================
  // Hydrate Form from Rule
  // =========================================================================
  function loadRule(ruleObj, asNew) {
    root.isNewRule = !!asNew
    root.pickedSuggestion = null
    root.showActiveWindows = false
    root.waitingScreenPick = false

    let r = ruleObj || {}
    let m = r.match || {}
    let modes = r.match_modes || {}
    let e = r.effects || {}

    root.ruleId = asNew ? "" : (r.id || "")
    root.ruleName = r.name || ""
    root.ruleDesc = r.description || ""
    root.ruleEnabled = (r.enabled !== undefined) ? !!r.enabled : true

    let pClass = parseMatchRegex(m.class || "", modes.class)
    root.matchClassRaw = pClass.raw
    root.matchClassMode = pClass.mode

    let pTitle = parseMatchRegex(m.title || "", modes.title)
    root.matchTitleRaw = pTitle.raw
    root.matchTitleMode = pTitle.mode

    let pIC = parseMatchRegex(m.initial_class || "", modes.initial_class)
    root.matchInitClassRaw = pIC.raw
    root.matchInitClassMode = pIC.mode

    let pIT = parseMatchRegex(m.initial_title || "", modes.initial_title)
    root.matchInitTitleRaw = pIT.raw
    root.matchInitTitleMode = pIT.mode

    root.matchWorkspace = m.workspace || ""
    root.matchTag = m.tag || ""
    root.matchXWayland = boolPtrToTri(m.xwayland)
    root.matchFloat = boolPtrToTri(m.float)
    root.matchFullscreen = boolPtrToTri(m.fullscreen)
    root.matchPin = boolPtrToTri(m.pin)

    root.effFloat = !!e.float
    root.effTile = !!e.tile
    root.effCenter = !!e.center
    root.effPin = !!e.pin

    let sz = e.size || {}
    root.effSizeEnabled = !!sz.enabled
    root.effSizeW = sz.width ? ("" + sz.width) : "880"
    root.effSizeH = sz.height ? ("" + sz.height) : "580"

    let mv = e.move || {}
    root.effMoveEnabled = !!mv.enabled
    root.effMoveX = mv.x ? ("" + mv.x) : ""
    root.effMoveY = mv.y ? ("" + mv.y) : ""

    root.effWorkspace = e.workspace || ""

    let op = e.opacity || {}
    root.effOpacityEnabled = !!op.enabled
    root.effOpacityActive = (op.active !== undefined && Number(op.active) > 0) ? Number(op.active) : 0.95
    root.effOpacityInactive = (op.inactive !== undefined && Number(op.inactive) > 0) ? Number(op.inactive) : 0.85
    root.effOpacityOverride = !!op.override

    root.effNoBlur = !!e.no_blur
    root.effNoShadow = !!e.no_shadow

    root.effBorderSizeEnabled = (e.border_size !== undefined && e.border_size !== null)
    root.effBorderSize = root.effBorderSizeEnabled ? Number(e.border_size) : 0

    root.effRoundingEnabled = (e.rounding !== undefined && e.rounding !== null)
    root.effRounding = root.effRoundingEnabled ? Number(e.rounding) : 0

    root.effNoAnim = !!e.no_anim
    root.effAnimation = e.animation || ""
    root.effSuppressEvent = e.suppress_event || ""
    root.effKeepAspectRatio = !!e.keep_aspect_ratio
    root.effStayFocused = !!e.stay_focused
    root.effNoFocus = !!e.no_focus
    root.effIdleInhibit = e.idle_inhibit || ""
    root.effFullscreen = !!e.fullscreen
    root.effMaximize = !!e.maximize

    let rawArr = []
    if (e.raw_effects && typeof e.raw_effects === "object") {
      let keys = Object.keys(e.raw_effects).sort()
      for (let i = 0; i < keys.length; i++) {
        rawArr.push({ "key": keys[i], "value": "" + e.raw_effects[keys[i]] })
      }
    }
    root.rawEffectsList = rawArr
    root.newRawKey = ""
    root.newRawVal = ""
  }

  function applyPickedWindow(winInfo) {
    if (!winInfo) return
    let cls = (winInfo["class"] || winInfo.initial_class || "").trim()
    if (cls.length > 0) {
      root.matchClassMode = "exact"
      root.matchClassRaw = cls
      if (root.ruleName.trim().length === 0) {
        root.ruleName = cls
      }
    }
    root.pickedSuggestion = {
      "class": cls,
      "initial_class": (winInfo.initial_class || cls).trim(),
      "title": (winInfo.title || "").trim(),
      "width": Number(winInfo.width || (winInfo.size ? winInfo.size[0] : 0) || 0),
      "height": Number(winInfo.height || (winInfo.size ? winInfo.size[1] : 0) || 0)
    }
    root.showActiveWindows = false
  }

  // =========================================================================
  // Build Rule Payload & Live Lua Preview
  // =========================================================================
  function buildRuleObject() {
    let matchObj = {}
    let modesObj = {}

    let cRegex = compileMatchRegex(root.matchClassRaw, root.matchClassMode)
    if (cRegex.length > 0) { matchObj.class = cRegex; modesObj.class = root.matchClassMode }

    let tRegex = compileMatchRegex(root.matchTitleRaw, root.matchTitleMode)
    if (tRegex.length > 0) { matchObj.title = tRegex; modesObj.title = root.matchTitleMode }

    let icRegex = compileMatchRegex(root.matchInitClassRaw, root.matchInitClassMode)
    if (icRegex.length > 0) { matchObj.initial_class = icRegex; modesObj.initial_class = root.matchInitClassMode }

    let itRegex = compileMatchRegex(root.matchInitTitleRaw, root.matchInitTitleMode)
    if (itRegex.length > 0) { matchObj.initial_title = itRegex; modesObj.initial_title = root.matchInitTitleMode }

    if (root.matchWorkspace.trim().length > 0) matchObj.workspace = root.matchWorkspace.trim()
    if (root.matchTag.trim().length > 0) matchObj.tag = root.matchTag.trim()

    let xw = triToBoolPtr(root.matchXWayland)
    if (xw !== undefined) matchObj.xwayland = xw
    let fl = triToBoolPtr(root.matchFloat)
    if (fl !== undefined) matchObj.float = fl
    let fs = triToBoolPtr(root.matchFullscreen)
    if (fs !== undefined) matchObj.fullscreen = fs
    let pn = triToBoolPtr(root.matchPin)
    if (pn !== undefined) matchObj.pin = pn

    let rawMap = {}
    let hasRaw = false
    for (let i = 0; i < root.rawEffectsList.length; i++) {
      let rk = (root.rawEffectsList[i].key || "").trim()
      let rv = (root.rawEffectsList[i].value || "").trim()
      if (rk.length > 0) {
        rawMap[rk] = rv
        hasRaw = true
      }
    }

    let effectsObj = {
      "float": root.effFloat,
      "tile": root.effTile,
      "center": root.effCenter,
      "pin": root.effPin,
      "size": {
        "enabled": root.effSizeEnabled,
        "width": root.effSizeW.trim(),
        "height": root.effSizeH.trim()
      },
      "move": {
        "enabled": root.effMoveEnabled,
        "x": root.effMoveX.trim(),
        "y": root.effMoveY.trim()
      },
      "workspace": root.effWorkspace.trim(),
      "opacity": {
        "enabled": root.effOpacityEnabled,
        "active": Math.round(root.effOpacityActive * 100) / 100,
        "inactive": Math.round(root.effOpacityInactive * 100) / 100,
        "override": root.effOpacityOverride
      },
      "no_blur": root.effNoBlur,
      "no_shadow": root.effNoShadow,
      "no_anim": root.effNoAnim,
      "animation": root.effAnimation.trim(),
      "suppress_event": root.effSuppressEvent.trim(),
      "keep_aspect_ratio": root.effKeepAspectRatio,
      "stay_focused": root.effStayFocused,
      "no_focus": root.effNoFocus,
      "idle_inhibit": root.effIdleInhibit,
      "fullscreen": root.effFullscreen,
      "maximize": root.effMaximize
    }
    if (root.effBorderSizeEnabled) effectsObj.border_size = root.effBorderSize
    if (root.effRoundingEnabled) effectsObj.rounding = root.effRounding
    if (hasRaw) effectsObj.raw_effects = rawMap

    return {
      "id": root.ruleId,
      "name": root.ruleName.trim(),
      "description": root.ruleDesc.trim(),
      "enabled": root.ruleEnabled,
      "match": matchObj,
      "match_modes": modesObj,
      "effects": effectsObj
    }
  }

  function luaQuote(s) {
    return "\"" + ("" + s).replace(/\\/g, "\\\\").replace(/"/g, "\\\"").replace(/\n/g, "\\n") + "\""
  }

  readonly property string liveLuaPreview: {
    // Depend explicitly on form properties so preview stays live
    let obj = buildRuleObject()
    let idPreview = obj.id && obj.id.length > 0 ? obj.id : "wr_yeni"
    let lines = []
    lines.push("hl.window_rule({")
    lines.push("  name = " + luaQuote("ogsshell-" + idPreview) + ",")
    lines.push("  enabled = " + (obj.enabled ? "true" : "false") + ",")
    lines.push("  match = {")
    let mKeys = ["class", "title", "initial_class", "initial_title", "workspace", "tag", "xwayland", "float", "fullscreen", "pin"]
    for (let i = 0; i < mKeys.length; i++) {
      let k = mKeys[i]
      if (obj.match[k] !== undefined && obj.match[k] !== "") {
        let v = obj.match[k]
        lines.push("    " + k + " = " + (typeof v === "boolean" ? (v ? "true" : "false") : luaQuote(v)) + ",")
      }
    }
    lines.push("  },")
    let e = obj.effects
    if (e.float) lines.push("  float = true,")
    if (e.tile) lines.push("  tile = true,")
    if (e.center) lines.push("  center = true,")
    if (e.pin) lines.push("  pin = true,")
    if (e.size.enabled && e.size.width && e.size.height) {
      if (/^\d+$/.test(e.size.width) && /^\d+$/.test(e.size.height)) {
        lines.push("  size = { " + e.size.width + ", " + e.size.height + " },")
      } else {
        lines.push("  size = " + luaQuote(e.size.width + " " + e.size.height) + ",")
      }
    }
    if (e.move.enabled && e.move.x && e.move.y) {
      lines.push("  move = " + luaQuote(e.move.x + " " + e.move.y) + ",")
    }
    if (e.workspace) lines.push("  workspace = " + luaQuote(e.workspace) + ",")
    if (e.opacity.enabled) {
      let a = Number(e.opacity.active).toFixed(2)
      let ia = Number(e.opacity.inactive).toFixed(2)
      let opS = e.opacity.override ? (a + " override " + ia + " override") : (a + " " + ia)
      lines.push("  opacity = " + luaQuote(opS) + ",")
    }
    if (e.no_blur) lines.push("  no_blur = true,")
    if (e.no_shadow) lines.push("  no_shadow = true,")
    if (e.border_size !== undefined) lines.push("  border_size = " + e.border_size + ",")
    if (e.rounding !== undefined) lines.push("  rounding = " + e.rounding + ",")
    if (e.no_anim) lines.push("  no_anim = true,")
    if (e.animation) lines.push("  animation = " + luaQuote(e.animation) + ",")
    if (e.suppress_event) lines.push("  suppress_event = " + luaQuote(e.suppress_event) + ",")
    if (e.keep_aspect_ratio) lines.push("  keep_aspect_ratio = true,")
    if (e.stay_focused) lines.push("  stay_focused = true,")
    if (e.no_focus) lines.push("  no_focus = true,")
    if (e.idle_inhibit) lines.push("  idle_inhibit = " + luaQuote(e.idle_inhibit) + ",")
    if (e.fullscreen) lines.push("  fullscreen = true,")
    if (e.maximize) lines.push("  maximize = true,")
    if (e.raw_effects) {
      let rKeys = Object.keys(e.raw_effects).sort()
      for (let j = 0; j < rKeys.length; j++) {
        let rk = rKeys[j]
        let rv = (e.raw_effects[rk] || "").trim()
        let formatted = (rv === "true" || rv === "false" || /^-?\d+(\.\d+)?$/.test(rv)) ? rv : luaQuote(rv)
        lines.push("  " + rk + " = " + formatted + ",")
      }
    }
    lines.push("})")
    return lines.join("\n")
  }

  function submitForm() {
    let obj = buildRuleObject()
    if (!obj.name || obj.name.length === 0) {
      root.notifyToast("Lütfen kural için bir ad girin.", true)
      return
    }
    if (Object.keys(obj.match).length === 0) {
      root.notifyToast("En az bir eşleşme kriteri (örn. Sınıf veya Başlık) belirtmelisiniz.", true)
      return
    }
    if (obj.effects.size.enabled && (!obj.effects.size.width || !obj.effects.size.height)) {
      root.notifyToast("Boyut kuralı açıkken genişlik ve yükseklik girilmelidir.", true)
      return
    }
    if (obj.effects.move.enabled && (!obj.effects.move.x || !obj.effects.move.y)) {
      root.notifyToast("Konum kuralı açıkken X ve Y değerleri girilmelidir.", true)
      return
    }
    root.saveRequested(obj)
  }

  // Listen for Screen Pick Result from WindowInspectorOverlay
  Connections {
    target: root.ipc
    function onWindowPicked(payload) {
      if (!root.waitingScreenPick) return
      root.waitingScreenPick = false
      if (!payload || payload.cancelled) {
        root.notifyToast("Pencere seçimi iptal edildi.", false)
        return
      }
      root.applyPickedWindow(payload)
      root.notifyToast("Pencere yakalandı: " + (payload.class || ""), false)
    }
  }

  onInitialRuleChanged: {
    if (initialRule !== null) {
      loadRule(initialRule, isNewRule)
    }
  }

  // =========================================================================
  // Reusable Inline Styled Input Component
  // =========================================================================
  component RuleTextField: Rectangle {
    id: tfWrap
    property string text: ""
    property string placeholder: ""
    property bool monospace: false
    signal edited(string newText)

    // Keep TextInput synchronized with external property bindings without breaking them
    onTextChanged: {
      if (tfInput.text !== text) {
        tfInput.text = text
      }
    }

    Layout.fillWidth: true
    implicitHeight: Math.max(34, Config.appRowHeight(34))
    radius: 8
    color: Style.appBackground
    border.color: tfInput.activeFocus ? Style.accent : Style.appBorder
    border.width: 1

    Behavior on border.color { ColorAnimation { duration: 120 } }

    TextInput {
      id: tfInput
      anchors.fill: parent
      anchors.leftMargin: 10
      anchors.rightMargin: 10
      verticalAlignment: TextInput.AlignVCenter
      color: Style.textPrimary
      font.family: tfWrap.monospace ? "JetBrainsMono Nerd Font, monospace" : Style.fontText
      font.pixelSize: Config.appFontSize(12)
      clip: true
      selectByMouse: true
      Component.onCompleted: text = tfWrap.text
      onTextEdited: {
        tfWrap.edited(text)
      }

      Text {
        anchors.fill: parent
        verticalAlignment: Text.AlignVCenter
        text: tfWrap.placeholder
        font.family: Style.fontText
        font.pixelSize: Config.appFontSize(12)
        color: Style.textMuted
        visible: tfInput.text.length === 0
        elide: Text.ElideRight
      }
    }
  }

  // Reusable Smart Match Row (Label + Mode Pills + Input)
  component SmartMatchField: Item {
    id: smf
    property string label: ""
    property string placeholder: ""
    property string valueText: ""
    property string mode: "exact"
    property bool showDivider: true
    signal valueEdited(string val)
    signal modeSelected(string newMode)

    Layout.fillWidth: true
    implicitHeight: smfCol.implicitHeight + (Config.appSpace(11) * 2)

    ColumnLayout {
      id: smfCol
      anchors.fill: parent
      anchors.leftMargin: 14
      anchors.rightMargin: 14
      anchors.topMargin: Config.appSpace(11)
      anchors.bottomMargin: Config.appSpace(11)
      spacing: 7

      RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Text {
          text: smf.label
          font.family: Style.fontText
          font.pixelSize: Config.appFontSize(12)
          font.weight: Font.Medium
          color: Style.textPrimary
          Layout.fillWidth: true
        }

        // Mode Pills: Tam Eşleş / İçerir / Regex
        RowLayout {
          spacing: 4

          Repeater {
            model: root.matchModeOptions
            delegate: Rectangle {
              required property var modelData
              readonly property bool isSel: smf.mode === modelData.id
              implicitWidth: modeLbl.implicitWidth + 14
              implicitHeight: Math.max(22, Config.appFontSize(10) + 12)
              radius: 6
              color: isSel ? Qt.alpha(Style.accent, 0.18) : (mPillMouse.containsMouse ? Style.surfaceHover : Style.appBackground)
              border.color: isSel ? Style.accent : Style.appBorder
              border.width: 1

              Text {
                id: modeLbl
                anchors.centerIn: parent
                text: modelData.label
                font.family: Style.fontText
                font.pixelSize: Config.appFontSize(10)
                font.weight: isSel ? Font.DemiBold : Font.Normal
                color: isSel ? Style.accent : Style.textMuted
              }

              MouseArea {
                id: mPillMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: smf.modeSelected(modelData.id)
              }
            }
          }
        }
      }

      RuleTextField {
        text: smf.valueText
        placeholder: smf.placeholder
        monospace: smf.mode === "regex"
        onEdited: t => smf.valueEdited(t)
      }
    }

    Rectangle {
      visible: smf.showDivider
      anchors.bottom: parent.bottom
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.leftMargin: 14
      anchors.rightMargin: 14
      height: 1
      color: Style.appBorder
      opacity: 0.7
    }
  }

  // Reusable Tri-State Selector Row
  component TriStateRow: Item {
    id: tsr
    property string title: ""
    property string currentVal: "any"
    property bool showDivider: true
    signal valuePicked(string val)

    Layout.fillWidth: true
    implicitHeight: Config.appRowHeight(44)

    RowLayout {
      anchors.fill: parent
      anchors.leftMargin: 14
      anchors.rightMargin: 14
      spacing: 10

      Text {
        text: tsr.title
        font.family: Style.fontText
        font.pixelSize: Config.appFontSize(12)
        font.weight: Font.Medium
        color: Style.textPrimary
        Layout.fillWidth: true
      }

      RowLayout {
        spacing: 4
        Repeater {
          model: root.triStateOptions
          delegate: Rectangle {
            required property var modelData
            readonly property bool isSel: tsr.currentVal === modelData.id
            implicitWidth: triLbl.implicitWidth + 16
            implicitHeight: Math.max(24, Config.appFontSize(11) + 12)
            radius: 6
            color: isSel ? Qt.alpha(Style.accent, 0.18) : (triMouse.containsMouse ? Style.surfaceHover : Style.appBackground)
            border.color: isSel ? Style.accent : Style.appBorder
            border.width: 1

            Text {
              id: triLbl
              anchors.centerIn: parent
              text: modelData.label
              font.family: Style.fontText
              font.pixelSize: Config.appFontSize(11)
              font.weight: isSel ? Font.DemiBold : Font.Normal
              color: isSel ? Style.accent : Style.textMuted
            }

            MouseArea {
              id: triMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: tsr.valuePicked(modelData.id)
            }
          }
        }
      }
    }

    Rectangle {
      visible: tsr.showDivider
      anchors.bottom: parent.bottom
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.leftMargin: 14
      anchors.rightMargin: 14
      height: 1
      color: Style.appBorder
      opacity: 0.7
    }
  }

  // =========================================================================
  // MAIN EDITOR BODY
  // =========================================================================
  ColumnLayout {
    id: editorCol
    width: parent.width
    spacing: 18

    // Top Navigation & Save Header
    RowLayout {
      Layout.fillWidth: true
      spacing: 10

      SettingsButton {
        text: "Kurallara Dön"
        iconText: "󰁍"
        onClicked: root.cancelRequested()
      }

      Text {
        text: root.isNewRule ? "Yeni Pencere Kuralı" : "Kuralı Düzenle"
        font.family: Style.fontDisplay
        font.pixelSize: Config.appFontSize(15)
        font.weight: Font.DemiBold
        color: Style.textPrimary
        Layout.fillWidth: true
      }

      RowLayout {
        spacing: 8
        Text {
          text: root.ruleEnabled ? "Aktif" : "Pasif"
          font.family: Style.fontText
          font.pixelSize: Config.appFontSize(12)
          color: root.ruleEnabled ? Style.accentGreen : Style.textMuted
        }
        SettingsToggle {
          checked: root.ruleEnabled
          onToggled: c => root.ruleEnabled = c
        }
      }

      SettingsButton {
        text: "Kaydet"
        iconText: "󰆓"
        isAccent: true
        onClicked: root.submitForm()
      }
    }

    // -----------------------------------------------------------------------
    // 1. General Identity
    // -----------------------------------------------------------------------
    ColumnLayout {
      Layout.fillWidth: true
      spacing: 8

      SettingsSectionHeader { titleText: "Kural Bilgisi" }

      SettingsCard {
        Item {
          Layout.fillWidth: true
          implicitHeight: infoGrid.implicitHeight + (Config.appSpace(12) * 2)

          ColumnLayout {
            id: infoGrid
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            anchors.topMargin: Config.appSpace(12)
            anchors.bottomMargin: Config.appSpace(12)
            spacing: 10

            RowLayout {
              Layout.fillWidth: true
              spacing: 10

              ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                Text {
                  text: "Kural Adı"
                  font.family: Style.fontText
                  font.pixelSize: Config.appFontSize(11)
                  font.weight: Font.Medium
                  color: Style.textSecondary
                }
                RuleTextField {
                  text: root.ruleName
                  placeholder: "Örn: Picture-in-Picture, Yüzer Pavucontrol..."
                  onEdited: t => root.ruleName = t
                }
              }

              ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                Text {
                  text: "Açıklama (İsteğe Bağlı)"
                  font.family: Style.fontText
                  font.pixelSize: Config.appFontSize(11)
                  font.weight: Font.Medium
                  color: Style.textSecondary
                }
                RuleTextField {
                  text: root.ruleDesc
                  placeholder: "Kısa not..."
                  onEdited: t => root.ruleDesc = t
                }
              }
            }
          }
        }
      }
    }

    // -----------------------------------------------------------------------
    // 2. Window Matching & Smart Pickers
    // -----------------------------------------------------------------------
    ColumnLayout {
      Layout.fillWidth: true
      spacing: 8

      RowLayout {
        Layout.fillWidth: true
        spacing: 8

        SettingsSectionHeader {
          titleText: "Hedef Pencere Eşleştirme (match)"
          Layout.fillWidth: true
        }

        SettingsButton {
          text: root.showActiveWindows ? "Listeyi Kapat" : "Açık Pencereden Seç"
          iconText: "󰖯"
          onClicked: {
            root.showActiveWindows = !root.showActiveWindows
            if (root.showActiveWindows && root.ipc) {
              root.ipc.getActiveWindows()
            }
          }
        }

        SettingsButton {
          text: root.waitingScreenPick ? "Pencere Bekleniyor..." : "Ekrandan Tıkla Seç"
          iconText: "󰆾"
          isAccent: root.waitingScreenPick
          onClicked: {
            if (!root.ipc) return
            root.waitingScreenPick = true
            root.ipc.startWindowPick()
          }
        }
      }

      // Active Windows Inline Picker Drawer
      SettingsCard {
        visible: root.showActiveWindows

        Item {
          Layout.fillWidth: true
          implicitHeight: activeWinCol.implicitHeight + 24

          ColumnLayout {
            id: activeWinCol
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8

            RowLayout {
              Layout.fillWidth: true
              spacing: 8

              RuleTextField {
                text: root.activeWinFilter
                placeholder: "Açık pencerelerde ara (class veya başlık)..."
                onEdited: t => root.activeWinFilter = t
              }

              SettingsButton {
                text: "Yenile"
                iconText: "󰑐"
                onClicked: if (root.ipc) root.ipc.getActiveWindows()
              }
            }

            Text {
              visible: root.filteredActiveWindows.length === 0
              text: "Eşleşen açık pencere bulunamadı."
              font.family: Style.fontText
              font.pixelSize: Config.appFontSize(12)
              color: Style.textMuted
              Layout.leftMargin: 4
            }

            ColumnLayout {
              Layout.fillWidth: true
              spacing: 4

              Repeater {
                model: root.filteredActiveWindows.slice(0, 12)
                delegate: Rectangle {
                  required property var modelData
                  Layout.fillWidth: true
                  implicitHeight: Config.appRowHeight(40)
                  radius: 8
                  color: winPickMouse.containsMouse ? Style.surfaceHover : Style.appBackground
                  border.color: winPickMouse.containsMouse ? Style.accent : Style.appBorder
                  border.width: 1

                  RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 10

                    Text {
                      text: "󰖯"
                      font.pixelSize: Config.appFontSize(14)
                      color: Style.accent
                    }

                    ColumnLayout {
                      Layout.fillWidth: true
                      spacing: 1

                      Text {
                        text: modelData.class || "(sınıfsız)"
                        font.family: Style.fontText
                        font.pixelSize: Config.appFontSize(12)
                        font.weight: Font.DemiBold
                        color: Style.textPrimary
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                      }

                      Text {
                        text: (modelData.title || "") + "  •  WS " + (modelData.workspace_name || modelData.workspace_id || "?") + "  •  " + (modelData.size ? (modelData.size[0] + "×" + modelData.size[1]) : "")
                        font.family: Style.fontText
                        font.pixelSize: Config.appFontSize(10)
                        color: Style.textMuted
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                      }
                    }

                    Text {
                      text: "Seç →"
                      font.family: Style.fontText
                      font.pixelSize: Config.appFontSize(11)
                      font.weight: Font.Medium
                      color: Style.accent
                    }
                  }

                  MouseArea {
                    id: winPickMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.applyPickedWindow(modelData)
                  }
                }
              }
            }
          }
        }
      }

      // Picked Window Suggestion Chips Banner (Title / Initial Class / Size)
      Rectangle {
        visible: root.pickedSuggestion !== null
        Layout.fillWidth: true
        implicitHeight: suggCol.implicitHeight + 20
        radius: 10
        color: Qt.alpha(Style.accent, 0.08)
        border.color: Qt.alpha(Style.accent, 0.35)
        border.width: 1

        ColumnLayout {
          id: suggCol
          anchors.fill: parent
          anchors.margins: 10
          spacing: 8

          RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
              text: "󰄬 Yakalanan pencere sınıfı eklendi. İsterseniz diğer alanları tek tıkla ekleyin:"
              font.family: Style.fontText
              font.pixelSize: Config.appFontSize(11)
              font.weight: Font.Medium
              color: Style.textPrimary
              Layout.fillWidth: true
              wrapMode: Text.WordWrap
            }

            Text {
              text: "󰅖"
              font.pixelSize: Config.appFontSize(12)
              color: Style.textMuted
              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.pickedSuggestion = null
              }
            }
          }

          Flow {
            Layout.fillWidth: true
            spacing: 6

            // Chip 1: Title
            Rectangle {
              visible: root.pickedSuggestion && (root.pickedSuggestion.title || "").length > 0
              implicitWidth: Math.min(300, chipTitleLbl.implicitWidth + 18)
              implicitHeight: Math.max(26, Config.appFontSize(11) + 12)
              radius: 13
              color: chipTitleMa.containsMouse ? Qt.alpha(Style.accent, 0.24) : Style.appCard
              border.color: Style.accent
              border.width: 1

              Text {
                id: chipTitleLbl
                anchors.centerIn: parent
                width: Math.min(282, implicitWidth)
                text: "+ Başlık: " + (root.pickedSuggestion ? root.pickedSuggestion.title : "")
                font.family: Style.fontText
                font.pixelSize: Config.appFontSize(11)
                color: Style.textPrimary
                elide: Text.ElideRight
              }

              MouseArea {
                id: chipTitleMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                  root.matchTitleMode = "contains"
                  root.matchTitleRaw = root.pickedSuggestion.title
                  root.notifyToast("Başlık eşleşmesi eklendi.", false)
                }
              }
            }

            // Chip 2: Initial Class
            Rectangle {
              visible: root.pickedSuggestion && (root.pickedSuggestion.initial_class || "").length > 0 && root.pickedSuggestion.initial_class !== root.pickedSuggestion.class
              implicitWidth: chipInitLbl.implicitWidth + 18
              implicitHeight: Math.max(26, Config.appFontSize(11) + 12)
              radius: 13
              color: chipInitMa.containsMouse ? Qt.alpha(Style.accent, 0.24) : Style.appCard
              border.color: Style.accent
              border.width: 1

              Text {
                id: chipInitLbl
                anchors.centerIn: parent
                text: "+ İlk Sınıf: " + (root.pickedSuggestion ? root.pickedSuggestion.initial_class : "")
                font.family: Style.fontText
                font.pixelSize: Config.appFontSize(11)
                color: Style.textPrimary
              }

              MouseArea {
                id: chipInitMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                  root.matchInitClassMode = "exact"
                  root.matchInitClassRaw = root.pickedSuggestion.initial_class
                  root.notifyToast("İlk sınıf eşleşmesi eklendi.", false)
                }
              }
            }

            // Chip 3: Current Window Size (W×H)
            Rectangle {
              visible: root.pickedSuggestion && root.pickedSuggestion.width > 0 && root.pickedSuggestion.height > 0
              implicitWidth: chipSizeLbl.implicitWidth + 18
              implicitHeight: Math.max(26, Config.appFontSize(11) + 12)
              radius: 13
              color: chipSizeMa.containsMouse ? Qt.alpha(Style.accent, 0.24) : Style.appCard
              border.color: Style.accent
              border.width: 1

              Text {
                id: chipSizeLbl
                anchors.centerIn: parent
                text: "+ Boyut: " + (root.pickedSuggestion ? (root.pickedSuggestion.width + "×" + root.pickedSuggestion.height) : "")
                font.family: Style.fontText
                font.pixelSize: Config.appFontSize(11)
                color: Style.textPrimary
              }

              MouseArea {
                id: chipSizeMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                  root.effSizeEnabled = true
                  root.effSizeW = "" + root.pickedSuggestion.width
                  root.effSizeH = "" + root.pickedSuggestion.height
                  root.notifyToast("Pencere boyutu (" + root.effSizeW + "×" + root.effSizeH + ") dolduruldu.", false)
                }
              }
            }
          }
        }
      }

      // Main Match Fields Card (Class & Title)
      SettingsCard {
        SmartMatchField {
          label: "Pencere Sınıfı (class)"
          placeholder: "Örn: firefox, kitty, org.kde.umbrello"
          valueText: root.matchClassRaw
          mode: root.matchClassMode
          showDivider: true
          onValueEdited: v => root.matchClassRaw = v
          onModeSelected: m => root.matchClassMode = m
        }

        SmartMatchField {
          label: "Pencere Başlığı (title)"
          placeholder: "Örn: Picture-in-Picture, ogsShell Ayarlar"
          valueText: root.matchTitleRaw
          mode: root.matchTitleMode
          showDivider: false
          onValueEdited: v => root.matchTitleRaw = v
          onModeSelected: m => root.matchTitleMode = m
        }
      }

      // Collapsible Extra Matchers
      SettingsCollapsibleSection {
        title: "Ek Eşleşme Kriterleri"
        subtitle: "initial_class, initial_title, workspace, tag, XWayland / Float / Fullscreen durum filtreleri"
        iconText: "󰈲"
        expanded: false

        SmartMatchField {
          label: "İlk Sınıf (initial_class)"
          placeholder: "Pencere ilk açıldığındaki sınıf"
          valueText: root.matchInitClassRaw
          mode: root.matchInitClassMode
          showDivider: true
          onValueEdited: v => root.matchInitClassRaw = v
          onModeSelected: m => root.matchInitClassMode = m
        }

        SmartMatchField {
          label: "İlk Başlık (initial_title)"
          placeholder: "Pencere ilk açıldığındaki başlık"
          valueText: root.matchInitTitleRaw
          mode: root.matchInitTitleMode
          showDivider: true
          onValueEdited: v => root.matchInitTitleRaw = v
          onModeSelected: m => root.matchInitTitleMode = m
        }

        Item {
          Layout.fillWidth: true
          implicitHeight: wsTagRow.implicitHeight + 22

          RowLayout {
            id: wsTagRow
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            anchors.topMargin: 11
            anchors.bottomMargin: 11
            spacing: 10

            ColumnLayout {
              Layout.fillWidth: true
              spacing: 4
              Text { text: "Çalışma Alanı Filtresi (workspace)"; font.family: Style.fontText; font.pixelSize: Config.appFontSize(11); color: Style.textSecondary }
              RuleTextField { text: root.matchWorkspace; placeholder: "Örn: w[tv1], 2"; onEdited: t => root.matchWorkspace = t }
            }

            ColumnLayout {
              Layout.fillWidth: true
              spacing: 4
              Text { text: "Etiket Filtresi (tag)"; font.family: Style.fontText; font.pixelSize: Config.appFontSize(11); color: Style.textSecondary }
              RuleTextField { text: root.matchTag; placeholder: "Örn: pip"; onEdited: t => root.matchTag = t }
            }
          }

          Rectangle {
            anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right
            anchors.leftMargin: 14; anchors.rightMargin: 14; height: 1; color: Style.appBorder; opacity: 0.7
          }
        }

        TriStateRow { title: "XWayland Penceresi"; currentVal: root.matchXWayland; showDivider: true; onValuePicked: v => root.matchXWayland = v }
        TriStateRow { title: "Yüzer Durumda (float)"; currentVal: root.matchFloat; showDivider: true; onValuePicked: v => root.matchFloat = v }
        TriStateRow { title: "Tam Ekran (fullscreen)"; currentVal: root.matchFullscreen; showDivider: true; onValuePicked: v => root.matchFullscreen = v }
        TriStateRow { title: "Sabitlenmiş (pin)"; currentVal: root.matchPin; showDivider: false; onValuePicked: v => root.matchPin = v }
      }
    }

    // -----------------------------------------------------------------------
    // 3. Core Effects: Placement & Geometry
    // -----------------------------------------------------------------------
    ColumnLayout {
      Layout.fillWidth: true
      spacing: 8

      SettingsSectionHeader { titleText: "Konum ve Boyut Efektleri" }

      SettingsCard {
        SettingsRow {
          iconText: "󰖲"
          iconColor: root.effFloat ? Style.accent : Style.textSecondary
          title: "Yüzer Pencere (float)"
          subtitle: "Pencereyi tiling düzeninden çıkarıp serbest yüzer pencere olarak açar."
          showDivider: true
          SettingsToggle {
            checked: root.effFloat
            onToggled: c => {
              root.effFloat = c
              if (c) root.effTile = false
            }
          }
        }

        SettingsRow {
          iconText: "󰘖"
          iconColor: root.effCenter ? Style.accent : Style.textSecondary
          title: "Ekranı Ortala (center)"
          subtitle: "Yüzer pencereyi aktif monitörün tam ortasına yerleştirir."
          showDivider: true
          SettingsToggle {
            checked: root.effCenter
            onToggled: c => root.effCenter = c
          }
        }

        SettingsRow {
          iconText: "󰐃"
          iconColor: root.effPin ? Style.accent : Style.textSecondary
          title: "Tüm Çalışma Alanlarında Sabitle (pin)"
          subtitle: "Çalışma alanı değiştirseniz de pencere ekranda kalır (yüzer pencereler için)."
          showDivider: true
          SettingsToggle {
            checked: root.effPin
            onToggled: c => root.effPin = c
          }
        }

        // Size Toggle + W/H Inputs
        SettingsRow {
          iconText: "󰩨"
          iconColor: root.effSizeEnabled ? Style.accent : Style.textSecondary
          title: "Özel Boyut (size)"
          subtitle: "Piksel (880, 580) veya yüzde/ifade (60%, monitor_w*0.5) destekler."
          showDivider: !root.effSizeEnabled
          SettingsToggle {
            checked: root.effSizeEnabled
            onToggled: c => root.effSizeEnabled = c
          }
        }

        Item {
          visible: root.effSizeEnabled
          Layout.fillWidth: true
          implicitHeight: sizeInputsRow.implicitHeight + 18

          RowLayout {
            id: sizeInputsRow
            anchors.fill: parent
            anchors.leftMargin: 44
            anchors.rightMargin: 14
            anchors.topMargin: 2
            anchors.bottomMargin: 12
            spacing: 10

            ColumnLayout {
              Layout.fillWidth: true
              spacing: 3
              Text { text: "Genişlik (W)"; font.family: Style.fontText; font.pixelSize: Config.appFontSize(10); color: Style.textMuted }
              RuleTextField { text: root.effSizeW; placeholder: "880 veya 60%"; onEdited: t => root.effSizeW = t }
            }

            Text { text: "×"; font.pixelSize: Config.appFontSize(14); color: Style.textMuted; Layout.topMargin: 14 }

            ColumnLayout {
              Layout.fillWidth: true
              spacing: 3
              Text { text: "Yükseklik (H)"; font.family: Style.fontText; font.pixelSize: Config.appFontSize(10); color: Style.textMuted }
              RuleTextField { text: root.effSizeH; placeholder: "580 veya 50%"; onEdited: t => root.effSizeH = t }
            }
          }

          Rectangle {
            anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right
            anchors.leftMargin: 14; anchors.rightMargin: 14; height: 1; color: Style.appBorder; opacity: 0.7
          }
        }

        // Move Toggle + X/Y Inputs
        SettingsRow {
          iconText: "󰆾"
          iconColor: root.effMoveEnabled ? Style.accent : Style.textSecondary
          title: "Özel Konum (move)"
          subtitle: "Piksel (100, 80) veya monitör ifadesi (monitor_w-496, monitor_h-286)."
          showDivider: !root.effMoveEnabled
          SettingsToggle {
            checked: root.effMoveEnabled
            onToggled: c => root.effMoveEnabled = c
          }
        }

        Item {
          visible: root.effMoveEnabled
          Layout.fillWidth: true
          implicitHeight: moveInputsRow.implicitHeight + 18

          RowLayout {
            id: moveInputsRow
            anchors.fill: parent
            anchors.leftMargin: 44
            anchors.rightMargin: 14
            anchors.topMargin: 2
            anchors.bottomMargin: 12
            spacing: 10

            ColumnLayout {
              Layout.fillWidth: true
              spacing: 3
              Text { text: "X Konumu"; font.family: Style.fontText; font.pixelSize: Config.appFontSize(10); color: Style.textMuted }
              RuleTextField { text: root.effMoveX; placeholder: "20 veya monitor_w-496"; onEdited: t => root.effMoveX = t }
            }

            ColumnLayout {
              Layout.fillWidth: true
              spacing: 3
              Text { text: "Y Konumu"; font.family: Style.fontText; font.pixelSize: Config.appFontSize(10); color: Style.textMuted }
              RuleTextField { text: root.effMoveY; placeholder: "60 veya monitor_h-286"; onEdited: t => root.effMoveY = t }
            }
          }

          Rectangle {
            anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right
            anchors.leftMargin: 14; anchors.rightMargin: 14; height: 1; color: Style.appBorder; opacity: 0.7
          }
        }

        // Target Workspace
        Item {
          Layout.fillWidth: true
          implicitHeight: wsTargetCol.implicitHeight + 22

          ColumnLayout {
            id: wsTargetCol
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            anchors.topMargin: 11
            anchors.bottomMargin: 11
            spacing: 6

            RowLayout {
              spacing: 8
              Text { text: "󱂬"; font.pixelSize: Config.appFontSize(15); color: root.effWorkspace ? Style.accent : Style.textSecondary; Layout.preferredWidth: 18; horizontalAlignment: Text.AlignHCenter }
              Text { text: "Hedef Çalışma Alanı (workspace)"; font.family: Style.fontText; font.pixelSize: Config.appFontSize(12); font.weight: Font.Medium; color: Style.textPrimary }
            }

            RuleTextField {
              text: root.effWorkspace
              placeholder: "Örn: 2, 4 silent, special:scratchpad"
              onEdited: t => root.effWorkspace = t
            }
          }
        }
      }
    }

    // -----------------------------------------------------------------------
    // 4. Core Effects: Appearance
    // -----------------------------------------------------------------------
    ColumnLayout {
      Layout.fillWidth: true
      spacing: 8

      SettingsSectionHeader { titleText: "Görünüm Efektleri" }

      SettingsCard {
        SettingsRow {
          iconText: "󰂵"
          iconColor: root.effOpacityEnabled ? Style.accent : Style.textSecondary
          title: "Özel Opaklık (opacity)"
          subtitle: "Pencere aktif ve pasif durumdayken şeffaflık oranını belirler."
          showDivider: true
          SettingsToggle {
            checked: root.effOpacityEnabled
            onToggled: c => root.effOpacityEnabled = c
          }
        }

        SettingsSliderRow {
          visible: root.effOpacityEnabled
          iconText: "󰖨"
          title: "Aktif Pencere Opaklığı"
          value: Math.round(root.effOpacityActive * 100)
          minValue: 10
          maxValue: 100
          step: 2
          unit: "%"
          showDivider: true
          onValueModified: val => root.effOpacityActive = Math.round(val) / 100.0
        }

        SettingsSliderRow {
          visible: root.effOpacityEnabled
          iconText: "󰖔"
          title: "Pasif Pencere Opaklığı"
          value: Math.round(root.effOpacityInactive * 100)
          minValue: 10
          maxValue: 100
          step: 2
          unit: "%"
          showDivider: true
          onValueModified: val => root.effOpacityInactive = Math.round(val) / 100.0
        }

        SettingsRow {
          visible: root.effOpacityEnabled
          iconText: "󰓡"
          title: "Kesin Değer Kullan (override)"
          subtitle: "Genel Hyprland opaklığıyla çarpmak yerine doğrudan bu değeri uygular."
          showDivider: true
          SettingsToggle {
            checked: root.effOpacityOverride
            onToggled: c => root.effOpacityOverride = c
          }
        }

        SettingsRow {
          iconText: "󰂷"
          iconColor: root.effNoBlur ? Style.accent : Style.textSecondary
          title: "Bulanıklığı Kapat (no_blur)"
          subtitle: "Bu pencerenin arkasındaki Hyprland blur shader'ını devre dışı bırakır."
          showDivider: true
          SettingsToggle { checked: root.effNoBlur; onToggled: c => root.effNoBlur = c }
        }

        SettingsRow {
          iconText: "󰃛"
          iconColor: root.effNoShadow ? Style.accent : Style.textSecondary
          title: "Gölgeyi Kapat (no_shadow)"
          subtitle: "Pencere altındaki drop-shadow efektini kaldırır."
          showDivider: true
          SettingsToggle { checked: root.effNoShadow; onToggled: c => root.effNoShadow = c }
        }

        SettingsRow {
          iconText: "󰆟"
          iconColor: root.effBorderSizeEnabled ? Style.accent : Style.textSecondary
          title: "Özel Kenarlık Kalınlığı (border_size)"
          subtitle: "Pencereye özel kenarlık kalınlığı atar (0 = kenarlıksız)."
          showDivider: !root.effBorderSizeEnabled
          SettingsToggle { checked: root.effBorderSizeEnabled; onToggled: c => root.effBorderSizeEnabled = c }
        }

        SettingsSliderRow {
          visible: root.effBorderSizeEnabled
          iconText: "󰆟"
          title: "Kenarlık Kalınlığı"
          value: root.effBorderSize
          minValue: 0
          maxValue: 10
          step: 1
          unit: "px"
          showDivider: true
          onValueModified: val => root.effBorderSize = Math.round(val)
        }

        SettingsRow {
          iconText: "󰗘"
          iconColor: root.effRoundingEnabled ? Style.accent : Style.textSecondary
          title: "Özel Köşe Yuvarlatma (rounding)"
          subtitle: "Pencereye özel köşe yarıçapı atar (0 = keskin köşe)."
          showDivider: false
          SettingsToggle { checked: root.effRoundingEnabled; onToggled: c => root.effRoundingEnabled = c }
        }

        SettingsSliderRow {
          visible: root.effRoundingEnabled
          iconText: "󰗘"
          title: "Köşe Yarıçapı"
          value: root.effRounding
          minValue: 0
          maxValue: 32
          step: 1
          unit: "px"
          showDivider: false
          onValueModified: val => root.effRounding = Math.round(val)
        }
      }
    }

    // -----------------------------------------------------------------------
    // 5. Progressive Disclosure: Advanced Behaviors
    // -----------------------------------------------------------------------
    SettingsCollapsibleSection {
      title: "Gelişmiş Davranışlar"
      subtitle: "Animasyon, olay bastırma, odak, en-boy oranı, uyku engelleyici, tam ekran/döşeme"
      iconText: "󰒓"
      expanded: false

      SettingsRow {
        iconText: "󰕮"
        title: "Döşemeye Zorla (tile)"
        subtitle: "Normalde yüzer açılan pencereyi tiling düzenine zorlar."
        showDivider: true
        SettingsToggle {
          checked: root.effTile
          onToggled: c => {
            root.effTile = c
            if (c) root.effFloat = false
          }
        }
      }

      SettingsRow {
        iconText: "󰊓"
        title: "Tam Ekran Aç (fullscreen)"
        showDivider: true
        SettingsToggle { checked: root.effFullscreen; onToggled: c => root.effFullscreen = c }
      }

      SettingsRow {
        iconText: "󰖯"
        title: "Ekranı Kapla (maximize)"
        showDivider: true
        SettingsToggle { checked: root.effMaximize; onToggled: c => root.effMaximize = c }
      }

      SettingsRow {
        iconText: "󰓅"
        title: "Animasyonu Kapat (no_anim)"
        subtitle: "Pencere açılış/kapanış/hareket animasyonlarını kapatır."
        showDivider: true
        SettingsToggle { checked: root.effNoAnim; onToggled: c => root.effNoAnim = c }
      }

      SettingsRow {
        iconText: "󰹙"
        title: "En-Boy Oranını Koru (keep_aspect_ratio)"
        subtitle: "Boyutlandırırken pencere oranını korur (PiP videolar için ideal)."
        showDivider: true
        SettingsToggle { checked: root.effKeepAspectRatio; onToggled: c => root.effKeepAspectRatio = c }
      }

      SettingsRow {
        iconText: "󰆾"
        title: "Odağı Koru (stay_focused)"
        subtitle: "Açıkken imleç başka yere gitse de klavye odağını tutar."
        showDivider: true
        SettingsToggle { checked: root.effStayFocused; onToggled: c => root.effStayFocused = c }
      }

      SettingsRow {
        iconText: "󰈉"
        title: "Odak Alma (no_focus)"
        subtitle: "Pencere açıldığında aktif pencereden odağı çalmaz."
        showDivider: true
        SettingsToggle { checked: root.effNoFocus; onToggled: c => root.effNoFocus = c }
      }

      Item {
        Layout.fillWidth: true
        implicitHeight: advInputsCol.implicitHeight + 22

        ColumnLayout {
          id: advInputsCol
          anchors.fill: parent
          anchors.leftMargin: 14
          anchors.rightMargin: 14
          anchors.topMargin: 11
          anchors.bottomMargin: 11
          spacing: 10

          RowLayout {
            Layout.fillWidth: true
            spacing: 10

            ColumnLayout {
              Layout.fillWidth: true
              spacing: 4
              Text { text: "Özel Animasyon (animation)"; font.family: Style.fontText; font.pixelSize: Config.appFontSize(11); color: Style.textSecondary }
              RuleTextField { text: root.effAnimation; placeholder: "Örn: popin 85%, slide"; onEdited: t => root.effAnimation = t }
            }

            ColumnLayout {
              Layout.fillWidth: true
              spacing: 4
              Text { text: "Olay Bastır (suppress_event)"; font.family: Style.fontText; font.pixelSize: Config.appFontSize(11); color: Style.textSecondary }
              RuleTextField { text: root.effSuppressEvent; placeholder: "Örn: maximize, fullscreen"; onEdited: t => root.effSuppressEvent = t }
            }
          }

          ColumnLayout {
            Layout.fillWidth: true
            spacing: 6

            Text { text: "Uyku / Ekran Koruyucu Engelleme (idle_inhibit)"; font.family: Style.fontText; font.pixelSize: Config.appFontSize(11); color: Style.textSecondary }

            RowLayout {
              spacing: 6
              Repeater {
                model: root.idleInhibitOptions
                delegate: Rectangle {
                  required property var modelData
                  readonly property bool isSel: root.effIdleInhibit === modelData.id
                  implicitWidth: iiLbl.implicitWidth + 18
                  implicitHeight: Math.max(28, Config.appFontSize(11) + 14)
                  radius: 7
                  color: isSel ? Qt.alpha(Style.accent, 0.18) : (iiMa.containsMouse ? Style.surfaceHover : Style.appBackground)
                  border.color: isSel ? Style.accent : Style.appBorder
                  border.width: 1

                  Text {
                    id: iiLbl
                    anchors.centerIn: parent
                    text: modelData.label
                    font.family: Style.fontText
                    font.pixelSize: Config.appFontSize(11)
                    font.weight: isSel ? Font.DemiBold : Font.Normal
                    color: isSel ? Style.accent : Style.textPrimary
                  }

                  MouseArea {
                    id: iiMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.effIdleInhibit = modelData.id
                  }
                }
              }
            }
          }
        }
      }
    }

    // -----------------------------------------------------------------------
    // 6. Progressive Disclosure: Raw Lua Effects Escape Hatch
    // -----------------------------------------------------------------------
    SettingsCollapsibleSection {
      title: "Ham Lua Efektleri (raw_effects)"
      subtitle: "Yukarıda olmayan herhangi bir Hyprland 0.57 efektini anahtar = değer olarak ekleyin"
      iconText: "󰅩"
      expanded: root.rawEffectsList.length > 0

      Item {
        Layout.fillWidth: true
        implicitHeight: rawCol.implicitHeight + 24

        ColumnLayout {
          id: rawCol
          anchors.fill: parent
          anchors.margins: 12
          spacing: 8

          Repeater {
            model: root.rawEffectsList
            delegate: RowLayout {
              required property var modelData
              required property int index
              Layout.fillWidth: true
              spacing: 8

              Rectangle {
                Layout.preferredWidth: 180
                implicitHeight: 30
                radius: 7
                color: Style.appBackground
                border.color: Style.appBorder
                border.width: 1
                Text {
                  anchors.fill: parent
                  anchors.leftMargin: 10
                  anchors.rightMargin: 8
                  verticalAlignment: Text.AlignVCenter
                  text: modelData.key
                  font.family: "JetBrainsMono Nerd Font, monospace"
                  font.pixelSize: Config.appFontSize(11)
                  color: Style.accent
                  elide: Text.ElideRight
                }
              }

              Text { text: "="; color: Style.textMuted; font.pixelSize: Config.appFontSize(12) }

              Rectangle {
                Layout.fillWidth: true
                implicitHeight: 30
                radius: 7
                color: Style.appBackground
                border.color: Style.appBorder
                border.width: 1
                Text {
                  anchors.fill: parent
                  anchors.leftMargin: 10
                  anchors.rightMargin: 8
                  verticalAlignment: Text.AlignVCenter
                  text: modelData.value
                  font.family: "JetBrainsMono Nerd Font, monospace"
                  font.pixelSize: Config.appFontSize(11)
                  color: Style.textPrimary
                  elide: Text.ElideRight
                }
              }

              SettingsButton {
                text: ""
                iconText: "󰆴"
                isDanger: true
                onClicked: {
                  let next = root.rawEffectsList.slice()
                  next.splice(index, 1)
                  root.rawEffectsList = next
                }
              }
            }
          }

          RowLayout {
            Layout.fillWidth: true
            spacing: 8

            RuleTextField {
              Layout.preferredWidth: 180
              Layout.fillWidth: false
              text: root.newRawKey
              placeholder: "anahtar (örn: content)"
              monospace: true
              onEdited: t => root.newRawKey = t
            }

            RuleTextField {
              text: root.newRawVal
              placeholder: "değer (örn: video, true, 12)"
              monospace: true
              onEdited: t => root.newRawVal = t
            }

            SettingsButton {
              text: "Ekle"
              iconText: "󰐕"
              onClicked: {
                let k = root.newRawKey.trim()
                let v = root.newRawVal.trim()
                if (!/^[a-zA-Z_][a-zA-Z0-9_]*$/.test(k)) {
                  root.notifyToast("Anahtar yalnızca harf, rakam ve _ içermelidir.", true)
                  return
                }
                if (v.length === 0) {
                  root.notifyToast("Lütfen bir değer girin.", true)
                  return
                }
                let next = root.rawEffectsList.slice()
                let replaced = false
                for (let i = 0; i < next.length; i++) {
                  if (next[i].key === k) {
                    next[i] = { "key": k, "value": v }
                    replaced = true
                    break
                  }
                }
                if (!replaced) next.push({ "key": k, "value": v })
                root.rawEffectsList = next
                root.newRawKey = ""
                root.newRawVal = ""
              }
            }
          }
        }
      }
    }

    // -----------------------------------------------------------------------
    // 7. Progressive Disclosure: Live Generated Lua Preview
    // -----------------------------------------------------------------------
    SettingsCollapsibleSection {
      title: "Canlı Lua Önizleme"
      subtitle: "generated_window_rules.lua dosyasına yazılacak Hyprland 0.57.2 Lua kodu"
      iconText: "󰢱"
      expanded: false

      Item {
        Layout.fillWidth: true
        implicitHeight: luaPreviewCol.implicitHeight + 24

        ColumnLayout {
          id: luaPreviewCol
          anchors.fill: parent
          anchors.margins: 12
          spacing: 8

          Rectangle {
            Layout.fillWidth: true
            implicitHeight: luaCodeText.implicitHeight + 20
            radius: 8
            color: Style.appBackground
            border.color: Style.appBorder
            border.width: 1

            Text {
              id: luaCodeText
              anchors.fill: parent
              anchors.margins: 10
              text: root.liveLuaPreview
              font.family: "JetBrainsMono Nerd Font, monospace"
              font.pixelSize: Config.appFontSize(11)
              color: Style.textPrimary
              wrapMode: Text.WrapAnywhere
            }
          }

          RowLayout {
            Layout.fillWidth: true
            Item { Layout.fillWidth: true }
            SettingsButton {
              text: "Lua Kodunu Kopyala"
              iconText: "󰆏"
              onClicked: {
                if (root.ipc && typeof root.ipc.copyClipboardItem === "function") {
                  root.ipc.copyClipboardItem("", root.liveLuaPreview)
                  root.notifyToast("Lua kural kodu panoya kopyalandı.", false)
                }
              }
            }
          }
        }
      }
    }

    // Bottom Save / Cancel Action Row
    RowLayout {
      Layout.fillWidth: true
      spacing: 10
      Layout.topMargin: 4

      Item { Layout.fillWidth: true }

      SettingsButton {
        text: "İptal"
        onClicked: root.cancelRequested()
      }

      SettingsButton {
        text: root.isNewRule ? "Kuralı Oluştur" : "Değişiklikleri Kaydet"
        iconText: "󰆓"
        isAccent: true
        onClicked: root.submitForm()
      }
    }
  }
}
