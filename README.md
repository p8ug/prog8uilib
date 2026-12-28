# Prog8 Text UI library

A text user interface library for retro computers, written in
[Prog8](https://github.com/irmen/prog8).  It draws windows with an optional
title and drop shadow, and has modal widgets that wait for keys and return
a result (the list, the input field and the text view can also stay on
the screen, fed one key at a time by the program: "Widgets that stay on
the screen"):

- a menu bar with pull-down menus, and pop-up menus, with hotkeys,
  separators and disabled items;
- one-line input fields that scroll, with STOP putting the text back;
- scrolling lists to choose a string from, with a letter jumping to the
  next string that starts with it;
- a file picker: a list of the files on the disk, sorted by name, a
  "save as" dialog, and a list of the drives to choose one from;
- dialogs: a window of labels, input fields, check boxes, radio buttons,
  lists and buttons, with the focus moving between them;
- message boxes: a few lines of text and a row of buttons;
- a status line of the keys the program takes ("F1 Menu  F5 Make");
- text views that scroll through a long text, such as a file or a log,
  and text buffers that keep the last lines added to them;
- an editor: a window in which a text is edited, kept in p8vi's gap
  buffer.

The screen under a menu, list or dialog is saved and put back; on the
C64 and the C128 it can be kept in an REU instead of main memory (see
"Extended memory").

It builds for the C64, C128, Commander X16, MEGA65, PET, VIC-20 (with the
24 KB expansion), Plus/4 (see "The Plus/4"), F256 (see "The F256") and the Picocomputer
6502 (see "The Picocomputer 6502").  Drawing is clipped to the screen, and the demo lays itself out for the
size of the screen (22x23 to 80x60).

## Building

It needs the `p8c` compiler and `p8lib`, which reads `p8lib.toml` for each
machine's source directories.  `p8lib install` first fetches the demos'
library (`oscii`, for the C64's OSCII demo: a dev-dependency, which a
program that uses uilib does not get).

    make              # build the demos for every machine into build/
    make check        # syntax check every machine
    make emu-c64      # build and run the menu demo in an emulator
    make emu-c64 DEMO=windows   # the window demo (emu-cx16, emu-pet32, ...)
    make emu-c64reu   # the REU build of the menu demo, with a 512 KB REU
    make emu-mega65xmem DEMO=edit   # the editor on the MEGA65, its text in the attic RAM
    make emu-cx16iso  # the X16's ISO build of the menu demo (see below)
    make emu-rp6502   # the Picocomputer's build, in rp6502-emu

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

A program that uses the whole screen (a terminal) can keep the menu bar
off it until a key brings it up: `uilib.menubar_popup(&&bar, 0)` keeps
the row under the bar, draws the bar and runs it as `menubar_run()` does,
and puts the row back, whatever was chosen.  `demo/term.p8` has one on
C=-M (Alt-M) over the terminal's first row; hide the terminal's cursor
around it (`term_focus()`).

## Keys and modifiers

The modifiers follow C64 OS: C= is the command key, as Cmd is on a Mac,
and `uilib.key_mods` has the bits of C64 OS's keymods (and of the digit
of a shortcut in its `menu.m` files): `MOD_SHIFT` 1, `MOD_CBM` 2,
`MOD_CTRL` 4.  On the Commander X16 Alt counts as C=, on the MEGA65 the
MEGA key.  `getkey()` gives a letter typed with C= or CTRL as the letter
itself, so C=-X is `'x'` with `MOD_CBM`, and CTRL-S is `'s'` with
`MOD_CTRL`, not Home.  CTRL-I and CTRL-X stay Tab and back-Tab.

The PC keyboards of the X16 and the Picocomputer have End, Page Up and
Page Down: `KEY_END`, `KEY_PAGE_UP` and `KEY_PAGE_DOWN` (the X16's codes,
$04, $82 and $02).  The platform's `uilib.PC_KEYS` says whether it has
them; on the other machines the widgets' code for them is left out.
F9 to F12 are `KEY_F9` to `KEY_F12` ($10, $15, $16, $17, the X16's and
the MEGA65's codes; the F256 and the Picocomputer give them too).
`KEY_BOTTOM` ($8f, no Commodore key's) is the end of a text, on every
machine: CTRL-End where there is End, and C= (Alt) with Home everywhere;
CTRL-Home is `KEY_CLR`, the start, as shift-Home is.  A list goes to its last string with End and a
window up or down with Page Up and Page Down (as with left and right), a
menu to its last item, an input field to the end of its text, a text
view to its last line and a page up or down, and the editor as below.

- A menu of the bar opens with C= and its hotkey (`uilib.menubar_mods`,
  `MOD_CBM` by default), so that a bare letter can go into the program's
  text.  Set it to 0 for bare letters (the PET, which has no C= key, has
  0).  In an open menu the items' hotkeys work with or without C=, and
  C= with another menu's hotkey moves there; with its own, it closes.
- `uilib.menu_close_key` (0, none, by default) closes a menu as STOP
  does: set it to the key with which the program opens the menu bar, so
  that the key opens and closes it (F1 in the menu demo).
- In a dialog a control's hotkey works with C= too, also while an input
  field has the focus.
- A program's own key commands are a table:

      uilib.KeyCommand[2] keys = [
          ['x', uilib.MOD_CBM, CMD_CUT],      ; C64 OS: "Cut:2xx"
          ['s', uilib.MOD_CBM, CMD_SAVE]      ; "Save:2ss"
      ]
      ubyte command = uilib.key_command(&&keys[0], len(keys), key)

  `uilib.menu_set_shortcuts(&&keys[0], len(keys))` makes the menus show
  each key command beside the item with the same command: "Cut  c=x"
  (`"alt-x"` on the X16, F256 and Picocomputer, `"mega-x"` on the MEGA65, `"^w"` for
  CTRL-W, `"f5"` for a function key).  A program's key commands and its
  menus' hotkeys both use C=, so they must not share a letter (in the demo C=-O is Open, as in C64 OS, and
  the Options menu is C=-P).

`demo/keys.p8` shows what `getkey()` returns for each key and the
modifiers it saw: `make emu-c64 DEMO=keys`.  On a C64 Ultimate, C=-F,
CTRL-S, Home and shift-F came out as described above, and the menu
demo's C= menus and key commands worked there and in VICE.  In x16emu
Alt-S and in xmega65 MEGA-S (the Mac's Option key) gave `'s'` with
`MOD_CBM`, and CTRL with a letter gave the letter with `MOD_CTRL`.

Not every CTRL letter reaches the program: the MEGA65's ROM keeps CTRL-S
for itself (it pauses the screen output) and `getkey()` never sees it,
and so does the C128's.  Use C= for a program's
key commands, as C64 OS does (C=-S to save), and keep CTRL for extras.  In VICE (the Makefile's `-keymap 1`,
for every Commodore machine) C= is the host's left Control key and CTRL
is Tab.

The KERNAL cannot tell left from right shift (C64 OS scans the keyboard
itself for that), so with it both are `MOD_SHIFT`.  The F256's modifiers
come from the kernel's key events (see "The F256"), the Picocomputer's
from its terminal: see "The Picocomputer 6502".

### The keyboard scanner (C64, VIC-20, X16)

On the C64, the VIC-20 and the Commander X16 uilib reads the keyboard
with the compiler's scanner (`%import keyboard`, `USE_KEYBOARD` in
`uilib_features`, on where `keyboard.AVAILABLE`; about 1.5 KB), not the
KERNAL:

- the modifiers are those held when the key went down, not when it was
  read;
- the two shift keys are apart: on the two cursor keys right shift gives
  the other direction (left, up) and left shift is `MOD_SHIFT`, which
  selects in an input field, as in C64 OS; on the other keys either shift
  is `MOD_SHIFT`, and right shift adds `MOD_RSHIFT` (8);
- every CTRL letter comes through, CTRL-S too, and a letter with C= or
  CTRL is the letter without a table.

On the X16 the cursor keys are four keys, so right shift with one is
`MOD_SHIFT` and `MOD_RSHIFT`, as on the other keys; ESC is STOP, as with the KERNAL; an
ISO program takes its keys from the KERNAL's ISO tables (`uilib.init()`
sets `kdev.table_set`).  STOP is the Pause key there.

`uilib.init()` turns it on, and the program turns it off before it ends
with `uilib.done()` (which does nothing without the scanner):

    uilib.init()
    defer uilib.done()

While it is on the KERNAL's keyboard gets no keys, so read keys with
`uilib.getkey()`, not `txt.waitkey()`.  A key put in the KERNAL's buffer
(by the program, or VICE's `-keybuf`) is still read, with the modifiers
in the KERNAL's `SHFLAG` ($028d): `uilib.init()` sets it to 0, and the
scanner leaves it alone (the KERNAL's own scan, which rewrites it, does
not run).
`USE_KEYBOARD = false` in a program's own `uilib_features.p8` keeps the
KERNAL's keyboard.

The scanner runs from the KERNAL's interrupt vector (CINV, $0314):
`keyboard.on()`, in `uilib.init()`, puts its own routine there (the scan,
then the KERNAL's clock and STOP, without the KERNAL's keyboard scan),
and `uilib.done()` puts the KERNAL's back.  A routine that the program
set before with `sys.set_irq` is not called while the scanner is on, and
is gone after `uilib.done()`.  A program with an interrupt routine of
its own (a network driver, music) sets it after `uilib.init()` and calls
`keyboard.step()` from it at every interrupt; on the X16 the keys still
come through `cx16.KEYHDL`, which `uilib.init()` has set.  p8c's
`lib/docs/keyboard.md`, "A program with an interrupt routine of its
own", has the details.

### The mouse (X16)

With `uilib_features.USE_MOUSE` (on the X16), `uilib.init()` shows the
KERNAL's mouse pointer, when the SMC says there is a mouse, and
`uilib.done()` hides it again.  `getkey()` and `pollkey()` give a press
of a button as `KEY_MOUSE`, with the text cell it was on in
`uilib.mouse_col` and `uilib.mouse_row` and the buttons pressed in
`uilib.mouse_buttons` (`MOUSE_LEFT`, `MOUSE_RIGHT`, `MOUSE_MIDDLE`), and
the modifier keys held in `key_mods`.  While a button is held, a move to
another cell comes as `KEY_MOUSE_DRAG`, with the cell in `mouse_col` and
`mouse_row`.  The wheel comes as `KEY_UP` and `KEY_DOWN`.  `uilib.mouse_in(col, row, width,
height)` says whether the click was in a rectangle.

The widgets take a click (with any button) as the key they would want
for it:

| Where | What a click does |
|-------|-------------------|
| a title of the menu bar | `menubar_find(bar, KEY_MOUSE)` gives its menu, for `menubar_run()` |
| an open menu | an item is chosen; another title of the bar moves to its menu; anywhere else closes the menu |
| a list | selects the string; a click on the selected one chooses it, as Return |
| a dialog | gives the control the focus; toggles a check box, chooses a radio button, presses a button; a click on a list's selected string presses the first button |
| an input field | puts the cursor there; a drag, or a click with shift, selects |
| the editor | puts the cursor there (at the line's end right of it); a drag, or a click with shift, selects (`USE_EDIT_SELECT`); a drag beyond the window stops at its edge, it does not scroll; a click outside the text comes back from `edit_run()` |
| the status line | `statusline_command(sl, KEY_MOUSE)` gives the command of the item clicked |

So a program's key loop that already passes its keys to
`statusline_command()` and `menubar_find()`, as `demo/menus.p8` does,
works with the mouse as it is.  A widget that does not take
`KEY_MOUSE_DRAG` ignores it, as a key it does not know, and so can the
program.  Text views take the wheel, but not clicks.

### Keys from a test (C64, VIC-20)

So a test from outside the machine (a monitor, the C64 Ultimate's
memory writes, a program in the same machine) can type any key, a
modifier too: C=-Z, CTRL-S, shift with a cursor key.  For each key:

1. write the modifiers to $028d: 1 shift, 2 C=, 4 CTRL, added up
   (0 for none);
2. put the key's code at $0277 and 1 at $c6 (the buffer's count);
3. wait until $c6 is 0 again: the key was read, with $028d;
4. write 0 to $028d (or the next key's modifiers).

The key is the character the KERNAL would type: `z` ($5a) with C= is
C=-Z, and the C= graphics character ($ad) works too; a letter with CTRL
is its letter (`s`, $53) or its control code ($13).  F1 is $85, cursor
right $1d, cursor down $11, Return $0d, STOP $03, DEL $14.  Right shift
(`MOD_RSHIFT`) cannot be given this way: put cursor left ($9d) and up
($91) themselves.

It works while the scanner runs (`uilib.KEYBOARD`): with the KERNAL's
keyboard, its scan sets $028d sixty times a second.  Keys can be put
several at a time (up to 10, $c6 the count) when they share their
modifiers.

A test program inside the machine can hand out keys another way:
uilib reads the KERNAL's buffer through GETIN ($ffe4), which goes
through the vector at $032a, so a routine put there can return its own
keys (carry clear, the key in A), with no buffer and no limit of 10;
$028d holds their modifiers as above.  nk's control agent does that.

On every machine (the F256 and the Picocomputer too, which have no
KERNAL's GETIN) a program can hand out keys through `uilib.key_routine`
(`USE_KEY_ROUTINE`): the address of a routine that `pollkey()` calls
before it looks at the keyboard, and so `getkey()` again and again while
it waits.  It returns a key in A as `getkey()` gives one (a `KEY_`
constant or the character typed, in the program's encoding; a letter
typed with C= or CTRL as the letter), with `uilib.key_mods` set to its
`MOD_` bits, or 0 at once when it has none:

    ubyte[] keys = ['a', uilib.KEY_F1, 'q']
    ubyte[] mods = [0, 0, uilib.MOD_CBM]
    ubyte next = 0
    uilib.key_routine = &feed

    sub feed() -> ubyte {
        if next == len(keys)
            return 0
        uilib.key_mods = mods[next]
        next++
        return keys[next - 1]
    }

So a control agent that gets keys over the network or a serial line
needs no hook of its own: tried on the C64, in MAME's F256K and on an
F256K2, where the keys came only from the routine.

`tools/uictl.py` does these steps for a script of keys, in VICE or on
a C64 Ultimate (next).  The `keys` demo shows each key with the
modifiers seen.

### Testing with uictl

`tools/uictl.py` types keys into a uilib program on a C64, a Plus/4, a
MEGA65, a Picocomputer 6502 or an F256 and reads its screen, from outside: the program
needs nothing for it.  Its scripts
are those of nk's control program (`nkctl.py` of prog8nkd), so a test
reads the same in both projects:

    # test/edit.uictl
    wait f1 open
    line Hello world
    type second line
    key del del
    expect |second li 
    key c=-z
    expect |second line
    key c=-q
    wait Save the changes
    key d
    wait ready.
    quit

| Command | |
|---|---|
| `key f1 down c=-s shift-left` | keys by name (`return`, `stop`, `del`, `up`, `f1` ... `f8`, `tab`, `end`, `pgup`, `pgdn`), a code (`$85`, `133`) or a character, with `c=-`, `ctrl-` or `shift-` held |
| `type text`, `line text` | the text typed; `line` adds RETURN |
| `wait text` | until the screen has the text (`--timeout`, 30 s) |
| `expect text`, `absent text` | fails unless (if) the screen has it now |
| `screen` | prints the screen as text |
| `pc key end` | the rest of the line, only on a machine with End, Page Up and Page Down (the Picocomputer) |
| `cbm expect there+` | the rest of the line, only on a Commodore, where C= with a letter types a graphics character (not the Picocomputer and the F256) |
| `ended` | until the program has ended (the C64's and MEGA65's `ready.`, the Picocomputer's exit) |
| `sleep 2` | seconds |
| `quit` | the end: VICE quits, the Ultimate goes on |

A key command returns when the program has read its keys and the screen
has stopped changing.  The screen is read as the lowercase character
set, without reverse video; uilib's box lines are `+`, `-` and `|`.
The program must read its keys with the scanner (the C64 builds).
Each build runs from a disk image of its own with only the program on
it (`build/<demo>-c64.d64`; a D81 for the MEGA65, in Xemu's drive 8), so
that the file picker shows a name the script knows.

On the MEGA65 it runs in Xemu without a window (`tools/m65test.sh`,
which starts `xmega65 -headless` with its UART monitor, `-uartmon`): the
keys go in the KERNAL's buffer (`$02b0`, their number in `$d0`), the
modifier keys are held down with the machine's virtual keys
(`$d615`-`$d617`, which uilib then sees in `$d611`), and the screen is
read where the VIC-IV says it is, 80 columns or 40.

    make test                       # every test/<demo>.uictl, C64 and C64 REU, in VICE
    make test-c64 DEMO=edit         # one, showing the screens it prints
    make test-c64reu DEMO=edit      # its REU build (with its .non)
    make test-plus4                 # every script on the Plus/4, in xplus4
    make test-c64u DEMO=edit        # on a C64 Ultimate (c64u), after loading it
    make test-mega65 DEMO=menus     # in Xemu's MEGA65 (xmega65; XMEGA65=path)
    make test-mega65xmem DEMO=menus # its build with the attic RAM
    make test-m65                   # every script, both MEGA65 builds
    make test-f256                  # every script in MAME's F256K (F256_DIR=../f256)
    make test-f256-one DEMO=edit    # one, showing the screens it prints

VICE runs with its binary monitor (`-binarymonitor`, port 6502), which
uictl reads and writes through (`tools/uitest.sh` starts it); on the
Ultimate it uses `c64u machine read-mem` and `write-mem`.  The exit
status is 0 when every `wait` and `expect` held.

## Input fields, lists and files

    str name = "?" * 24
    uilib.InputField field = [&&name, len(name) + 1, col, row, 16, color]
    bool ok = uilib.input_run(&&field)          ; false for STOP

    uword[3] @nosplit names = ["c64", "cx16", "mega65"]
    uilib.ListBox list = [&&names, len(names), "Target", col, row, 16, 6, 0, 0, false]
    ubyte chosen = uilib.list_run(&&list, &&style, 0)   ; 255 for STOP

    %import uilib_files
    uword file = uilib.file_pick("Open", uilib.NULL, &&style, col, row, 20, 14)

A list's strings are a `uword` array with `@nosplit`.  Its last three
fields are the list's own (the selected string, the first one shown, and
whether its screen was kept): give them as 0, 0, false.

Shift-space types a space in input fields and the editor, not `$a0`
(PETSCII's shifted space, ISO's no-break space): `typed_key()` turns it
into one.  A space typed with shift still held looks the same either
way, but `$a0` is not a space to a compiler or in a file name.  A program
that wants `$a0` typed (a PETSCII drawing, say) sets `USE_SHIFT_SPACE`;
`getkey()` returns `$a0` either way.  The F256's kernel gives a space for
shift-space anyway.

An `$a0` already in a text (and PETSCII's `$e0`, the same character) is
shown as a space in reverse, in input fields and the editor, so that it
does not hide (in a selection, which is reversed, as a plain space);
`USE_SHOW_SPACES` off shows it as the font has it.  Those are the only
characters that are blank: the control codes are reversed letters on the
Commodores and in the X16's ISO font, glyphs of the F256's font, and `?`
on the Picocomputer.

The file picker's names are sorted by name, ignoring case (a shifted
letter in PETSCII, a capital in ISO, sorts with its small one), unless
`USE_FILES_SORT` is off: then they are in the order the disk lists them.
The listings have no directories yet (the SD card's leave them out, and
a 1541's disk has none).

### Saving

    str name = "?" * 16                         ; with the name to start with
    if uilib.file_save("Save as", name, len(name) + 1, uilib.NULL, &&style) {
        if not uilib.write_file_text(name, &&text)
            void uilib.msg_box("Save", "could not save", "&Ok", &&style)
    }

    when uilib.ask_save_changes("the log", &&style) {   ; before changes are lost
        uilib.ANSWER_SAVE -> ...
        uilib.ANSWER_DISCARD -> ...
        uilib.ANSWER_CANCEL -> ...                      ; also STOP
    }

`file_save()` (from `uilib_files`) is "save as": a dialog with the file's
name and the files on the disk that match a pattern (NULL for all);
moving in the list puts a file's name in the field.  A name that is on the
disk already is replaced only after `ask_replace()` ("Replace name?").  It
returns true with the name to save to.  `write_file_text()` writes a text
buffer (in main or extended memory) to a sequential file, replacing one of
that name, and says whether the drive took it; `file_exists()` asks
whether a file is there.  `ask_save_changes()` has Save, Discard and
Cancel, or on a screen under 35 columns Yes and No, with STOP to cancel.
A dialog's list can fill an input field the same way: set
`uilib.dialog_follow` to the field (and `dialog_follow_index` to its
number) before `dialog_run()`, and back to NULL after it.  The menu demo
has File, Save log as, and asks to save a changed log when it ends (not on
the VIC-20 and the PET, whose demos have no room for it).

### A file a piece at a time

A file can be written while the program goes on with other things (a
terminal's capture, a file transfer): `write_file_open(name)` replaces a
file of that name, `write_file_append(name)` adds to one or makes it (not
on the F256, whose kernel does not append yet: `write_ok` is false),
`write_file_bytes(bytes, count)` writes a piece, and `write_file_close()`
says whether all of it was written; `file_error()` says what went wrong.
`uilib.write_ok` says whether it is going well: false when the file could
not be opened, or after an error.  Between two pieces the program may
draw, read keys, open menus and read or write another file: on the
Commodores each piece is sent to the drive on its own (`CHKOUT` and
`CLRCHN`), the drive's command channel stays open while a file is (closing
it closes all of the drive's files), shared by reading and writing, and
writing has its own channel on the drive (3, reading's is 2).
`write_file_check()` asks the drive whether all is well: a full disk is in
the drive's status, not the KERNAL's, and comes back from it before the
end ("72, disk full").  A 1541 takes 0.3 to 0.4 s for 128 bytes, a 1581
half of that.  `read_file_open()`, `read_file_bytes()` and
`read_file_close()` read one a piece at a time the same way.
`make test-write` tries it in VICE, on a 1541 and a 1581.

### Drives

`uilib.drive_choose(&&style)` (from `uilib_files`) lists the drives that
are there, devices 8 to 15, and makes the one chosen
`uilib.current_drive` (`diskio.drivenumber` on the Commodore machines),
which the file picker, Save as and the file routines use.  False for
STOP.  Save as has a Drive button for it, and the menu demo File, Drive.
A drive is found with the platform's `drive_present(device)`: LISTEN on
the serial bus, so a missing one does not hang the machine; on the PET the
IEEE-488 bus's "device not present".  Checked on the C64 (VICE, drives 8
and 9); the PET and the others are not checked yet.

Input fields have C64 OS's edit keys: C=-A selects the whole text, C=-C
copies the selection (or the whole text) to the clipboard
(`uilib.clipboard`, 128 bytes, shared by every field), C=-X cuts it, C=-V
puts the clipboard in place of the selection or at the cursor, and C=-Z
puts the text back as it was when the field was started (C=-Z again brings
the changes back).  The keys are the table `uilib.edit_keys`, which a
program may change; the PET, without a C= key, has none unless the program
gives it some.  The edit keys were checked by hand in the menu demo's name
field.

Shift with left and right selects where the cursor keys are four keys:
the X16, the C128's top row arrows, the Plus/4 and the MEGA65; and on the
C64 with the keyboard scanner, left shift (right shift turns the cursor
key around).  That is the platform's `SHIFT_SELECTS`.  A character or DEL
replaces the selection, and left or right without shift ends it at its
start or end, as on the Mac.  The VIC-20's and PET's two cursor keys use
shift for left and up, so there shift does not select (C=-A does) until
the scanner comes to them.
On the C128, shift with the two CRSR keys at the bottom selects the other
way.  The Plus/4 gives shift with a cursor key as `<`, `]`, `$cc` and
`$ce`, so in a field those select or move instead of typing `<` and `]`.

## Dialogs and message boxes

    uilib.Control[4] controls = [
        ; kind, label, col, row, width, height, data, size, value
        [uilib.ControlKind::label, "&Name:", 2, 1, 0, 0, uilib.NULL, 0, 0],
        [uilib.ControlKind::input, uilib.NULL, 8, 1, 12, 0, &name, len(name) + 1, 0],
        [uilib.ControlKind::check, "&Verbose", 2, 3, 0, 0, uilib.NULL, 0, 0],
        [uilib.ControlKind::button, "&Ok", 2, 5, 0, 0, uilib.NULL, 0, 1]
    ]
    uilib.Dialog dialog = ["Settings", &&controls[0], len(controls), col, row, 22, 7, 1]
    ubyte button = uilib.dialog_run(&&dialog, &&style)  ; 0 when cancelled

    ubyte answer = uilib.msg_box("Exit", "Leave the make tool?", "&Yes|&No", &&style)

A control's col and row count from the dialog's upper left corner.  The
dialog changes the controls' values (and the fields' texts) in place;
STOP, or a button whose value is 0, cancels it and puts them back.  Tab
(CTRL-I on the C64) and shift-Tab, or the cursor keys that a control does
not use, move the focus; Return presses the first button.  Up and down
move over a radio button's options, and on to the next control at the
ends, without choosing one: Space chooses the one that has the focus (a
hotkey or a click chooses at once).  Radio button
options and message box buttons are labels separated by `|`; a message
box's lines are separated by `\n`, and it returns the number of the
button, or 255 for STOP.

Check boxes and radio buttons are drawn as text, `[x]` and `(*)`.  A
program with a font that has marks for them sets `uilib.marks`, and they
are drawn as a glyph, a space and the label; a menu item with
`uilib.MENU_CHECKED` in its flags shows the mark `checked` (`*` without
marks) before its label:

    uilib.Marks c64os_marks = [$6a, $6b, $6c, $6d, $71]  ; check box off, on,
    uilib.marks = &&c64os_marks                          ; radio off, on, check mark

The OSCII demo (below) uses C64 OS's.

## Status line and text views

    uilib.StatusItem[2] items = [
        ["F1 Menu", uilib.KEY_F1, CMD_MENU],    ; the first word is the key
        ["F5 Make", uilib.KEY_F5, CMD_MAKE]
    ]
    uilib.StatusLine status_line = [&&items[0], len(items), 24, &&style]
    uilib.statusline_draw(&&status_line)
    ubyte command = uilib.statusline_command(&&status_line, uilib.getkey())

A status item stands for one key with no modifiers: `statusline_command()`
compares only the key, so an item for `m` answers to a plain `m`.  For a
key with C= or CTRL, such as C=-M ("alt-m" on the X16), give the item the
key 0, which no key is (it is only shown), make its label at start from
the machine's name for C= (`uilib.MOD_CBM_LABEL`: "c=-", "alt-",
"mega-"), and find the command with `key_command()` and a
`uilib.KeyCommand` (the key, its `MOD_` bits, the command), as
`demo/term.p8` does:

    uilib.KeyCommand[1] keys = [['m', uilib.MOD_CBM, CMD_MENU]]
    str menu_label = "????????????"
    void strings.copy(uilib.MOD_CBM_LABEL, menu_label)
    void strings.append(menu_label, "m Menu")       ; "c=-m Menu", "alt-m Menu"
    items[0].label = menu_label                     ; and items[0].key = 0
    ...
    ubyte key = uilib.getkey()
    ubyte command = uilib.key_command(&&keys[0], len(keys), key)
    if command == 0
        command = uilib.statusline_command(&&status_line, key)

    uilib.TextBuffer log = [memory("log", 1024, 1), 1024, 0, 0]
    uilib.textbuf_clear(&&log)
    uilib.textbuf_line(&&log, "make hello")     ; drops the first lines when full
    uilib.TextView view = [&&log, "Log", col, row, 40, 20, 0, 0, false]
    uilib.textview_run(&&view, &&style, true)   ; true: start at the end

A text view shows a text buffer: lines that end with `\n`, up to 64 KB.
In a text view, up and down scroll a line, left and right (and Page Up
and Page Down) a page, Home and CLR (and End, and `KEY_BOTTOM`) go to the first and last line, and `<` and `>` scroll sideways.
`uilib.read_file_text(name, &&buffer)` (from `uilib_files`) reads a file
into a buffer, as much of it as fits; `textbuf_append()` adds bytes
without dropping any.

In an extended memory build a text buffer can be in the REU:
`uilib.textbuf_open(&&log, "mylog", 16384)` (after `uilib.init()`, before
`xmem.require()`) reserves it there under the program's name for it, and
does nothing in a main memory build.  The rest is the same; the view
reads the REU's text through a 256-byte cache.  So that the buffer takes
no main memory there, give it a size that follows the build:

    uilib.TextBuffer log = [memory("log", if uilib.XMEM 1 else 1024, 1), 1024, 0, 0]

## Widgets that stay on the screen

A list, an input field and a text view can stay on the screen while the
program goes on, several at once: the lobby of a network game, with its
rooms, its chat and the line to type in (`demo/lobby.p8`).  The program
owns the loop.  `uilib.pollkey()` gives a key, or 0 at once when there is
none, so that the program does its other work between keys; it gives
each key to the widget that has the focus, and the widget says what it
did with it:

    void uilib.list_open(&&rooms, &&style, false)     ; false: keep nothing under it
    void uilib.textview_open(&&chat, &&style, true, false)
    uilib.input_start(&&line_field)
    uilib.input_draw(&&line_field, uilib.input_cursor, false)
    repeat {
        ubyte key = uilib.pollkey()
        if key == 0 {
            network()                       ; the program's own work
            continue
        }
        when uilib.input_step(&&line_field, key) {
            uilib.STEP_DONE -> send(line)   ; Return
            uilib.STEP_CANCEL -> {}         ; STOP: the text as it was
            uilib.STEP_UNUSED -> keys(key)  ; Tab, F1: the program's keys
        }
    }

| Step routine | `STEP_DONE` (Return) | `STEP_CANCEL` (STOP/ESC) |
|---|---|---|
| `list_step(&&list, &&style, key)` | `list.selected` is chosen | |
| `input_step(&&field, key)` | the text is done | the text is put back as it was |
| `textview_step(&&view, &&style, key)` | | |

`STEP_USED` means the widget used the key and drew itself again;
`STEP_UNUSED` that the key is not for it (Tab, a function key, a command
key, and up and down at a list's first and last string), so the program
takes it.

- **Focus** is the program's business.  `list_draw(&&list, &&style,
  focused)` draws a list with or without its selection reversed; a field
  gets the focus with `input_start()` and
  `input_draw(&&field, uilib.input_cursor, false)`, and loses it with
  `input_draw(&&field, 255, false)`.  Only one field is edited at a time:
  its cursor, selection and undo text are kept in uilib, and
  `input_start()` starts them again.
- **Data that changes**: `list_set_items(&&list, &&style, &&items[0],
  count, focused)` gives the list its strings again and draws it; the
  selection stays at its number, or goes to the last string when the list
  got shorter.  `textview_add(&&view, &&style, text)` adds to the view's
  buffer and draws it: at the text's end if it showed the end before,
  else at the same lines (also when the buffer dropped its first lines).
- **The screen under them**: `list_open()` and `textview_open()` keep it
  only when their last argument is true; then `list_close()` and
  `textview_close()` put it back, in the opposite order to the opens (the
  saved screen is a stack).  A widget that is always on the screen keeps
  nothing.
- **Modal widgets meanwhile**: menus, dialogs and message boxes still
  wait in `getkey()`.  With `uilib_features.USE_IDLE` (not on the VIC-20),
  `getkey()` calls the program's `uilib.idle_routine` again and again
  while it waits (`uilib.idle_routine = &answer_network`), so that a
  "leave the room?" box does not stop the connection.  It must be short
  and leave the screen alone.

`list_run()`, `input_run()` and `textview_run()` are these routines with
a loop of `getkey()`.  A dialog runs its lists and fields with the lower
level `list_key()` and `input_key()`, which only change the widget.

## A terminal

`uilib_term` (imported on its own) is a window that shows what comes
from the other end as a terminal would: from a BBS, a serial port or
another program, in PETSCII (the Commodore screen editor's control codes)
or ANSI (a VT100's escape sequences).  The connection is the program's:
it hands the terminal the bytes it receives, and sends what the terminal
makes of a key.  So a test can feed it a file, and `demo/term.p8` has no
other end at all: what is typed comes back, and F3 and F5 play samples.

    %import uilib_term

    uilib.Terminal term
    term.title = "BBS"
    term.col = 0
    term.row = 0
    term.width = 40
    term.height = 24
    term.mode = uilib.TERM_ANSI         ; or uilib.TERM_PETSCII
    term.frameless = false              ; true: no frame, the text over all of it
    term.host = uilib.TERM_UTF8         ; ANSI above $7f: UTF-8, TERM_LATIN1 or TERM_CP437
    void uilib.term_open(&&term, &&style, false)    ; false: keep nothing under it
    repeat {
        if received() {
            uilib.term_write(&&term, buffer, count)     ; the bytes from the other end
            send(uilib.term_reply())                    ; its answers: "" for none
        }
        ubyte key = uilib.pollkey()
        if key != 0
            send(uilib.term_key(&&term, key))           ; a string: "" for none
    }

| Routine | What it does |
|---|---|
| `term_open(&&t, &&style, keep)` | draws the window, empty; false when it is not on the screen as a whole, or under 3x3 (1x1 frameless) |
| `term_write(&&t, bytes, count)`, `term_print(&&t, text)` | shows bytes that came from the other end |
| `term_key(&&t, key)` | the bytes a key sends, in the terminal's character set |
| `term_reply()` | the terminal's answers to the other end's questions since the last call, `""` for none |
| `term_focus(&&t, focused)` | shows or hides the cursor, when the focus moves to another widget |
| `term_clear(&&t)` | clears the window |
| `term_close(&&t)` | puts back the screen under it, when `keep` kept it |

- **PETSCII**: the colour codes, reverse on and off, the cursor keys,
  Home, CLR, DEL and INST, and Return (which also ends reverse).  After a
  line's last column the cursor moves as the C64's KERNAL has it (tried in
  VICE): left, DEL, right and up go from the next line's start (left and
  DEL to the last column), and down, Return and the next character to the
  next line, once.  `$0e` and `$8e` (the lowercase and the uppercase set,
  which C64 BBSes send) set `t.upper` and `t.charset_changed`: the program
  switches the screen's set (`txt.uppercase()`, `txt.lowercase()`), clears
  `t.charset_changed`, and goes back to the lowercase set while a menu is up,
  as the `term` demo does (not in ISO, which has one set).  `$08` and `$09`
  (the lock) are left out.  The
  keys are sent as they are (uilib's `KEY_` codes are PETSCII's), but End,
  Page Up, Page Down and `KEY_BOTTOM`, which PETSCII has not, send nothing.
  C= with a letter sends nothing (the program reads the C= keys it wants
  first), or with `t.cbm_graphics` the graphics character that a
  Commodore's keyboard types for it (`cbm_graphic()`; not on the F256 and
  the Picocomputer).
- **ANSI**: CR, LF, BS and Tab; `ESC [` with `A`-`G`, `H`, `f`, `d`
  (the cursor), `J`, `K`, `X` (erasing), `L`, `M` (lines in and out), `@`,
  `P` (characters in and out), `S`, `T` (scrolling up and down), `r`
  (the scrolling region: LF, `ESC D`, `ESC E`, `ESC M`, `L`, `M`, `S` and
  `T` scroll only its lines; `ESC [ r` and `ESC c` make it the whole
  window again), `s`, `u`, `m` (bold, reverse, the eight colours and the
  bright ones), `b` (the last character again), `I` and `Z` (tab stops
  on and back, every 8 columns), and `h`/`l` with `4` (insert mode),
  `?1` (the cursor keys send `ESC O A` to `D`, Home `ESC O H` and End
  `ESC O F`, as `vt100` and `xterm` want), `?7` (wrapping: off, the last
  column takes what comes after it), `?25` (the cursor), `?47`, `?1047`
  and `?1049` (the other screen: cleared, and the first one's text back
  after it, when the save stack had room for it, on `?1049` its cursor
  too; a widget opened before it and closed while it is up would take
  that text, as the save stack is a stack); `ESC 7`, `8`, `D`, `M`, `E`
  and `c`.  Bold in the default colour is `t.bright`, which `term_open()`
  makes ANSI's bright white (set it after `term_open()` for another).
  The 256 colours (`38;5;n`) and exact ones (`38;2;r;g;b`, which fish 4
  sends) are the nearest of the machine's 16 colours themselves, by the
  differences of red, green and blue and of their hues (brown and the
  middle gray too, which ANSI's 16 have not); a clear colour is not made a
  gray.  It takes some 4 ms on a C64.  Powerline's arrows and branch, in
  many prompts, are drawn as arrows and a tee.  Backgrounds (`40`-`47`,
  `100`-`107`, `49`, `48;5;n` and `48;2;r;g;b`) are drawn where cells have a background of their
  own (the X16, the F256 and the Picocomputer: `HAS_CELL_BACKGROUND`),
  and erased lines and reversed text take them; the default is the
  window's (`t.default_paper`, from `term_open()`).  Elsewhere black text
  on a background shows as reverse in the background's colour, so that a
  status bar (`ESC [ 30 ; 47 m`) can be read, and the other backgrounds
  are left out.  Where cells have backgrounds, text in the window's
  background's colour on it (a host's black on a black screen) is
  `uilib.term_instead`'s colour when the program gives one (a colour byte;
  `TERM_DEFAULT`, the default, leaves it so; PETSCII's colour codes too),
  and the default colour on a background of the same colour is in the
  window's background's colour.  The rest is read and left out: sequences with `<`
  `=` `>` `?` other than `h` and `l` (fish 4 asks `ESC [ ? u` and
  `ESC [ > 4 ; 1 m`), and the strings of `ESC P`, `X`, `^` and `_`, to
  their end, as `ESC ]`'s.  Return sends CR, DEL
  BS (`$7f` with `t.del_7f`, as `linux`'s terminfo has it), STOP/ESC ESC,
  the cursor keys, Home, End, Insert, Page Up and Page Down and F1 to F12
  a VT220's sequences, and CTRL with a letter its control code.  C= (Alt)
  with a key sends nothing, or with `t.meta` ESC and the key (Meta, as
  Emacs and readline take it): the program reads the C= keys it wants
  for itself first.  On a
  PETSCII keyboard the characters PETSCII has no key for are on C64 OS's
  keys: shift `*` sends `` ` ``, shift `+` `{`, shift pound `|`, shift
  `-` `}`, shift up arrow `~` (pound, up arrow and left arrow are `\`,
  `^` and `_`).  (The X16's PC keyboard types none of `\ | _ { } ~` in
  PETSCII: its KERNAL has no PETSCII code for them.  Its ISO build does.)
- **Answers**: `ESC [ 6 n` (where is the cursor?) is answered
  `ESC [ row ; col R` (in the window's inside, from 1), `ESC [ 5 n`
  `ESC [ 0 n`, and `ESC [ c` `ESC [ ? 6 c` (a VT102, as Linux's console
  says): BBSes ask, to find out whether the caller has ANSI, and some
  programs, for the screen's size.  `term_write()` keeps them, up to 32
  bytes (`TERM_REPLY_SIZE`: an answer that does not fit is dropped,
  whole), and `term_reply()` gives
  them to the program to send, after each `term_write()`.  A BEL sets
  `t.bell`, for the program to sound or flash, and to clear.
- **The character sets** are converted, whatever the program's is: ANSI's
  ASCII and PETSCII on a PETSCII screen, and on an ISO screen (the X16's
  ISO builds, the Picocomputer, the F256), and the letters typed the other
  way.  PETSCII's graphics show only on a PETSCII screen.  ANSI's bytes
  above `$7f` are `t.host`'s: Latin-1 (`TERM_LATIN1`, the default),
  UTF-8 (`TERM_UTF8`, what a Linux host sends) or code page 437
  (`TERM_CP437`, a BBS's).  In UTF-8 a character takes a cell, and the
  wide ones (CJK, emoji) two: `?` and a space; a character cut short is a
  `?`.  Latin-1's characters show as ISO on an ISO screen; on a PETSCII
  one its letters show without their accents (`cafe`), the no-break space
  as a space and the rest as `?`.  An ISO program's keys above `$7f` are
  sent in the host's set.
- **Lines and blocks**: DEC line drawing (`ESC ( 0` and `ESC ( B`, and
  G1's, `ESC ) 0`, with SO and SI), code page 437 (the host's, or
  `ESC [ 11 m` to `ESC [ 10 m`, the `linux` and `ansi` terminfo's), and
  UTF-8's (U+2500 to U+259F, arrows, `•`, `◆`, `π`, `≤`, `≥`, `≠`) are
  drawn as the screen's own glyphs: single and double lines, corners,
  tees, shades, blocks and half blocks, round corners, arrows.  Each
  platform has the nearest of its font (`term_glyph()`, in its
  `uilib_term_platform.p8`): the Picocomputer's font is code page 437 and
  has nearly all; the F256's has thick lines for the double ones, round
  corners, triangles for the arrows; the Commodore lowercase set has
  single lines, half blocks and a checkerboard for the shades, ↑ and ←,
  and ncurses's ASCII (`v`, `>`, `+`, `*`) for the others; the X16's ISO
  font has no lines, so `-`, `|` and `+`.  A program with a font of its
  own (OSCII, say) points `t.glyphs` at its table: a screen code for each
  glyph, `TERM_GLYPHS + 1` of them in the order of the `G_` constants in
  `uilib_term.p8` (the first for none, `?`); `NULL`, the platform's.  It
  can change it whenever it changes the font.  UTF-8's quotes and dashes are
  ASCII's, and the other characters `?`.  `USE_TERM_GLYPHS` off (about
  1.1 KB on the C64) makes them all `?`.  A program's own strings for the terminal are `iso:` or
  `petscii:` strings, with LF as `\x0a` (`p8c` makes `\n` the machine's
  new line, 13 on a Commodore, in an `iso:` string too).
- **Without a frame** (`frameless`) the text fills the window from
  `col`, `row`: a full-screen terminal of 40 or 80 columns, as hosts lay
  out for.  The title is not drawn.  After `term_open()`, `t.cols` and
  `t.rows` are the inside's size (the window's, less the frame), the
  size to tell a telnet host.
- **Parameters**: an escape sequence keeps sixteen (`TERM_PARAMS`), the
  rest are dropped.  A colour of 256 (`38;5;n`) or of red, green and blue
  (`38;2;r;g;b`, and `48`'s) takes its numbers with it, and is the
  nearest of the 16.
- **The cursor** is the cell under it in reverse video.  The window has
  to be on the screen as a whole, and keeps nothing of what scrolls out
  of it.  It scrolls a row at a time with the platform's `copy_cells()`:
  in screen memory on the C64, the C128 and the Plus/4, with VERA's two
  data ports on the X16, the RIA's two ports on the Picocomputer, the
  text and colour pages on the F256; a cell at a time on the others.  A
  scroll of a full 80x60 window on the X16 takes about 132,000 cycles
  (60 a second; `make bench-term`), of 40x23 on the C64 2.7 jiffies.
  A run of printable characters (up to a control code, an escape sequence
  or the line's end) is drawn at once: the colours worked out once, ASCII
  turned into screen codes from a table, and the cells put with the
  platform's `put_cells()` (VERA's address set once on the X16, screen
  memory on the C64 and the C128, a cell at a time on the others).  On
  the X16 a character takes about 290 cycles (27,000 a second); on the C64
  40 lines of 38 take 37 jiffies (2,500 a second).
  **Jump scrolling**: a line feed on the last line scrolls the lines
  with it at once that come after it in the same `term_write()`, with
  nothing between them that moves the cursor (printable characters, CR,
  BS, Tab, `ESC [ ... K` and colours, but not a background's, go): ten
  lines in one write take about 22,000 cycles a line on the X16, 123,000
  a line at a time (`make bench-term`).  What is on the screen at the end
  is the same; set `t.smooth` for a line at a time.  `ESC [ n L`, `M`,
  `S` and `T` move their lines once too.
- **Sizes** on the C64: about 4 KB, of which ANSI is 1.9 KB and PETSCII
  340 bytes; `USE_TERM_ANSI` or `USE_TERM_PETSCII` off leaves one out.

## Features and sizes

uilib's optional features and the sizes of its buffers are constants in
`src/uilib_features.p8`.  A program that wants other values puts its own
`uilib_features.p8`, with the same block and every constant, in a
directory that comes before uilib's in `-srcdirs`: the compiler takes a
module from the first directory that has it.  A feature that is off is
left out of the program, code and buffer.

| Constant | Default | What it is |
|---|---|---|
| `USE_XMEM` | `xmem.OVERLAYS or uilib.XMEM_ALWAYS` | the save stack and text buffers in the REU (below) |
| `XMEM_SAVE_SIZE` | 16384 | extended memory bytes for the save stack |
| `USE_KEYBOARD` | `keyboard.AVAILABLE` (the C64, VIC-20, X16) | the keyboard scanner (about 1.5 KB) |
| `USE_SHORTCUTS` | off on the VIC-20 | menus show key commands (about 300 bytes) |
| `USE_CLIPBOARD` | on | the edit keys and the clipboard (about 400 bytes) |
| `CLIPBOARD_SIZE` | 128, 64 on the VIC-20 | the clipboard's bytes |
| `USE_LINE_ENDS` | off on the VIC-20 and the PET | the editor reads and writes a file's line ends as they are (about 1 KB) |
| `USE_CHARSET` | off on the VIC-20 and the PET | the editor translates a file in the other character set (about 210 bytes) |
| `USE_EDIT_SELECT` | off on the VIC-20 and the PET | the editor's selection: shift with the cursor keys, and calls for the program's clipboard (about 1.1 KB on the C64) |
| `EDIT_TAB_WIDTH` | 4 | the editor's Tab inserts spaces to the next stop, every this many columns, and shift-Tab deletes them; 0 leaves Tab to the program |
| `CHARSET_OSCII` | off | the translation changes the letters only (a font with `` _ ` { \| } ~ `` at their ASCII codes, such as OSCII) |
| `USE_MOUSE` | on the X16 (the only machine with a mouse yet) | clicks in menus, lists, dialogs, input fields, the editor and the status line, drags, and the wheel (about 1.7 KB, and 360 bytes more with the editor) |
| `USE_IDLE` | off on the VIC-20 | `getkey()` calls `uilib.idle_routine` while it waits (about 60 bytes) |
| `USE_KEY_ROUTINE` | true, false on the VIC-20 | `key_routine`: keys from the program before the keyboard (below) |
| `USE_TERM_ANSI`, `USE_TERM_PETSCII` | on | the terminal's character sets (`uilib_term`, A terminal): ANSI about 1.9 KB, PETSCII 340 bytes |
| `USE_TERM_GLYPHS` | on | the terminal's lines and blocks (DEC line drawing, code page 437, UTF-8's) as the screen's glyphs, about 1.1 KB; off, `?` |
| `SAVE_SIZE` | the machine's: 6144 on the Picocomputer, 4096 on the X16, MEGA65 and F256, 2048 on the Plus/4, 1536 on the C64 and C128, 1024 on the PET, 768 on the VIC-20: each holds a whole screen | the save stack in main memory, for the screen under menus, dialogs and kept windows (not used with `USE_XMEM`): a cell's character and its colour, which takes 4 bits on the C64, C128 and VIC-20 and nothing on the PET |
| `SAVE_AT` | 0 | where the save stack is: 0 for its own memory in the program (`uilib_save`), or an address that the program gives it (not the C64's I/O). On the C64 it may be under the BASIC or KERNAL ROM (`$e000` with a screen and fonts elsewhere): the ROMs are off, interrupts held, a row at a time while it is read and written; 1.5 KB less in the program |
| `INPUT_UNDO_AT`, `DIALOG_UNDO_AT`, `CLIPBOARD_AT` | 0 | where the input field's undo buffer, the dialog's and the clipboard are (640 bytes together on the C64): 0 for their own memory in the program, or an address of ordinary RAM that the program gives them, not under a ROM (the C64's `$0400`-`$07ff` when the screen is elsewhere, as with the OSCII font). The clipboard there is emptied by the first `init()` |
| `INPUT_UNDO_SIZE` | 256 | an input field's text as it was, for STOP and C=-Z: a field of more bytes has no undo |
| `DIALOG_UNDO_SIZE` | 256 | a dialog's values as they were, for Cancel: the controls that do not fit keep their changes |
| `FILES_BUFFER_SIZE` | 2048, 768 on the VIC-20 | the file picker's names (in extended memory with `USE_XMEM`) |
| `FILES_MAX` | 128, 48 on the VIC-20 | the most files it shows |
| `USE_FILES_SORT` | true, false on the VIC-20 | the file picker's names sorted by name (370 bytes; 760 with `USE_XMEM`) |
| `USE_SHIFT_SPACE` | false | shift-space types `$a0` in input fields and the editor (off: a space; see below) |
| `USE_SHOW_SPACES` | true | `$a0` (and PETSCII's `$e0`) shown as a reversed space in input fields and the editor |

The defaults depend on the machine (`sys.target`) where the VIC-20's 24 KB
need it; a program's own copy gives plain values.

A program that opens no menus, dialogs or message boxes, and no list or
text view with `keep` (such as one with only the widgets that stay on the
screen), can give `SAVE_SIZE` 1: about 4 KB more on the X16, 1.5 KB on the
C64.  A window that does not fit in the save stack still opens, but what
was under it is not put back when it closes: the program draws it again.
`INPUT_UNDO_SIZE` of 1 leaves undo out of every field (about 50 bytes
of code check a field's size against it when it is under 256), and
`DIALOG_UNDO_SIZE` of 1 makes Cancel keep every change.

## Extended memory

`USE_XMEM` keeps the screen under menus, dialogs, lists and text views
in extended memory, through the compiler's `xmem` and `xrects` modules:
the REU on the C64 and the C128 (40 columns).  The 2 KB buffer in main
memory goes, and saving and restoring a window is about three times as
fast.  Text buffers opened with `textbuf_open()` go there too (see
above): the demo's REU builds keep an 8 KB log and up to 32 KB of a file
in the REU, where the main memory builds have 1 KB and 2 KB.  So do the
file picker's names and where each begins (`FILES_BUFFER_SIZE` and
`FILES_MAX` words, 2.3 KB of main memory): its lists, and the list in
Save as, bring in only the names they show (`list_far()`, into a
51-byte buffer; the name `file_pick()` returns is that buffer, until a
list of files is drawn again).
`uilib.XMEM` is a constant that is true in such a build.

Its default is `xmem.OVERLAYS`: on when the program has overlays in the
REU.  Such a program needs the REU anyway and has `xmem`'s code already,
so the REU costs it nothing more, and there is nothing to set.  A program
without overlays stays a main memory build and pays nothing.  One without
overlays can still set `USE_XMEM = true` in its own copy of the module;
it then brings in `xmem`'s code (about 5.4 KB, so for now the save stack
alone does not make such a program smaller) and needs an REU.  It is on
too where the platform's `XMEM_ALWAYS` says so: on the Picocomputer,
whose screen is in XRAM, which `xmem` gives out (see "The Picocomputer
6502"), on the X16, whose banked RAM every machine has, and on the
F256, which has 448 KB beyond the program's 64 KB (see "The F256"):
there the save stack and the file picker's names leave the main memory,
for about 3 KB of `xmem`'s code.

`uilib.init()` reserves
`XMEM_SAVE_SIZE` bytes (16 KB) of the REU under the name `uilib_save`; the
program then stops when there is no REU, or too small a one:

    uilib.init()
    if uilib.XMEM and not xmem.require()
        return              ; it said "needs an reu of at least 128 kb"

(With overlays, this check comes before the first call into one, which
would also stop without an REU.)

On the Commander X16 and the MEGA65 `xmem` is their own extended memory
(the X16's banked RAM), and the screen is in the video chip, which
`xrects` cannot copy: there `USE_XMEM` reserves `uilib_save` in it too,
and the cells under a window are read as without extended memory and
copied there a row at a time, through an 80-byte buffer of main memory
(`uilib.SAVE_COPY`; `uilib.SAVE_XMEM`, the `xrects` way, is false, from
the platform's `SCREEN_IN_MEMORY`).  The 4 KB save buffer goes, and 16
KB hold a full screen of 80 by 60.  (Without `USE_XMEM` a window too
large for the 4 KB is not restored: the program draws over it again.)
On the machines without
`xmem` (`xmem.AVAILABLE` is false) the switch does nothing.  `demo/xmem/uilib_features.p8` turns
it on for the demos' REU builds without overlays,
`build/<demo>-c64reu.prg` and `build/<demo>-c128reu.prg`, and for their
MEGA65 builds in its attic RAM, `build/<demo>-mega65xmem.prg`.  The
editor's plain MEGA65 build has a `uilib_features.p8` of its own
(`demo/edit-mega65/`) with a 1 KB save stack, so that about 6 KB are left
for the text and its undo log.  Its attic RAM build keeps the text in the
page store: see "The text in the REU: the page store" below.

## ISO on the Commander X16

The X16 can show ISO-8859-15 (Latin-1 with the euro) instead of PETSCII.
uilib does that when the program is built with p8c's `-encoding iso`:
then every string and character, uilib's too, is ISO, and `uilib.ISO`
is true (a constant: `sys.target == 16 and 'a' == $61`).  Nothing else
is set; `uilib.init()` switches the screen to the ISO character set
(`txt.iso()`).

    p8c -target cx16 -encoding iso -srcdirs ... program.p8

(`%encoding iso` in the program's own module is not enough: uilib's
strings would stay PETSCII.)  What changes:

- characters go to the screen as they are (no PETSCII conversion), and
  the input fields and the editor take the Latin-1 letters;
- the ISO font has no box lines and no shade: the themes are of `+`, `-`
  and `|` (`theme3` of `#`), `GLYPH_SHADE` is a middle dot and
  `GLYPH_BLOCK` is `#`;
- reverse video swaps the colours of a cell, as on the F256, instead of
  using the reversed half of the font, which ISO does not have.  Such a
  cell needs the screen's background colour: `uilib.init()` reads it from
  the top left corner into `uilib.background`, and a program that
  changes the background after `init()` sets it too;
- Alt with a letter gives the letter itself, and CTRL with a letter its
  code (1-26); hotkeys and key commands are compared in lowercase.
- the drive's commands stay PETSCII (`petscii:"s:"`, `petscii:",s,w"`
  in uilib, as in `diskio`); a file's name goes to the drive as it is.

`make` builds the demos so too, `build/<demo>-cx16iso.prg`, and
`make check` checks them (`make check-iso`).  The other machines are
PETSCII (the F256 and the Picocomputer are always ISO: `uilib.ISO` is
true there).

## The Plus/4

The Plus/4's demos are built for the library's `plus4ram` target
(`PTARGET_plus4` in the `Makefile`), not `plus4`: the program runs with
the ROMs switched out, and has the RAM up to the I/O at `$fd00`, where
`plus4` has to end at `$8000` (the menu demo ends at about `$a100`, the
editor at `$ae00`, and the editor's text has the rest).  `ram_top()` is
`$fd00` there, and `$8000` when the ROMs are in (TED's `$ff13`).  At the
start the library puts a copy of the KERNAL's jump table in the RAM
under it, each entry switching the ROMs in for the call and out again,
so the KERNAL is called as on the other machines; the interrupt and
the library's handlers (the keyboard scanner's) switch the same way.
The KERNAL reads a file's name from the RAM under the ROMs, so a name
may be anywhere.  The target's file in p8p8's library
(`targets/plus4ram/target.properties`) says what does not work so:
`PRIMM`, `BRK`, and an interrupt handler a program puts in `CINV`
itself.  A C16 (16 KB) cannot run these programs: they return to BASIC
at once.

The screen (`$0c00`) and its colours (`$0800`) are in the CPU's memory,
so `SCREEN_IN_MEMORY` is true, as on the C64.  The test scripts run in
`xplus4` (`make test-plus4`; uictl's `--kind plus4`).

## The F256

p8c's `f256` target, for the F256K and F256K2 (and the Jr.) under the
MicroKernel: `make` builds `build/<demo>-f256.pgz`, which SuperBASIC's
`/- name` runs from the SD card (`make emu-f256` puts it on the card
image in `../f256` and starts MAME's F256K there).  The screen is 80 by
60, in ISO, with the font's box lines (`theme1` thin, `theme2` thick,
`theme5` with round corners), its checkerboard and block for shadows, and
the C64's colours, which the library loads at the start.

The kernel gives a key as an event, and the modifier keys as events of
their own; the library's `f256.key_get()` gives each key with its raw
code (`f256.key_raw`) and the modifiers held (`f256.key_mods`), which
uilib reads so:

| Keys | uilib |
|---|---|
| Alt or FOENIX with a letter | the letter with `MOD_CBM` (Alt-X opens a menu) |
| CTRL with a letter | the letter with `MOD_CTRL` |
| shift with a cursor key | the key with `MOD_SHIFT` (it selects) |
| shift-HOME, CTRL-HOME | `KEY_END`, `KEY_CLR` (the top) |
| CTRL-shift-HOME (CTRL-End), Alt-HOME | `KEY_BOTTOM` (the end of the text) |
| CTRL with up and down | `KEY_PAGE_UP`, `KEY_PAGE_DOWN` |
| shift-DEL, shift-TAB | `KEY_INSERT`, `KEY_BACKTAB` |
| RUN/STOP (shift-RUN/STOP is ESC) | `KEY_ESCAPE` |

The files are the SD card's current directory (`diskio.drivenumber` 0),
through `diskio`, which asks the kernel; a name may be a path (the file
module is the Picocomputer's: `src/diskfiles/`).  The IEC
drives (1 and 2) have not been tried, and `drive_choose()` lists none:
it knows Commodore device numbers.  The mouse is not read yet.

Every F256 has 448 KB of RAM beyond the program's 64 KB, which the
library's `xmem` gives out, so `xmem` is in every build (the platform's
`XMEM_ALWAYS`): the save stack (16 KB, `XMEM_SAVE_SIZE`) and the file
picker's names are there.  `xmem` copies through the window at
`$a000`-`$bfff`, so such a program ends below `$a000`, and `ram_top()`
is `$a000`.  The editor keeps its text there too, in the page store
(`src/store/f256/uilib_editstore.p8`), as on the X16; with it the edit
demo fits below `$a000` only with overlays
(`demo/edit-f256/edit_overlays.p8`: the dialogs and file commands, and
Find and Go to), which are segments of its own `.pgz` and run in the
same window.  So, as on the X16, what reads or writes the text's bytes
stays in main memory (see "The text in banked RAM").

`make test-f256` runs the scripts in MAME's F256K without a window: uictl
starts it (`uictl.py f256`, with the MAME that has the machine, its ROM
set and an SD card image: `F256_DIR`, `../f256` by default, or
`F256_MAME`, `F256_ROMS` and `F256_SDCARD`) with the program alone on a
copy of the card, and a Lua script in MAME (`tools/f256ctl.lua`) presses
the keys on the keyboard's matrix and reads the screen; the machine runs
only while uictl lets it, as the Picocomputer's emulator does.  The
ROM set is `~/Emulation/F256/roms-kernel-2026-12` where it is there
(`F256_NEW_ROMS`), with a newer MicroKernel: with the January 2025
kernel's, MAME can hang when the machine starts again after a program, so
SuperBASIC does not come back and a script's `ended` fails.

## The Picocomputer 6502

p8c's `rp6502` target: `make` builds `build/<demo>-rp6502.rp6502`, the
machine's ROM file, and `make emu-rp6502` runs one in `rp6502-emu`.

**The screen.**  The machine's console is a terminal, which cannot be
read back, so `uilib.init()` puts up a screen of its own: the video's
characters (mode 1) on a canvas of 640 by 480, 80 columns of 30 rows in
the font of 8 by 16, cleared to `uilib.text_color` (white) on
`uilib.background` (blue).  `uilib.done()` gives the canvas back to the
console.  The screen is in XRAM, in regions that `uilib.init()` reserves
from `xmem` (`xmem.init()` first, if the program has not called it), so
a program that uses XRAM itself asks `xmem` for it too, and finds these
by name:

| `xmem` region | bytes | address | |
|---|---|---|---|
| `screen` | 4800 | `uilib.screen_xram` | the cells: a character and a byte of two colours each |
| `screen.conf` | 48 | `uilib.config_xram` | the mode's config |
| | | `uilib.palette_xram` | its sixteen colours, 16 bytes into `screen.conf`: the C64's, so `COLOR_BLUE` is the C64's blue |

`xmem` is the library's extended memory in every build here
(`XMEM_ALWAYS`, the default of `USE_XMEM`): the screen under menus (16
KB of `uilib_save`), the file picker's names and the text buffers are in
XRAM too, and the 6 KB save buffer of main memory goes.  `xmem.require()`
is always true on this machine.  A program that turns `USE_XMEM` off in
its own `uilib_features.p8` keeps the save stack in main memory, but the
screen is still reserved from `xmem`.

What `txt` prints still goes to the console, which is not seen while
uilib's screen is up.

**Characters.**  The font is the machine's own, code page 437, which has
box lines: `theme1` is single lines, `theme2` double, `theme3` solid,
`theme4` half blocks, `theme5` single lines with double ones across, and
`GLYPH_SHADE` and `GLYPH_BLOCK` are the font's shade and block.  Strings
are ISO 8859-15, as on the X16 in ISO; `screen_char()` draws a Latin-1
letter as code page 437 has it (or the plain letter where it has none),
and a letter typed on the keyboard comes back in ISO.  Reverse video
swaps a cell's colours, as in the X16's ISO.

**Keys** come from the console as a terminal sends them, and `getkey()`
turns them into uilib's codes: the cursor keys, Home (with shift or Ctrl
`KEY_CLR`, with Alt `KEY_BOTTOM`), Insert, F1 to F12, Tab and shift-Tab, Backspace as
`KEY_DELETE`, and ESC as STOP.  Alt counts as C= (`MENU_MODS`, `"alt-x"`
in a menu), and Ctrl with a letter is the letter with `MOD_CTRL`
(Ctrl-C too).  Shift, Alt and Ctrl with the cursor and function keys are
in `key_mods`, so shift with a cursor key selects.  End, Page Up and
Page Down are `KEY_END`, `KEY_PAGE_UP` and `KEY_PAGE_DOWN` (Ctrl-End
`KEY_BOTTOM`); Delete has no
uilib code yet and is left out.

**Files** are the current directory's (`diskio`, the system's calls).
There are no drive numbers: `drive_choose()` finds none, and Save as
says "Files" without one.  New texts get the machine's line end, LF.

**Tests.**  `make test-rp6502` runs the scripts of `test/` against its
builds: `tools/uictl.py rp6502 --rom <file>` starts `rp6502-emu` with
the program in a new directory of its own (its current directory, for
the file picker), types into the console as a terminal does, and reads
uilib's screen from XRAM, where `xmem`'s catalog says `screen` is.  The emulator runs only when uictl lets
frames pass, so a script takes no longer than it needs.

## A font of its own: OSCII (C64)

`demo/osciiui.p8` (`make emu-c64 DEMO=osciiui`, the C64 only) runs uilib
with OSCII, from the `oscii` library (`p8ug/prog8oscii`, a
dev-dependency of uilib in `p8lib.toml`: only the demo uses it, a
program that uses uilib does not get it; `p8lib docs oscii`): the C64 OS
character set, which has the ASCII characters PETSCII lacks (`` \ ^ _ `
{ | } ~ ``) and C64 OS's glyphs for user interfaces (arrows, check boxes,
radio buttons, the clock, the Commodore logo ...) at `$61`-`$76`, with box
lines in its custom characters (`$77`-`$7f`, reversed at `$f7`-`$ff`).
The demo makes a theme of the library's box codes (`oscii.BOX_UL` ...;
the tees facing down and up are the cross, as no C64 OS glyph is given
up for them), with C64 OS's diagonal stripes for the desktop, and C64
OS's check boxes, radio buttons and check mark as `uilib.marks`.  File,
About and Quit; Show, Glyphs and Ascii; and Options, Settings (a dialog),
C64 OS marks (them or uilib's text marks) and Stripes (the desktop) show
what it has.

`oscii.expand()` writes the font: the program carries its lower half
(1 KB) and makes the upper half, the reverse but for three characters.
`oscii_vic.start()` shows it on a moved screen and `oscii_vic.stop()`
goes back.  The font goes into the RAM under the KERNAL at `$f800` and
the screen to `$c800` (the VIC-II's bank 3).  A program with overlays
has its overlay window at `$c000`-`$cfdf`, where that screen is, and the
rest of bank 3 has no room for one (the CPU reaches the I/O chips at
`$d000` and reads the KERNAL at `$e000`), so then the font goes to
`$b000` and the screen to `$b800`, in bank 2 (`main.CHARS`,
`main.SCREEN`).  The demo's REU build (`make emu-c64reu DEMO=osciiui`)
has its Show windows in an overlay to try that; the plain build is made
with `-nooverlays`.  The overlay is in `build/osciiui-c64reu.non`, which
goes on the disk with the program.  The KERNAL follows `HIBASE`, and
`txt` (so uilib) its row table `txt.setchr._screenrows`, which
`oscii_vic` moves.  `txt.setcc` takes the colour's row from its own
table, so it is right on a moved screen (p8p8's library, since
2026-12-08); the screen's fill and scroll routines are not, and uilib
does not use them.  On the C64 `uilib.SCREEN_RAM` is a variable, which
such a program sets, so that an REU build saves the moved screen.  A
program whose editor reads and writes ASCII files with this font sets
`CHARSET_OSCII` ("Line ends and the character set").

## The editor

    %import uilib_edit

    main {
        uilib.EditView view = ["name", 0, 0, 40, 23]   ; title, col, row, width, height

        sub start() {
            uilib.init()
            if not uilib.edit_init(sys.progend(), uilib.ram_top())  ; the text's memory
                return                                  ; (the page store: no REU)
            repeat {
                ubyte key = uilib.edit_run(&&view, &&style)
                ...                                     ; a key it did not take
            }
        }
    }

`uilib_edit` edits a text in a window.  The text is in p8vi's text store
(`src/store/`, the block `uilib_store`), in the main memory given to
`edit_init()`: `sys.progend()` to the platform's `ram_top()` is all the
memory after the program.  `edit_run()` takes the cursor keys,
Home (the start of the line), CLR and CTRL-Home (the start of the text),
`KEY_BOTTOM`, CTRL-End or C=-Home (the end of the text), End (the end
of the line), Page Up and Page Down (a window up and down, keeping the
column), DEL, Return, Tab and shift-Tab (spaces to the next tab stop,
and back) and characters, and returns any other key (STOP, a function
key, a key with C= or CTRL) for the program to do: open, save, quit.  The next
`edit_run()` draws the window again.  `edit_load(name)` reads a file into
the text (`uilib.edit_cut` when it did not all fit), `edit_save(name)`
writes it, `edit_new()` empties it, and `uilib_store.modified` says whether
it was changed since.  A long line scrolls sideways.  `edit_undo()` undoes
the last run of typing or of deleting, and redoes it when called again
(C=-Z in the demo).

### Selecting, and the clipboard

With `uilib_features.USE_EDIT_SELECT` (on but on the VIC-20 and the
PET), shift with a cursor key, Home, End, Page Up or Page Down selects,
from where the cursor was, where the platform's `SHIFT_SELECTS` says
that shift with them can be told: the X16, the C128, the Plus/4, the
MEGA65, the Picocomputer, and the C64 with its keyboard scanner
(`USE_KEYBOARD`), left shift (right shift turns the two CRSR keys
around).  The selection is drawn reversed, a line's end in it as a
space, and the cursor is not drawn while there is one.  A character,
Return or Tab takes its place (one change for `edit_undo()`), DEL
deletes it, left and right end it at its start and end (as on the
Mac), and another key that moves ends it where it goes.

The clipboard is the program's, so that it can be as big as it likes
(uilib's, for the input fields, is 128 bytes):

| Call | |
|---|---|
| `edit_selection() -> uword, uword` | the selection's start and length (0: none); `uilib_store.copy_out(start, count, buffer)` copies it |
| `edit_select(start, end)` | selects from start up to end, with the cursor at end: `edit_select(0, uilib_store.length())` is C=-A |
| `edit_delete_selection() -> bool` | deletes it (C=-X after the copy): false when there is none |
| `edit_insert(bytes, count) -> bool` | puts count bytes in place of the selection, or at the cursor (C=-V), the cursor after them: false when the text has no room, and nothing changes |

The edit demo has C=-A, C=-C, C=-X and C=-V, with uilib's clipboard: a
longer selection is copied as far as it fits.  The store keeps a third
mark (`uilib.EDIT_ANCHOR`) for the selection, which moves with the text
as the others do.

### The cursor's position, go to, find

- `edit_line()` and `edit_col()` are the cursor's line and column,
  counted from 1, for a status line.  `edit_line()` counts from the line
  it knew at its last call, so after a key it looks at a line or two.
  It counts from the start only when the text changed before that line
  (two lines joined above it, undo), which it learns from the store's
  change tracking (`uilib_store.change_start`; it calls
  `change_reset()`).  The page store counts from its pages' line counts,
  the gap buffer through the text.
- Before `edit_run()` waits for a key, it looks whether the cursor
  moved or the text changed since it last looked (and it does when it
  starts).  If so, it sets `uilib.edit_moved`, which the program clears,
  and calls the subroutine at `uilib.edit_on_move` (0: none).  The
  demo draws "12:5" there:

      uilib.edit_on_move = &show_position
      sub show_position() {
          uilib.edit_moved = false
          ...  uilib.edit_line()  ...  uilib.edit_col()  ...
      }

- `edit_goto(line, col)` puts the cursor there.  A line past the end
  means the last line, and a column past a line's end means its end.
  When the line is not in the window, the next `edit_run()` shows it
  with a third of the window's lines above it; when it is, the window
  stays.  It is false when the text is empty.  For a compiler's
  "file:line:col", and for a Go to line command (C=-L in the demo).
- `edit_find(pattern, forward, ignore_case)` looks for 1 to
  `uilib.EDIT_FIND_MAX` (32) characters within a line, from the cursor.
  Forward, it finds the first match that starts after the cursor;
  backward, the last that starts before it.  At the end of the text it
  goes on from the other end, once.  It puts the cursor at the start of
  the match and shows it as `edit_goto()` does.  It is false when there
  is no match, and then the cursor stays.  With `ignore_case`, A-Z and
  a-z are the same; in PETSCII the capitals are $c1-$da and $61-$7a,
  and in ISO the Latin-1 capitals ($c0-$de, except $d7) count too.  The
  editor keeps only the last pattern, which `edit_find()` gives it; the
  program has the dialog and the keys (C=-F, and C=-G and C=-H to find
  the next one and the one before, in the demo).  It reads the text
  through the store, 256 bytes at a time, into the editor's line buffer
  in main memory.  So it works the same with both stores, and on the
  X16, where the page store's pages are used in place at $a000, it
  keeps no page's address.
- For a Replace command, `edit_find_set(pattern, ignore_case)` takes
  the pattern without looking for it (false when `edit_find()` would
  refuse it), `edit_find_on(here)` finds it forward from the cursor up to
  the end of the text, without going round (with `here`, a match that
  starts at the cursor counts), and `edit_replace(with)` replaces the
  match at the cursor and puts the cursor after it.  `edit_replace()` is
  false when the pattern is not at the cursor or the text has no room,
  and then nothing changes.  The replacements, with only `edit_find_on()`
  between them, are one change for `edit_undo()`.  The program asks at
  each match; the demo's C=-R:

  ```prog8
  if uilib.edit_find_set(find_text, true) {
      bool here = true
      while uilib.edit_find_on(here) {
          here = true
          ; (draw the window, ask: y, n, a for all, another key stops)
          if key == 'n' {
              here = false
              continue
          }
          if not uilib.edit_replace(with_text)
              break               ; the text is full
      }
  }
  ```

### Several texts, one at a time

The store holds one text.  To switch files, a program saves the changes
if it wants them, keeps the position, and loads the other file:

    uword line = uilib.edit_line()
    uword col = uilib.edit_col()
    void uilib.edit_load("b.p8")
    ...
    void uilib.edit_load("a.p8")
    void uilib.edit_goto(line, col)       ; where the user was

Each of `edit_load()` and `edit_new()` starts from scratch.  It empties
the undo log, puts the marks (the cursor and the window's top) at the
start, scrolls back to the left, forgets the column that up and down
keep to and the line that `edit_line()` counted from, clears
`edit_cut`, and gives the text a new text's line end (`edit_load()`
then the file's, "Line ends and the character set").  The store's yank
buffer (`uilib_store.yank()`, `put()`) stays, so a program that copies
with it can paste into another file, and so does `edit_foreign`, the
program's choice of character set for the next file.
The editor itself has no copy or paste; with the gap buffer, the
program gives the yank buffer its memory (`yank_buf`, `yank_size`).

`uilib_store.modified` after each of them:

| After | `modified` |
|---|---|
| `edit_load()` | false |
| `edit_save()` (when it was written) | false |
| `edit_new()` | false |
| typing, deleting, `edit_undo()` | true |
| `edit_undo()` back to the text as it was saved | true: the store does not know where the save was |

### Line ends and the character set

A file's lines end with CR (the Commodore machines), LF (Unix, the Mac)
or CR LF (DOS, Windows).  `edit_load()` takes the line end from the
first CR or LF in the file, and the text keeps it: `uilib_store.eol` is
that character (a CR LF file's is CR, its LFs are left out), and
`uilib.edit_line_end` says which it was: `EDIT_CR`, `EDIT_LF` or
`EDIT_CRLF`.  `edit_save()` writes it back so (CR LF again), so a file
is saved with the line ends it had.  A file without a line end keeps a
new text's, `uilib.edit_new_line_end`, which `edit_new()` gives a new
text: `'\n'`, which is CR on the Commodore machines in PETSCII and in
ISO (an ISO program that wants LF for new files sets `EDIT_LF`).
`edit_set_line_end(ending)` changes the text's (for a "save with LF"
command): every CR becomes LF or the other way, not undone by
`edit_undo()`.  A program that reads the text itself looks for
`uilib_store.eol`, not `'\n'`.

The character set is the program's choice, not a guess: with
`uilib.edit_foreign` true, `edit_load()` translates the file from the
other set into the program's (ASCII into PETSCII in a PETSCII program,
PETSCII into ASCII in an ISO one), and `edit_save()` back, so that the
file's bytes come back the same.  The program sets it before
`edit_load()` (from a menu item, a setting) and leaves it for the
`edit_save()` of that text; nothing in uilib changes it.  The
translation is p8vi's (`src/store/uilib_charset.p8`): the letters swap
their cases' codes, and `` _ ` { | } ~ `` are the PETSCII codes typed for
them on C64 OS's keys, as in the terminal: shift left arrow, `*`, `+`,
pound, `-` and up arrow ($a4, $c0, $db, $a9, $dd, $de).  (With the
C64's own font those show as its graphics: `|` as a triangle, `}` as a
line.)  A PETSCII program with a font that shows them at
their ASCII codes, such as the OSCII font on the C64, sets
`CHARSET_OSCII` in its `uilib_features`: then only the letters are
translated, and a typed `_` is saved as `_`.

Both are switches in `uilib_features` (`USE_LINE_ENDS`, about 1 KB, and
`USE_CHARSET`, about 210 bytes), off on the VIC-20 and the PET, where
the editor keeps `'\n'` and the bytes as they are.  With the page store
a CR LF pair may be split between two pieces of the file: its LF is left
out too.  The edit demo's REU build has the reading and writing in its
file commands' overlay.  `make test-files` (`tools/filetest.sh`) reads
and writes files with each line end, and an ASCII file translated, on
the X16's testbench (the gap buffer in PETSCII, the page store in ISO),
and compares what it wrote.

### Keys that come back to the program

`edit_run()` takes these keys, and only these:
- the cursor keys, Home, CLR, `KEY_BOTTOM`, End, Page Up, Page Down, DEL and Return,
  and with shift the ones that select (see "Selecting, and the
  clipboard");
- Tab and back-Tab (CTRL-I and CTRL-X on the machines without them),
  unless `uilib_features.EDIT_TAB_WIDTH` is 0: Tab inserts spaces up to
  the next tab stop, every `EDIT_TAB_WIDTH` (4) columns, and back-Tab
  deletes the spaces before the cursor back to the stop before it
  (nothing that is not a space).  Undo takes them as typing and
  deleting.  The text has no tab characters of its own: one that a file
  has takes one column, as any character;
- the characters: $20-$7e and $a0-$ff, in PETSCII and in ISO.

It does not take them when C=/Alt or CTRL is held (but CTRL-I and CTRL-X
as Tab and back-Tab).  `edit_run()` returns
every other key, with `uilib.key_mods` still set as `getkey()` set it:
- every key with C= (Alt on the X16, MEGA on the MEGA65) or CTRL,
  cursor keys and DEL too; a letter comes back as the letter;
- STOP (and ESC, both `KEY_ESCAPE`);
- F1-F12 (`KEY_F9` to `KEY_F12` on the X16, the MEGA65, the F256 and
  the Picocomputer);
- Tab (CTRL-I on the C64) and back-Tab, when `EDIT_TAB_WIDTH` is 0;
- Insert (shift-DEL);
- shift-Return ($8d), shift-STOP ($83);
- the X16's other keys: Delete, and so on.
  These are the codes below $20 and $80-$9f that are not listed above.

The same holds on the C64 with the keyboard scanner and on the X16 in
PETSCII and in ISO.  Two exceptions: the C128's and the MEGA65's ROMs
keep CTRL-S for themselves (see "Keys and modifiers"), and shift with a
letter types the capital.  So a program's commands are C= with a letter
(C=-F, C=-G, C=-L ... as in C64 OS), a function key, or CTRL with a
letter as an extra.

### Sizes and overlays

Uncalled subroutines are left out of the program by p8c, so a program
pays only for the parts it calls; there is no switch in
`uilib_features`.  The bytes, from the C64's and the X16's builds:

| Part | Subroutines | C64 | X16 |
|---|---|---|---|
| always | `edit_note_move` (in `edit_run`) | 111 | 111 |
| position | `edit_line`, `edit_col`, `edit_count_lines` | 350 | 345 |
| go to | `edit_goto`, `edit_place`, and the store's `line_offset`, `prev_line` | 590 | 585 |
| find | `edit_find`, `edit_find_set`, `edit_find_forward`, `edit_find_backward`, `edit_match`, `edit_fold` (and `edit_place`) | 1110 | 1082 |
| replace | `edit_find_on`, `edit_replace` (and `edit_find_set`, `edit_find_forward`, `edit_match`, `edit_fold`, `edit_place`) | 372 | 362 |

With the page store, the position also brings in the store's
`line_number` and a larger `line_offset`: about 430 bytes more.

They can all be in an overlay (`%overlay 2, uilib.edit_find, ...`, as
the demo's REU build does), on the C64 and on the X16, with one
exception: `edit_note_move` stays in the main program.  They reach the
text only through the store's routines, they keep no address of a page,
and their buffer (`uilib.edit_chars`, 256 bytes) is in main memory.  On
the X16, p8c chooses the overlay's bank again after each call out of an
overlay, so a call into the store, which maps a page at $a000, comes
back to the overlay.  `edit_note_move` calls `edit_on_move` through an
address (`call()`), which p8c does not wrap that way: keep it in the
main program.  The subroutine at `edit_on_move` may be in the main
program or in an overlay (its address is then p8c's thunk), as the
demo's `search.show_position` is.  The store's own routines
(`uilib_store.line_offset`, `line_number`, `prev_line`, which go to line
and the position bring in) may be in an overlay on the C64, as in the
demo's REU build, but not on the X16: there the page store maps its
pages at $a000, where the overlay's own code is.

### Syntax highlighting

The editor colours the text with a highlighter that the program brings,
with p8vi's interface (p8vi's `docs/HIGHLIGHT.md`).  uilib's own
`src/uilib_highlight.p8` does nothing (`ENABLED` false), and then no
code for it is in the program.  A program puts its own
`uilib_highlight.p8` in a directory before uilib's in `-srcdirs`
(`p8lib srcdirs -own` takes it: `p8lib.toml` lets a program replace
the module), with the block `uilib_highlight`:

    uilib_highlight {
        const bool ENABLED = true
        sub row(ubyte state, pointer text, ubyte n, bool line_end, pointer colours) -> ubyte
        sub sync(uword position) -> ubyte
    }

- `row()` gives the `n` characters at `text` (as they are in the text,
  PETSCII or ISO, without the line's end) their colours, 0-15, one per
  character at `colours`, starting in `state` (one byte that the
  highlighter gives a meaning to, 0 for nothing: inside a comment, a
  string), and returns the state they end in.  `line_end` is true for
  the piece that ends the line.
- `sync(position)` gives the state that the line at `position` starts
  in, from the text before it (`uilib_store.get()`,
  `uilib_store.copy_out()`).  It must agree with `row()`.
- `uilib.edit_plain` is the window's colour, for plain text.

What differs from p8vi: uilib's editor does not wrap lines, it scrolls
a long one sideways, so a "row" of p8vi's is a piece of a line here.
`row()` is given each line whole, in pieces of up to 255 characters:
the part left of the window, the part in it, which it colours, and the
part right of it, so that a comment that starts right of the window
still colours the lines below.  An empty line, or one whose end is all
left of the window, comes as a piece of 0 characters with `line_end`.
So the same rule holds as in p8vi: colour from the characters and the
state only, however a line is cut.  The highlighter's names are
`uilib_highlight`, `uilib_store` and `uilib.edit_plain` instead of
p8vi's `highlight`, `buffer` and `hlscreen.plain`; the rest of a
highlighter for p8vi works as it is.

The editor keeps the state that each row of the window starts in.  A
key that changes a line draws again the rows below it that now start
in another state (typing `/*` colours the rest as a comment, deleting
it colours it back).  `sync()` is called when the window is drawn whole
and its top line is not the one it was, or one line down, or the text
was changed other than by `edit_run()`'s keys (`edit_undo()`,
`edit_load()`, the program).  A long text wants a `sync()` that keeps
the state at a few places.  The colour put on the screen is the
highlighter's with the window's background (the X16).

It costs about 1050 bytes of code on the C64 and the X16, and 320 bytes
of buffers (`uilib_edit_colours`, `uilib_edit_hl`); p8vi's test
highlighter about 500 more.  The highlighter is called for every line
drawn: keep it in the main program.  `make` builds the edit demo with
p8vi's test highlighter (`test/highlight/uilib_highlight.p8`: `[ ]`
comments that nest, `"` strings and `;` comments to the end of the
line, digits): `build/edit-c64hl.prg` and `build/edit-cx16hl.prg` (ISO),
tried in VICE and x16emu.

### The text in the REU: the page store

The store is one of two, which `uilib_editstore.p8` chooses:

- **The gap buffer** (the default but on the X16, `src/store/uilib_editstore.p8`): the
  text in one block of the main memory given to `edit_init()`.  Small
  (about 3.5 KB of code) and on every machine.  It takes its undo log,
  `uilib.edit_undo_size` bytes (1 KB), from the top of that memory when
  there is four times as much; 0 turns undo off.
- **The page store**: the text in 1 KB pages in a kept region of
  extended memory (the REU on the C64 and the C128, through p8c's `xmem`
  and `xpages`), up to 64 KB of it, with the undo log and the yank buffer
  in pages too.  Of the memory given to `edit_init()` it uses up to four
  pages as a cache (`uilib_pagemem.SLOTS`): the rest is free for the
  program.  The region is shared with overlays, uilib's saved screens and
  the program's own `xmem` regions.  Its name is
  `uilib_pagemem.region_name` ("uilib_text"; a program sets its own
  before `edit_init()`), and `uilib_pagemem.pages_wanted` its pages (80
  at most, the default).  `edit_init()` is false when there is no REU or
  no room in it: `xmem.require()` then says what is missing.  It costs
  about 6.5 KB more code than the gap buffer, and 768 bytes of buffers.
  On the X16 the pages are in its banked RAM and used where they are, in
  the window at $a000 (`xmem.MAPPED`): no cache in main memory.

A program chooses the page store with a `uilib_editstore.p8` of its own,
before uilib's in `-srcdirs`, that says `%import uilib_pagestore`, as the
demos' REU builds do (`demo/xmem/uilib_editstore.p8`).  It is a file, not
a switch in `uilib_features`, because only one store can be imported:
both are the block `uilib_store`.  `uilib_store.PAGED` says which it is.

The store's blocks are `uilib_store`, `uilib_pos`, `uilib_fastmem` and,
for the page store, `uilib_pagemem`.
`src/store/` is a copy of p8vi's files, renamed for uilib (see its
README): it may become a library of its own, which uilib and p8vi would
both use.

`demo/edit.p8` (`make emu-c64 DEMO=edit`) is an editor: F1 or C=-O opens
a file, F3 or C=-S saves it, F5 Save as, F7 a new text, C=-Z undoes (not
on the VIC-20, which has no room for it), STOP or C=-Q quits, and it asks
before a changed text is lost.  C=-F finds (it asks what), C=-G finds the
next and C=-H the one before, C=-R replaces (it asks at each place: y,
n, or a for all that follow), C=-L goes to a line, and the cursor's line
and column are on the right of the message row (not on the VIC-20 and
the PET, which have no room for them).  `test/edit.uictl` checks them
(`make test`), and they were tried on the X16 in ISO, with a Latin-1
capital and a text longer than the window.  Checked in VICE on the C64: typing,
moving, saving, opening and scrolling both ways, and undo.  It has about
20 KB for the text on the C64, but only about 3 KB on the PET and 1.8 KB
on the VIC-20 (too little there for the undo log).

Its C64 REU build (`make emu-c64reu DEMO=edit`) keeps the text in the
page store and has its file commands in an overlay, as a program with
both would; its overlay file, `build/edit-c64reu.non`, goes on the disk
with it.  Checked in VICE with a 512 KB REU: an 11 KB file read into the
pages, changed, saved and compared on the host, undo and redo, and the
message without an REU.  The program ends at about $b800, so two
pages of cache fit below $c000: Find and Go to line are in a second
overlay, with the editor's and the store's subroutines that only they
use (the `%overlay` lines are in `demo/edit_overlays.p8`).  The C128's REU build keeps the gap
buffer, without overlays: with the page store it does not fit below the
C128's overlay window at $b000 (`demo/xmem/c128/`).

### The text in banked RAM (X16)

On the X16 the editor keeps the text in the page store, in the banked
RAM, which every X16 has: `src/store/cx16/uilib_editstore.p8`, which p8lib
takes for the X16 instead of `src/store/uilib_editstore.p8` (the module
is in `variants` in `p8lib.toml`).  A program can still choose the gap
buffer with a `uilib_editstore.p8` of its own.

The editor demo's X16 builds (`edit-cx16`, `edit-cx16iso` and
`edit-cx16hl`) fit only with overlays, in the banked RAM too (`demo/edit-cx16/edit_overlays.p8`,
from `p8analyze`): the `.prg` is then a loader, which reads the program
and its overlays from `build/edit-cx16.non` on the disk it was loaded
from, so the two files go together (`make emu-cx16 DEMO=edit` runs
`x16emu` with `-fsroot build`).  An X16 overlay runs where it is, in the
window at $a000, where the page store also uses its pages: so what reads
or writes the text's bytes (`uilib_store`, `uilib_charset`, the file's
bytes, and `edit_load()` and `edit_save()`, which hand a page's address
from one to the other) has to stay in main memory.  That holds for any
X16 program with overlays that uses the editor.  The dialogs, the
file picker, Find and Go to are in the overlays.  Checked in x16emu: the
62 KB README.md opened with the mouse from the file picker, Go to line
1100, typing.

The MEGA65's attic RAM build (`make test-mega65xmem DEMO=edit`) keeps
the text in the page store too.  A MEGA65 program starts at $2001 and its
overlay window is at $a000, so the program, the page store and `xmem`'s
code have 32 KB, and the store's pages in main RAM have to fit in it as
well.  It has its own `%overlay` lines (`demo/xmem/mega65/edit_overlays.p8`,
which `-srcdirs` finds before `demo/edit_overlays.p8`), from p8p8's
`p8analyze` with room for two pages: the file commands and Find and Go to
as on the C64, and with them what runs once (the start, finding the attic
RAM) or for one command (undo, the status line), but nothing that runs
for each key.  Its overlays are in `build/edit-m65x.non` (`-ovname`: a
name on the disk has 16 letters at most), which goes on its D81.  Checked
in Xemu: the editor's script, and a text saved and read back.

## Layout

- `src/uilib.p8`: the portable library, with `src/uilib_menu.p8` (menus),
  `src/uilib_input.p8` (input fields), `src/uilib_list.p8` (lists),
  `src/uilib_dialog.p8` (dialogs and message boxes), `src/uilib_status.p8`
  (the status line), `src/uilib_text.p8` (text views and buffers) and
  `src/uilib_files.p8` (the file picker, Save as, drives and reading
  and writing files), `src/uilib_edit.p8` (the editor) and
  `src/uilib_term.p8` (the terminal).
- `src/store/`: p8vi's text store, which the editor uses.
- `src/cbm/`: what the Commodore machines share (PETSCII box characters,
  themes, colours); `src/cbmdir/` the file picker's listing into extended
  memory, for all of them but the PET.
- `src/diskfiles/`: the files of the Picocomputer and the F256, through
  their `diskio`.
- `src/<machine>/uilib_platform.p8`: each machine's own part.
- `src/uilib_features.p8`: the switches of optional features (extended
  memory).
- `demo/windows.p8`, `demo/menus.p8`, `demo/edit.p8`, `demo/lobby.p8`,
  `demo/term.p8`: the demos; `demo/xmem/` has the
  features module of their REU builds.

The menu demo has been run on the C64, C128, Commander X16, MEGA65,
VIC-20, Plus/4 and PET, and in the emulators of the Picocomputer 6502
(`rp6502-emu`) and the F256 (MAME's F256K); not yet on those two
machines.

## Screenshots

Some screenshots from the C64 showing upper / lower case and drop shadows.

![VICE screenshot of text windows with lowercase titles](images/vice-boxes-lower-case.png)

![VICE screenshot of text windows with uppercase titles](images/vice-boxes-upper-case.png)

![VICE screenshot of text windows with drop shadows 1&2](images/vice-shadow1-2.png)

![VICE screenshot of text windows with drop shadows 3&4](images/vice-shadow3-4.png)

![VICE screenshot of text windows with drop shadows 5&6](images/vice-shadow5-6.png)
