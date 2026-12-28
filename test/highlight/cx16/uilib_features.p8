; Switches for optional features of uilib: the copy for the X16's
; highlight build (build/edit-cx16hl.prg), whose demo, highlighter and
; editor do not fit in the X16's main memory with the line ends and the
; character set: those two are off, and the save stack is 3 KB, which the
; editor's dialogs and the file picker need no more than.  Otherwise the library's defaults
; (src/uilib_features.p8): keep every constant the same as there.
;
; These are the defaults.  A program that wants others puts its own
; uilib_features.p8 (with the same block name and every const) in a
; directory that comes before uilib's in -srcdirs: the compiler takes a
; module from the first directory that has it.  The switches are
; constants, so the code of a feature that is off is left out of the
; program.  A program's copy must have every one of them: copy this file
; and change what it wants.
%import xmem
%import keyboard

uilib_features {
    %option ignore_unused

    ; ---- extended memory ----

    ; Keep the screen under menus, dialogs and lists in extended memory
    ; (the REU on the C64 and the C128, the banked RAM of the X16, the
    ; MEGA65's, through the compiler's xmem) instead of the SAVE_SIZE buffer in main memory, and the text
    ; buffers opened with textbuf_open().  The default is on when the
    ; program has overlays in extended memory (xmem.OVERLAYS): it needs the
    ; REU then anyway, and has xmem's code already.  Set it to true to use
    ; the REU without overlays; then the program checks with xmem.require()
    ; after uilib.init() and stops when it says no.  On a machine whose
    ; library has no extended memory (xmem.AVAILABLE false) it does nothing.
    const bool USE_XMEM = xmem.OVERLAYS or uilib.XMEM_ALWAYS

    ; bytes of extended memory for the screen under menus and dialogs:
    ; two for each character cell, and 12 more for each window
    const long XMEM_SAVE_SIZE = 16384

    ; ---- the keyboard ----

    ; read the keyboard with the compiler's scanner (keyboard) instead of
    ; the KERNAL, where the machine has one (keyboard.AVAILABLE: the C64
    ; for now): then the two shift keys are apart, so on the two cursor
    ; keys right shift gives the other direction and left shift selects,
    ; the modifiers are those held when the key went down, and CTRL-S
    ; comes through.  About 1 KB.  uilib.init() turns it on and
    ; uilib.done() off: a program calls done() before it ends.
    const bool USE_KEYBOARD = keyboard.AVAILABLE

    ; ---- parts that can be left out ----
    ; (the defaults leave out what the VIC-20, with 24 KB, can least spare)

    ; menus show the program's key commands beside their items
    ; (menu_set_shortcuts()): about 300 bytes of code
    const bool USE_SHORTCUTS = sys.target != 20

    ; input fields have the edit keys (C=-X/C/V/Z) and the clipboard:
    ; about 400 bytes of code, and CLIPBOARD_SIZE bytes
    const bool USE_CLIPBOARD = true
    const ubyte CLIPBOARD_SIZE = if sys.target == 20 64 else 128     ; with its 0

    ; the editor reads a file's line ends as they are (CR, LF, or CR LF,
    ; which is CR in the text) and writes them back so (edit_line_end):
    ; about 1 KB of code.  Off, a text's lines end with '\n' (CR),
    ; and a file with other line ends shows as one long line.
    const bool USE_LINE_ENDS = false

    ; the editor translates a file in the other character set (ASCII in a
    ; PETSCII program, PETSCII in an ISO one) when the program says so
    ; (uilib.edit_foreign): about 210 bytes of code
    const bool USE_CHARSET = false
    ; the program shows ASCII's _ ` { | } ~ at their ASCII codes, as the
    ; OSCII font on the C64 does: the translation changes the letters only,
    ; not those into the PETSCII codes typed for them (C64 OS's keys)
    const bool CHARSET_OSCII = false

    ; the editor's Tab inserts spaces to the next stop, every this many
    ; columns, and shift-Tab deletes them back to the stop before
    ; (uilib_edit); 0 leaves Tab to the program (edit_run() returns it)
    const ubyte EDIT_TAB_WIDTH = 4

    ; the editor's selection: shift with the cursor keys selects (where
    ; the platform's SHIFT_SELECTS: on the C64 with USE_KEYBOARD, left
    ; shift), typing or DEL replaces it, and the program has
    ; edit_selection(), edit_select(), edit_delete_selection() and
    ; edit_insert() for its clipboard (uilib_edit)
    const bool USE_EDIT_SELECT = sys.target != 20 and sys.target != 32

    ; the mouse, where there is one (the X16): clicks in menus, lists,
    ; dialogs, input fields, the editor and the status line (uilib.p8's
    ; "the mouse")
    const bool USE_MOUSE = sys.target == 16

    ; getkey() calls the program's uilib.idle_routine while it waits
    ; for a key (a program that reads the keys itself uses pollkey()):
    ; about 60 bytes of code
    const bool USE_IDLE = sys.target != 20

    ; uilib.key_routine: a routine of the program (a test's control agent,
    ; say) that pollkey() and getkey() ask for a key before the keyboard,
    ; on every machine.  Off on the VIC-20, for its memory.
    const bool USE_KEY_ROUTINE = sys.target != 20

    ; the terminal's character sets (uilib_term.p8): turn one off to leave
    ; it out of a program that has only the other
    const bool USE_TERM_ANSI = true
    const bool USE_TERM_PETSCII = true
    ; ANSI's lines and blocks (DEC line drawing, code page 437, UTF-8's)
    ; drawn as the screen's, about 1.1 KB; off, they are '?'
    const bool USE_TERM_GLYPHS = true

    ; ---- buffer sizes ----

    ; the save stack in main memory, for the screen under menus, dialogs,
    ; message boxes, and lists and text views opened to keep it: for each
    ; character cell two bytes, one and a half where colours take 4 bits
    ; (C64, C128, VIC-20) and one without colours (PET), and four more for
    ; each window.  The default is the machine's (uilib.SAVE_SIZE, a whole
    ; screen: 4 KB on the X16, the MEGA65 and the F256, 2 KB on the
    ; Plus/4, 1.5 KB on the C64 and C128, 1 KB on the PET, 768 bytes on
    ; the VIC-20).  A program that opens
    ; none of them can give 1: a window that does not fit still opens, but
    ; what was under it is not put back when it closes (the program draws
    ; it again).  Not used with USE_XMEM (XMEM_SAVE_SIZE).
    const uword SAVE_SIZE = 3072
    ; where the save stack is: 0 for memory of its own in the program
    ; ("uilib_save"), or an address, from which SAVE_SIZE bytes are the
    ; program's to give (not in the C64's I/O, $d000-$dfff).  On the C64 it
    ; may be under the BASIC or KERNAL ROM ($a000-$bfff, $e000-$ffff): the
    ; ROMs are switched off a row at a time, with interrupts held, while
    ; the stack is read and written.
    const uword SAVE_AT = 0

    ; where the input field's undo buffer, the dialog's and the clipboard
    ; are: 0 for memory of their own in the program, or an address from
    ; which their size (INPUT_UNDO_SIZE, DIALOG_UNDO_SIZE, CLIPBOARD_SIZE)
    ; is the program's to give.  Ordinary RAM, not under a ROM: such as
    ; the C64's $0400-$07ff when the screen is elsewhere (OSCII's font).
    const uword INPUT_UNDO_AT = 0
    const uword DIALOG_UNDO_AT = 0
    const uword CLIPBOARD_AT = 0

    ; an input field's text as it was when it was started, for STOP and
    ; C=-Z: a field of more bytes (InputField.size) than this has no undo
    ; (STOP and C=-Z leave its text).  256 for every field; 1 for none.
    const uword INPUT_UNDO_SIZE = 256

    ; a dialog's values as they were when it opened, for Cancel: one byte
    ; for each check box, radio group and list, and each input field's size;
    ; the controls that do not fit keep their changes
    const uword DIALOG_UNDO_SIZE = 256

    ; the file picker's names (each with a 0), and how many it shows
    const uword FILES_BUFFER_SIZE = if sys.target == 20 768 else 2048
    const ubyte FILES_MAX = if sys.target == 20 48 else 128

    ; the file picker's names sorted by name, ignoring case (off: in the
    ; order the disk lists them).  Off on the VIC-20, where it would take
    ; some 370 bytes of its memory (760 in an extended memory build).
    const bool USE_FILES_SORT = sys.target != 20

    ; shift-space ($a0: PETSCII's shifted space, ISO's no-break space)
    ; typed as itself in input fields and the editor.  Off: it types a
    ; space, so that a space typed with shift still held is one (an $a0
    ; looks the same but is not a space to a compiler, nor in a file name)
    const bool USE_SHIFT_SPACE = false

    ; the characters that look like a space but are not one ($a0, and in
    ; PETSCII $e0, its other code) shown in input fields and the editor:
    ; as a space in reverse (in a selection, not reversed).  Off: as the
    ; font has them (blank on most machines)
    const bool USE_SHOW_SPACES = true
}
