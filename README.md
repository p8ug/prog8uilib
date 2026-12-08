# Prog8 Text UI library

A text user interface library for retro computers, written in
[Prog8](https://github.com/irmen/prog8).  It draws windows with an optional
title and drop shadow, and has modal widgets that wait for keys and return
a result:

- a menu bar with pull-down menus, and pop-up menus, with hotkeys,
  separators and disabled items;
- one-line input fields that scroll, with STOP putting the text back;
- scrolling lists to choose a string from, with a letter jumping to the
  next string that starts with it;
- a file picker: a list of the files on the disk.

The screen under a menu, list or dialog is saved and put back.

It builds for the C64, C128, Commander X16, MEGA65, PET, VIC-20 (with the
24 KB expansion), Plus/4 and F256.  Drawing is clipped to the screen, and the demo lays itself out for the
size of the screen (22x23 to 80x60).

## Building

It needs the `p8c` compiler and `p8lib`, which reads `p8lib.toml` for each
machine's source directories.

    make              # build the demos for every machine into build/
    make check        # syntax check every machine
    make emu-c64      # build and run the menu demo in an emulator
    make emu-c64 DEMO=windows   # the window demo (emu-cx16, emu-pet32, ...)

## Menus

    uilib.MenuItem[3] build_items = [
        ["&Make", CMD_MAKE, 0],
        [uilib.NULL, 0, 0],                 ; a separator
        ["&Clean", CMD_CLEAN, 0]
    ]
    uilib.Menu[1] menus = [ ["&Build", &&build_items[0], len(build_items), 0] ]
    uilib.Style style = [uilib.NULL, uilib.COLOR_LIGHT_GRAY, uilib.COLOR_RED,
                             uilib.COLOR_DARK_GRAY, uilib.NULL]
    uilib.MenuBar bar = [&&menus[0], len(menus), 0, &&style]

    uilib.menubar_draw(&&bar)
    ubyte command = uilib.menubar_run(&&bar, 0)    ; 0 when nothing was chosen

The character after `&` is the hotkey.  `uilib.getkey()` returns keys as
the `uilib.KEY_` constants on every machine; see `demo/menus.p8`.

## Input fields, lists and files

    str name = "?" * 24
    uilib.InputField field = [&&name, len(name) + 1, col, row, 16, color]
    bool ok = uilib.input_run(&&field)          ; false for STOP

    uword[3] @nosplit names = ["c64", "cx16", "mega65"]
    uilib.ListBox list = [&&names, len(names), "Target", col, row, 16, 6]
    ubyte chosen = uilib.list_run(&&list, &&style, 0)   ; 255 for STOP

    %import uilib_files
    uword file = uilib.file_pick("Open", uilib.NULL, &&style, col, row, 20, 14)

A list's strings are a `uword` array with `@nosplit`.  The file picker is
empty on the F256 for now: its diskio has no directory listing.

## Layout

- `src/uilib.p8`: the portable library, with `src/uilib_menu.p8` (menus),
  `src/uilib_input.p8` (input fields), `src/uilib_list.p8` (lists) and
  `src/uilib_files.p8` (the file picker).
- `src/cbm/`: what the Commodore machines share (PETSCII box characters,
  themes, colours).
- `src/<machine>/uilib_platform.p8`: each machine's own part.
- `demo/windows.p8`, `demo/menus.p8`: the demos.

The menu demo has been run on the C64, C128, Commander X16, MEGA65,
VIC-20, Plus/4 and PET.  The F256 version is only compile tested: the
program does not come up yet, which may be the compiler's limited F256
support.  It draws its boxes with plain ASCII characters, and its colours
and keys are not yet checked.

## Screenshots

Some screenshots from the C64 showing upper / lower case and drop shadows.

![VICE screenshot of text windows with lowercase titles](images/vice-boxes-lower-case.png)

![VICE screenshot of text windows with uppercase titles](images/vice-boxes-upper-case.png)

![VICE screenshot of text windows with drop shadows 1&2](images/vice-shadow1-2.png)

![VICE screenshot of text windows with drop shadows 3&4](images/vice-shadow3-4.png)

![VICE screenshot of text windows with drop shadows 5&6](images/vice-shadow5-6.png)
