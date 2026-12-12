import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "nicow.touchscreen"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  // The touchscreen-ctl helper mirrors its state here on every change;
  // watching the file beats polling and catches CLI toggles too. The file
  // lives in root-owned /run and disappears on reboot (touch defaults to on).
  property string statePath: "/run/touchscreen-ctl.state"
  property bool touchOn: true

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  FileView {
    path: root.statePath
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.touchOn = text().trim() === "on"
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰝁"
    dimmed: !root.touchOn
    tooltipText: root.touchOn ? strings.t("tooltip.on") : strings.t("tooltip.off")
    onPressed: function(mouseButton) {
      root.bar.run("sudo -n /usr/local/bin/touchscreen-ctl toggle")
    }
  }
}
