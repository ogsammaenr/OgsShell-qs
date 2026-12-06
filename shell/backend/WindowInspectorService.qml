pragma Singleton

import QtQuick

QtObject {
  id: root

  property bool isOpen: false
  property string mode: "inspect" // "inspect" | "pick"
  property string copiedClass: ""
  property double copiedTimestamp: 0

  function open() {
    mode = "inspect";
    copiedClass = "";
    isOpen = true;
  }

  function openPickMode() {
    mode = "pick";
    copiedClass = "";
    isOpen = true;
  }

  function close() {
    isOpen = false;
    copiedClass = "";
    mode = "inspect";
  }

  function toggle() {
    if (isOpen) {
      close();
    } else {
      open();
    }
  }

  function notifyCopied(className) {
    copiedClass = className;
    copiedTimestamp = Date.now();
  }
}
