import QtQuick
import QtQuick.Layouts
import "../components"

ColumnLayout {
    spacing: 16
    readonly property var pal: hub.palette
    property string selectedSsid: ""
    property string wifiPwd: ""

    Item { Layout.preferredHeight: 6 }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Wi-Fi & Networking (NetworkManager)"
        subtitle: "Scan and connect to wireless networks directly."

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Wi-Fi Radio"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubChip { text: "Disconnect"; onClicked: hub.disconnectWifi("") }
            HubChip { text: "Scan"; onClicked: hub.refreshWifi() }
            HubSwitch { checked: hub.wifiEnabled; onToggled: (c) => hub.setWifiEnabled(c) }
        }

        Repeater {
            model: hub.wifiNetworks
            delegate: Rectangle {
                required property var modelData
                Layout.fillWidth: true
                Layout.preferredHeight: 44
                radius: 10
                color: modelData.inUse ? (pal.surfaceVariant || "#DAE6D7") : (pal.surfaceLow || "#F1F4F2")
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12; anchors.rightMargin: 12
                    Text {
                        Layout.fillWidth: true
                        text: modelData.ssid + (modelData.inUse ? " (Connected)" : "")
                        font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B"
                    }
                    Text {
                        text: `${modelData.signal}%`
                        font.family: "Red Hat Mono"; font.pixelSize: 12; color: pal.onSurfaceVariant || "#3F493F"
                    }
                    HubChip {
                        visible: !modelData.inUse
                        text: "Connect"
                        onClicked: selectedSsid = modelData.ssid
                    }
                }
            }
        }

        RowLayout {
            visible: selectedSsid !== ""
            Layout.fillWidth: true
            spacing: 8
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 36
                radius: 18
                color: pal.surfaceLow || "#F1F4F2"
                border.width: 1; border.color: pal.outlineVariant || "#BECABC"
                TextInput {
                    anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14
                    verticalAlignment: TextInput.AlignVCenter
                    echoMode: TextInput.Password
                    color: pal.onSurface || "#181C1B"
                    onTextChanged: wifiPwd = text
                    Text {
                        visible: parent.text.length === 0
                        anchors.fill: parent; verticalAlignment: TextInput.AlignVCenter
                        text: `Password for ${selectedSsid}`
                        color: pal.onSurfaceVariant || "#3F493F"
                    }
                }
            }
            HubChip {
                text: "Join"
                active: true
                onClicked: {
                    hub.connectWifi(selectedSsid, wifiPwd);
                    selectedSsid = "";
                    wifiPwd = "";
                }
            }
        }
    }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Bluetooth (BlueZ)"
        subtitle: "Manage Bluetooth adapter power and known devices."

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Bluetooth Adapter"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubChip { text: "Refresh"; onClicked: hub.refreshBluetooth() }
            HubChip { text: "Power On"; active: true; onClicked: hub.setBluetoothPower(true) }
            HubChip { text: "Off"; onClicked: hub.setBluetoothPower(false) }
        }

        Repeater {
            model: hub.bluetoothDevices
            delegate: Rectangle {
                required property var modelData
                Layout.fillWidth: true
                Layout.preferredHeight: 46
                radius: 10
                color: modelData.connected ? (pal.surfaceVariant || "#DAE6D7") : (pal.surfaceLow || "#F1F4F2")
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12; anchors.rightMargin: 12
                    spacing: 8
                    Column {
                        Layout.fillWidth: true
                        Text {
                            text: modelData.name + (modelData.connected ? " (Connected)" : "")
                            font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B"
                        }
                        Text {
                            text: modelData.mac
                            font.family: "Red Hat Mono"; font.pixelSize: 10; color: pal.onSurfaceVariant || "#3F493F"
                        }
                    }
                    HubChip {
                        visible: !modelData.connected
                        text: "Connect"
                        active: true
                        onClicked: hub.connectBluetoothDevice(modelData.mac)
                    }
                    HubChip {
                        visible: modelData.connected === true
                        text: "Disconnect"
                        onClicked: hub.disconnectBluetoothDevice(modelData.mac)
                    }
                }
            }
        }
    }

    Item { Layout.preferredHeight: 28 }
}
