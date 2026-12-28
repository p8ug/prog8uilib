# AGENTS

## Setup check

Before any Prog8 work, check that `.prog8-reference/VERSION` exists.  If it
does not, the reference files have not been downloaded yet: stop and ask
the user to run `python3 setup.py` (or `py setup.py` on Windows) from the
repository root, or offer to run it yourself.  Do not continue without
the reference files.

There is a new compiler, p8p8, to use via the program `p8c` in the path.
Its library is in ~/.local/lib/p8p8.

## Agent skills

The author of the Prog8 compiler has created agent skill files for writing
software with Prog8 and 6502 assembler.

Note that any file references in the skills files below are relative
to the `.prog8-reference` directory.

Read `.prog8-reference/.agents/skills/prog8-coder/SKILL.md` when writing or
reviewing Prog8 code (skip this if your tool already loaded it as a skill).

Only read `.prog8-reference/.agents/skills/asm6502-coder/SKILL.md`
when writing or debugging `%asm`, `asmsub`, `extsub`, or `.asm` code.

## Prog8 project
- uilib is a small text user interface library for retro computers.
  The machines it builds for are the `TARGETS` of the `Makefile`:
  c64, cx16, c128, pet32, vic20 (compiled as `vic20plus24`, the 24 KB expansion), plus4
  (compiled as `plus4ram`, the program with the ROMs switched out: the
  README's "The Plus/4"; `p8lib srcdirs` is given the directory's name),
  mega65, f256 (the README's "The F256") and rp6502 (the Picocomputer
  6502: `src/rp6502/`, the README's "The Picocomputer 6502").
- This project uses `make` with instructions written in the `Makefile`.
  - After changing source code run `make check` to syntax check every
    machine (`make check-c64` for one).
  - Run `make` to build every demo for every machine into
    `build/<demo>-<target>.prg` (`.pgz` for the f256), and the REU builds
    `build/<demo>-c64reu.prg` and `build/<demo>-c128reu.prg`, and the
    MEGA65's in its attic RAM, `build/<demo>-mega65xmem.prg` (with
    `demo/xmem` first in `-srcdirs`, for its `uilib_features.p8`; the
    editor's with overlays, its own `%overlay` lines in
    `demo/xmem/mega65/edit_overlays.p8` and its overlays in
    `build/edit-m65x.non`, on its D81 with it), and
    the Commander X16's ISO builds `build/<demo>-cx16iso.prg` (`-encoding
    iso`: `uilib.ISO`, the README's "ISO on the Commander X16").
    `make check` checks those too (`make check-xmem`, `make check-iso`),
    and the edit demo with `test/highlight`'s highlighter in front of the
    library's (`build/edit-c64hl.prg`, `build/edit-cx16hl.prg` in ISO;
    `make check-hl`; the README's "Syntax highlighting").
    The editor's X16 builds (`edit-cx16`, `edit-cx16iso`, `edit-cx16hl`)
    keep the text in the banked RAM (the X16's store,
    `src/store/cx16/uilib_editstore.p8`, a variant in `p8lib.toml`) and
    have overlays (`demo/edit-cx16/edit_overlays.p8`): the `.prg` is a loader that reads
    `build/<build>.non` from the disk it was loaded from (the README's
    "The text in banked RAM").  The F256's editor (`edit-f256`) too: the page
    store (`src/store/f256/`) and overlays
    (`demo/edit-f256/edit_overlays.p8`), but in its own `.pgz`.
  - `make emu-<target>` builds one machine's demo and runs it in its
    emulator (VICE, x16emu, xmega65); `DEMO=windows` or `DEMO=menus`
    (the default) chooses it.  It does not return until the window is
    closed.  `make emu-c64reu` and `make emu-c128reu` run the REU builds
    with an REU of `EMU_REUSIZE` (512) KB; `make emu-mega65xmem` the
    MEGA65's attic RAM build, with its D81 in drive 8.
- `p8lib` reads `p8lib.toml` and gives each target's source directories.
  When running `p8c` directly, get them the same way as the `Makefile`:
  `p8c -srcdirs $(p8lib srcdirs -target c64 --own) -target c64 -check demo/menus.p8`.
  Use `-check` for a fast syntax-only pass and `-o build/<file>` to keep
  the project clean.
- Each build writes `build/<name>.d` (`p8c -depfile`): the files it was
  built from, which the `Makefile` includes, so `make` rebuilds only what
  a change touches; `p8lib.lock` and `p8lib.toml` rebuild everything.
  After changing the compiler's options in the `Makefile`, run `make -B`.

## Repository rules

- The library's source code goes in `src/`; the portable part is
  `src/uilib.p8`, with the menus, input fields, lists, dialogs, status
  line, text views and file picker in `src/uilib_menu.p8`,
  `src/uilib_input.p8`, `src/uilib_list.p8`, `src/uilib_dialog.p8`,
  `src/uilib_status.p8`, `src/uilib_text.p8`, `src/uilib_files.p8` and
  `src/uilib_edit.p8` (the editor, with `src/uilib_highlight.p8`, the
  highlighter that does nothing, which a program replaces),
  `src/uilib_term.p8` (a terminal window, PETSCII and ANSI), and the
  switches of optional features in `src/uilib_features.p8`.  `src/store/`
  is a copy of p8vi's text store (its gap buffer and page store), which
  the editor uses (`uilib_editstore.p8` chooses which; the REU builds take
  the page store from `demo/xmem/`, but the C128's from `demo/xmem/c128/`):
  change it in p8vi and copy it again, renamed as its README says (blocks
  `uilib_store`, `uilib_pos`, `uilib_fastmem`, for `p8lib check`).  The demo
  programs are in `demo/`, and `DEMOS` in the `Makefile` lists them.
- Target specific (non-portable) code goes in the target's directory,
  e.g. `src/c64/`, in a file named after the module with `_platform.p8`
  appended: `src/c64/uilib_platform.p8`, imported with
  `%import uilib_platform`.  It merges into the module's block with
  `%option merge`.  Code that all the Commodore machines share (PETSCII
  screen codes, themes, the C64 colours) is in `src/cbm/`, which
  `p8lib.toml` puts behind each Commodore target's own directory.  A
  module may not be in both a target's directory and `src/cbm/`:
  `p8lib` refuses it.  `src/cbmdir/` (the file picker's listing into
  extended memory, with `diskio.lf_start_list()`) comes after `src/cbm/`
  for every Commodore machine but the PET, whose `diskio` has no
  `lf_start_list()`: its module of that name is in `src/pet32/`.
  `src/diskfiles/` is the file module (`uilib_files_platform.p8`) of the
  machines whose `diskio` is the system's own calls, the Picocomputer
  and the F256, behind their own directories.
- Optional features and buffer sizes are constants in
  `src/uilib_features.p8` (`USE_KEYBOARD`, the C64's keyboard scanner;
  `USE_XMEM`, which defaults to `xmem.OVERLAYS` or the platform's
  `XMEM_ALWAYS`: on when the program has overlays in the REU, and always
  on the X16, the Picocomputer and the F256; `USE_MOUSE`, the X16's mouse; `USE_SHORTCUTS`,
  `USE_CLIPBOARD`, the clipboard's and the file picker's sizes,
  `USE_FILES_SORT` (its names sorted), `USE_SHIFT_SPACE` (shift-space
  typed as `$a0`), `USE_SHOW_SPACES` (`$a0` shown reversed),
  `USE_LINE_ENDS` and `USE_CHARSET` for the editor's files, `USE_IDLE`
  for the program's `idle_routine` in `getkey()`, `USE_KEY_ROUTINE` for
  its `key_routine` (keys before the keyboard, on every machine), `USE_TERM_ANSI` and
  `USE_TERM_PETSCII` for the terminal's character sets, `USE_TERM_GLYPHS`
  for its lines and blocks, `SAVE_SIZE`, `SAVE_AT` (the save stack at an
  address of the program's, on the C64 under its ROMs), `INPUT_UNDO_AT`,
  `DIALOG_UNDO_AT` and `CLIPBOARD_AT` (the same for those buffers, in
  ordinary RAM),
  `INPUT_UNDO_SIZE` and `DIALOG_UNDO_SIZE` for the save stack and the
  undo buffers, with
  smaller defaults on the VIC-20).  A copy of the module (such as
  `demo/xmem/uilib_features.p8`, `test/highlight/cx16/`'s for the
  X16's highlight build, and `demo/edit-mega65/`'s for the editor's
  MEGA65 build, with a 1 KB save stack so that it has room for its undo
  log; the Makefile puts `demo/<demo>-<target>` first where there is
  one) must have every constant: add a new one to all
  of them.  Code for one is written `if uilib.XMEM { ... }` (or
  `if uilib.SAVE_XMEM`, for the screen under windows, which the C64
  and C128 copy with xrects: `SCREEN_IN_MEMORY`; `uilib.SAVE_COPY` on the
  X16 and MEGA65, a row at a time through xmem) so that it folds
  away.  Names used in
  such code must exist on every target even where it folds away: that is
  why every platform gives `SCREEN_IN_MEMORY`, `SCREEN_RAM` and `COLOR_RAM`.
- The comment at the top of `src/uilib.p8` lists what every platform
  file has to give (colours, glyphs, themes, keys, reverse video, the
  save buffer's size).  Each target has to give all of it, with the same
  names and parameters.
- Strings that the library draws are ordinary strings in the program's
  encoding (PETSCII on Commodore machines, ISO on the F256), not `sc:`
  strings: the library converts them with `screen_char`.
- A new target needs a directory in `src/`, an entry under `[targets]`
  in `p8lib.toml` (with `src/cbm` and `src/cbmdir` for a Commodore
  machine), and its name in `TARGETS` in the `Makefile`.
- An address is not 16 bits on every machine: a parameter that takes
  `&array` is `^^ubyte`, not `uword`.
- Try to use portable libraries, and create portable libraries and code
  as much as possible.  Ask questions if you're unsure.

# Agent context

## Prog8 language overview

The `.prog8-reference` directory holds the Prog8 and 6502 assembler portions
of the upstream Prog8 compiler repository: agent skills, docs, the grammar,
the standard library and example code.  It is generated by `setup.py` to
match the installed `prog8c` version, which is recorded in
`.prog8-reference/VERSION`.

The syntax of the Prog8 language is documented in an ANTLR4 grammar file.
If a syntax question isn't answered by an existing skill file or a `-check`
message, grep `.prog8-reference/parser/src/main/antlr/Prog8ANTLR.g4` for the rule.

There is documentation in `.prog8-reference/docs/source` and below is a
table of the most relevant files to view.
Do not blindly read all of the files.  Use the command below, replacing `libraries.rst`
with the appropriate file, to see the section headers.

`awk 'NR>1 && /^[\^\*=~-]+$/ && prev ~ /^[A-Za-z]/ {print (NR-1) ": " prev} {prev=$0}' .prog8-reference/docs/source/libraries.rst`

|Filename|
|--------|
|`compiling.rst`|
|`libraries.rst`|
|`programming.rst`|
|`structpointers.rst`|
|`targetsystem.rst`|
|`variables.rst`|


## Prog8 context files

These files in `.context/` must only add what the upstream skills don't
already cover.

| Filename                       |Status|Description|
|--------------------------------|------|-----------|
| `modules.md`         |partial|Prog8 standard library modules|
| `versions.md`         |partial|Prog8 compiler versions and their features|
| `gametank_sdk.md`     |complete|GameTank game development: the SDK routines of the `gametank` target, with examples|
| `nes_sdk.md`          |complete|NES game development with the `nes` and `nesmmc1` targets: the PPU, the vertical blank, banks, the save page|
| `snes_sdk.md`         |complete|SNES game development with the `snes` target: layers, the draw queue and the maps in RAM, sprites, sound, saves, banks|
| `genesis_sdk.md`      |complete|Genesis game development with the `genesis` target: tiles, layers, sprites, the two sound chips, saves|

Only look in `.context/versions.md` if there is a possible compiler bug.

Read `.context/gametank_sdk.md` before writing or changing a GameTank program.

Read `.context/nes_sdk.md` before writing or changing the NES version.

Read `.context/snes_sdk.md` before writing or changing the SNES version.

Read `.context/genesis_sdk.md` before writing or changing the Genesis version.

### Finding context
- When grepping in `.prog8-reference` add `--include=*.p8` to limit the
searches to only Prog8 source code.
- A compact list of every library module, subroutine and signature for
each target is in
`.prog8-reference/docs/source/_static/symboldumps/skeletons-<target>.txt`.
Grep it rather than reading it whole.

## Prog8 standard library code

The preferred way to search the standard library is `prog8c -libsearch`
with a quoted regex:
- `prog8c -libsearch 'sub\s+print\s?\('` finds the definitions of `print`.
- `prog8c -libsearch 'txt\.print_ub'` finds uses of `txt.print_ub`.

Normally it is not necessary, but `prog8c -libdump build/` dumps the
library source for the exact compiler in use into `build/prog8lib-*`.
Run `make clean` first if a different compiler version was used before,
so only one matching directory exists.

The library source is also in `.prog8-reference/compiler/res/prog8lib/`
(never read whole files), but it may not match the `prog8c` binary if
the compiler was changed after `setup.py` was run, so trust `-libsearch`
and `-libdump` results over it.

When using versions of `prog8c` older than v12.2, warn the user and ask if they
want to proceed with the older version of the compiler.

## Prog8 sample code
Do not blindly read whole example files.  Use `grep`.

Directories with some example code written in Prog8:
- `.prog8-reference/examples/`
- `.prog8-reference/benchmark-program/`
- `.prog8-reference/benchmark-c/`
- `.prog8-reference/compiler/test/arithmetic/`
- `.prog8-reference/compiler/test/comparisons/`

## Testing Prog8 source code changes

After a change, run `make check`, `make` and `make test`: the scripts in
`test/` (`test/<demo>.uictl`) typed into the C64 and C64 REU builds of
their demos in VICE by `tools/uictl.py` (the README's "Testing with
uictl"; the same script commands as nk's `nkctl.py`).  After a change to
the terminal (`uilib_term`) also run `make test-term`
(`tools/termtest.sh`: `test/term/termtest.p8` on the X16's testbench,
the cells read back: frames, sizes, parameters).  After a change to
the file routines (`uilib_files_platform.p8`) run `make test-write`
(`tools/writetest.sh`: `test/files/wtest.p8` in VICE on a 1541 and a
1581: a file written a piece at a time with another read between, append,
a full disk).  After a change to
the editor's file reading or writing also run `make test-files`
(`tools/filetest.sh`: line ends and the character set, on the X16's
testbench).  After a change for the MEGA65 also run `make test-m65`:
the scripts against its builds, plain and in the attic RAM, in Xemu
without a window (`tools/m65test.sh`, `xmega65 -headless` and its UART
monitor; `make test-mega65 DEMO=edit` for one).  After a change for
the Picocomputer 6502 also run `make test-rp6502`: the scripts against
its builds in `rp6502-emu`, which `tools/uictl.py rp6502` starts itself;
`make emu-rp6502` runs a demo in its window.  After a change for the F256
also run `make test-f256`: the scripts in MAME's F256K
(`make test-f256-one DEMO=edit` prints the screens of one).  After a change for the
Plus/4 also run `make test-plus4`: the scripts in `xplus4`
(`tools/uitest.sh` with `X64=xplus4 MODEL=plus4ntsc KIND=plus4`).  A new feature of a demo gets a few lines in its script; `make test-c64 DEMO=edit` prints
the screens of a script's `screen` commands, for writing one.  Then run
the demos in an emulator (`make emu-c64`, `make emu-cx16`, ...).
`osciiui` (the C64 only: `EXTRA_DEMOS_c64` in the `Makefile`) shows the
OSCII font, from the `oscii` library (a dev-dependency in `p8lib.toml`).
Its REU build has an overlay (the Show windows), so its font is in the
VIC-II's bank 2; the plain build is `-nooverlays`, bank 3.  The overlay
is in `build/osciiui-c64reu.non`, which has to be on the disk the
program is loaded from: `make emu-c64reu DEMO=osciiui` makes that disk.
`windows` draws pages of windows and waits for a key before each of the
next pages; `menus` has a menu bar with pull-downs, a pop-up, a list
(Options, Target), an input field (Options, Name), a dialog (Options,
Settings), message boxes (File, About; STOP on the desktop), a status
line (F1, F3, F5, F7), the log in a text view (F7) and the file picker
(File, Open, or F3), which shows the chosen file in a text view.
`lobby` has the widgets that stay on the screen (the README's "Widgets
that stay on the screen"): a list of rooms, a chat text view and an input
line at once, fed keys from `pollkey()`, Tab between them; F3 and F5 open
and close a room (`list_set_items()`, `textview_add()`), F1 a message
box whose `getkey()` calls `idle()`.  `term` is a terminal (`uilib_term`) with what is typed
echoed: F1 switches between ANSI and PETSCII, F3 and F5 play a sample of
each, F7 quits.  `edit` is an editor (F1 open, F3
save, F5 save as, F7 new, C=-Z undo, C=-F find, C=-G and C=-H the next and
the one before, C=-L go to line, STOP quit; the line:column on the right
of the message row); its C64 REU build has the page store and overlays
(the file commands, and Find and Go to with the editor's subroutines for
them), so it starts from a disk with its `.non` file
(`make emu-c64reu DEMO=edit`).  Typing in it with `-keybuf` works
like the other demos.  For the
file picker, attach a disk: `-8 disk.d64` (on `xpet` also
`-drive8type 2031`).

VICE can run a demo without a window, type keys and save a screenshot:

    x64sc -default -keymap 1 -model ntsc -warp -limitcycles 14000000 \
        -keybuf-delay 300 -keybuf '\x85\x1d' -exitscreenshot shot.png \
        -autostartprgmode 1 -autostart build/menus-c64.prg

(`\x85` is F1, `\x86` F3, `\x87` F5, `\x88` F7, `\x1d` cursor right, `\x11` cursor down, `\x0d` Return,
`\x03` STOP, `\x14` DEL, `\x09` Tab; `xvic`, `xpet` and `xplus4` take the same options.
Give VICE `-keymap 1` on every launch, so that the keys are the same on
every machine.)
`keys` shows what `uilib.getkey()` returns for each key and the
modifiers it saw (`make emu-c64 DEMO=keys`); in VICE with `-keymap 1`
(the Makefile's `VICE_KEYMAP`, on every VICE launch), C= is
the host's left Control and CTRL is Tab.
`-keybuf` puts characters in the keyboard buffer: it cannot hold C= or
CTRL.  The C64 and VIC-20 builds read
the keyboard with the compiler's scanner (`uilib.KEYBOARD`), which VICE
cannot press keys for; `uilib.getkey()` still takes what `-keybuf` puts
in the KERNAL's buffer, with the modifiers in $028d (0: `uilib.init()`
clears it), so the same `-keybuf` tests work.  For C=, CTRL and shift,
write $028d with the key (the README's "Keys from a test"): `uictl`'s
`key c=-z` does that.
Right shift (left, up) is tried by hand (`keys`).

The REU builds: run `x64sc` (or `x128` with `-exitscreenshotvicii`)
with `-reu -reusize 512` to use the REU, and without `-reu` for the
"needs an reu" message.  With the same `-keybuf`, the plain and REU
builds should leave the same screen.

The F256 builds run in MAME's F256K (`../f256`, which `make emu-f256`
starts with a window); `make test-f256` runs the scripts in it without
one (`uictl.py f256` starts MAME with `tools/f256ctl.lua`, which presses
the keyboard's matrix keys).  The hardware has not been tried.

The `x16` tools, when there are
any, can load `build/menus-cx16.prg` (or `menus-cx16iso.prg`) and take a
screenshot.  They type keys by writing the KERNAL's keyboard queue in
RAM bank 0 (ROM R49): the keys at $a800 (up to 10), their number at
$a80a, and the modifiers at $a80c (1 shift, 2 Alt, 4 CTRL, as uilib's
MOD_ bits): `b` ($42 in PETSCII, $62 in ISO) with 2 there is Alt-B.
Clear $a80c again after the keys were read.
