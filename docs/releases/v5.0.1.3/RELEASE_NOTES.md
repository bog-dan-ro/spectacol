# Spectacol 5.0 RC3

Spectacol 5.0 RC3 (build `5.0.1.3`) updates the on-screen Spectrum keyboard
on phones, tablets and Android TV. Thanks to everyone who tried the earlier
builds.

## On-screen Spectrum keyboard

The full 48K keyboard adapts to phones and tablets. Long key legends wrap on narrow
portrait screens, and the Spectrum display makes room for the keys by default.
You can still enable **Overlapped Virtual Keyboard** in **Options -> Peripherals**.

Enable sticky shifts from the touch toolbar or **Options -> Peripherals**. Tap
**Caps Shift** or **Symbol Shift**, then tap another key to enter the combination
with one finger.

<a href="android-phone-keyboard.png"><img src="android-phone-keyboard.png" width="360" alt="The full 48K keyboard and a Sinclair BASIC demo in Spectacol on an Android phone emulator in portrait"></a>

<a href="android-tablet-keyboard.png"><img src="android-tablet-keyboard.png" width="880" alt="The full 48K keyboard and the same Sinclair BASIC demo in Spectacol on an Android tablet emulator in landscape"></a>

## Changes since RC2

- On Android TV, open the Spectrum keyboard from **Spectacol -> On-screen
  keyboard**. The selected key has a more visible highlight, and pressing a
  gamepad button makes that controller active. Linux menu navigation is more
  consistent when using an analog stick.
- Press the right stick (**R3**) to open **Joystick Type** with the default
  gamepad mapping. **Quick load snapshot** is still available from the
  **Spectacol** menu and can be assigned to a button in **Controller mapping**.
  The default **R2** quick-load shortcut has been removed.
- New settings default to **Turbo** under **Options -> General -> Loader
  acceleration**. ZxKit v0.5 also fixes instant loading for some tapes with an
  extra byte after the checksum. [ZxKit v0.5](https://github.com/bog-dan-ro/ZxKit/releases/tag/v0.5)
- Audio playback retries after an I/O failure. The Romanian translation has
  been updated.

## Builds and feedback

[Build and packaging instructions](../../../BUILD.md) | [Spectacol 5.0 RC2 notes](https://github.com/bog-dan-ro/spectacol/releases/tag/v5.0.1.2)

If you report a regression, include your device, emulated machine and media
format. [Report an issue](https://github.com/bog-dan-ro/spectacol/issues)

Spectacol and ZxKit use AI assistance under the maintainer's direction.
[Project README](../../../README.md)
