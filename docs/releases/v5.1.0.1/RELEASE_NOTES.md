# Spectacol 5.1

Spectacol 5.1 brings the ZX Spectrum Next, the Romanian HC-2000 and CoBra, and a
redesigned Qt 6 interface to Spectacol. The emulator now runs on ZxKit, with
real-time tape loading, floppy disk emulation, and support for the Next's Z80N
instructions. Thanks to everyone who tested the betas and release candidates and
reported what broke. [ZxKit](https://github.com/bog-dan-ro/ZxKit)

I moved on from Fuse with a heavy heart. It powered Spectacol for years, and I
want to thank everyone who built and maintained such a wonderful emulator. I
needed a core that could support the ZX Spectrum Next and Romanian clones like
the HC-2000 and CoBra. Keeping my patches rebased as Fuse evolved was taking more
and more time, and I found its build system difficult to work with, especially
on Android.

## From Sinclair BASIC to NextZXOS

- Run the classic Sinclair models from the 16K through the +3e, alongside
  Pentagon, Scorpion and Timex machines. You can set custom ROMs per machine.
- Boot the ZX Spectrum Next into NextZXOS. Spectacol downloads the official
  distribution and sets up the SD card image. Use **Media → SD card** to copy
  files onto the card or update the distribution. NEX programs that stream data
  after launch can keep their files open through SZX snapshots and rewind.
- Boot CP/M on the HC-2000 and CoBra. The CoBra has an 80-column display and
  supports disk-based CP/M on the 80 KB model.

<a href="https://raw.githubusercontent.com/bog-dan-ro/spectacol/refs/tags/v5.0.1.3/docs/releases/v5.0.0.1/next-nextzxos.png"><img src="https://raw.githubusercontent.com/bog-dan-ro/spectacol/refs/tags/v5.0.1.3/docs/releases/v5.0.0.1/next-nextzxos.png" width="720" alt="NextZXOS running in Spectacol"></a>

## Games, files and peripherals

- Browse your collection by cover, grid or list in the **File Browser**. Search
  ZXInfo or the Internet Archive from **Spectacol → Search online**, then pick a
  file to play. Downloads stay on your device for offline play.
- Open tapes, disks, Microdrive cartridges and the Next SD card like folders in
  the twin-panel **File Manager**. Copy files between images, inspect Spectrum
  screens and disassembly, or edit BASIC and text with a physical keyboard.
  [File Manager guide](https://github.com/bog-dan-ro/spectacol/blob/master/docs/file-manager.md)
- Mount an `.mdr` cartridge on a compatible Spectrum and type `CAT 1` in 48 BASIC
  to list its contents. Connect the ZX Printer to print a BASIC listing or copy
  the screen, then export the paper as PDF, PNG, PBM or text. Recognized text in
  PDFs is searchable. [Microdrive and printer guide](https://github.com/bog-dan-ro/spectacol#zx-microdrive)
- Spectacol saves changes to mounted floppy disks when you pause, switch
  machines, eject or replace a disk, or quit. If the original is read-only or
  inside an archive, Spectacol saves a recovery `.dsk` in **Saves**. Modified
  tapes prompt you to save before you eject or replace them.
- New settings use **Turbo** under **Options → General → Loader acceleration**.
  ZxKit v0.5 also fixes instant loading for some tapes with an extra byte after
  the checksum. [ZxKit v0.5](https://github.com/bog-dan-ro/ZxKit/releases/tag/v0.5)

## Playing and debugging

- Use touch, a gamepad, a TV remote, or a keyboard and mouse. The full 48K
  on-screen keyboard makes room for the game on phones and tablets. With sticky
  shifts enabled, you can enter **Caps Shift** and **Symbol Shift** combinations
  with one finger. On Android TV, open it from **Spectacol → On-screen keyboard**.
- Map controller buttons to Spectrum keys or emulator actions, and assign
  profiles per game. With the default mapping, press the right stick (**R3**) to
  open **Joystick Type**. **Quick load snapshot** is in the **Spectacol** menu
  and can be assigned in **Controller mapping**.
  [Controller profiles guide](https://github.com/bog-dan-ro/spectacol/blob/master/docs/controller-profiles.md)
- Debug with breakpoints, watchpoints, bank-aware stepping and physical memory
  editing. Inspect the Next's registers and memory mapping, or load sjasmplus
  symbols to see labels and source lines in the disassembly.
  [Debugger guide](https://github.com/bog-dan-ro/spectacol/blob/master/docs/debugger.md)

<a href="https://raw.githubusercontent.com/bog-dan-ro/spectacol/refs/tags/v5.0.1.3/docs/releases/v5.0.1.3/android-phone-keyboard.png"><img src="https://raw.githubusercontent.com/bog-dan-ro/spectacol/refs/tags/v5.0.1.3/docs/releases/v5.0.1.3/android-phone-keyboard.png" width="340" alt="Full 48K on-screen keyboard on an Android phone in portrait mode"></a>

<a href="https://raw.githubusercontent.com/bog-dan-ro/spectacol/refs/tags/v5.0.1.3/docs/releases/v5.0.1.3/android-tablet-keyboard.png"><img src="https://raw.githubusercontent.com/bog-dan-ro/spectacol/refs/tags/v5.0.1.3/docs/releases/v5.0.1.3/android-tablet-keyboard.png" width="720" alt="Full 48K on-screen keyboard on an Android tablet in landscape mode"></a>

## Changes since 5.0 RC3

- On Android phones and tablets, **Options → Screen → Use full display** lets
  the game image extend into display cutouts and system bar areas in full-screen
  mode. Menus and touch controls stay inside the safe area.
- The File Browser restores the last selected entry when reopened and keeps a
  file selected after you rename it.

## Upgrading from Spectacol 3

If Spectacol detects your old folder, **Files from Spectacol 3** offers to copy
your games, snapshots and recordings into the new app folder. Your originals
stay where they are. On Android TV devices without a folder picker, the import
can copy only the files Android grants it permission to read.

Spectacol follows your system language by default. To choose English or Romanian,
go to **Options → General → Language**, then restart the app.

## Builds and feedback

The build guide covers Android, the Linux AppImage and portable Windows builds.
[Build and packaging instructions](https://github.com/bog-dan-ro/spectacol/blob/master/BUILD.md) · [Spectacol 5.0 RC3 notes](https://github.com/bog-dan-ro/spectacol/releases/tag/v5.0.1.3)

If you find a regression, include your device, emulated machine and media format.
[Report an issue](https://github.com/bog-dan-ro/spectacol/issues)

Spectacol and ZxKit use AI assistance under the maintainer's direction.
[Project README](https://github.com/bog-dan-ro/spectacol#readme)
