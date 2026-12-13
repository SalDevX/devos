/* SPDX-License-Identifier: GPL-3.0-or-later
 *
 * Scionux Calamares view module: scionuxnetwork — page UI
 *
 * "Connect before you install", and only if you want to: Scionux installs
 * offline and Next always works (Config::isComplete), so the page has no Skip.
 * A network joined here is copied to the installed system (networkcfg). The
 * backend object is exposed as `config`.
 *
 * One card under the heading, in one of four views: the Wi-Fi list, joining a
 * network, online, and no Wi-Fi. Joining is its own view, not a row of the
 * list, because the backend sends the list again every few seconds and the
 * rows are rebuilt each time: a password field in one would lose what was
 * typed. Colours are the window's (the installer's GTK theme, through Qt), so
 * the page sits on it like the other pages; the accent is the logo's blue.
 */
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: root
    color: pal.window

    SystemPalette { id: pal; colorGroup: SystemPalette.Active }

    readonly property color cText: pal.windowText
    readonly property color cMuted: Qt.rgba(cText.r, cText.g, cText.b, 0.62)
    readonly property color cLine: Qt.rgba(cText.r, cText.g, cText.b, 0.09)
    readonly property color cFill: Qt.rgba(cText.r, cText.g, cText.b, 0.045)
    readonly property color cAccent: "#1793d1"
    readonly property color cGood: "#3fb950"
    readonly property color cBad: "#f0645c"
    readonly property real baseSize: Qt.application.font.pointSize

    // The network being joined (empty: the list), and whether Join was pressed
    // for it, so an error from an earlier network isn't shown under this one.
    property string joining: ""
    property bool joiningSecured: false
    property bool attempted: false

    readonly property string view: config.online ? "online"
                                  : config.unavailable ? "none"
                                  : joining.length > 0 ? "join" : "list"

    function join(ssid, secured) {
        joining = ssid
        joiningSecured = secured
        attempted = false
        pw.text = ""
        if (secured)
            pw.forceActiveFocus()
        else
            tryJoin()
    }
    function tryJoin() {
        attempted = true
        config.connectToWifi(joining, joiningSecured ? pw.text : "")
    }

    Connections {
        target: config
        function onStateChanged() {
            if (config.failed && root.joiningSecured) {
                pw.text = ""
                pw.forceActiveFocus()
            }
        }
    }

    // ---- Pieces --------------------------------------------------------------

    component LinkButton: AbstractButton {
        id: link
        implicitWidth: linkLabel.implicitWidth + 16
        implicitHeight: 28
        contentItem: Label {
            id: linkLabel
            text: link.text
            color: link.enabled ? root.cAccent : root.cMuted
            font.underline: link.hovered && link.enabled
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Item {}
        HoverHandler { cursorShape: Qt.PointingHandCursor }
    }

    component PrimaryButton: AbstractButton {
        id: primary
        implicitWidth: Math.max(96, primaryLabel.implicitWidth + 36)
        implicitHeight: 34
        contentItem: Label {
            id: primaryLabel
            text: primary.text
            color: primary.enabled ? "#ffffff" : root.cMuted
            font.bold: true
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: 6
            color: !primary.enabled ? root.cFill
                   : primary.down ? Qt.darker(root.cAccent, 1.2)
                   : primary.hovered ? Qt.lighter(root.cAccent, 1.12) : root.cAccent
        }
    }

    component SignalBars: Row {
        id: signalBars
        property int strength: 0
        readonly property int bars: strength >= 80 ? 4 : strength >= 55 ? 3
                                    : strength >= 30 ? 2 : strength > 0 ? 1 : 0
        spacing: 2
        Repeater {
            model: 4
            Rectangle {
                width: 3
                height: 4 + index * 3
                radius: 1
                anchors.bottom: parent.bottom
                color: index < signalBars.bars ? root.cAccent
                       : Qt.rgba(root.cText.r, root.cText.g, root.cText.b, 0.18)
            }
        }
    }

    component Lock: Item {
        implicitWidth: 10
        implicitHeight: 12
        Rectangle {
            x: 2; y: 0; width: 6; height: 9; radius: 3
            color: "transparent"
            border.width: 1.5
            border.color: root.cMuted
        }
        Rectangle { x: 0; y: 5; width: 10; height: 7; radius: 1.5; color: root.cMuted }
    }

    component Separator: Rectangle {
        Layout.fillWidth: true
        implicitHeight: 1
        color: root.cLine
    }

    // ---- The page --------------------------------------------------------------

    ColumnLayout {
        anchors.centerIn: parent
        width: Math.min(parent.width - 96, 560)
        spacing: 0

        Label {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: qsTr("Connect to the internet")
            color: root.cText
            font.pointSize: root.baseSize * 2
            font.bold: true
        }
        Label {
            Layout.fillWidth: true
            Layout.topMargin: 10
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: qsTr("Optional: Scionux installs offline. A network joined here carries over.")
            color: root.cMuted
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.topMargin: 28
            Layout.preferredHeight: 300
            radius: 10
            color: root.cFill
            border.width: 1
            border.color: root.cLine
            clip: true

            // -- The list ------------------------------------------------------
            ColumnLayout {
                anchors.fill: parent
                spacing: 0
                visible: root.view === "list"

                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 42
                    Layout.leftMargin: 18
                    Layout.rightMargin: 8
                    spacing: 8
                    Label {
                        Layout.fillWidth: true
                        text: qsTr("WI-FI NETWORKS")
                        color: root.cMuted
                        font.pointSize: root.baseSize * 0.82
                        font.bold: true
                        font.letterSpacing: 1.2
                    }
                    BusyIndicator {
                        running: config.busy
                        visible: config.busy
                        implicitWidth: 18
                        implicitHeight: 18
                    }
                    LinkButton {
                        text: qsTr("Rescan")
                        enabled: !config.busy
                        onClicked: config.refresh()
                    }
                }
                Separator {}

                ListView {
                    id: list
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    model: config.networks
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: ScrollBar {}

                    delegate: ItemDelegate {
                        id: row
                        width: list.width
                        height: 46
                        leftPadding: 18
                        rightPadding: 18
                        property int strength: modelData.signal
                        onClicked: root.join(modelData.ssid, modelData.secured)

                        background: Rectangle {
                            color: row.down ? root.cLine : row.hovered ? root.cFill : "transparent"
                        }
                        contentItem: RowLayout {
                            spacing: 14
                            SignalBars {
                                strength: row.strength
                                Layout.alignment: Qt.AlignVCenter
                            }
                            Label {
                                Layout.fillWidth: true
                                text: modelData.ssid
                                color: root.cText
                                elide: Text.ElideRight
                            }
                            Label {
                                text: modelData.secured ? modelData.security : qsTr("Open")
                                color: root.cMuted
                                font.pointSize: root.baseSize * 0.86
                            }
                            Lock {
                                visible: modelData.secured
                                Layout.alignment: Qt.AlignVCenter
                            }
                        }
                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.leftMargin: 18
                            height: 1
                            color: root.cLine
                            visible: index < list.count - 1
                        }
                    }

                    ColumnLayout {
                        anchors.centerIn: parent
                        visible: list.count === 0
                        spacing: 10
                        BusyIndicator {
                            Layout.alignment: Qt.AlignHCenter
                            running: config.busy
                            visible: config.busy
                        }
                        Label {
                            Layout.alignment: Qt.AlignHCenter
                            text: config.busy ? qsTr("Looking for networks…")
                                              : qsTr("No Wi-Fi networks in range.")
                            color: root.cMuted
                        }
                    }
                }
            }

            // -- Joining one ---------------------------------------------------
            ColumnLayout {
                anchors.fill: parent
                spacing: 0
                visible: root.view === "join"

                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 42
                    Layout.leftMargin: 8
                    Layout.rightMargin: 18
                    LinkButton {
                        text: qsTr("‹  All networks")
                        enabled: !config.connecting
                        onClicked: root.joining = ""
                    }
                    Item { Layout.fillWidth: true }
                }
                Separator {}

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.margins: 24
                    spacing: 12

                    Label {
                        Layout.fillWidth: true
                        text: root.joining
                        color: root.cText
                        font.pointSize: root.baseSize * 1.4
                        font.bold: true
                        elide: Text.ElideRight
                    }
                    Label {
                        Layout.fillWidth: true
                        text: root.joiningSecured ? qsTr("Enter the network's password.")
                                                  : qsTr("An open network: no password needed.")
                        color: root.cMuted
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 4
                        visible: root.joiningSecured
                        spacing: 8
                        TextField {
                            id: pw
                            Layout.fillWidth: true
                            implicitHeight: 36
                            leftPadding: 12
                            placeholderText: qsTr("Password")
                            placeholderTextColor: root.cMuted
                            color: root.cText
                            selectionColor: root.cAccent
                            echoMode: reveal.checked ? TextInput.Normal : TextInput.Password
                            enabled: !config.connecting
                            onAccepted: if (text.length > 0) root.tryJoin()
                            background: Rectangle {
                                radius: 6
                                color: Qt.rgba(0, 0, 0, 0.22)
                                border.width: 1
                                border.color: pw.activeFocus ? root.cAccent
                                              : Qt.rgba(root.cText.r, root.cText.g, root.cText.b, 0.16)
                            }
                        }
                        LinkButton {
                            id: reveal
                            checkable: true
                            text: checked ? qsTr("Hide") : qsTr("Show")
                        }
                    }
                    Label {
                        Layout.fillWidth: true
                        visible: root.attempted && (config.failed || config.connecting)
                        text: config.statusMessage
                        color: config.failed ? root.cBad : root.cMuted
                        wrapMode: Text.WordWrap
                    }
                    Item { Layout.fillHeight: true }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12
                        Item { Layout.fillWidth: true }
                        BusyIndicator {
                            running: config.connecting
                            visible: config.connecting
                            implicitWidth: 24
                            implicitHeight: 24
                        }
                        PrimaryButton {
                            text: root.attempted && config.failed && !root.joiningSecured
                                  ? qsTr("Try again") : qsTr("Join")
                            enabled: !config.connecting && (!root.joiningSecured || pw.text.length > 0)
                            onClicked: root.tryJoin()
                        }
                    }
                }
            }

            // -- Online --------------------------------------------------------
            ColumnLayout {
                anchors.centerIn: parent
                width: parent.width - 48
                spacing: 10
                visible: root.view === "online"

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    width: 48
                    height: 48
                    radius: 24
                    color: Qt.rgba(root.cGood.r, root.cGood.g, root.cGood.b, 0.16)
                    Canvas {
                        anchors.fill: parent
                        onPaint: {
                            const c = getContext("2d")
                            c.reset()
                            c.strokeStyle = root.cGood
                            c.lineWidth = 3
                            c.lineCap = "round"
                            c.lineJoin = "round"
                            c.beginPath()
                            c.moveTo(15, 25)
                            c.lineTo(21.5, 31)
                            c.lineTo(33, 18)
                            c.stroke()
                        }
                    }
                }
                Label {
                    Layout.fillWidth: true
                    Layout.topMargin: 6
                    horizontalAlignment: Text.AlignHCenter
                    text: config.ethernetConnected ? qsTr("Wired connection")
                          : qsTr("Connected to “%1”").arg(root.joining)
                    color: root.cText
                    font.pointSize: root.baseSize * 1.3
                    font.bold: true
                    elide: Text.ElideRight
                }
                Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: qsTr("You're online. Press Next to go on.")
                    color: root.cMuted
                }
            }

            // -- No Wi-Fi ------------------------------------------------------
            ColumnLayout {
                anchors.centerIn: parent
                width: parent.width - 64
                spacing: 8
                visible: root.view === "none"

                Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: qsTr("No Wi-Fi here")
                    color: root.cText
                    font.pointSize: root.baseSize * 1.3
                    font.bold: true
                }
                Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: config.statusMessage + " " + qsTr("Press Next to install offline.")
                    color: root.cMuted
                }
                LinkButton {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 6
                    text: qsTr("Try again")
                    onClicked: config.refresh()
                }
            }
        }
    }
}
