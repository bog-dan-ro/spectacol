/*
    Copyright (c) 2015-2026, BogDan Vatra <bogdan@kde.org>

    This program is free software: you can redistribute it and/or modify
    it under the terms of the GNU General Public License as published by
    the Free Software Foundation, either version 3 of the License, or
    (at your option) any later version.

    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
    GNU General Public License for more details.

    You should have received a copy of the GNU General Public License
    along with this program.  If not, see <http://www.gnu.org/licenses/>.
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtGamepadLegacy
import Spectacol

// @scope main.qml

Item {
    id: onScreenKeyboard
    enabled: visible

    // The height needed for the keys and the bottom inset.
    readonly property real keyboardHeight: grid.height + anchors.bottomMargin
    property real bottomOffset: 0
    // Use the parent's system insets, since the keyboard's margins affect its own SafeArea.
    property real bottomInset: 0
    property real horizontalInset: 0
    property bool textInputMode: false
    readonly property bool portrait: Window.window ? Window.window.width < Window.window.height : width < height
    readonly property bool televisionLayout: !textInputMode && Theme.television
    readonly property bool touchLayout: !textInputMode && !televisionLayout && ZxEmulator.touchscreen
    readonly property bool compactTouchLayout: touchLayout && fullLabels && parent !== null
                                               && Math.min(parent.width, parent.height) < 10 * Theme.touchTarget
    readonly property bool wrapKeywords: compactTouchLayout && portrait
    readonly property bool shareExtendedLegendRow: televisionLayout || (touchLayout && !portrait)
    readonly property int landscapeRowHeight: {
        const rowHeight = Math.max(1, Math.floor(height / 10));
        // On narrow touch screens, full legends can use up to half the screen height.
        return compactTouchLayout ? Math.max(rowHeight, Math.min(Theme.touchTarget, Math.floor(height / 8))) : rowHeight;
    }
    readonly property real maxCellWidth: {
        if (compactTouchLayout)
            return width;
        if (touchLayout && !portrait)
            return Math.max(Theme.touchTarget, landscapeRowHeight * 1.4);
        return televisionLayout || portrait || textInputMode || gamepadMode ? width : Screen.pixelDensity * 9;
    }
    signal textKeyPressed(int key, string text)
    readonly property bool cobraMode: !textInputMode && ZxEmulator.settings.currentMachine.startsWith("CoBra")
    readonly property int cobraFlag: 0x20000000
    readonly property int cobraControlKey: Qt.Key_Control | cobraFlag
    readonly property bool nextMode: !textInputMode && ZxEmulator.settings.currentMachine === "ZX Spectrum Next"
    readonly property int nextFlag: 0x10000000
    readonly property bool extendedLayout: !textInputMode && !cobraMode
                                           && ZxEmulator.settings.keyboardLayout === ZxSettings.PlusKeyboard
    // On other machines, the extra keys send 48K key chords.
    readonly property int plusFlag: 0x08000000
    readonly property var plusChords: [
        [Qt.Key_Shift, Qt.Key_1], [Qt.Key_Shift, Qt.Key_2], [Qt.Key_Shift, Qt.Key_3], [Qt.Key_Shift, Qt.Key_4],
        [Qt.Key_Shift, Qt.Key_9], [Qt.Key_Shift, Qt.Key_Control], [Qt.Key_Shift, Qt.Key_Space], [Qt.Key_Shift, Qt.Key_0],
        [Qt.Key_Control, Qt.Key_O], [Qt.Key_Control, Qt.Key_P], [Qt.Key_Shift, Qt.Key_7], [Qt.Key_Control, Qt.Key_N],
        [Qt.Key_Control, Qt.Key_M], [Qt.Key_Shift, Qt.Key_5], [Qt.Key_Shift, Qt.Key_6], [Qt.Key_Shift, Qt.Key_8]]
    // Keywords and symbols on the keys, or only their letters
    readonly property bool fullLabels: !textInputMode && ZxEmulator.settings.keyboardLayout !== ZxSettings.ShortKeyboard
    readonly property int columns: cobraMode ? 12 : extendedLayout ? 14 : 10
    property bool gamepadMode: false
    property bool stickyCSSS: textInputMode || gamepadMode || stickyCSSSButton.checked
    onCobraModeChanged: releasePressedKeys()
    onNextModeChanged: releasePressedKeys()
    onExtendedLayoutChanged: releasePressedKeys()
    onGamepadModeChanged: releasePressedKeys()
    Component.onDestruction: releasePressedKeys()

    KeyboardInput {
        id: input
        sticky: onScreenKeyboard.stickyCSSS
        extraModifier: onScreenKeyboard.cobraControlKey
        onKeyChanged: (key, pressed) => {
            if (onScreenKeyboard.textInputMode) {
                if (pressed && !input.isModifier(key))
                    onScreenKeyboard.typeTextKey(key);
                return;
            }
            if (key & nextFlag)
                ZxEmulator.setNextKeyState(key & ~nextFlag, pressed);
            else if (key & plusFlag)
                ZxEmulator.setVirtualChord(key & ~plusFlag, plusChords[key & ~plusFlag], pressed);
            else if (key & cobraFlag)
                ZxEmulator.setCobraKeyState(key & ~cobraFlag, pressed);
            else if (pressed)
                ZxEmulator.keyPress(key);
            else
                ZxEmulator.keyRelease(key);
        }
    }

    Connections {
        target: ZxEmulator
        function onPausedChanged() {
            if (ZxEmulator.paused)
                onScreenKeyboard.releasePressedKeys();
        }
    }
    Connections {
        target: onScreenKeyboard.Window.window
        function onActiveChanged() {
            const window = onScreenKeyboard.Window.window;
            if (!window || !window.active)
                onScreenKeyboard.releasePressedKeys();
        }
    }

    anchors {
        // As low as the system bars allow
        bottomMargin: bottomInset + (touchLayout || televisionLayout ? Theme.sp(2) : 0)
        leftMargin: horizontalInset + (compactTouchLayout ? Theme.sp(1)
                         : touchLayout || televisionLayout ? Theme.sp(2)
                         : textInputMode || onScreenKeyboard.portrait ? 0 : Screen.pixelDensity * 2)
        rightMargin: onScreenKeyboard.anchors.leftMargin
    }

    function releasePressedKeys(): void {
        input.clear();
    }

    function gamepadKey(owner: string, key: int, pressed: bool): void {
        if (!pressed)
            input.release(owner, false);
        else if (onScreenKeyboard.visible && Qt.application.state === Qt.ApplicationActive
                 && (onScreenKeyboard.textInputMode || !ZxEmulator.paused))
            input.hold(owner, key);
    }

    readonly property var textSymbols: ({
        "1":"!", "2":"@", "3":"#", "4":"$", "5":"%", "6":"&", "7":"'", "8":"(", "9":")", "0":"_",
        "Q":"<=", "W":"<>", "E":">=", "R":"<", "T":">", "Y":"[", "U":"]", "I":"`", "O":";", "P":"\"",
        "A":"~", "S":"|", "D":"\\", "F":"{", "G":"}", "H":"^", "J":"-", "K":"+", "L":"=",
        "Z":":", "X":"\u00a3", "C":"?", "V":"/", "B":"*", "N":",", "M":"."
    })
    function textLabel(key: int): string {
        if (key === Qt.Key_Shift) return qsTr("Caps Shift");
        if (key === Qt.Key_Control) return qsTr("Symbols");
        if (key === Qt.Key_Space) return qsTr("Space");
        if (key === Qt.Key_Enter) return qsTr("Enter");
        const caps = input.heldKeys.includes(Qt.Key_Shift);
        if (caps && key === Qt.Key_0) return "\u232b";
        const letter = String.fromCharCode(key);
        if (input.heldKeys.includes(Qt.Key_Control)) return textSymbols[letter] || letter;
        return caps ? letter : letter.toLowerCase();
    }
    function typeTextKey(key: int): void {
        const caps = input.heldKeys.includes(Qt.Key_Shift);
        if (key === Qt.Key_Enter)
            textKeyPressed(Qt.Key_Return, "");
        else if (key === Qt.Key_Space)
            textKeyPressed(0, " ");
        else if (caps && key === Qt.Key_0)
            textKeyPressed(Qt.Key_Backspace, "");
        else if (caps && key >= Qt.Key_5 && key <= Qt.Key_8) {
            const arrows = [Qt.Key_Left, Qt.Key_Down, Qt.Key_Up, Qt.Key_Right];
            textKeyPressed(arrows[key - Qt.Key_5], "");
        } else
            textKeyPressed(0, textLabel(key));
    }
    function navigateTextInput(key: int, pressed: bool): void {
        if (key === Qt.Key_Return) {
            if (pressed)
                input.press("navigation", grid.model.get(grid.currentIndex).code);
            else
                input.release("navigation", false);
        } else if (pressed) {
            switch (key) {
            case Qt.Key_Left: grid.moveCurrentIndexLeft(); break;
            case Qt.Key_Right: grid.moveCurrentIndexRight(); break;
            case Qt.Key_Up: grid.moveCurrentIndexUp(); break;
            case Qt.Key_Down: grid.moveCurrentIndexDown(); break;
            }
        }
    }

    onVisibleChanged: {
        if (textInputMode) {
            if (!visible) releasePressedKeys();
            return;
        }
        ZxEmulator.processInputEvents = !visible;
        if (visible) {
            grid.currentIndex = columns * 2 + 4;
            grid.forceActiveFocus(Qt.OtherFocusReason);
        } else {
            releasePressedKeys();
        }
    }
    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Escape) {
            event.accepted = true;
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Select) {
            event.accepted = true;
            if (!event.isAutoRepeat && !ZxEmulator.paused)
                input.press("navigation", grid.model.get(grid.currentIndex).code);
        }
    }
    Keys.onReleased: (event) => {
        if (event.key === Qt.Key_Escape) {
            event.accepted = true;
            onScreenKeyboard.visible = false;
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Select) {
            event.accepted = true;
            if (!event.isAutoRepeat)
                input.release("navigation", false);
        }
    }

    Timer {
        // A short CS+SS chord switches the ROM into extended mode. Other
        // owners of a modifier keep it held when these latches expire.
        running: !onScreenKeyboard.textInputMode && input.latchedKeys.indexOf(Qt.Key_Control) >= 0 &&
                 input.latchedKeys.indexOf(Qt.Key_Shift) >= 0
        interval: 200
        onTriggered: {
            input.releaseLatch(Qt.Key_Control);
            input.releaseLatch(Qt.Key_Shift);
        }
    }

    GamepadNavigation {
        id: gamepad
        gamepad: Gamepad {
            deviceId: ZxEmulator.gamepadId
            readonly property bool leftEnter: buttonL2 >= 0.5
            readonly property bool rightEnter: buttonR2 >= 0.5
            onButtonL1Changed: onScreenKeyboard.gamepadKey("gamepad:L1", Qt.Key_Shift, buttonL1)
            onButtonR1Changed: onScreenKeyboard.gamepadKey("gamepad:R1", Qt.Key_Control, buttonR1)
            onLeftEnterChanged: onScreenKeyboard.gamepadKey("gamepad:L2", Qt.Key_Enter, leftEnter)
            onRightEnterChanged: onScreenKeyboard.gamepadKey("gamepad:R2", Qt.Key_Enter, rightEnter)
            onDeviceIdChanged: onScreenKeyboard.releasePressedKeys()
            onConnectedChanged: if (!connected) onScreenKeyboard.releasePressedKeys()
        }
        active: onScreenKeyboard.visible && !onScreenKeyboard.textInputMode
        buttonAKey: Qt.Key_Return
        buttonBKey: Qt.Key_Escape
        buttonXKey: Qt.Key_unknown
        buttonYKey: Qt.Key_unknown
        buttonGuideKey: Qt.Key_unknown
        buttonL1Key: Qt.Key_unknown
        buttonL2Key: Qt.Key_unknown
        buttonL3Key: Qt.Key_unknown
        buttonR1Key: Qt.Key_unknown
        buttonR2Key: Qt.Key_unknown
        buttonR3Key: Qt.Key_unknown
        buttonSelectKey: Qt.Key_unknown
        buttonStartKey: Qt.Key_unknown
    }

    ListModel {
        id: zx48Keyboard
        // numeric row
        ListElement{ code:Qt.Key_1; letter:"1"; keyword:"EDIT"; redsymbol:"!"; extgreen:"BLUE"; extred: "DEF FN"; graphics:""; buttonColor:"blue"}
        ListElement{ code:Qt.Key_2; letter:"2"; keyword:"CAPS LOCK"; redsymbol:"@"; extgreen:"RED"; extred: "FN"; graphics:""; buttonColor:"red"}
        ListElement{ code:Qt.Key_3; letter:"3"; keyword:"TRUE VIDEO"; redsymbol:"#"; extgreen:"MAGENTA"; extred: "LINE"; graphics:""; buttonColor:"magenta"}
        ListElement{ code:Qt.Key_4; letter:"4"; keyword:"INV. VIDEO"; redsymbol:"$"; extgreen:"GREEN"; extred: "OPEN #"; graphics:""; buttonColor:"green"}
        ListElement{ code:Qt.Key_5; letter:"5"; keyword:"\u2190"; redsymbol:"%"; extgreen:"CYAN"; extred: "CLOSE #"; graphics:""; buttonColor:"cyan"}
        ListElement{ code:Qt.Key_6; letter:"6"; keyword:"\u2193"; redsymbol:"&"; extgreen:"YELLOW"; extred: "MOVE"; graphics:""; buttonColor:"yellow"}
        ListElement{ code:Qt.Key_7; letter:"7"; keyword:"\u2191"; redsymbol:"'"; extgreen:"WHITE"; extred: "ERASE"; graphics:""; buttonColor:"white"}
        ListElement{ code:Qt.Key_8; letter:"8"; keyword:"\u2192"; redsymbol:"("; extgreen:""; extred: "POINT"; graphics:""}
        ListElement{ code:Qt.Key_9; letter:"9"; keyword:"GRAPHICS"; redsymbol:")"; extgreen:""; extred: "CAT"; graphics:""}
        ListElement{ code:Qt.Key_0; letter:"0"; keyword:"DELETE"; redsymbol:"_"; extgreen:"BLACK"; extred: "FORMAT"; graphics:""; buttonColor:"black"}

        // q row
        ListElement{ code:Qt.Key_Q; letter:"Q"; keyword:"PLOT"; redsymbol:"<="; extgreen:"SIN"; extred: "ASN"}
        ListElement{ code:Qt.Key_W; letter:"W"; keyword:"DRAW"; redsymbol:"<>"; extgreen:"COS"; extred: "ACS"}
        ListElement{ code:Qt.Key_E; letter:"E"; keyword:"REM"; redsymbol:">="; extgreen:"TAN"; extred: "ATN"}
        ListElement{ code:Qt.Key_R; letter:"R"; keyword:"RUN"; redsymbol:"<"; extgreen:"INT"; extred: "VERIFY"}
        ListElement{ code:Qt.Key_T; letter:"T"; keyword:"RAND"; redsymbol:">"; extgreen:"RND"; extred: "MERGE"}
        ListElement{ code:Qt.Key_Y; letter:"Y"; keyword:"RETURN"; redsymbol:"AND"; extgreen:"STR$"; extred: "["}
        ListElement{ code:Qt.Key_U; letter:"U"; keyword:"IF"; redsymbol:"OR"; extgreen:"CHR$"; extred: "]"}
        ListElement{ code:Qt.Key_I; letter:"I"; keyword:"INPUT"; redsymbol:"AT"; extgreen:"CODE"; extred: "IN"}
        ListElement{ code:Qt.Key_O; letter:"O"; keyword:"POKE"; redsymbol:";"; extgreen:"PEEK"; extred: "OUT"}
        ListElement{ code:Qt.Key_P; letter:"P"; keyword:"PRINT"; redsymbol:"\""; extgreen:"TAB"; extred: "\u00A9"}

        // a row
        ListElement{ code:Qt.Key_A; letter:"A"; keyword:"NEW"; redsymbol:"STOP"; extgreen:"READ"; extred: "~"}
        ListElement{ code:Qt.Key_S; letter:"S"; keyword:"SAVE"; redsymbol:"NOT"; extgreen:"RESTORE"; extred: "|"}
        ListElement{ code:Qt.Key_D; letter:"D"; keyword:"DIM"; redsymbol:"STEP"; extgreen:"DATA"; extred: "\\"}
        ListElement{ code:Qt.Key_F; letter:"F"; keyword:"FOR"; redsymbol:"TO"; extgreen:"SGN"; extred: "{"}
        ListElement{ code:Qt.Key_G; letter:"G"; keyword:"GOTO"; redsymbol:"THEN"; extgreen:"ABS"; extred: "}"}
        ListElement{ code:Qt.Key_H; letter:"H"; keyword:"GOSUB"; redsymbol:"\u2191"; extgreen:"SQR"; extred: "CIRCLE"}
        ListElement{ code:Qt.Key_J; letter:"J"; keyword:"LOAD"; redsymbol:"-"; extgreen:"VAL"; extred: "VAL$"}
        ListElement{ code:Qt.Key_K; letter:"K"; keyword:"LIST"; redsymbol:"+"; extgreen:"LEN"; extred: "SCREEN$"}
        ListElement{ code:Qt.Key_L; letter:"L"; keyword:"LET"; redsymbol:"="; extgreen:"USR"; extred: "ATTR"}
        ListElement{ code:Qt.Key_Enter; letter:"ENTER"}

        // z row
        ListElement{ code:Qt.Key_Shift; letter:"CAPS SHIFT"}
        ListElement{ code:Qt.Key_Z; letter:"Z"; keyword:"COPY"; redsymbol:":"; extgreen:"LN"; extred: "BEEP"}
        ListElement{ code:Qt.Key_X; letter:"X"; keyword:"CLEAR"; redsymbol:"\u00A3"; extgreen:"EXP"; extred: "INK"}
        ListElement{ code:Qt.Key_C; letter:"C"; keyword:"CONT"; redsymbol:"?"; extgreen:"L PRINT"; extred: "PAPER"}
        ListElement{ code:Qt.Key_V; letter:"V"; keyword:"CLS"; redsymbol:"/"; extgreen:"L LIST"; extred: "FLASH"}
        ListElement{ code:Qt.Key_B; letter:"B"; keyword:"BORDER"; redsymbol:"*"; extgreen:"BIN"; extred: "BRIGHT"}
        ListElement{ code:Qt.Key_N; letter:"N"; keyword:"NEXT"; redsymbol:","; extgreen:"INKEY$"; extred: "OVER"}
        ListElement{ code:Qt.Key_M; letter:"M"; keyword:"PAUSE"; redsymbol:"."; extgreen:"PI"; extred: "INVERSE"}
        ListElement{ code:Qt.Key_Control; letter:"SYMBOL SHIFT"; buttonColor:"red"}
        ListElement{ code:Qt.Key_Space; letter:"BREAK SPACE"}
    }

    ListModel { id: cobraKeyboard }
    ListModel { id: nextKeyboard }
    ListModel { id: plusKeyboard }

    Component.onCompleted: {
        if (textInputMode) {
            grid.currentIndex = 24;
            return;
        }
        const extraCodes = [Qt.Key_F1, Qt.Key_F2, Qt.Key_F3, Qt.Key_F4,
                            Qt.Key_Escape, Qt.Key_Enter, Qt.Key_Control, Qt.Key_ScrollLock];
        const extraLabels = ["F1", "F2", "F3", "F4", "ESC", "LINE FEED", "CTRL", "NO SCROLL"];
        const nextCodes = [14,9,11,12, 10,8,13,15, 7,6,3,5, 4,1,2,0];
        const nextLabels = ["EDIT","CAPS LOCK","TRUE VIDEO","INV VIDEO", "GRAPH","EXTEND","BREAK","DELETE",
                            ";", "\"", "\u2191", ",", ".", "\u2190", "\u2193", "\u2192"];
        for (let row = 0; row < 4; ++row) {
            for (let column = 0; column < 10; ++column) {
                const original = zx48Keyboard.get(row * 10 + column);
                nextKeyboard.append({code: original.code, letter: original.letter,
                    keyword: original.keyword || "", redsymbol: original.redsymbol || "",
                    extgreen: original.extgreen || "", extred: original.extred || "",
                    buttonColor: original.buttonColor || ""});
                plusKeyboard.append({code: original.code, letter: original.letter,
                    keyword: original.keyword || "", redsymbol: original.redsymbol || "",
                    extgreen: original.extgreen || "", extred: original.extred || "",
                    buttonColor: original.buttonColor || ""});
                cobraKeyboard.append({code: original.code, letter: original.letter,
                    keyword: original.keyword || "", redsymbol: original.redsymbol || "",
                    extgreen: original.extgreen || "", extred: original.extred || "",
                    buttonColor: original.buttonColor || ""});
            }
            for (let column = 0; column < 4; ++column) {
                const extra = row * 4 + column;
                nextKeyboard.append({code: nextCodes[extra] | nextFlag, letter: nextLabels[extra],
                    keyword: "", redsymbol: "", extgreen: "", extred: "", buttonColor: ""});
                plusKeyboard.append({code: extra | plusFlag, letter: nextLabels[extra],
                    keyword: "", redsymbol: "", extgreen: "", extred: "", buttonColor: ""});
            }
            for (let column = 0; column < 2; ++column) {
                const extra = row * 2 + column;
                cobraKeyboard.append({code: extraCodes[extra] | cobraFlag, letter: extraLabels[extra],
                    keyword: "", redsymbol: "", extgreen: "", extred: "", buttonColor: ""});
            }
        }
    }

    component KeyLegend: Text {
        property real fontHeight: height
        color: Theme.text
        font.weight: Font.DemiBold
        font.pixelSize: Math.max(1, Math.min(Theme.body, Math.floor(fontHeight * 0.9)))
        fontSizeMode: Text.Fit
        minimumPixelSize: 1
        textFormat: Text.PlainText
        verticalAlignment: Text.AlignVCenter
    }

    SequentialAnimation {
        id: selectionBlink
        loops: Animation.Infinite
        NumberAnimation {
            target: grid
            property: "selectionOpacity"
            from: 1
            to: 0
            duration: 500
        }
        NumberAnimation {
            target: grid
            property: "selectionOpacity"
            from: 0
            to: 1
            duration: 500
        }
    }

    SequentialAnimation {
        id: selectionBlinkColor
        loops: Animation.Infinite
        ColorAnimation {
            target: grid
            property: "selectionColor"
            from: "blue"
            to: "yellow"
            duration: 500
        }
        ColorAnimation {
            target: grid
            property: "selectionColor"
            from: "yellow"
            to: "red"
            duration: 500
        }
        ColorAnimation {
            target: grid
            property: "selectionColor"
            from: "red"
            to: "blue"
            duration: 500
        }
    }

    GridView {
        id: grid
        property real selectionOpacity: 1
        property color selectionColor: Qt.blue
        readonly property int blinkingTvIndex: !onScreenKeyboard.touchLayout && onScreenKeyboard.visible
                                               && onScreenKeyboard.gamepadMode && !Theme.reduceMotion ? currentIndex : -1
        onBlinkingTvIndexChanged: {
            if (blinkingTvIndex >= 0) {
                selectionBlink.restart();
                selectionBlinkColor.restart();
            } else {
                selectionBlink.stop();
                selectionBlinkColor.stop()
                selectionOpacity = 1;
            }
        }
        focus: onScreenKeyboard.visible && !onScreenKeyboard.textInputMode
        anchors {
            horizontalCenter: parent.horizontalCenter
            bottom: parent.bottom
            bottomMargin: onScreenKeyboard.bottomOffset
        }
        cellWidth: Math.max(1, Math.floor(Math.min(onScreenKeyboard.width / onScreenKeyboard.columns,
                                                   onScreenKeyboard.maxCellWidth)))
        cellHeight: {
            if (onScreenKeyboard.televisionLayout || (onScreenKeyboard.touchLayout && !onScreenKeyboard.portrait))
                return Math.min(cellWidth, onScreenKeyboard.landscapeRowHeight);
            if (!onScreenKeyboard.touchLayout)
                return cellWidth;
            // Narrow portrait keys need space for two lines of keywords.
            const targetHeight = Theme.touchTarget + (onScreenKeyboard.wrapKeywords ? Theme.sp(5) : 0);
            return Math.max(cellWidth, Math.min(targetHeight, Math.floor(onScreenKeyboard.height / 6)));
        }
        width: cellWidth * onScreenKeyboard.columns
        height: cellHeight * 4
        model: cobraMode ? cobraKeyboard : extendedLayout ? (nextMode ? nextKeyboard : plusKeyboard) : zx48Keyboard
        currentIndex: onScreenKeyboard.columns * 2 + 4
        onCurrentIndexChanged: input.release("navigation", false)
        onActiveFocusChanged: if (!activeFocus) input.release("navigation", true)
        interactive: false
        keyNavigationEnabled: gamepadMode

        // One area owns the whole keyboard, so every point has a stable ID.
        // Sliding off a key keeps its original hold until release/cancellation.
        MultiPointTouchArea {
            anchors.fill: parent
            minimumTouchPoints: 1
            maximumTouchPoints: 10
            z: 2
            onPressed: (points) => {
                if (ZxEmulator.paused && !onScreenKeyboard.textInputMode)
                    return;
                for (const point of points) {
                    // indexAt takes content coordinates; the view's origin can
                    // shift when the layout changes size or machine.
                    const index = grid.indexAt(point.x + grid.contentX, point.y + grid.contentY);
                    const item = grid.itemAtIndex(index);
                    if (item && item.contains(item.mapFromItem(grid, point.x, point.y)))
                        input.press("touch:" + point.pointId, grid.model.get(index).code);
                }
            }
            onReleased: (points) => {
                for (const point of points)
                    input.release("touch:" + point.pointId, false);
            }
            onCanceled: (points) => {
                for (const point of points)
                    input.release("touch:" + point.pointId, true);
            }
        }

        delegate: Item {
            id: keyTile
            required property int code
            required property string letter
            required property string keyword
            required property string redsymbol
            required property string extgreen
            required property string extred
            required property string buttonColor
            readonly property bool detailed: onScreenKeyboard.fullLabels && keyword.length > 0
            readonly property bool held: input.heldKeys.includes(code)
            readonly property bool selected: onScreenKeyboard.gamepadMode && GridView.isCurrentItem

            width: grid.cellWidth
            height: grid.cellHeight

            Rectangle {
                id: keyFace
                anchors.fill: keyTile
                anchors.margins: onScreenKeyboard.compactTouchLayout ? 0 : Math.min(Theme.sp(0.5), keyTile.width / 8, keyTile.height / 8)
                radius: onScreenKeyboard.compactTouchLayout ? 0 : Math.min(Theme.radiusSmall, width / 4, height / 4)
                color: keyTile.held ? Qt.tint(Theme.raised, Theme.accentFill) : Theme.raised
                border.width: keyTile.held || keyTile.selected ? Theme.focusLine : Theme.line
                border.color: keyTile.held || keyTile.selected ? grid.selectionColor : Theme.outline

                Item {
                    id: legends
                    anchors.fill: keyFace
                    anchors.margins: Math.min(Theme.sp(onScreenKeyboard.compactTouchLayout ? 0.5 : 1), keyFace.width / 8, keyFace.height / 8)
                    anchors.topMargin: onScreenKeyboard.touchLayout || onScreenKeyboard.televisionLayout ? Theme.line : anchors.margins
                    anchors.bottomMargin: anchors.topMargin
                    readonly property real secondaryHeight: {
                        if (onScreenKeyboard.shareExtendedLegendRow)
                            return Math.floor(height * 0.3);
                        const fraction = onScreenKeyboard.touchLayout && !onScreenKeyboard.compactTouchLayout ? 0.22 : 0.2;
                        return Math.floor(height * fraction);
                    }
                    readonly property real keywordHeight: onScreenKeyboard.wrapKeywords ? 2 * secondaryHeight : secondaryHeight
                    readonly property real primaryHeight: height - keywordHeight
                        - (onScreenKeyboard.shareExtendedLegendRow ? secondaryHeight : 2 * secondaryHeight)

                    KeyLegend {
                        id: inkLegend
                        visible: keyTile.detailed && text.length > 0
                        width: onScreenKeyboard.shareExtendedLegendRow && keyTile.extred.length ? Math.floor(legends.width * 0.55) : legends.width
                        height: legends.secondaryHeight
                        color: Theme.keyboardInk[keyTile.buttonColor] || Theme.success
                        text: keyTile.extgreen
                    }
                    KeyLegend {
                        id: primaryLegend
                        y: keyTile.detailed ? legends.secondaryHeight : 0
                        width: keyTile.detailed && keyTile.redsymbol.length ? Math.floor(legends.width * 0.4) : legends.width
                        height: keyTile.detailed ? legends.primaryHeight : legends.height - shortcutLegend.height
                        horizontalAlignment: keyTile.detailed ? Text.AlignLeft : Text.AlignHCenter
                        font.weight: Font.Bold
                        font.pixelSize: Math.max(1, Math.min(Theme.display, Math.floor(height * 0.85)))
                        wrapMode: keyTile.detailed ? Text.NoWrap : Text.WordWrap
                        color: !onScreenKeyboard.textInputMode && keyTile.code === Qt.Key_Control ? Theme.danger : Theme.text
                        text: onScreenKeyboard.textInputMode ? onScreenKeyboard.textLabel(keyTile.code) : keyTile.letter
                    }
                    KeyLegend {
                        visible: keyTile.detailed && text.length > 0
                        y: primaryLegend.y
                        x: primaryLegend.width
                        width: legends.width - x
                        height: legends.primaryHeight
                        horizontalAlignment: Text.AlignRight
                        color: Theme.danger
                        text: keyTile.redsymbol
                    }
                    KeyLegend {
                        visible: keyTile.detailed
                        y: primaryLegend.y + legends.primaryHeight
                        width: legends.width
                        height: legends.keywordHeight
                        fontHeight: legends.secondaryHeight
                        horizontalAlignment: Text.AlignRight
                        wrapMode: onScreenKeyboard.wrapKeywords ? Text.WordWrap : Text.NoWrap
                        maximumLineCount: 2
                        text: keyTile.keyword
                    }
                    KeyLegend {
                        visible: keyTile.detailed && text.length > 0
                        y: onScreenKeyboard.shareExtendedLegendRow ? 0 : legends.height - height
                        x: onScreenKeyboard.shareExtendedLegendRow && inkLegend.visible ? Math.min(legends.width, inkLegend.width + Theme.sp(0.5)) : 0
                        width: legends.width - x
                        height: legends.secondaryHeight
                        horizontalAlignment: onScreenKeyboard.shareExtendedLegendRow ? Text.AlignRight : Text.AlignLeft
                        color: Theme.danger
                        text: keyTile.extred
                    }
                    KeyLegend {
                        id: shortcutLegend
                        visible: onScreenKeyboard.gamepadMode && Theme.gamepadHints && text.length > 0
                        anchors.bottom: legends.bottom
                        width: legends.width
                        height: visible ? legends.secondaryHeight : 0
                        horizontalAlignment: Text.AlignRight
                        color: Theme.textMuted
                        text: keyTile.code === Qt.Key_Shift ? "L1" : keyTile.code === Qt.Key_Control ? "R1"
                            : keyTile.code === Qt.Key_Enter ? "L2/R2" : ""
                    }
                }
            }

            Rectangle {
                // Add the extra stroke outside the key so the legends stay clear.
                visible: keyTile.selected && !onScreenKeyboard.touchLayout
                opacity: visible ? grid.selectionOpacity : 1
                anchors.fill: keyFace
                anchors.margins: -Theme.focusLine
                radius: keyFace.radius + Theme.focusLine
                color: "transparent"
                border.width: 3 * Theme.focusLine
                border.color: grid.selectionColor
            }
        }
    }
}
