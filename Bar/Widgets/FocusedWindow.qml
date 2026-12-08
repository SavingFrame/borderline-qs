import Quickshell
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import qs.Theme
import qs.Settings

// Focused app name and icon for the bar's monitor.
RowLayout {
    id: root

    required property ShellScreen screen
    readonly property HyprlandMonitor monitor: screen ? Hyprland.monitorFor(screen) : null
    readonly property HyprlandToplevel toplevel: {
        const window = Hyprland.activeToplevel;
        if (!window || !root.monitor)
            return null;
        // Only show the window on the bar of the monitor it is on.
        return window.workspace === root.monitor.activeWorkspace ? window : null;
    }
    readonly property string appId: toplevel?.wayland?.appId || toplevel?.lastIpcObject?.class || ""
    readonly property var entry: {
        if (!appId || DesktopEntries.applications.values.length === 0)
            return null;
        return DesktopEntries.byId(appId) ?? DesktopEntries.heuristicLookup(appId);
    }
    readonly property string appName: entry?.name || appId

    visible: toplevel !== null && appName !== ""
    spacing: Settings.px(6)

    Text {
        text: root.appName
        color: Theme.textPrimary
        elide: Text.ElideRight
        maximumLineCount: 1
        font.family: Settings.fontFamily
        font.pixelSize: Settings.px(13)
        font.weight: Font.Medium
        Layout.alignment: Qt.AlignVCenter
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Layout.maximumWidth: implicitWidth
    }

    Image {
        id: appIcon
        visible: status === Image.Ready
        source: root.appId ? Quickshell.iconPath(root.entry?.icon || root.appId, true) : ""
        sourceSize: Qt.size(32, 32)
        fillMode: Image.PreserveAspectFit
        smooth: true
        Layout.preferredWidth: Settings.px(18)
        Layout.preferredHeight: Settings.px(18)
        Layout.alignment: Qt.AlignVCenter
    }
}
