# Spectacol 5.0 RC2

Spectacol 5.0.1.2 saves changes made inside emulated floppy disks, reduces File
Browser scrolling lag, and fixes gamepad input in the Android TV on-screen
keyboard.

## Floppy disk saves

- Spectacol saves changes when you pause emulation, switch machines, eject or
  replace a floppy, or quit.
- Spectacol updates the original disk image when it can do so safely. For a
  read-only or archived image, it writes a recovery `.dsk` to **Saves** and shows
  the path.

## File Browser

- The File Browser remembers your selection when you close it and keeps those
  settings writes out of scrolling. [Scrolling lag report](https://github.com/bog-dan-ro/spectacol/issues/159)
- The **Covers** view shows reflections on touchscreens.

## Android TV and online search

- Focus a text field and press **A** on your gamepad or **OK** on your TV remote
  to open the Android keyboard. Use the D-pad or stick to move between keys.
- Online search loads the next page when you reach the end of the results.
  Wide screens can fit more covers per row.

![The Android TV keyboard open over Spectacol's search field, with gamepad hints visible](android-tv-keyboard.png)

![Four columns of online search results on Android TV after the next page loads](online-search-results.png)

## Builds and feedback

Android source builds fetch OpenSSL during CMake configuration.
[Build and packaging instructions](../../../BUILD.md)

If you find a regression, include your device, emulated machine and media format.
[Report an issue](https://github.com/bog-dan-ro/spectacol/issues)

Spectacol and ZxKit use AI assistance under the maintainer’s direction.
[Project README](../../../README.md)
