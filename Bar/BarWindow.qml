import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import qs.Theme
import qs.Bar.Widgets
import qs.Settings
import qs.BarOsd
import qs.ControlCenter
import qs.Media
import qs.Notifications

PanelWindow {
    id: root
    color: "transparent"
    required property var modelData
    screen: modelData
    anchors.top: true
    margins.top: Settings.barTopMargin

    implicitWidth: Math.round(modelData.width * Settings.barWidthRatio)
    implicitHeight: Settings.px(Settings.barHeight)

    property bool controlCenterOpened: false
    required property BarOsdController osdController
    required property NotificationService notificationService
    readonly property real barRoundness: 1 - controlCenter.reveal
    readonly property bool osdVisible: root.screen !== null && root.screen === root.osdController.osdScreen

    readonly property alias brightness: monitorBrightness

    MonitorBrightness {
        id: monitorBrightness
        monitorSerial: {
            const monitors = Hyprland.monitors.values;
            const monitor = monitors.find(item => item.name === root.screen?.name);
            const serial = monitor?.lastIpcObject.serial?.trim() ?? "";
            // Never guess a DDC target when the serial is missing or ambiguous.
            return serial && !monitors.some(item => item !== monitor && item.lastIpcObject.serial?.trim() === serial) ? serial : "";
        }
        onPreview: level => root.osdController.showProgressOverlayOnScreen("\uE1AC", level, root.screen)
    }

    IdleInhibitor {
        window: root
        enabled: QuickSettings.caffeine
    }

    Rectangle {
        anchors.fill: parent
        topLeftRadius: Settings.barCornerRadius
        topRightRadius: Settings.barCornerRadius
        bottomLeftRadius: Settings.barCornerRadius * root.barRoundness
        bottomRightRadius: Settings.barCornerRadius * root.barRoundness
        color: Qt.tint(Theme.background, Theme.barOutline)

        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            color: Theme.background
            radius: Math.max(0, Settings.barCornerRadius - 1)
            bottomLeftRadius: radius * root.barRoundness
            bottomRightRadius: radius * root.barRoundness
            anchors.bottomMargin: root.barRoundness

            Item {
                opacity: root.osdVisible ? 0 : 1
                enabled: !root.osdVisible
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10

                RowLayout {
                    anchors.left: parent.left
                    anchors.right: centerRow.left
                    anchors.rightMargin: Settings.px(12)
                    anchors.verticalCenter: parent.verticalCenter
                    Workspace {
                        screen: root.screen
                    }
                    FocusedWindow {
                        screen: root.screen
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        // Shrink when space runs out, but never grow past the content.
                        Layout.maximumWidth: implicitWidth
                        Layout.leftMargin: Settings.px(4)
                    }
                    Item {
                        Layout.fillWidth: true
                    }
                }

                RowLayout {
                    id: centerRow
                    anchors.centerIn: parent
                    ClockWidget {
                        onDateTapped: root.toggleControlCenter(ControlCenter.Calendar)
                        onTimeTapped: root.toggleControlCenter(ControlCenter.Home)
                    }
                }

                RowLayout {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    MediaVisualizer {
                        visible: Settings.barVisualizerEnabled
                        player: root.osdController.player

                        HoverHandler {
                            cursorShape: Qt.PointingHandCursor
                        }

                        TapHandler {
                            acceptedButtons: Qt.LeftButton
                            onTapped: root.toggleControlCenter(ControlCenter.Sound)
                        }
                    }
                    KeyboardLayout {}
                    SystemTray {}
                    Network {
                        HoverHandler {
                            cursorShape: Qt.PointingHandCursor
                        }

                        TapHandler {
                            acceptedButtons: Qt.LeftButton
                            onTapped: root.toggleControlCenter(ControlCenter.Network)
                        }
                    }
                    Bluetooth {
                        HoverHandler {
                            cursorShape: Qt.PointingHandCursor
                        }

                        TapHandler {
                            acceptedButtons: Qt.LeftButton
                            onTapped: root.toggleControlCenter(ControlCenter.Bluetooth)
                        }
                    }
                    Volume {
                        HoverHandler {
                            cursorShape: Qt.PointingHandCursor
                        }

                        TapHandler {
                            acceptedButtons: Qt.LeftButton
                            onTapped: root.toggleControlCenter(ControlCenter.Sound)
                        }
                    }
                    Row {
                        spacing: 2
                        Accessible.role: Accessible.Button
                        Accessible.name: "Notifications (" + root.notificationService.count + ")"
                        Accessible.onPressAction: root.toggleNotifications()

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.notificationService.dnd ? "\uE7F6" : "\uE7F4"
                            color: Theme.textPrimary
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: Settings.px(Settings.iconSize)
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: root.notificationService.count > 0
                            text: root.notificationService.count > 99 ? "99+" : String(root.notificationService.count)
                            color: Theme.textPrimary
                            font.family: Settings.fontFamily
                            font.pixelSize: Settings.px(14)
                            font.features: { "tnum": 1 }
                        }

                        HoverHandler {
                            cursorShape: Qt.PointingHandCursor
                        }

                        TapHandler {
                            acceptedButtons: Qt.LeftButton
                            onTapped: root.toggleNotifications()
                        }
                    }
                }

                Behavior on opacity {
                    NumberAnimation {
                        duration: 170
                        easing.type: Easing.OutCubic
                    }
                }
            }

            BarOsd {
                id: osdBar

                trackWidth: parent.width * 0.4
                opacity: root.osdVisible ? 1 : 0
                enabled: root.osdVisible
                anchors.centerIn: parent
                value: root.osdController.osdPercent
                icon: root.osdController.osdIcon
                osdMode: root.osdController.osdMode
                player: root.osdController.player

                Behavior on opacity {
                    NumberAnimation {
                        duration: 170
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }
    }

    ControlCenter {
        id: controlCenter
        // anchor.window: root
        implicitWidth: root.implicitWidth
        anchor.window: root
        anchor.rect.x: 0
        // Overlap the bar by one logical pixel to hide fractional-scale seams.
        anchor.rect.y: root.height - 1
        opened: root.controlCenterOpened
        brightness: root.brightness
        notificationService: root.notificationService
        onDismissRequested: root.controlCenterOpened = false
    }

    function toggleNotifications(): void {
        root.toggleControlCenter(ControlCenter.Notifications);
    }

    function toggleControlCenter(tab: int): void {
        if (root.controlCenterOpened && controlCenter.activeTab === tab) {
            root.controlCenterOpened = false;
        } else {
            controlCenter.activeTab = tab;
            root.controlCenterOpened = true;
        }
    }
}
