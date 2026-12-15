/* SPDX-License-Identifier: GPL-3.0-or-later
 *
 * Scionux's edition page: which desktop the installed system keeps.
 *
 * Calamares' packagechooserq (the instance packagechooserq@edition,
 * modules/edition.conf) loads this page and exposes its Config as `config`;
 * setting config.packageChoice picks an edition, and the choice reaches
 * globalStorage as packagechooser_edition when the page is left. The job
 * scionuxedition then removes what the edition leaves out. The choices are
 * the names in `editions` below, the keys of scionuxedition's EDITIONS: keep
 * both lists the same (the smoke test checks it). The summary page shows the
 * name picked.
 *
 * The look is the network page's: the window's colours (the installer's GTK
 * theme, through Qt), the logo's blue for the choice.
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
    readonly property real baseSize: Qt.application.font.pointSize

    readonly property var editions: [
        { choice: "Scionux XFCE", title: "Scionux XFCE",
          tagline: qsTr("Classic desktop, easy start"),
          about: qsTr("The classic edition: a full XFCE desktop, ready to work."),
          display: "X11", ai: false, best: qsTr("Most machines") },
        { choice: "Scionux DWM", title: "Scionux DWM",
          tagline: qsTr("Lean tiling, AI tools, runs on a potato"),
          about: qsTr("dwm tiling on X11: lean, fast, AI-centric."),
          display: "X11", ai: true, best: qsTr("Old and low-end hardware (the potato pick)") },
        { choice: "Scionux DWL", title: "Scionux DWL",
          tagline: qsTr("Modern tiling, AI tools, Wayland"),
          about: qsTr("DWL: dwm-style tiling, on Wayland."),
          display: "Wayland", ai: true, best: qsTr("Needs a GPU that handles Wayland well") },
        { choice: "All editions", title: qsTr("Install all"),
          tagline: qsTr("Trying every edition"),
          about: qsTr("Installs all three; switch at login."),
          display: "X11 + Wayland", ai: true, best: qsTr("Depends on the session chosen") }
    ]

    // The arrows move the choice too, in reading order.
    focus: true
    function step(by) {
        let i = editions.findIndex(e => e.choice === config.packageChoice)
        i = Math.max(0, Math.min(editions.length - 1, (i < 0 ? 0 : i) + by))
        config.packageChoice = editions[i].choice
    }
    Keys.onLeftPressed: step(-1)
    Keys.onRightPressed: step(1)
    Keys.onUpPressed: step(-2)
    Keys.onDownPressed: step(2)

    component Chip: Rectangle {
        id: chip
        property alias text: chipLabel.text
        property color tint: root.cMuted
        implicitWidth: chipLabel.implicitWidth + 16
        implicitHeight: 22
        radius: 11
        color: Qt.rgba(tint.r, tint.g, tint.b, 0.14)
        Label {
            id: chipLabel
            anchors.centerIn: parent
            color: chip.tint
            font.pointSize: root.baseSize * 0.82
            font.bold: true
        }
    }

    component Card: AbstractButton {
        id: card
        required property var edition
        readonly property bool picked: config.packageChoice === edition.choice
        onClicked: { config.packageChoice = edition.choice; root.forceActiveFocus() }
        HoverHandler { cursorShape: Qt.PointingHandCursor }

        background: Rectangle {
            radius: 10
            color: card.picked ? Qt.rgba(root.cAccent.r, root.cAccent.g, root.cAccent.b, 0.10)
                   : card.hovered ? Qt.rgba(root.cText.r, root.cText.g, root.cText.b, 0.07)
                   : root.cFill
            border.width: card.picked ? 2 : 1
            border.color: card.picked ? root.cAccent : root.cLine
        }

        contentItem: ColumnLayout {
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                // the radio mark
                Rectangle {
                    implicitWidth: 18
                    implicitHeight: 18
                    radius: 9
                    color: "transparent"
                    border.width: 2
                    border.color: card.picked ? root.cAccent
                                  : Qt.rgba(root.cText.r, root.cText.g, root.cText.b, 0.35)
                    Rectangle {
                        anchors.centerIn: parent
                        width: 8; height: 8; radius: 4
                        color: root.cAccent
                        visible: card.picked
                    }
                }
                Label {
                    Layout.fillWidth: true
                    text: card.edition.title
                    color: root.cText
                    font.pointSize: root.baseSize * 1.2
                    font.bold: true
                    elide: Text.ElideRight
                }
                Chip { text: card.edition.display }
            }
            Label {
                Layout.fillWidth: true
                Layout.leftMargin: 28
                text: card.edition.tagline
                color: root.cMuted
                font.bold: true
                wrapMode: Text.WordWrap
            }
            Label {
                Layout.fillWidth: true
                Layout.leftMargin: 28
                Layout.topMargin: 2
                text: card.edition.about
                color: root.cText
                wrapMode: Text.WordWrap
            }
            Item { Layout.fillHeight: true }
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 28
                spacing: 10
                Chip {
                    Layout.alignment: Qt.AlignTop
                    text: card.edition.ai ? qsTr("AI tools") : qsTr("No AI tools")
                    tint: card.edition.ai ? root.cAccent : root.cMuted
                }
                Label {
                    Layout.fillWidth: true
                    text: card.edition.best
                    color: root.cMuted
                    font.pointSize: root.baseSize * 0.9
                    wrapMode: Text.WordWrap
                }
            }
        }
        padding: 16
    }

    ColumnLayout {
        anchors.centerIn: parent
        width: Math.min(parent.width - 96, 760)
        spacing: 0

        Label {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: qsTr("Choose your edition")
            color: root.cText
            font.pointSize: root.baseSize * 2
            font.bold: true
        }
        Label {
            Layout.fillWidth: true
            Layout.topMargin: 10
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: qsTr("Each edition is a desktop of its own. Pick one, or install all and switch at login.")
            color: root.cMuted
        }

        GridLayout {
            Layout.fillWidth: true
            Layout.topMargin: 28
            columns: 2
            columnSpacing: 14
            rowSpacing: 14
            uniformCellWidths: true
            uniformCellHeights: true

            Repeater {
                model: root.editions
                Card {
                    required property var modelData
                    edition: modelData
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 150
                }
            }
        }
    }
}
