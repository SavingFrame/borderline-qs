import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import qs.BarOsd
import qs.Notifications

Scope {
    id: root

    required property NotificationService notificationService

    function refreshWorkspaceWindows() {
        Hyprland.refreshToplevels();
    }

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (event.name === "movewindowv2" || event.name === "activewindowv2")
                Qt.callLater(root.refreshWorkspaceWindows);
        }
    }

    BarOsdController {
        id: barOsdController
    }

    function focusedBar(): BarWindow {
        const screenName = Hyprland.focusedMonitor?.name;
        return barWindows.instances.find(window => window.screen?.name === screenName) ?? null;
    }

    IpcHandler {
        target: "barOsd"

        function brightnessUp() {
            root.focusedBar()?.brightness.adjust(1);
        }

        function brightnessDown() {
            root.focusedBar()?.brightness.adjust(-1);
        }

        function brightnessShow() {
            root.focusedBar()?.brightness.show();
        }
    }

    IpcHandler {
        target: "controlCenter"

        function toggleNotifications(): void {
            const bar = root.focusedBar() ?? barWindows.instances[0];
            bar?.toggleNotifications();
        }
    }

    Variants {
        id: barWindows
        model: Quickshell.screens
        BarWindow {
            osdController: barOsdController
            notificationService: root.notificationService
        }
    }
}
