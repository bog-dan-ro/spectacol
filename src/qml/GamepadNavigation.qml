/* Copyright (c) 2015-2026, BogDan Vatra. SPDX-License-Identifier: GPL-3.0-or-later */

import QtQuick
import QtGamepadLegacy as Legacy

Legacy.GamepadKeyNavigation {
    id: navigation

    property bool textInputActive: DesktopInput.visible
    readonly property bool nativeKeyboardVisible: Qt.platform.os === "android" && Qt.inputMethod.visible
    property bool ready: false
    property bool repeating: false
    property int stickDirection: 0
    function updateStickDirection() {
        if (!ready || !active || !gamepad || Qt.application.state !== Qt.ApplicationActive) {
            stickDirection = 0;
            return;
        }
        const held = stickDirection !== 0;
        const threshold = held ? 0.35 : 0.5;
        const left = Math.max(Math.abs(gamepad.axisLeftX), Math.abs(gamepad.axisLeftY)) >= threshold;
        const x = left ? gamepad.axisLeftX : gamepad.axisRightX;
        const y = left ? gamepad.axisLeftY : gamepad.axisRightY;
        const vertical = stickDirection === upKey || stickDirection === downKey;
        let horizontal;
        if (held && Math.abs(vertical ? y : x) >= threshold)
            horizontal = !vertical;
        else if (Math.max(Math.abs(x), Math.abs(y)) >= 0.5)
            horizontal = Math.abs(x) > Math.abs(y);
        else {
            stickDirection = 0;
            return;
        }
        stickDirection = horizontal ? (x < 0 ? leftKey : rightKey) : (y < 0 ? upKey : downKey);
    }
    Component.onCompleted: ready = true
    onReadyChanged: updateStickDirection()
    onActiveChanged: updateStickDirection()
    onGamepadChanged: updateStickDirection()
    onNativeKeyboardVisibleChanged: {
        if (nativeKeyboardVisible)
            stickRepeat.stop();
    }
    onStickDirectionChanged: {
        stickRepeat.stop();
        repeating = false;
        if (!nativeKeyboardVisible && stickDirection && stickDirection !== Qt.Key_unknown) {
            ZxEmulator.sendNavigationKey(stickDirection);
            stickRepeat.start();
        }
    }
    property Timer stickRepeat: Timer {
        interval: navigation.repeating ? 90 : 400
        onTriggered: {
            if (!navigation.stickDirection)
                return;
            ZxEmulator.sendNavigationKey(navigation.stickDirection);
            navigation.repeating = true;
            restart();
        }
    }
    property Connections stickDevice: Connections {
        target: navigation.gamepad
        function onDeviceIdChanged() {
            navigation.stickRepeat.stop();
            navigation.updateStickDirection();
        }
        function onConnectedChanged() {
            if (!navigation.gamepad.connected)
                navigation.stickRepeat.stop();
        }
        function onAxisLeftXChanged() { navigation.updateStickDirection(); }
        function onAxisLeftYChanged() { navigation.updateStickDirection(); }
        function onAxisRightXChanged() { navigation.updateStickDirection(); }
        function onAxisRightYChanged() { navigation.updateStickDirection(); }
    }
    property Connections applicationState: Connections {
        target: Qt.application
        function onStateChanged() { navigation.updateStickDirection(); }
    }

    // The text keyboard owns X while open; restore the page's shortcut on close.
    property Binding textInputShortcut: Binding {
        target: navigation
        property: "buttonXKey"
        value: Qt.Key_Backspace
        when: navigation.textInputActive
        restoreMode: Binding.RestoreBindingOrValue
    }
    property list<Binding> textInputModifiers: [
        Binding {
            target: navigation
            property: "buttonL1Key"
            value: Qt.Key_unknown
            when: navigation.textInputActive
            restoreMode: Binding.RestoreBindingOrValue
        },
        Binding {
            target: navigation
            property: "buttonR1Key"
            value: Qt.Key_unknown
            when: navigation.textInputActive
            restoreMode: Binding.RestoreBindingOrValue
        },
        Binding {
            target: navigation
            property: "buttonL2Key"
            value: Qt.Key_unknown
            when: navigation.textInputActive
            restoreMode: Binding.RestoreBindingOrValue
        },
        Binding {
            target: navigation
            property: "buttonR2Key"
            value: Qt.Key_unknown
            when: navigation.textInputActive
            restoreMode: Binding.RestoreBindingOrValue
        }
    ]
}
