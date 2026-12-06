/* Copyright (c) 2015-2026, BogDan Vatra. SPDX-License-Identifier: GPL-3.0-or-later */

pragma Singleton
import QtQuick

// The emulator's stand-in for GamepadNavigation: it records the keys the sticks send.
QtObject {
    property list<int> navigationKeys
    function sendNavigationKey(key: int) {
        navigationKeys.push(key);
    }
}
