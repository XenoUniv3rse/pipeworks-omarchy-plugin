import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import qs.Commons
import qs.Ui

// What the window shows while the daemon is not answering: why, and - when it
// is missing packages - the command that installs them, with a button to copy
// it. On a fresh machine that is the one thing standing between the plugin and
// working, and retyping package names from a window is fiddly.
ColumnLayout {
  id: root

  // The plugin's own service (Service.qml), which supervises the daemon. Null
  // when the daemon was started some other way.
  property var service: null

  spacing: Style.space(8)

  readonly property bool missing: !!root.service && root.service.dependenciesChecked
    && !root.service.dependenciesOk

  // The check names python3 itself when it cannot run at all; Arch's package
  // for that is "python".
  readonly property var missingPackages: {
    var missing = root.service && root.service.missingDependencies ? root.service.missingDependencies : []
    return missing.map(function (name) { return name === "python3" ? "python" : name })
  }
  readonly property string installCommand: "sudo pacman -S --needed " + root.missingPackages.join(" ")
  property bool installCopied: false

  // Why the check says each package is missing, and which Python it asked.
  // A package that is installed but still reported is nearly always being
  // looked for by a different interpreter than the one pacman installed it
  // for, and this is what makes that visible.
  readonly property string dependencyDetail: {
    if (!root.service) return ""
    var errors = root.service.dependencyErrors || ({})
    var lines = []
    for (var name in errors) lines.push((name === "python3" ? "python" : name) + ": " + errors[name])
    if (root.service.dependencyPython) lines.push("Checked with " + root.service.dependencyPython + ".")
    lines.push("Checking again every 10 seconds.")
    return lines.join("\n")
  }

  function copyInstallCommand() {
    // Passed as an argument, not through a shell: nothing to quote.
    copier.command = ["wl-copy", "--", root.installCommand]
    copier.running = true
    root.installCopied = true
    copiedTimer.restart()
  }

  Process { id: copier }

  Timer {
    id: copiedTimer
    interval: 2000
    onTriggered: root.installCopied = false
  }

  Text {
    Layout.fillWidth: true
    text: {
      if (!root.service) return "The Pipeworks daemon is not running, or has no channels configured yet."
      if (!root.service.dependenciesChecked) return "Checking dependencies..."
      if (!root.service.dependenciesOk)
        return "Missing packages:\n  " + root.missingPackages.join("\n  ") + "\n\nInstall them with:"
      return "Starting the mixer...\n" + root.service.statusSummary
    }
    color: Util.alpha(Color.foreground, 0.5)
    font.family: Style.font.family
    font.pixelSize: Style.font.body
    wrapMode: Text.WordWrap
  }

  RowLayout {
    visible: root.missing
    Layout.fillWidth: true
    spacing: Style.space(6)

    Rectangle {
      Layout.fillWidth: true
      Layout.preferredHeight: installText.implicitHeight + Style.space(10)
      radius: Math.round(Style.space(5))
      color: Util.alpha(Color.foreground, 0.07)

      Text {
        id: installText
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: Style.space(8)
        anchors.rightMargin: Style.space(8)
        text: root.installCommand
        color: Color.foreground
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
        // At spaces, so a package name is never split across lines.
        wrapMode: Text.Wrap
      }
    }

    Button {
      text: root.installCopied ? "Copied" : "Copy"
      // md-content_copy (U+F018F) / md-check (U+F012C)
      iconText: root.installCopied ? "\u{f012c}" : "\u{f018f}"
      iconSize: Style.font.bodySmall
      fontSize: Style.font.bodySmall
      bordered: true
      foreground: root.installCopied ? Color.accent : Color.foreground
      fontFamily: Style.font.family
      tooltipText: "Copy the install command to paste into a terminal"
      onClicked: root.copyInstallCommand()
    }
  }

  // Installed them? This checks again - the service also does so by itself
  // every ten seconds while anything is missing, and starts the mixer as soon
  // as nothing is.
  RowLayout {
    visible: root.missing
    Layout.fillWidth: true
    spacing: Style.space(6)

    Text {
      Layout.fillWidth: true
      text: root.dependencyDetail
      color: Util.alpha(Color.foreground, 0.5)
      font.family: Style.font.family
      font.pixelSize: Style.font.caption
      wrapMode: Text.Wrap
    }

    Button {
      readonly property bool checking: !!root.service && root.service.checkingDependencies
      text: checking ? "Checking…" : "Check again"
      // md-refresh (U+F0450)
      iconText: "\u{f0450}"
      iconSize: Style.font.bodySmall
      fontSize: Style.font.bodySmall
      bordered: true
      enabled: !checking
      foreground: Color.foreground
      fontFamily: Style.font.family
      tooltipText: "Check for the packages again, after installing them"
      onClicked: root.service.checkDependencies()
    }
  }
}
