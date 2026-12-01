/* Copyright (c) 2015-2026, BogDan Vatra. SPDX-License-Identifier: GPL-3.0-or-later */

package eu.licentia.games.spectacol;

import android.view.InputDevice;
import android.view.KeyEvent;
import android.view.MotionEvent;

import androidx.core.view.ViewCompat;
import androidx.core.view.WindowInsetsCompat;

import org.qtproject.qt.android.bindings.QtActivity;

public class SpectacolActivity extends QtActivity
{
    @Override
    public boolean dispatchKeyEvent(KeyEvent event)
    {
        // Unhandled gamepad buttons can fall back to Android's D-pad and Back keys.
        if (isControllerKey(event) && isKeyboardVisible())
            return false;
        return super.dispatchKeyEvent(event);
    }

    @Override
    public boolean dispatchGenericMotionEvent(MotionEvent event)
    {
        // Android likewise turns unhandled stick and hat motion into D-pad keys.
        if (event.isFromSource(InputDevice.SOURCE_JOYSTICK) && isKeyboardVisible())
            return false;
        return super.dispatchGenericMotionEvent(event);
    }

    private boolean isKeyboardVisible()
    {
        WindowInsetsCompat insets = ViewCompat.getRootWindowInsets(getWindow().getDecorView());
        return insets != null && insets.isVisible(WindowInsetsCompat.Type.ime());
    }

    private static boolean isControllerKey(KeyEvent event)
    {
        if (event.isFromSource(InputDevice.SOURCE_GAMEPAD)
                || event.isFromSource(InputDevice.SOURCE_JOYSTICK))
            return true;

        // A controller can report its D-pad keys with a separate input source.
        InputDevice device = event.getDevice();
        return device != null && device.supportsSource(InputDevice.SOURCE_GAMEPAD)
                && event.isFromSource(InputDevice.SOURCE_DPAD);
    }
}
