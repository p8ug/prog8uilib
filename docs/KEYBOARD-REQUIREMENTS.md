# What uilib needs from a keyboard matrix scanner

> The compiler's library now has the scanner for the C64 (`%import
> keyboard`, its `lib/docs/keyboard.md`), and uilib uses it there
> (`USE_KEYBOARD` in `uilib_features`; see the README, "The keyboard
> scanner").  This note stays as the list for the other machines.

uilib is the text UI library (menus, dialogs, input fields, text views,
and later an editor).  It reads keys through the KERNAL (`GETIN`) and
the modifier flags (SHFLAG, or the machine's own), and that is no longer
enough.  This note lists what it would want from one keyboard scanner in
the standard library, which a program turns on.  It is one project's
requirements, to be collected with others' (games, the editor).

The key conventions follow C64 OS, which is modeled on the Mac: C= is
the command key (C=-X/C/V/Z for cut, copy, paste and undo, C=-O to open),
and a shortcut in its `menu.m` files is a modifier digit and a key, with
the bits of its `keymods`: left shift 1, C= 2, CTRL 4, right shift 8.
uilib already uses those bits (`uilib.key_mods`); `MOD_RSHIFT` (8) is
waiting for a scanner.

## What the KERNAL cannot do

Found while adding modifier keys to uilib (C64 KERNAL tables, VICE and a
C64 Ultimate, x16emu, xmega65, x128):

| Problem | Where | Why it matters |
|---|---|---|
| Left and right shift are one flag | C64, C128, VIC-20, Plus/4 | C64 OS uses right shift for the direction of the two cursor keys and left shift to extend a selection.  Without it a C64 editor cannot select to the left or up |
| C= with a cursor key gives the shifted code (left, up) | C64 tables | C= cannot be a selection modifier either |
| CTRL with a cursor key gives nothing (`$FF`), and so does shift with C= | C64 tables | no third meaning for the cursor keys at all |
| CTRL-S never reaches the program | C128, MEGA65 ROMs (pause) | the most wanted CTRL shortcut |
| CTRL with a letter is the same code as an editing key: CTRL-S is Home, CTRL-T DEL, CTRL-M Return, CTRL-Q down, CTRL-I Tab | all Commodore KERNALs | uilib must read SHFLAG to tell them apart |
| C= with a letter gives a graphics code, not the letter | all | uilib keeps a table to turn it back |
| The modifiers are read when the key is taken from the buffer, not when it was pressed | all | with fast typing, or a key in the buffer, a modifier can be lost or added |
| Shift with C= switches the character set | all, unless locked | uilib locks it on the C64 and VIC-20 only; the C128's and Plus/4's flags are not known to it |
| No "is this key down", and only one key at a time | all | games want several keys at once; an editor wants to know a modifier is still held |

## Requirements

### 1. Keys as events, with the modifiers of the moment they were pressed

- A queue (16 keys or so) of events: the key and the modifiers that were
  held when it went down.  Reading one gives both:

      ubyte key, mods = keyboard.get()       ; 0, 0 when there is none
      ubyte key, mods = keyboard.wait()

- The modifier mask in C64 OS's bits: left shift 1, C= 2, CTRL 4, right
  shift 8.  More bits for the machines that have more keys: ALT (C128,
  MEGA65), the MEGA key (or MEGA counts as C=, as uilib does now), CAPS
  LOCK as a state, not a modifier.
- `flush()`, and a way to see whether a key is waiting.

### 2. Which key, as well as what it types

Each event says the key in two ways, so that a program takes the one it
needs:

- **What it types**, in the program's encoding, in the KERNAL's codes
  where there is one (`$0d` Return, `$1d` cursor right, `$85` F1 ...), so
  that a program written for `GETIN` keeps working.
- **Which key it is**, without the modifiers: a letter as the letter (C=-X
  is `'x'` with C=, not `$bd`), CTRL-S as `'s'` with CTRL (not Home), and
  each cursor key as itself.  This is what uilib does by hand now with
  SHFLAG and a table, and what key commands and menus compare.

For the C64's and VIC-20's two cursor keys, "which key" is the physical
key, and the program decides (with uilib that is: right shift gives the
other direction, left shift extends a selection).  A third form, the
matrix position (row and column), would serve games and keyboard layouts.

### 3. The state of the keyboard

- `down(key) -> bool` for one key (by matrix position or a constant per
  key), at the moment it is asked.
- The whole matrix as a few bytes, for games.
- The modifiers held now (`keyboard.mods()`), apart from those of an
  event.
- Ghosting: on the C64 three keys at the corners of a rectangle in the
  matrix make a fourth look pressed.  The scanner should say when what it
  read can be ghosted (or leave such a read out) rather than give a key
  that was not pressed.  Modifiers on rows of their own are the common
  case to get right (shift with two other keys).

### 4. Keys the KERNAL keeps for itself

- Every key reaches the program, also CTRL-S, NO SCROLL and the like; the
  program decides what they do.
- STOP is a key like the others (uilib takes it as Escape).  STOP with
  RESTORE (an NMI) is left alone.
- Shift with C= does not switch the character set while the scanner is
  on.

### 5. Repeat

- Keys repeat when held, with a delay and a rate that the program can
  set; which keys repeat (all, or only the cursor keys, DEL and space, as
  the KERNAL's default).
- A repeated key is an event like the first, with the modifiers held at
  that moment.

### 6. Living with the rest of the machine

- Turned on and off by the program at run time; off, the KERNAL's
  keyboard is as it was (buffer, SHFLAG, repeat, the character set
  switch).  A program that ends must be able to leave the machine as it
  found it.
- It runs from the system's interrupt (in place of the KERNAL's scan, or
  after it), so the jiffy clock, disk and serial I/O, and the KERNAL's
  other work go on.  It must not take longer than the KERNAL's scan by
  much: uilib draws while keys come in.
- Port 1's joystick shares the C64's keyboard lines: a moved joystick must
  not give keys (or the scanner says it cannot tell).
- Its own state in a few bytes, its code small: the VIC-20 version of
  uilib's demo has a few hundred bytes free.

### 7. One interface on every machine

| Machine | What it has | Notes |
|---|---|---|
| C64 | CIA 1 matrix | the main case |
| C128 | CIA 1 matrix and the extra keys at `$d02f` (ALT, NO SCROLL, the top row's arrows, the keypad), CAPS LOCK | 40 and 80 columns the same |
| VIC-20 | VIA matrix | two cursor keys, as the C64 |
| Plus/4 | TED's keyboard latch (`$ff08`) | four cursor keys |
| MEGA65 | its matrix, or the hardware's typed-key queue (`$d610`) and modifiers (`$d611`, which has left and right shift apart) | the hardware may do most of it |
| Commander X16 | PS/2 through the SMC; the KERNAL's queue and `kbdbuf_get_modifiers` | left and right shift and Alt apart if the KERNAL can give them |
| PET | business or graphics keyboard matrix | no C= or CTRL |
| F256 | its own keyboard | uilib reads no modifiers there yet |

The same routines and constants on each, and on a machine without a
scanner they say so.

### 8. A constant for feature switches

- `keyboard.AVAILABLE` (a `const bool`): this machine's library has the
  scanner.
- Whether a program uses it is the program's choice, in a features
  module of its own (as uilib does for the REU with `uilib_features`):
  code written `if keyboard.AVAILABLE and uilib_features.USE_SCANNER`
  is left out of a program that does not want it, which then pays
  nothing.

## What uilib would do with it

- `uilib.getkey()` takes the key, "which key" and the modifiers from the
  scanner instead of `GETIN` and SHFLAG; the C= letter table and the CTRL
  guesses go.
- `key_mods` gets right shift (8), so key commands and menu shortcuts can
  name it, as C64 OS's do.
- The editor widget: shift and the cursor keys extend a selection on
  every machine; on the C64 and VIC-20 right shift gives the direction
  and left shift the selection.
- CTRL-S and the other keys the ROMs keep can be key commands.

## What uilib does not need

- Mouse, joystick or paddles (other drivers).
- Keyboard layouts other than the machine's own (but a layout table
  would be the place for them later).

## Testing

VICE's `-keybuf` puts characters in the KERNAL's buffer; it cannot hold
a modifier or press a key in the matrix, so a scanner cannot be tested
with it.  uilib's `demo/keys.p8` shows what a program gets for each key
and the modifiers it saw, for checking by hand on each machine; VICE's
positional keymap (`-keymap 1`) puts C= on the host's left Control and
CTRL on Tab, and has the two shift keys apart.  A scanner's own test
could show the matrix live and list each event with its modifiers.
