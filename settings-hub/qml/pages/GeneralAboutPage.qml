import QtQuick
import QtQuick.Layouts
import "../components"

ColumnLayout {
    id: root
    spacing: 16
    readonly property var pal: hub.palette
    property var sysSummary: ({})
    property var dtInfo: ({})
    property var defApps: ({ currentBrowser: "firefox.desktop", browsers: [] })
    property var mimeApps: ({ currentFiles: "", currentEditor: "", currentPdf: "", currentImage: "", fileManagers: [], textEditors: [], pdfViewers: [], imageViewers: [] })
    property var startupApps: []
    property var timezones: []
    property var updatesInfo: ({ count: 0, packages: [] })
    property string doctorOutput: ""
    property bool showNotices: false
    property string noticesText: ""

    function refreshAll() {
        sysSummary = hub.getSystemSummary();
        dtInfo = hub.getDateTimeInfo();
        defApps = hub.getDefaultApps();
        mimeApps = hub.getDefaultMimeApps();
        startupApps = hub.getStartupApps();
        timezones = hub.listCommonTimezones();
        hostField.text = sysSummary.hostName || "";
    }

    Component.onCompleted: refreshAll()
    onVisibleChanged: if (visible) refreshAll()

    Item { Layout.fillWidth: true; Layout.preferredHeight: 4 }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "About This YohakuOS"
        subtitle: "Hardware specifications, kernel, compositor and live Wayland desktop versions"

        RowLayout {
            Layout.fillWidth: true
            spacing: 14

            Image {
                Layout.preferredWidth: 54
                Layout.preferredHeight: 54
                source: {
                    const tid = pal.id || "twilight";
                    if (tid === "sakura" || tid === "mineral") return "qrc:/brand/icon-mineral.png";
                    if (tid === "moss") return "qrc:/brand/icon-moss.png";
                    return "qrc:/brand/icon-scenic.png";
                }
                fillMode: Image.PreserveAspectFit
                smooth: true
            }

            Column {
                Layout.fillWidth: true
                spacing: 3
                RowLayout {
                    spacing: 8
                    Image {
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 15
                        source: "qrc:/brand/emblem.png"
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }
                    Text {
                        text: "YohakuOS · 余白"
                        font.family: "Ubuntu Sans"
                        font.pixelSize: 16
                        font.weight: Font.Bold
                        color: pal.primary || "#C48BFF"
                    }
                }
                Text {
                    text: `Theme: ${pal.label || "Twilight Dusk"} · User: ${((hub.settings || ({})).shell || ({})).userName || "System Default"}`
                    font.family: "Sora"
                    font.pixelSize: 11
                    color: pal.onSurfaceVariant || "#3F493F"
                }
            }
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: 16
            rowSpacing: 8

            Repeater {
                model: [
                    { k: "Desktop", v: sysSummary.deVersion || "YohakuOS 1.5 (Wayland)" },
                    { k: "Base OS", v: sysSummary.osName || "Ubuntu / Debian Linux" },
                    { k: "Machine", v: sysSummary.hardwareModel || "Linux Workstation" },
                    { k: "Compositor", v: sysSummary.compositor || "MangoWC (Wayland + SceneFX)" },
                    { k: "Processor", v: `${sysSummary.cpuModel || "CPU"} (${sysSummary.cpuCores || "-"} threads)` },
                    { k: "Memory", v: sysSummary.memTotalGb ? `${sysSummary.memUsedGb || "-"} / ${sysSummary.memTotalGb} GB` : "-" },
                    { k: "Root Disk", v: sysSummary.diskTotalGb ? `${sysSummary.diskFreeGb || "-"} GB free of ${sysSummary.diskTotalGb} GB (${sysSummary.diskFs || "ext4"})` : "-" },
                    { k: "Kernel", v: `${sysSummary.kernel || "-"} (${sysSummary.arch || "x86_64"})` }
                ]
                delegate: Column {
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        text: modelData.k
                        font.family: "Sora"; font.pixelSize: 10
                        color: pal.onSurfaceVariant || "#3F493F"
                    }
                    Text {
                        width: parent.width
                        text: modelData.v
                        font.family: "Red Hat Mono"; font.pixelSize: 11; font.weight: Font.Medium
                        color: pal.onSurface || "#181C1B"
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Computer Name, Date & Time"
        subtitle: "Configure system hostname and automatic NTP clock synchronization"

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 36
                radius: 10
                color: pal.surfaceContainer || "#EBEFED"
                border.width: hostField.activeFocus ? 2 : 1
                border.color: hostField.activeFocus ? (pal.primary || "#00652C") : (pal.outlineVariant || "#BECABC")
                TextInput {
                    id: hostField
                    anchors.fill: parent
                    anchors.leftMargin: 12; anchors.rightMargin: 12
                    verticalAlignment: TextInput.AlignVCenter
                    font.family: "Red Hat Mono"; font.pixelSize: 12
                    color: pal.onSurface || "#181C1B"
                    clip: true
                }
            }
            HubChip {
                text: "Set Hostname"
                active: true
                onClicked: {
                    if (hub.setHostName(hostField.text)) {
                        root.refreshAll();
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Column {
                Layout.fillWidth: true
                spacing: 2
                Text {
                    text: dtInfo.localTime || "-"
                    font.family: "Red Hat Mono"; font.pixelSize: 12; font.weight: Font.Medium
                    color: pal.onSurface || "#181C1B"
                }
                Text {
                    text: `Timezone: ${dtInfo.timezone || "Local"}  ·  ${dtInfo.ntpSynced ? "NTP Synced" : "Local Clock"}`
                    font.family: "Sora"; font.pixelSize: 11
                    color: pal.onSurfaceVariant || "#3F493F"
                }
            }
            HubSwitch {
                checked: dtInfo.ntp !== false
                onToggled: (v) => {
                    hub.setNtpEnabled(v);
                    dtInfo = hub.getDateTimeInfo();
                }
            }
        }

        Text { text: "System Timezone"; font.family: "Sora"; font.pixelSize: 12; font.weight: Font.Medium; color: pal.onSurface || "#181C1B" }
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: root.timezones
                delegate: HubChip {
                    required property string modelData
                    text: modelData
                    active: (dtInfo.timezone || "") === modelData
                    onClicked: {
                        hub.setTimezone(modelData);
                        dtInfo = hub.getDateTimeInfo();
                    }
                }
            }
        }
    }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Default Applications"
        subtitle: "Choose default Web Browser, File Manager, Text Editor, PDF and Image viewer"

        Text { text: `Web Browser (${defApps.currentBrowser || "firefox.desktop"})`; font.family: "Sora"; font.pixelSize: 12; font.weight: Font.Medium; color: pal.onSurface || "#181C1B" }
        Flow {
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: defApps.browsers || []
                delegate: HubChip {
                    required property var modelData
                    text: modelData.name || modelData.id
                    active: modelData.id === defApps.currentBrowser
                    onClicked: {
                        hub.setDefaultBrowser(modelData.id);
                        defApps = hub.getDefaultApps();
                    }
                }
            }
        }

        Text { visible: (mimeApps.fileManagers || []).length > 0; text: `File Manager (${mimeApps.currentFiles || ""})`; font.family: "Sora"; font.pixelSize: 12; font.weight: Font.Medium; color: pal.onSurface || "#181C1B" }
        Flow {
            visible: (mimeApps.fileManagers || []).length > 0
            Layout.fillWidth: true; spacing: 8
            Repeater {
                model: mimeApps.fileManagers || []
                delegate: HubChip {
                    required property var modelData
                    text: modelData.name || modelData.id
                    active: modelData.id === mimeApps.currentFiles
                    onClicked: { hub.setDefaultMimeApp("inode/directory", modelData.id); mimeApps = hub.getDefaultMimeApps(); }
                }
            }
        }

        Text { visible: (mimeApps.textEditors || []).length > 0; text: `Text Editor (${mimeApps.currentEditor || ""})`; font.family: "Sora"; font.pixelSize: 12; font.weight: Font.Medium; color: pal.onSurface || "#181C1B" }
        Flow {
            visible: (mimeApps.textEditors || []).length > 0
            Layout.fillWidth: true; spacing: 8
            Repeater {
                model: (mimeApps.textEditors || []).slice(0, 8)
                delegate: HubChip {
                    required property var modelData
                    text: modelData.name || modelData.id
                    active: modelData.id === mimeApps.currentEditor
                    onClicked: { hub.setDefaultMimeApp("text/plain", modelData.id); mimeApps = hub.getDefaultMimeApps(); }
                }
            }
        }

        Text { visible: (mimeApps.pdfViewers || []).length > 0; text: `PDF Viewer (${mimeApps.currentPdf || ""})`; font.family: "Sora"; font.pixelSize: 12; font.weight: Font.Medium; color: pal.onSurface || "#181C1B" }
        Flow {
            visible: (mimeApps.pdfViewers || []).length > 0
            Layout.fillWidth: true; spacing: 8
            Repeater {
                model: (mimeApps.pdfViewers || []).slice(0, 8)
                delegate: HubChip {
                    required property var modelData
                    text: modelData.name || modelData.id
                    active: modelData.id === mimeApps.currentPdf
                    onClicked: { hub.setDefaultMimeApp("application/pdf", modelData.id); mimeApps = hub.getDefaultMimeApps(); }
                }
            }
        }

        Text { visible: (mimeApps.imageViewers || []).length > 0; text: `Image Viewer (${mimeApps.currentImage || ""})`; font.family: "Sora"; font.pixelSize: 12; font.weight: Font.Medium; color: pal.onSurface || "#181C1B" }
        Flow {
            visible: (mimeApps.imageViewers || []).length > 0
            Layout.fillWidth: true; spacing: 8
            Repeater {
                model: (mimeApps.imageViewers || []).slice(0, 8)
                delegate: HubChip {
                    required property var modelData
                    text: modelData.name || modelData.id
                    active: modelData.id === mimeApps.currentImage
                    onClicked: { hub.setDefaultMimeApp("image/png", modelData.id); mimeApps = hub.getDefaultMimeApps(); }
                }
            }
        }
    }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Startup Applications & OS Updates"
        subtitle: "Manage login autostart entries (~/.config/autostart) and check APT system updates"

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Text {
                Layout.fillWidth: true
                text: updatesInfo.count > 0 ? `${updatesInfo.count} package updates available` : "Check Ubuntu/Debian repositories for pending updates"
                font.family: "Sora"; font.pixelSize: 12; color: pal.onSurface || "#181C1B"
            }
            HubChip { text: "Check Updates"; onClicked: updatesInfo = hub.checkSystemUpdates() }
            HubChip { text: "Upgrade in Terminal"; active: updatesInfo.count > 0; onClicked: hub.launchSystemUpgrade() }
        }

        Repeater {
            model: root.startupApps
            delegate: RowLayout {
                required property var modelData
                Layout.fillWidth: true
                spacing: 8
                Column {
                    Layout.fillWidth: true
                    Text { text: modelData.name || modelData.fileName; font.family: "Sora"; font.pixelSize: 12; color: pal.onSurface || "#181C1B" }
                    Text { text: modelData.exec || modelData.fileName; font.family: "Red Hat Mono"; font.pixelSize: 10; color: pal.onSurfaceVariant || "#3F493F"; elide: Text.ElideRight; width: parent.width }
                }
                HubSwitch {
                    checked: modelData.enabled === true
                    onToggled: (v) => {
                        hub.setStartupAppEnabled(modelData.fileName, v);
                        startupApps = hub.getStartupApps();
                    }
                }
            }
        }
    }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Diagnostics & Services"
        subtitle: "Reload compositor, restart Yohaku Shell or verify desktop services with yohaku doctor"

        Flow {
            Layout.fillWidth: true
            spacing: 8
            HubChip { text: "Reload MangoWC"; onClicked: hub.reloadCompositor() }
            HubChip { text: "Restart Yohaku Shell"; onClicked: hub.restartShell() }
            HubChip { text: "Open Terminal"; onClicked: hub.launchTerminal() }
            HubChip { text: "Yohaku Fastfetch"; onClicked: hub.launchTerminalFastfetch() }
            HubChip { text: "Welcome Tour"; onClicked: hub.openWelcomeWizard() }
            HubChip {
                text: "Run System Doctor"
                active: true
                onClicked: root.doctorOutput = hub.runDoctor()
            }
        }

        Rectangle {
            visible: root.doctorOutput !== ""
            Layout.fillWidth: true
            implicitHeight: docTxt.implicitHeight + 20
            radius: 12
            color: pal.surfaceContainer || "#EBEFED"
            border.width: 1
            border.color: pal.outlineVariant || "#BECABC"

            Text {
                id: docTxt
                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                anchors.margins: 10
                text: root.doctorOutput
                font.family: "Red Hat Mono"; font.pixelSize: 11
                color: pal.onSurface || "#181C1B"
                wrapMode: Text.Wrap
            }
        }
    }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Credits & Open-Source Licenses"
        subtitle: "Attributions for Yohaku Docs/Slides/Sheets/PDF/Photo/Film (ArtCraft), Alacritty, OpenCode, Rustyard, RustyFiles, Mozilla Firefox, MangoWC & Quickshell."

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Text {
                Layout.fillWidth: true
                text: hub.isZedInstalled() ? "Optional Zed Editor detected (installed via zed.dev)." : "Zed Editor is optional and not redistributed inside YohakuOS."
                font.family: "Sora"; font.pixelSize: 12; color: pal.onSurface || "#181C1B"
            }
            HubChip {
                text: hub.isZedInstalled() ? "Update Zed" : "Install Zed (zed.dev)"
                onClicked: hub.installOfficialZed()
            }
            HubChip {
                text: root.showNotices ? "Hide Notices" : "View Notices"
                active: root.showNotices
                onClicked: {
                    if (!root.noticesText) root.noticesText = hub.getThirdPartyNotices();
                    root.showNotices = !root.showNotices;
                }
            }
        }

        Rectangle {
            visible: root.showNotices
            Layout.fillWidth: true
            implicitHeight: noticesTxt.implicitHeight + 24
            radius: 12
            color: pal.surfaceContainer || "#EBEFED"
            border.width: 1
            border.color: pal.outlineVariant || "#BECABC"

            Text {
                id: noticesTxt
                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                anchors.margins: 12
                text: root.noticesText
                font.family: "Red Hat Mono"; font.pixelSize: 10
                color: pal.onSurface || "#181C1B"
                wrapMode: Text.Wrap
            }
        }
    }

    Item { Layout.fillWidth: true; Layout.preferredHeight: 24 }
}
