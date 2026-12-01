import Quickshell
import Quickshell.Io
import QtQuick
import qs.Settings

Scope {
    id: root

    required property string monitorSerial
    signal preview(real level)

    property int maximum: 0
    property int desired: 0
    property int pendingSteps: 0
    property bool needsWrite: false
    property bool showRequested: false
    property bool readRequested: false
    property bool available: false
    readonly property real level: maximum > 0 ? desired / maximum : 0

    function setLevel(level: real) {
        if (!available)
            return;
        const target = Math.round(Math.max(0, Math.min(1, level)) * maximum);
        if (target === desired)
            return;
        desired = target;
        needsWrite = true;
        Qt.callLater(pump);
    }

    function refresh() {
        if (ddc.running && ddc.sent < 0)
            return;
        readRequested = true;
        pump();
    }

    function adjust(steps: int) {
        if (!monitorSerial)
            return;
        if (maximum === 0) {
            pendingSteps += steps;
        } else {
            const step = Math.max(1, Math.round(maximum * Settings.brightnessStepPercent / 100));
            desired = Math.max(0, Math.min(maximum, desired + steps * step));
            needsWrite = true;
            preview(desired / maximum);
        }
        Qt.callLater(pump);
    }

    function show() {
        showRequested = true;
        pump();
    }

    function pump() {
        if (!monitorSerial || ddc.running)
            return;

        const command = ["timeout", "-k", "1s", "5s", "ddcutil", "--sn", monitorSerial];
        ddc.serial = monitorSerial;
        if (needsWrite) {
            needsWrite = false;
            ddc.sent = desired;
            ddc.exec([...command, "--noverify", "setvcp", "10", String(desired)]);
        } else if (maximum === 0 || showRequested || readRequested) {
            readRequested = false;
            ddc.sent = -1;
            ddc.exec([...command, "--terse", "getvcp", "10"]);
        }
    }

    Component.onCompleted: Qt.callLater(pump)

    onMonitorSerialChanged: {
        available = false;
        maximum = 0;
        desired = 0;
        pendingSteps = 0;
        needsWrite = false;
        showRequested = false;
        readRequested = false;
        Qt.callLater(pump);
    }

    Process {
        id: ddc
        property string serial
        property int sent: -1 // A negative value means this command is a read.
        environment: ({
                LC_ALL: "C"
            })
        stdout: StdioCollector {
            id: output
        }

        onExited: function (exitCode, exitStatus) {
            if (ddc.serial !== root.monitorSerial) {
                Qt.callLater(root.pump);
                return;
            }
            const ok = exitCode === 0 && exitStatus === 0;
            if (ddc.sent >= 0) {
                // Keep only the latest target. Don't retry failed writes on a loop.
                if (root.desired === ddc.sent)
                    root.needsWrite = false;
                if (!ok) {
                    root.readRequested = true;
                    console.warn("Brightness write failed for", ddc.serial, "(exit", exitCode + ")");
                }
                Qt.callLater(root.pump);
                return;
            }

            const showLevel = root.showRequested;
            root.showRequested = false;
            const steps = root.pendingSteps;
            root.pendingSteps = 0;
            const reading = ok && /^VCP\s+10\s+C\s+(\d+)\s+(\d+)\s*$/.exec(output.text);
            if (!reading || Number(reading[2]) === 0) {
                root.available = false;
                root.maximum = 0;
                console.warn("Could not read monitor brightness for", ddc.serial, "(exit", exitCode + ")");
                return;
            }

            root.maximum = Number(reading[2]);
            root.available = true;
            // An adjustment made during a read takes priority over the readback.
            if (root.needsWrite) {
                root.desired = Math.min(root.desired, root.maximum);
                Qt.callLater(root.pump);
                return;
            }

            root.desired = Math.min(Number(reading[1]), root.maximum);
            if (steps !== 0)
                root.adjust(steps);
            else if (showLevel)
                root.preview(root.desired / root.maximum);
        }
    }
}
