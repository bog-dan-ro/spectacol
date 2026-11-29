# Spectacol 5.0 RC1

Spectacol 5.0.1.1 fixes duplicate gamepad directions on Android, adds a Romanian
interface, and improves compatibility with ZX Spectrum Next software.

![R-Type running on the ZX Spectrum Next in Spectacol](next-r-type.png)

*R-Type* for the ZX Spectrum Next is LoccyDaBorg’s port of the PC Engine version.
[Port announcement](https://www.reddit.com/r/zxspectrum/comments/1y67iq9/rtype_for_the_spectrum_next_pc_engine_port/)

## Android gamepads and file imports

- Android gamepad navigation no longer receives an extra D-pad event from
  joystick motion. The D-pad and analog stick are handled independently, so
  each D-pad press moves the menu selection by one row.
- Android TV devices without a working folder picker can copy games and
  snapshots directly from the old Spectacol 3 folder when Android grants read
  access. The import screen reports access problems and stays navigable with the
  TV remote.
- Enter and remote OK activate focused buttons consistently across dialogs and
  pages such as the debugger and file manager.

## Language, keyboard and files

- The interface follows the system language by default. Choose **Options →
  General → Language** to select English or Romanian, then restart Spectacol.
- Physical keyboards now type Spectrum punctuation such as brackets and braces
  using the appropriate Spectrum key combinations.
- The desktop File Browser restores keyboard focus when it opens. Downloads
  from online catalogues keep readable filenames without catalogue IDs and hashes.
- Linux desktop integration registers **Open With** for TAP, TZX and PZX tapes,
  SNA, SZX, ZX-STATE and Z80 snapshots, RZX recordings, and Spectrum Next NEX
  programs. AppImage users need an integration tool that registers MIME packages.
  [Linux packaging instructions](../../../BUILD.md#appimage)

![Spectacol’s General options in Romanian with Română selected](romanian-language.png)

![The Spectacol File Browser with a game selected](file-browser.png)

## ZxKit v0.4

- **ZX Spectrum Next** programs can keep a NEX file open for streaming data
  after launch, including through SZX snapshots and rewind. Copper timing,
  TurboSound routing and levels, and CTC timer interrupts improve graphics and
  PCM audio compatibility. The Multiface NMI button requires a Multiface ROM.
- **CoBra** floppy games load correctly through DEVIL on the 64K and 80K models.
  The 80K model also fixes the handoff from CP/M to Spectrum mode for games.
- **Z80 snapshots** with invalid frame timing can now be loaded.
- **zx-mcp**, ZxKit’s development server, adds screen text recognition, input
  timed to emulator frames, RZX playback controls, media and printer operations,
  and inspection of Next hardware and UART activity.

[ZxKit changes from v0.3 to v0.4](https://github.com/bog-dan-ro/ZxKit/compare/v0.3...v0.4)

## Builds and feedback

Source builds now require Qt LinguistTools on the build host to compile the
embedded translations. The Linux AppImage build is documented in the packaging
guide. The Flatpak build recipe was removed.
[Build and packaging instructions](../../../BUILD.md)

If you report a regression, include your device, emulated machine and media
format. [Report an issue](https://github.com/bog-dan-ro/spectacol/issues)

## AI disclosure

Spectacol and ZxKit use AI assistance under the maintainer’s direction.
[Project README](../../../README.md)
