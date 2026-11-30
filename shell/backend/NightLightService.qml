pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Item {
  id: root
  visible: false

  property bool enabled: Config.nightLightEnabled
  property int temperature: Config.nightLightTemperature

  property bool _hydrated: false
  property bool _hasPendingCmd: false
  property bool _pendingEnabled: false
  property int _pendingTemp: 3800

  Process {
    id: applyProc
    onExited: {
      if (root._hasPendingCmd) {
        let nextEn = root._pendingEnabled
        let nextTemp = root._pendingTemp
        root._hasPendingCmd = false
        root._runHyprsunset(nextEn, nextTemp)
      }
    }
  }

  Timer {
    id: saveDebounceTimer
    interval: 220
    repeat: false
    onTriggered: {
      Config.saveConfig({
        "night_light": {
          "enabled": root.enabled,
          "temperature": root.temperature
        }
      })
    }
  }

  Connections {
    target: Config
    function onConfigUpdated() {
      let cfgEn = Config.nightLightEnabled
      let cfgTemp = Config.nightLightTemperature
      let changed = (cfgEn !== root.enabled || cfgTemp !== root.temperature)
      root.enabled = cfgEn
      root.temperature = cfgTemp
      if (!root._hydrated && Config.initialLoadDone) {
        root._hydrated = true
        if (root.enabled) {
          root._dispatch(true, root.temperature)
        }
      } else if (changed && !saveDebounceTimer.running) {
        root._dispatch(root.enabled, root.temperature)
      }
    }
  }

  function _runHyprsunset(enableState, kelvin) {
    let k = Math.max(2000, Math.min(6500, Math.round(kelvin)))
    let cmd = enableState
      ? ("if pgrep -x hyprsunset >/dev/null 2>&1; then " +
         "hyprctl hyprsunset temperature " + k + " >/dev/null 2>&1; " +
         "else nohup hyprsunset -t " + k + " >/dev/null 2>&1 </dev/null & fi")
      : ("if pgrep -x hyprsunset >/dev/null 2>&1; then " +
         "hyprctl hyprsunset identity >/dev/null 2>&1; fi")

    applyProc.command = ["/usr/bin/bash", "-c", cmd]
    applyProc.running = true
  }

  function _dispatch(enableState, kelvin) {
    if (applyProc.running) {
      root._hasPendingCmd = true
      root._pendingEnabled = enableState
      root._pendingTemp = kelvin
      return
    }
    root._runHyprsunset(enableState, kelvin)
  }

  function setEnabled(state) {
    let next = !!state
    root.enabled = next
    root._dispatch(next, root.temperature)
    saveDebounceTimer.restart()
  }

  function toggle() {
    setEnabled(!root.enabled)
  }

  function setTemperature(kelvin, autoEnable) {
    let clamped = Math.max(2000, Math.min(6500, Math.round(kelvin / 50) * 50))
    root.temperature = clamped
    if (autoEnable !== false && !root.enabled) {
      root.enabled = true
    }
    if (root.enabled) {
      root._dispatch(true, clamped)
    }
    saveDebounceTimer.restart()
  }

  Component.onCompleted: {
    if (Config.initialLoadDone) {
      root._hydrated = true
      if (root.enabled) {
        root._dispatch(true, root.temperature)
      }
    }
  }
}
