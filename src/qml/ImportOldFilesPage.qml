/*
    Copyright (c) 2015-2026, BogDan Vatra <bogdan@kde.org>

    This program is free software: you can redistribute it and/or modify
    it under the terms of the GNU General Public License as published by
    the Free Software Foundation, either version 3 of the License, or
    (at your option) any later version.

    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
    GNU General Public License for more details.

    You should have received a copy of the GNU General Public License
    along with this program. If not, see <http://www.gnu.org/licenses/>.
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtGamepadLegacy
import Spectacol

// @scope main.qml
Sheet {
    id: page
    readonly property var storage: ZxEmulator.deviceStorage
    readonly property bool finished: !storage.importing && storage.importFinished
    readonly property bool useFolderPicker: storage.available
    crumb: qsTr("Options")
    title: qsTr("Files from Spectacol 3")
    hints: storage.importing || finished ? [
        { pad: "B", key: "Esc", text: qsTr("Close"), action: () => mainScreen.closePage() }
    ] : [
        { pad: "A", key: "Enter", text: useFolderPicker ? qsTr("Choose") : qsTr("Copy") },
        { pad: "B", key: "Esc", text: qsTr("Later"), action: () => page.later() }
    ]
    function later() {
        storage.postponeLegacyImport(false);
        mainScreen.closePage();
    }
    GamepadNavigation {
        gamepad: Gamepad { deviceId: ZxEmulator.gamepadId }
        buttonAKey: Qt.Key_Return
        buttonBKey: Qt.Key_Escape
    }
    Flickable {
        id: scroller
        anchors.fill: parent
        contentHeight: column.implicitHeight + 2 * column.y
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollIndicator.vertical: ScrollIndicator {}

        function ensureVisible(item: Item) {
            const y = item.mapToItem(scroller.contentItem, 0, 0).y;
            if (y < contentY)
                contentY = y;
            else if (y + item.height > contentY + height)
                contentY = Math.min(contentHeight - height, y + item.height - height);
        }

        component ImportButton: DialogButton {
            id: button
            Layout.fillWidth: true
            onActiveFocusChanged: if (activeFocus) scroller.ensureVisible(button)
        }

        ColumnLayout {
            id: column
            x: Theme.sp(Theme.touchScreenUi ? 3 : 6)
            y: x
            width: scroller.width - 2 * x
            spacing: Theme.sp(Theme.touchScreenUi ? 3 : 5)
            Text {
                Layout.fillWidth: true
                text: qsTr("Spectacol 3 kept your games, snapshots and recordings in “%1”.").arg(page.storage.legacyFolder)
                wrapMode: Text.Wrap
                font.pixelSize: Theme.body
                color: Theme.text
                Accessible.role: Accessible.StaticText
                Accessible.name: text
            }
            Text {
                Layout.fillWidth: true
                visible: !page.storage.importing && !page.finished
                text: page.useFolderPicker
                      ? qsTr("Choose the folder, then “Use this folder” and “Allow”. Spectacol copies its files into its own folder and leaves the originals where they are.")
                      : Qt.platform.os === "android"
                      ? qsTr("This device has no system folder picker. Spectacol can copy only the files Android already lets it read.")
                      : qsTr("Spectacol copies the files into its own folder and leaves the originals where they are.")
                wrapMode: Text.Wrap
                font.pixelSize: Theme.body
                color: Theme.textMuted
                Accessible.role: Accessible.StaticText
                Accessible.name: text
            }
            Text {
                objectName: "importStatus"
                Layout.fillWidth: true
                visible: text !== ""
                text: page.storage.importing ? qsTr("Copying… %n file(s) so far", "", page.storage.importedFiles)
                                             : page.storage.importSummary
                wrapMode: Text.Wrap
                font.pixelSize: Theme.body
                font.weight: Font.DemiBold
                color: page.storage.importing || page.finished ? Theme.accent : Theme.danger
                Accessible.role: Accessible.StaticText
                Accessible.name: text
            }
            ImportButton {
                id: chooseButton
                objectName: "importChoose"
                visible: !page.finished
                enabled: !page.storage.importing
                focus: !page.finished
                text: page.useFolderPicker ? qsTr("Choose the old folder") : qsTr("Copy from the old folder")
                onClicked: page.storage.importLegacyFolder()
                onEnabledChanged: if (enabled && visible) forceActiveFocus()
                KeyNavigation.down: laterButton
            }
            ImportButton {
                id: laterButton
                visible: !page.storage.importing && !page.finished
                text: qsTr("Ask me later")
                onClicked: page.later()
                KeyNavigation.up: chooseButton
                KeyNavigation.down: neverButton
            }
            ImportButton {
                id: neverButton
                visible: !page.storage.importing && !page.finished
                text: qsTr("Don't ask again")
                onClicked: {
                    page.storage.postponeLegacyImport(true);
                    pageLoader.source = "";
                }
                KeyNavigation.up: laterButton
            }
            ImportButton {
                id: doneButton
                visible: page.finished
                text: qsTr("Done")
                onClicked: pageLoader.source = ""
                focus: page.finished
                onVisibleChanged: if (visible) forceActiveFocus()
            }
        }
    }
}
