/*
    SPDX-FileCopyrightText: 2026 zcs <zcs@local>
    SPDX-License-Identifier: MIT

    Panel widget monitoring the Strata inference server over HTTP.
    The compact (panel) representation mimics the systemmonitor compact
    face: thin colored vertical bars next to small value readouts,
    arranged in two rows.
*/

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    // ---- palette ----
    readonly property color colGreen: "#4caf50"
    readonly property color colOrange: "#ff9800"
    readonly property color colRed: "#f44336"
    readonly property color colMagenta: "#ec407a"
    readonly property color colCyan: "#26c6da"
    readonly property color colPurple: "#ab47bc"
    readonly property color colGray: "#9e9e9e"

    // ---- configuration ----
    property string url: (plasmoid.configuration.url && plasmoid.configuration.url.length > 0)
        ? plasmoid.configuration.url
        : "http://192.168.1.100:8080/metrics"
    property int intervalMs: (plasmoid.configuration.intervalMs > 0) ? plasmoid.configuration.intervalMs : 1000

    // ---- state ----
    property bool online: false
    property string lastError: ""
    property var m: ({})

    // ---- polling ----
    function applyMetrics(obj) {
        var hw = obj.hardware || {};
        var hs = obj.hardware_static || {};
        var live = obj.live || {};
        var tot = obj.totals || {};
        var hist = obj.history || {};
        var vramUsed = hw.gpu_mem_used || 0;
        var vramTotal = hw.gpu_mem_total || 0;
        var ramUsed = hw.ram_used || 0;
        var ramTotal = hw.ram_total || 0;
        root.m = {
            gpuUtil: (hw.gpu_util != null) ? hw.gpu_util : -1,
            gpuTemp: (hw.gpu_temp != null) ? hw.gpu_temp : -1,
            gpuPower: hw.gpu_power || 0,
            gpuPowerLimit: hw.gpu_power_limit || 0,
            vramUsed: vramUsed,
            vramTotal: vramTotal,
            vramPct: vramTotal > 0 ? (vramUsed / vramTotal * 100) : 0,
            cpu: (hw.cpu != null) ? hw.cpu : -1,
            ramUsed: ramUsed,
            ramTotal: ramTotal,
            ramPct: ramTotal > 0 ? (ramUsed / ramTotal * 100) : 0,
            tok: (live.tok_s != null) ? live.tok_s : (hw.tok_s || 0),
            prefill: hw.prefill_tok_s_mean || 0,
            state: live.state || "idle",
            queued: live.queued || 0,
            cacheHit: (tot.prompt_tokens > 0) ? (tot.reused / tot.prompt_tokens * 100) : 0,
            requests: tot.requests || 0,
            gpuName: hs.gpu_name || "",
            cpuName: hs.cpu_name || "",
            histGpu: hist.gpu_util || [],
            histTok: hist.tok_s || [],
            prefillNow: (live.prefill_tok_s_mean != null) ? live.prefill_tok_s_mean : (hw.prefill_tok_s_mean || 0),
            pcieRx: hw.gpu_pcie_rx_mb || 0,
            pcieTx: hw.gpu_pcie_tx_mb || 0
        };
        root.online = true;
    }

    function poll() {
        if (typeof XMLHttpRequest === "undefined") {
            root.online = false;
            root.lastError = "XMLHttpRequest unavailable";
            return;
        }
        var xhr = new XMLHttpRequest();
        xhr.open("GET", root.url);
        xhr.onreadystatechange = function () {
            if (xhr.readyState !== 4) return;
            if (xhr.status === 200) {
                try {
                    root.applyMetrics(JSON.parse(xhr.responseText));
                    root.lastError = "";
                } catch (e) {
                    root.online = false;
                    root.lastError = "parse: " + e;
                }
            } else {
                root.online = false;
                root.lastError = "HTTP " + xhr.status;
            }
        };
        xhr.send();
    }

    Component.onCompleted: root.poll()
    onUrlChanged: root.poll()

    Timer {
        interval: root.intervalMs
        repeat: true
        running: true
        onTriggered: root.poll()
    }

    onMChanged: {
        if (sparkGpu) sparkGpu.requestPaint();
        if (sparkTok) sparkTok.requestPaint();
    }

    // ---- formatting helpers ----
    function sevPct(p) { return p < 60 ? root.colGreen : (p < 85 ? root.colOrange : root.colRed) }
    function sevTemp(t) { return t < 65 ? root.colGreen : (t < 85 ? root.colOrange : root.colRed) }

    function fmtShort(bytes) {
        var gib = 1024 * 1024 * 1024;
        if (bytes >= gib) return (bytes / gib).toFixed(1) + "G";
        if (bytes >= 1048576) return Math.round(bytes / 1048576) + "M";
        return bytes + "B";
    }
    function fmtLong(bytes) {
        var gib = 1024 * 1024 * 1024;
        if (bytes >= gib) return (bytes / gib).toFixed(2) + " GiB";
        if (bytes >= 1048576) return (bytes / 1048576).toFixed(1) + " MiB";
        return bytes + " B";
    }

    function barColorFor(p) { return root.online ? root.sevPct(p) : root.colGray }
    function tempColorFor(t) { return root.online ? root.sevTemp(t) : root.colGray }
    function powerColor() {
        if (!root.online) return root.colGray;
        if (!(root.m.gpuPowerLimit > 0)) return root.colCyan;
        return root.sevPct(root.m.gpuPower / root.m.gpuPowerLimit * 100);
    }
    function txtPct(p) { return (root.online && p >= 0) ? Math.round(p) + "%" : "–" }
    function txtTemp(t) { return (root.online && t >= 0) ? t + "°C" : "–" }
    function txtPower() { return (root.online && root.m.gpuPower > 0) ? Math.round(root.m.gpuPower) + "W" : "–" }
    function txtMem(u, t) { return (root.online && t > 0) ? root.fmtShort(u) + "/" + root.fmtShort(t) : "–" }
    function txtTok() { return (root.online && root.m.tok > 0) ? root.m.tok.toFixed(0) + " t/s" : "–" }
    function txtPrefill() { return (root.online && root.m.prefillNow > 0) ? root.m.prefillNow.toFixed(0) + "t/s" : "–" }
    function txtPcie() { return root.online ? Math.round(root.m.pcieRx) + "M/s" : "–" }
    function txtState() { return root.online ? (root.m.state + (root.m.queued > 0 ? " q" + root.m.queued : "")) : "offline" }
    function colorState() {
        if (!root.online) return root.colRed;
        if (root.m.queued > 0) return root.colOrange;
        return root.m.state === "idle" ? root.colGreen : root.colMagenta;
    }

    Plasmoid.icon: "utilities-system-monitor"
    // Tooltips are properties of PlasmoidItem (root), not of the Plasmoid
    // singleton — assigning them via Plasmoid.* fails at load time.
    toolTipMainText: root.online
        ? "Strata · " + root.txtState() + " · " + root.txtTok() + " · GPU " + root.txtPct(root.m.gpuUtil)
        : "Strata offline: " + root.lastError

    // One cell of the compact face: colored bar + value text.
    component MetricCell: Row {
        property color barColor: "#888888"
        property string label: ""
        property real rowH: 10
        property real fontPx: 8
        property real cellW: -1
        spacing: Math.max(1, Math.round(rowH * 0.12))

        Rectangle {
            id: bar
            width: Math.max(2, Math.round(rowH * 0.14))
            height: parent.height
            radius: 1
            color: parent.barColor
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.cellW > 0 ? Math.max(4, parent.cellW - bar.width - parent.spacing) : -1
            text: parent.label
            color: Kirigami.Theme.textColor
            font.pixelSize: parent.fontPx
            elide: Text.ElideRight
        }
    }

    // ---- compact representation (panel) ----
    compactRepresentation: Item {
        id: compact
        Layout.preferredWidth: Kirigami.Units.gridUnit * 17
        Layout.minimumWidth: Kirigami.Units.gridUnit * 9

        // Cell geometry derives from the externally-set compact size only,
        // never from content implicit widths (avoids binding loops).
        readonly property real cellGap: Math.max(2, Math.round(compact.height * 0.04))
        readonly property real cellW: (compact.width - 4 * cellGap) / 5

        Column {
            id: col
            anchors.fill: parent
            spacing: Math.max(1, Math.round(compact.height * 0.04))

            Row {
                id: row1
                height: (col.height - col.spacing) / 2
                spacing: compact.cellGap

                MetricCell {
                    width: compact.cellW
                    height: row1.height
                    rowH: row1.height
                    fontPx: Math.max(6, Math.min(13, Math.round(row1.height * 0.62)))
                    cellW: compact.cellW
                    barColor: root.barColorFor(root.m.gpuUtil)
                    label: root.txtPct(root.m.gpuUtil)
                }
                MetricCell {
                    width: compact.cellW
                    height: row1.height
                    rowH: row1.height
                    fontPx: Math.max(6, Math.min(13, Math.round(row1.height * 0.62)))
                    cellW: compact.cellW
                    barColor: root.tempColorFor(root.m.gpuTemp)
                    label: root.txtTemp(root.m.gpuTemp)
                }
                MetricCell {
                    width: compact.cellW
                    height: row1.height
                    rowH: row1.height
                    fontPx: Math.max(6, Math.min(13, Math.round(row1.height * 0.62)))
                    cellW: compact.cellW
                    barColor: root.powerColor()
                    label: root.txtPower()
                }
                MetricCell {
                    width: compact.cellW
                    height: row1.height
                    rowH: row1.height
                    fontPx: Math.max(6, Math.min(13, Math.round(row1.height * 0.62)))
                    cellW: compact.cellW
                    barColor: root.barColorFor(root.m.vramPct)
                    label: root.txtMem(root.m.vramUsed, root.m.vramTotal)
                }
                MetricCell {
                    width: compact.cellW
                    height: row1.height
                    rowH: row1.height
                    fontPx: Math.max(6, Math.min(13, Math.round(row1.height * 0.62)))
                    cellW: compact.cellW
                    barColor: root.online ? root.colOrange : root.colGray
                    label: root.txtPcie()
                }
            }

            Row {
                id: row2
                height: (col.height - col.spacing) / 2
                spacing: compact.cellGap

                MetricCell {
                    width: compact.cellW
                    height: row2.height
                    rowH: row2.height
                    fontPx: Math.max(6, Math.min(13, Math.round(row2.height * 0.62)))
                    cellW: compact.cellW
                    barColor: root.barColorFor(root.m.cpu)
                    label: root.txtPct(root.m.cpu)
                }
                MetricCell {
                    width: compact.cellW
                    height: row2.height
                    rowH: row2.height
                    fontPx: Math.max(6, Math.min(13, Math.round(row2.height * 0.62)))
                    cellW: compact.cellW
                    barColor: root.barColorFor(root.m.ramPct)
                    label: root.txtMem(root.m.ramUsed, root.m.ramTotal)
                }
                MetricCell {
                    width: compact.cellW
                    height: row2.height
                    rowH: row2.height
                    fontPx: Math.max(6, Math.min(13, Math.round(row2.height * 0.62)))
                    cellW: compact.cellW
                    barColor: root.online ? root.colCyan : root.colGray
                    label: root.txtTok()
                }
                MetricCell {
                    width: compact.cellW
                    height: row2.height
                    rowH: row2.height
                    fontPx: Math.max(6, Math.min(13, Math.round(row2.height * 0.62)))
                    cellW: compact.cellW
                    barColor: root.online ? root.colPurple : root.colGray
                    label: root.txtPrefill()
                }
                MetricCell {
                    width: compact.cellW
                    height: row2.height
                    rowH: row2.height
                    fontPx: Math.max(6, Math.min(13, Math.round(row2.height * 0.62)))
                    cellW: compact.cellW
                    barColor: root.colorState()
                    label: root.txtState()
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: Plasmoid.expanded = !Plasmoid.expanded
        }
    }

    // ---- full representation (popup) ----
    fullRepresentation: Item {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 30
        Layout.preferredHeight: Kirigami.Units.gridUnit * 26

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.largeSpacing
            spacing: Kirigami.Units.smallSpacing

            RowLayout {
                Layout.fillWidth: true
                PlasmaExtras.Heading {
                    level: 2
                    text: "Strata Monitor"
                }
                Item { Layout.fillWidth: true }
                Rectangle {
                    width: 10
                    height: 10
                    radius: 5
                    color: root.colorState()
                    Layout.alignment: Qt.AlignVCenter
                }
                PlasmaComponents.Label { text: root.txtState() }
            }

            PlasmaComponents.Label {
                Layout.fillWidth: true
                visible: !root.online
                color: root.colRed
                wrapMode: Text.WordWrap
                text: "offline — " + root.lastError
            }

            GridLayout {
                columns: 2
                columnSpacing: Kirigami.Units.largeSpacing
                rowSpacing: Kirigami.Units.smallSpacing
                Layout.fillWidth: true

                PlasmaComponents.Label { text: "GPU:"; font.weight: Font.Bold }
                PlasmaComponents.Label {
                    text: root.txtPct(root.m.gpuUtil) + "  ·  " + root.txtTemp(root.m.gpuTemp)
                        + "  ·  " + root.txtPower() + (root.m.gpuPowerLimit > 0 ? " / " + Math.round(root.m.gpuPowerLimit) + "W" : "")
                }
                PlasmaComponents.Label { text: "VRAM:"; font.weight: Font.Bold }
                PlasmaComponents.Label {
                    text: root.online ? (root.fmtLong(root.m.vramUsed) + " / " + root.fmtLong(root.m.vramTotal)
                        + " (" + root.m.vramPct.toFixed(0) + "%)") : "–"
                }
                PlasmaComponents.Label { text: "RAM:"; font.weight: Font.Bold }
                PlasmaComponents.Label {
                    text: root.online ? (root.fmtLong(root.m.ramUsed) + " / " + root.fmtLong(root.m.ramTotal)
                        + " (" + root.m.ramPct.toFixed(0) + "%)") : "–"
                }
                PlasmaComponents.Label { text: "CPU:"; font.weight: Font.Bold }
                PlasmaComponents.Label { text: root.txtPct(root.m.cpu) }
                PlasmaComponents.Label { text: "PCIe:"; font.weight: Font.Bold }
                PlasmaComponents.Label {
                    text: root.online
                        ? (root.m.pcieRx.toFixed(0) + " MB/s →GPU · " + root.m.pcieTx.toFixed(0) + " MB/s ←GPU")
                        : "–"
                }
                PlasmaComponents.Label { text: "Decode:"; font.weight: Font.Bold }
                PlasmaComponents.Label {
                    text: root.txtTok() + (root.m.prefill > 0 ? "  (prefill " + root.m.prefill.toFixed(0) + " t/s)" : "")
                }
                PlasmaComponents.Label { text: "Cache hit:"; font.weight: Font.Bold }
                PlasmaComponents.Label { text: root.online ? root.m.cacheHit.toFixed(0) + "%" : "–" }
                PlasmaComponents.Label { text: "Requests:"; font.weight: Font.Bold }
                PlasmaComponents.Label { text: root.online ? root.m.requests : "–" }
                PlasmaComponents.Label { text: "GPU:"; font.weight: Font.Bold }
                PlasmaComponents.Label { text: root.m.gpuName || "–"; elide: Text.ElideRight }
                PlasmaComponents.Label { text: "CPU:"; font.weight: Font.Bold }
                PlasmaComponents.Label { text: root.m.cpuName || "–"; elide: Text.ElideRight }
            }

            PlasmaComponents.Label {
                text: "GPU % (last 60 samples)"
                opacity: 0.7
                font.pointSize: 8
            }
            Canvas {
                id: sparkGpu
                Layout.fillWidth: true
                Layout.preferredHeight: Kirigami.Units.gridUnit * 5
                onPaint: {
                    var ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    var arr = root.m.histGpu;
                    if (!arr || arr.length < 2) return;
                    ctx.strokeStyle = root.colGreen;
                    ctx.lineWidth = 2;
                    ctx.beginPath();
                    for (var i = 0; i < arr.length; ++i) {
                        var x = i / (arr.length - 1) * width;
                        var y = height - 2 - (Math.min(arr[i], 100) / 100) * (height - 4);
                        if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
                    }
                    ctx.stroke();
                }
            }

            PlasmaComponents.Label {
                text: "tok/s (last 60 samples)"
                opacity: 0.7
                font.pointSize: 8
            }
            Canvas {
                id: sparkTok
                Layout.fillWidth: true
                Layout.preferredHeight: Kirigami.Units.gridUnit * 5
                onPaint: {
                    var ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    var arr = root.m.histTok;
                    if (!arr || arr.length < 2) return;
                    var max = 10;
                    for (var j = 0; j < arr.length; ++j) max = Math.max(max, arr[j]);
                    ctx.strokeStyle = root.colCyan;
                    ctx.lineWidth = 2;
                    ctx.beginPath();
                    for (var i = 0; i < arr.length; ++i) {
                        var x = i / (arr.length - 1) * width;
                        var y = height - 2 - (arr[i] / max) * (height - 4);
                        if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
                    }
                    ctx.stroke();
                }
            }

            Item { Layout.fillHeight: true }

            PlasmaComponents.Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignRight
                opacity: 0.6
                font.pointSize: 8
                elide: Text.ElideMiddle
                text: root.url
            }
        }
    }
}