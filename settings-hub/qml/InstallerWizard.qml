import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "components"

// Unique YohakuOS Graphical Installer (`yohaku-installer` / `yohaku-hub --installer`).
// Uses a calm Setup-Assistant step navigation cadence with Yohaku's own Mineral/Twilight aesthetic.
ApplicationWindow {
    id: inst

    visible: true
    width: 880
    height: 620
    minimumWidth: 780
    minimumHeight: 540
    title: "Install YohakuOS"
    color: "transparent"

    readonly property var pal: hub.palette
    property int step: 0
    readonly property int totalSteps: 8
    readonly property var stepNames: ["Welcome", "Region", "Apps", "Storage", "Account", "Look", "Install", "Done"]

    // User selections
    property string keyboardLayout: "us"
    property string timezone: "Asia/Kolkata"
    property var disks: []
    property string selectedDisk: ""
    property bool eraseConfirmed: false

    property string fullName: ""
    property string username: ""
    property string hostName: "yohaku-pc"
    property string password: ""
    property string passwordConfirm: ""
    property bool autoLogin: false
    property string selectedTheme: (hub.palette && hub.palette.id) ? hub.palette.id : "twilight"

    property bool optArtCraft: true
    property bool optOpenCode: true
    property bool optRustTools: true
    property bool optFirefox: true
    property bool optRustyFiles: false
    property bool optZed: false

    property string validationError: ""
    readonly property bool isDryRun: hub.installerDryRun

    function canAdvance(): bool {
        validationError = "";
        if (step === 3) {
            if (!selectedDisk) {
                validationError = "Select a destination drive to continue.";
                return false;
            }
            if (!eraseConfirmed) {
                validationError = "Confirm that erasing the selected drive is okay.";
                return false;
            }
        } else if (step === 4) {
            if (!/^[a-z_][a-z0-9_-]{0,31}$/.test(username.trim())) {
                validationError = "Username must start with lowercase letter/underscore (a-z, 0-9, -, _).";
                return false;
            }
            if (!/^[a-zA-Z0-9][a-zA-Z0-9-]{0,62}$/.test(hostName.trim())) {
                validationError = "Hostname must be alphanumeric (hyphens allowed).";
                return false;
            }
            if (password.length < 4) {
                validationError = "Password must be at least 4 characters.";
                return false;
            }
            if (password !== passwordConfirm) {
                validationError = "Passwords do not match.";
                return false;
            }
        }
        return true;
    }

    function beginInstall(): void {
        step = 6;
        hub.startSystemInstall({
            disk: selectedDisk,
            fullName: fullName.trim() || username.trim(),
            username: username.trim(),
            hostName: hostName.trim(),
            password: password,
            keyboard: keyboardLayout,
            timezone: timezone,
            themeMode: selectedTheme,
            autoLogin: autoLogin,
            optArtCraft: optArtCraft,
            optOpenCode: optOpenCode,
            optRustTools: optRustTools,
            optFirefox: optFirefox,
            optRustyFiles: optRustyFiles,
            optZed: optZed
        });
    }

    Connections {
        target: hub
        function onInstallerFinished(success) {
            if (success) {
                inst.step = 7;
            }
        }
    }

    Component.onCompleted: {
        inst.disks = hub.listInstallerDisks() || [];
        if (inst.disks.length > 0) {
            inst.selectedDisk = inst.disks[0].path;
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: 20
        color: inst.pal.background || "#100C22"
        border.width: 1
        border.color: inst.pal.outlineVariant || "#3F3168"
        clip: true

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // Top Chrome Bar (Step Breadcrumb Pills + Circular Yohaku Controls)
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 54
                color: inst.pal.surfaceLow || "#171230"

                Rectangle {
                    anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                    height: 1; color: inst.pal.outlineVariant || "#3F3168"
                }

                DragHandler {
                    onActiveChanged: {
                        if (active) inst.startSystemMove();
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 18
                    anchors.rightMargin: 18
                    spacing: 12

                    Image {
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 16
                        source: "qrc:/brand/emblem.png"
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }

                    Text {
                        text: inst.isDryRun ? "YohakuOS Installer · Preview Mode" : "YohakuOS Installer · 余白"
                        font.family: "Ubuntu Sans"
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                        color: inst.pal.onSurface || "#F3EEF9"
                    }

                    Item { Layout.fillWidth: true }

                    Row {
                        spacing: 6
                        Repeater {
                            model: inst.totalSteps
                            delegate: Rectangle {
                                required property int index
                                readonly property bool active: index === inst.step
                                readonly property bool done: index < inst.step
                                width: active ? 22 : 8
                                height: 8
                                radius: 4
                                color: active ? (inst.pal.primary || "#C48BFF")
                                              : (done ? (inst.pal.primaryContainer || "#642AB5")
                                                      : (inst.pal.surfaceHighest || "#362B66"))
                                Behavior on width { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                            }
                        }
                    }

                    Item { Layout.preferredWidth: 10 }

                    HubWindowControls {
                        targetWindow: inst
                        showMaximize: false
                        onCloseRequested: hub.cancelSystemInstall()
                    }
                }
            }

            // Main Step Canvas
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                // STEP 0: WELCOME
                ColumnLayout {
                    visible: inst.step === 0
                    anchors.fill: parent
                    anchors.margins: 36
                    spacing: 18

                    Item { Layout.fillHeight: true }

                    Image {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: 88
                        Layout.preferredHeight: 88
                        source: "qrc:/brand/icon-scenic.png"
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "Welcome to YohakuOS"
                        font.family: "Ubuntu Sans"
                        font.pixelSize: 30
                        font.weight: Font.Bold
                        color: inst.pal.onSurface || "#F3EEF9"
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.maximumWidth: 560
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: "Calm Wayland workspace crafted on Ubuntu 26.04 LTS with hybrid floating + tiling, Yohaku Office & Creative apps, Alacritty, Rustyard utilities, OpenCode AI, and unmodified Mozilla Firefox."
                        font.family: "Sora"
                        font.pixelSize: 13
                        color: inst.pal.onSurfaceVariant || "#C9BBE3"
                    }

                    Row {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 14

                        HubChip {
                            text: "Try YohakuOS Live"
                            active: false
                            onClicked: inst.close()
                        }
                        HubChip {
                            text: "Install to Computer"
                            active: true
                            onClicked: inst.step = 1
                        }
                    }

                    Item { Layout.fillHeight: true }
                }

                // STEP 1: KEYBOARD & TIMEZONE
                ScrollView {
                    visible: inst.step === 1
                    anchors.fill: parent
                    anchors.margins: 28
                    clip: true

                    ColumnLayout {
                        width: parent.width
                        spacing: 14

                        Text {
                            text: "Region & Keyboard"
                            font.family: "Ubuntu Sans"; font.pixelSize: 22; font.weight: Font.Bold
                            color: inst.pal.onSurface || "#F3EEF9"
                        }

                        HubCard {
                            title: "Keyboard Layout"
                            subtitle: "Select primary XKB layout for desktop & lock screen"
                            Flow {
                                Layout.fillWidth: true
                                spacing: 8
                                Repeater {
                                    model: [
                                        { code: "us", label: "English (US)" },
                                        { code: "gb", label: "English (UK)" },
                                        { code: "in", label: "English (India)" },
                                        { code: "de", label: "German" },
                                        { code: "fr", label: "French" },
                                        { code: "jp", label: "Japanese" }
                                    ]
                                    delegate: HubChip {
                                        required property var modelData
                                        text: modelData.label
                                        active: inst.keyboardLayout === modelData.code
                                        onClicked: inst.keyboardLayout = modelData.code
                                    }
                                }
                            }
                        }

                        HubCard {
                            title: "Time Zone"
                            subtitle: "Used for clock, logs, and notifications"
                            Flow {
                                Layout.fillWidth: true
                                spacing: 8
                                Repeater {
                                    model: ["Asia/Kolkata", "UTC", "America/New_York", "America/Los_Angeles", "Europe/London", "Europe/Berlin", "Asia/Tokyo", "Asia/Singapore"]
                                    delegate: HubChip {
                                        required property string modelData
                                        text: modelData
                                        active: inst.timezone === modelData
                                        onClicked: inst.timezone = modelData
                                    }
                                }
                            }
                        }
                    }
                }

                // STEP 2: APPS & OPTIONAL ZED (OPTION A)
                ScrollView {
                    visible: inst.step === 2
                    anchors.fill: parent
                    anchors.margins: 28
                    clip: true

                    ColumnLayout {
                        width: parent.width
                        spacing: 12

                        Text {
                            text: "Out-of-the-Box Apps"
                            font.family: "Ubuntu Sans"; font.pixelSize: 22; font.weight: Font.Bold
                            color: inst.pal.onSurface || "#F3EEF9"
                        }

                        HubCard {
                            title: "Included Yohaku Suite"
                            subtitle: "All pre-installed apps comply with upstream MIT / Apache-2.0 / MPL-2.0 licenses"

                            RowLayout {
                                Layout.fillWidth: true
                                Column {
                                    Layout.fillWidth: true
                                    Text { text: "Yohaku Office & Creative Suite + CLIs"; font.family: "Sora"; font.pixelSize: 13; font.weight: Font.DemiBold; color: inst.pal.onSurface || "#F3EEF9" }
                                    Text { text: "Docs, Slides, Sheets, PDF, Photo, Film (based on ArtCraft, MIT/Apache-2.0)"; font.family: "Sora"; font.pixelSize: 11; color: inst.pal.onSurfaceVariant || "#C9BBE3" }
                                }
                                HubSwitch { checked: inst.optArtCraft; onToggled: (v) => inst.optArtCraft = v }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Column {
                                    Layout.fillWidth: true
                                    Text { text: "OpenCode AI Agent (MIT)"; font.family: "Sora"; font.pixelSize: 13; font.weight: Font.DemiBold; color: inst.pal.onSurface || "#F3EEF9" }
                                    Text { text: "Model-agnostic open-source coding agent for local Ollama or BYO keys"; font.family: "Sora"; font.pixelSize: 11; color: inst.pal.onSurfaceVariant || "#C9BBE3" }
                                }
                                HubSwitch { checked: inst.optOpenCode; onToggled: (v) => inst.optOpenCode = v }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Column {
                                    Layout.fillWidth: true
                                    Text { text: "Alacritty + Rustyard CLI Utilities"; font.family: "Sora"; font.pixelSize: 13; font.weight: Font.DemiBold; color: inst.pal.onSurface || "#F3EEF9" }
                                    Text { text: "Alacritty, Rustyard, bottom, dysk, dust, ripgrep, eza, bat, fd"; font.family: "Sora"; font.pixelSize: 11; color: inst.pal.onSurfaceVariant || "#C9BBE3" }
                                }
                                HubSwitch { checked: inst.optRustTools; onToggled: (v) => inst.optRustTools = v }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Column {
                                    Layout.fillWidth: true
                                    Text { text: "Mozilla Firefox (Official Unmodified .deb)"; font.family: "Sora"; font.pixelSize: 13; font.weight: Font.DemiBold; color: inst.pal.onSurface || "#F3EEF9" }
                                    Text { text: "Installed unaltered from packages.mozilla.org (no Snap)"; font.family: "Sora"; font.pixelSize: 11; color: inst.pal.onSurfaceVariant || "#C9BBE3" }
                                }
                                HubSwitch { checked: inst.optFirefox; onToggled: (v) => inst.optFirefox = v }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Column {
                                    Layout.fillWidth: true
                                    Text { text: "RustyFiles File Manager (Experimental)"; font.family: "Sora"; font.pixelSize: 13; font.weight: Font.DemiBold; color: inst.pal.onSurface || "#F3EEF9" }
                                    Text { text: "MIT GPU file manager — GNOME Files stays installed as safe fallback"; font.family: "Sora"; font.pixelSize: 11; color: inst.pal.onSurfaceVariant || "#C9BBE3" }
                                }
                                HubSwitch { checked: inst.optRustyFiles; onToggled: (v) => inst.optRustyFiles = v }
                            }
                        }

                        HubCard {
                            title: "Optional External Tool — Not Bundled in ISO"
                            subtitle: "Downloaded directly from zed.dev on first boot under Zed Terms of Service"

                            RowLayout {
                                Layout.fillWidth: true
                                Column {
                                    Layout.fillWidth: true
                                    Text { text: "Download Official Zed Editor After Install"; font.family: "Sora"; font.pixelSize: 13; font.weight: Font.DemiBold; color: inst.pal.onSurface || "#F3EEF9" }
                                    Text { text: "YohakuOS does not redistribute Zed binaries; triggers https://zed.dev/install.sh once online"; font.family: "Sora"; font.pixelSize: 11; color: inst.pal.onSurfaceVariant || "#C9BBE3" }
                                }
                                HubSwitch { checked: inst.optZed; onToggled: (v) => inst.optZed = v }
                            }
                        }
                    }
                }

                // STEP 3: STORAGE & PARTITIONING
                ColumnLayout {
                    visible: inst.step === 3
                    anchors.fill: parent
                    anchors.margins: 28
                    spacing: 14

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            text: "Choose Installation Drive"
                            font.family: "Ubuntu Sans"; font.pixelSize: 22; font.weight: Font.Bold
                            color: inst.pal.onSurface || "#F3EEF9"
                        }
                        HubChip {
                            text: "Rescan Drives"
                            onClicked: {
                                inst.disks = hub.listInstallerDisks() || [];
                                if (inst.disks.length > 0 && !inst.selectedDisk) {
                                    inst.selectedDisk = inst.disks[0].path;
                                }
                            }
                        }
                    }

                    ScrollView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true

                        ColumnLayout {
                            width: parent.width
                            spacing: 10

                            Repeater {
                                model: inst.disks
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool sel: inst.selectedDisk === modelData.path
                                    Layout.fillWidth: true
                                    implicitHeight: 68
                                    radius: 14
                                    color: sel ? (inst.pal.surfaceContainer || "#211A42") : (inst.pal.surfaceLow || "#171230")
                                    border.width: sel ? 2 : 1
                                    border.color: sel ? (inst.pal.primary || "#C48BFF") : (inst.pal.outlineVariant || "#3F3168")

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.margins: 16
                                        spacing: 12
                                        Column {
                                            Layout.fillWidth: true
                                            Text {
                                                text: `${modelData.model || "Disk"}  ·  ${modelData.path}`
                                                font.family: "Ubuntu Sans"; font.pixelSize: 14; font.weight: Font.DemiBold
                                                color: inst.pal.onSurface || "#F3EEF9"
                                            }
                                            Text {
                                                text: `${modelData.size || ""}  ·  ${modelData.transport || "storage"}  ${modelData.removable ? "(Removable)" : ""}`
                                                font.family: "Red Hat Mono"; font.pixelSize: 11
                                                color: inst.pal.onSurfaceVariant || "#C9BBE3"
                                            }
                                        }
                                        Text {
                                            visible: sel
                                            text: "SELECTED"
                                            font.family: "Red Hat Mono"; font.pixelSize: 10; font.weight: Font.Bold
                                            color: inst.pal.primary || "#C48BFF"
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            inst.selectedDisk = modelData.path;
                                            inst.eraseConfirmed = false;
                                        }
                                    }
                                }
                            }
                        }
                    }

                    HubCard {
                        title: "Safety Confirmation"
                        subtitle: inst.isDryRun
                                  ? "Dry-run preview mode is active — no data will be erased."
                                  : "Erasing creates a fresh GPT layout (512 MiB EFI + ext4 root)."

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                Layout.fillWidth: true
                                text: `Erase all data on ${inst.selectedDisk || "selected drive"}`
                                font.family: "Sora"; font.pixelSize: 13; font.weight: Font.DemiBold
                                color: inst.pal.error || "#F43F5E"
                            }
                            HubSwitch { checked: inst.eraseConfirmed; onToggled: (v) => inst.eraseConfirmed = v }
                        }
                    }
                }

                // STEP 4: ACCOUNT
                ScrollView {
                    visible: inst.step === 4
                    anchors.fill: parent
                    anchors.margins: 28
                    clip: true

                    ColumnLayout {
                        width: parent.width
                        spacing: 12

                        Text {
                            text: "Create Your Account"
                            font.family: "Ubuntu Sans"; font.pixelSize: 22; font.weight: Font.Bold
                            color: inst.pal.onSurface || "#F3EEF9"
                        }

                        HubCard {
                            title: "User & Computer Name"
                            subtitle: "Default shell is Fish with Yohaku Fastfetch branding"

                            TextField {
                                Layout.fillWidth: true
                                placeholderText: "Full Name"
                                text: inst.fullName
                                onTextChanged: {
                                    inst.fullName = text;
                                    if (!inst.username) {
                                        inst.username = text.trim().toLowerCase().replace(/[^a-z0-9]+/g, "").slice(0, 20);
                                    }
                                }
                            }
                            TextField {
                                Layout.fillWidth: true
                                placeholderText: "username (lowercase, e.g. alex)"
                                text: inst.username
                                onTextChanged: inst.username = text
                            }
                            TextField {
                                Layout.fillWidth: true
                                placeholderText: "hostname (e.g. yohaku-pc)"
                                text: inst.hostName
                                onTextChanged: inst.hostName = text
                            }
                            TextField {
                                Layout.fillWidth: true
                                placeholderText: "Password (min 4 characters)"
                                echoMode: TextInput.Password
                                text: inst.password
                                onTextChanged: inst.password = text
                            }
                            TextField {
                                Layout.fillWidth: true
                                placeholderText: "Confirm Password"
                                echoMode: TextInput.Password
                                text: inst.passwordConfirm
                                onTextChanged: inst.passwordConfirm = text
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    Layout.fillWidth: true
                                    text: "Log in automatically without password prompt"
                                    font.family: "Sora"; font.pixelSize: 12
                                    color: inst.pal.onSurface || "#F3EEF9"
                                }
                                HubSwitch { checked: inst.autoLogin; onToggled: (v) => inst.autoLogin = v }
                            }
                        }
                    }
                }

                // STEP 5: LOOK & THEME
                ColumnLayout {
                    visible: inst.step === 5
                    anchors.fill: parent
                    anchors.margins: 28
                    spacing: 16

                    Text {
                        text: "Choose Your Atmosphere"
                        font.family: "Ubuntu Sans"; font.pixelSize: 22; font.weight: Font.Bold
                        color: inst.pal.onSurface || "#F3EEF9"
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 14
                        rowSpacing: 14

                        Repeater {
                            model: [
                                { id: "twilight", label: "Twilight Dusk", desc: "Fuji night violet & crisp accents", swatch: "#C48BFF", bg: "#100C22" },
                                { id: "sakura", label: "Sakura Dawn", desc: "Daylight blossom light palette", swatch: "#B82E6F", bg: "#FAF7FD" },
                                { id: "mineral", label: "Daylight Mineral", desc: "Calm botanical off-white workspace", swatch: "#00652C", bg: "#F7FAF8" },
                                { id: "moss", label: "Deep Moss", desc: "Low-glare forest dark palette", swatch: "#79DB8D", bg: "#101413" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool sel: inst.selectedTheme === modelData.id
                                Layout.fillWidth: true
                                Layout.preferredHeight: 112
                                radius: 16
                                color: modelData.bg
                                border.width: sel ? 3 : 1
                                border.color: sel ? modelData.swatch : (inst.pal.outlineVariant || "#3F3168")

                                Column {
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Rectangle {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: 34; height: 10; radius: 5
                                        color: modelData.swatch
                                    }
                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: modelData.label
                                        font.family: "Ubuntu Sans"; font.pixelSize: 15; font.weight: Font.Bold
                                        color: modelData.id === "sakura" || modelData.id === "mineral" ? "#181C1B" : "#F3EEF9"
                                    }
                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: modelData.desc
                                        font.family: "Sora"; font.pixelSize: 11
                                        color: modelData.id === "sakura" || modelData.id === "mineral" ? "#4A5550" : "#C9BBE3"
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        inst.selectedTheme = modelData.id;
                                        hub.setThemeMode(modelData.id);
                                    }
                                }
                            }
                        }
                    }

                    HubCard {
                        title: "Ready to Install"
                        subtitle: `Target: ${inst.selectedDisk}  ·  User: ${inst.username}@${inst.hostName}  ·  Theme: ${inst.selectedTheme}  ·  Zed: ${inst.optZed ? "Download from zed.dev on first boot" : "Skip"}`
                    }

                    Item { Layout.fillHeight: true }
                }

                // STEP 6: LIVE INSTALL PROGRESS
                ColumnLayout {
                    visible: inst.step === 6
                    anchors.fill: parent
                    anchors.margins: 28
                    spacing: 14

                    Text {
                        text: hub.installerRunning ? "Installing YohakuOS..." : "Installation Status"
                        font.family: "Ubuntu Sans"; font.pixelSize: 22; font.weight: Font.Bold
                        color: inst.pal.onSurface || "#F3EEF9"
                    }

                    Text {
                        Layout.fillWidth: true
                        text: hub.installerStatusText || "Starting..."
                        font.family: "Sora"; font.pixelSize: 13
                        color: inst.pal.onSurfaceVariant || "#C9BBE3"
                        wrapMode: Text.WordWrap
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 12
                        radius: 6
                        color: inst.pal.surfaceContainer || "#211A42"
                        clip: true

                        Rectangle {
                            width: parent.width * Math.max(0, Math.min(1, hub.installerProgress / 100.0))
                            height: parent.height
                            radius: 6
                            color: inst.pal.primary || "#C48BFF"
                            Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 14
                        color: inst.pal.surfaceLow || "#171230"
                        border.width: 1
                        border.color: inst.pal.outlineVariant || "#3F3168"
                        clip: true

                        ScrollView {
                            anchors.fill: parent
                            anchors.margins: 12
                            TextArea {
                                readOnly: true
                                wrapMode: TextEdit.Wrap
                                font.family: "Red Hat Mono"; font.pixelSize: 11
                                color: inst.pal.onSurface || "#F3EEF9"
                                text: hub.installerLog || "Waiting for installer output..."
                                background: null
                            }
                        }
                    }
                }

                // STEP 7: COMPLETE
                ColumnLayout {
                    visible: inst.step === 7
                    anchors.fill: parent
                    anchors.margins: 36
                    spacing: 16

                    Item { Layout.fillHeight: true }

                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: 72
                        Layout.preferredHeight: 72
                        radius: 36
                        color: inst.pal.primaryContainer || "#642AB5"
                        Text {
                            anchors.centerIn: parent
                            text: "✓"
                            font.family: "Sora"; font.pixelSize: 32; font.weight: Font.Bold
                            color: inst.pal.onPrimaryContainer || "#FFFFFF"
                        }
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: inst.isDryRun ? "Preview Complete!" : "YohakuOS is Installed!"
                        font.family: "Ubuntu Sans"; font.pixelSize: 26; font.weight: Font.Bold
                        color: inst.pal.onSurface || "#F3EEF9"
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.maximumWidth: 520
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: inst.isDryRun
                              ? "Dry-run simulation finished with zero disk writes. Boot the Live ISO on target hardware to perform a real install."
                              : "Remove your USB drive and reboot to enter your new YohakuOS desktop."
                        font.family: "Sora"; font.pixelSize: 13
                        color: inst.pal.onSurfaceVariant || "#C9BBE3"
                    }

                    Row {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 12
                        HubChip {
                            text: "Close"
                            active: false
                            onClicked: inst.close()
                        }
                        HubChip {
                            visible: !inst.isDryRun
                            text: "Reboot Now"
                            active: true
                            onClicked: hub.rebootSystem()
                        }
                    }

                    Item { Layout.fillHeight: true }
                }
            }

            // Inline Validation Message
            Text {
                visible: inst.validationError !== ""
                Layout.fillWidth: true
                Layout.leftMargin: 28
                Layout.rightMargin: 28
                Layout.bottomMargin: 6
                text: inst.validationError
                font.family: "Sora"; font.pixelSize: 12; font.weight: Font.Medium
                color: inst.pal.error || "#F43F5E"
            }

            // Bottom Wizard Bar
            Rectangle {
                visible: inst.step !== 0 && inst.step !== 7
                Layout.fillWidth: true
                Layout.preferredHeight: 58
                color: inst.pal.surfaceLow || "#171230"

                Rectangle {
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                    height: 1; color: inst.pal.outlineVariant || "#3F3168"
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 20
                    anchors.rightMargin: 20

                    HubChip {
                        text: inst.step === 6 ? "Cancel" : "Back"
                        onClicked: {
                            if (inst.step === 6) {
                                hub.cancelSystemInstall();
                                inst.step = 5;
                            } else {
                                inst.validationError = "";
                                inst.step = Math.max(0, inst.step - 1);
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: `Step ${inst.step + 1} of ${inst.totalSteps} · ${inst.stepNames[inst.step]}`
                        font.family: "Sora"; font.pixelSize: 11
                        color: inst.pal.onSurfaceVariant || "#C9BBE3"
                    }

                    Item { Layout.fillWidth: true }

                    HubChip {
                        visible: inst.step < 6
                        text: inst.step === 5 ? (inst.isDryRun ? "Run Dry-Run Install" : "Install Now") : "Continue"
                        active: true
                        onClicked: {
                            if (!inst.canAdvance()) return;
                            if (inst.step === 5) {
                                inst.beginInstall();
                            } else {
                                inst.step += 1;
                            }
                        }
                    }
                }
            }
        }
    }
}
