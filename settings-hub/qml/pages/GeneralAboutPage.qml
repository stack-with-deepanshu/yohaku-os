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
    property string doctorOutput: ""

    function refreshAll() {
        sysSummary = hub.getSystemSummary();
        dtInfo = hub.getDateTimeInfo();
        defApps = hub.getDefaultApps();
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
                    { k: "Desktop", v: sysSummary.deVersion || "YohakuOS 1.3 (Wayland)" },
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
    }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Default Web Browser"
        subtitle: `Current default: ${defApps.currentBrowser || "firefox.desktop"}`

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

    Item { Layout.fillWidth: true; Layout.preferredHeight: 24 }
}
