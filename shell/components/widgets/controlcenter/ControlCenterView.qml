import QtQuick
import QtQuick.Layouts
import "./views"
import "../../.."
import "../../../backend/ControlCenterCatalog.js" as CCCatalog

Item {
  id: root

  property var ipc
  property string currentView: "MAIN" // "MAIN" | "WIFI" | "BLUETOOTH" | "NOTIFICATIONS" | "CLIPBOARD" | "KEYBOARD" | "THEMES" | "AUDIO_MIXER" | "WEATHER" | "COLOR_PICKER"
  signal pickColorRequested(string formatOverride)

  function resetToMain() {
    currentView = "MAIN"
  }

  function setView(v) {
    if (v && v.length > 0) {
      let target = v.toUpperCase()
      if (target === "AUDIO" || target === "MIXER") target = "AUDIO_MIXER"
      else if (target === "COLOR" || target === "COLORS") target = "COLOR_PICKER"
      currentView = target
    } else {
      currentView = "MAIN"
    }
  }

  // Dynamic Grid Geometry Computation for MAIN Dashboard
  readonly property var mainGridDims: {
    let _rev = Config.configRevision
    return CCCatalog.computeGridPixelSize(Config.controlCenterNormalized)
  }

  // Geometry hints for DynamicIsland container
  readonly property int preferredIslandWidth: {
    if (currentView === "MAIN") return mainGridDims.islandWidth
    if (currentView === "THEMES") return 540
    if (currentView === "WEATHER") return 548
    if (currentView === "COLOR_PICKER") return 500
    if (currentView === "AUDIO_MIXER") return 490
    return 480
  }
  readonly property int preferredIslandHeight: {
    if (currentView === "MAIN") return mainGridDims.islandHeight
    if (currentView === "THEMES") return 356
    if (currentView === "WEATHER") return 440
    if (currentView === "COLOR_PICKER") return 360
    if (currentView === "AUDIO_MIXER") return 350
    return 330
  }

  // ==========================================
  // Sub-Views Container (Lazy Loaded via Loaders)
  // ==========================================
  Item {
    anchors.fill: parent

    // 1. Main Dashboard (Immediate — User-Configurable Grid Engine)
    ControlCenterMain {
      anchors.fill: parent
      ipc: root.ipc
      visible: root.currentView === "MAIN"
      onOpenView: viewName => {
        root.currentView = viewName
      }
      onPickColorRequested: fmt => {
        root.pickColorRequested(fmt)
      }
    }

    // 2. Wi-Fi Sub-App (Lazy Loaded)
    Loader {
      anchors.fill: parent
      active: root.currentView === "WIFI"
      visible: active
      sourceComponent: WifiView {
        ipc: root.ipc
        onBackRequested: root.currentView = "MAIN"
      }
    }

    // 3. Bluetooth Sub-App (Lazy Loaded)
    Loader {
      anchors.fill: parent
      active: root.currentView === "BLUETOOTH"
      visible: active
      sourceComponent: BluetoothView {
        ipc: root.ipc
        onBackRequested: root.currentView = "MAIN"
      }
    }

    // 4. Notifications Sub-App (Lazy Loaded)
    Loader {
      anchors.fill: parent
      active: root.currentView === "NOTIFICATIONS"
      visible: active
      sourceComponent: NotificationsView {
        ipc: root.ipc
        onBackRequested: root.currentView = "MAIN"
      }
    }

    // 5. Clipboard Sub-App (Lazy Loaded)
    Loader {
      anchors.fill: parent
      active: root.currentView === "CLIPBOARD"
      visible: active
      sourceComponent: ClipboardView {
        ipc: root.ipc
        onBackRequested: root.currentView = "MAIN"
      }
    }

    // 6. Keyboard Layout Sub-App (Lazy Loaded)
    Loader {
      anchors.fill: parent
      active: root.currentView === "KEYBOARD"
      visible: active
      sourceComponent: KeyboardLayoutView {
        ipc: root.ipc
        onBackRequested: root.currentView = "MAIN"
      }
    }

    // 7. Themes Sub-App (Lazy Loaded)
    Loader {
      anchors.fill: parent
      active: root.currentView === "THEMES"
      visible: active
      sourceComponent: ThemesView {
        ipc: root.ipc
        onBackRequested: root.currentView = "MAIN"
      }
    }

    // 8. Audio Mixer Sub-App (Lazy Loaded)
    Loader {
      anchors.fill: parent
      active: root.currentView === "AUDIO_MIXER"
      visible: active
      sourceComponent: AudioMixerView {
        ipc: root.ipc
        onBackRequested: root.currentView = "MAIN"
      }
    }

    // 9. Weather Sub-App (Lazy Loaded)
    Loader {
      anchors.fill: parent
      active: root.currentView === "WEATHER"
      visible: active
      sourceComponent: WeatherView {
        ipc: root.ipc
        onBackRequested: root.currentView = "MAIN"
      }
    }

    // 10. Color Picker Studio Sub-App (Lazy Loaded)
    Loader {
      anchors.fill: parent
      active: root.currentView === "COLOR_PICKER"
      visible: active
      sourceComponent: ColorPickerView {
        ipc: root.ipc
        onBackRequested: root.currentView = "MAIN"
        onPickRequested: fmt => root.pickColorRequested(fmt)
      }
    }
  }
}
