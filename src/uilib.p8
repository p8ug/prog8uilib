%import strings
%import textio
%import uilib_platform
%import uilib_menu
%import uilib_input
%import uilib_list
%import uilib_dialog
%import uilib_status
%import uilib_text
%import uilib_features
%import xmem
%import xrects
%import keyboard

; uilib: a small text user interface library.
;
; Each machine's uilib_platform.p8 (in src/<target>/, the Commodore machines
; with src/cbm/ behind it) merges into this block and gives:
;   COLOR_BLACK .. COLOR_LIGHT_GREY   the machine's colours, by the C64's names
;   GLYPH_SHADE, GLYPH_BLOCK          characters for a window's shadow
;   theme1 .. theme5, theme_nosides, theme_ascii, theme_default
;                                     box drawing themes
;   text_color                        the colour text is printed in
;   screen_char(ch) -> ubyte          a string's character as a screen code
;   REVERSE_BIT, reverse_color(c)     how a character is shown in reverse
;   ink_color(color, ink) -> ubyte    color with its foreground ink (a colour
;                                     0-15), the background kept, and
;   ink_of(color) -> ubyte            its foreground: the editor's
;                                     highlighting
;   HAS_CELL_BACKGROUND,              whether each cell has a background of
;   cell_color(ink, paper) -> ubyte   its own, the colour byte that
;   paper_of(color) -> ubyte          restore_cell() takes for a foreground
;                                     and a background ink (0-15; the ink
;                                     alone without), and the background
;                                     ink of get_color()'s byte: the
;                                     terminal's ANSI backgrounds
;   set_cell(col, row, char, color)   puts a character and a colour (as
;                                     put() has them) on the screen
;   restore_cell(col, row, char, c)   puts back a character and the colour
;                                     that get_color() gave for it
;   put_cells(col, row, codes, count, color)  puts count screen codes on
;                                     a row, each with restore_cell()'s
;                                     colour (the terminal's runs of text)
;   copy_cells(col, from, to, count)  copies count cells of row from,
;                                     characters and colours, to the same
;                                     columns of row to (the terminal's
;                                     scroll): as quick as the machine can
;   ISO                               true when the strings and the screen
;                                     are ISO (the F256; the X16 built with
;                                     -encoding iso), false for PETSCII
;   LATIN1                            true when screen_char() gives
;                                     Latin-1's characters ($a0-$ff) a
;                                     glyph of the font's (the X16's ISO
;                                     font, the Picocomputer's), false
;                                     when the terminal has to draw them
;                                     without accents (the F256's font
;                                     has lines and shapes there)
;   SAVE_SIZE                         bytes for the screen under menus
;                                     (uilib_features.SAVE_SIZE's default)
;   open_append(name)                 (a machine without src/cbm) opens a
;                                     file to write at its end, or false
;   cbm_graphic(key)                  the graphics character of C= and a
;                                     letter (key, with MOD_CBM), else 0
;   save_ram(on)                      makes the save stack's memory
;                                     readable (on) and puts back what was
;                                     (off), around each row: the C64's
;                                     ROMs off for a stack under them
;                                     (uilib_features.SAVE_AT), nothing
;                                     elsewhere
;   SAVE_COLORS                       what the save stack keeps of a cell's
;                                     colour: 2 a byte, 1 four bits (two
;                                     in a byte), 0 nothing (no colours)
;   SCREEN_IN_MEMORY                  true when the screen and its colours
;                                     are in the CPU's memory, so that an
;                                     extended memory build keeps the screen
;                                     under menus there (xrects); false
;                                     where they are in the video chip's
;                                     own memory (X16, MEGA65 ...)
;   SCREEN_RAM, COLOR_RAM             where they are (0 without
;                                     SCREEN_IN_MEMORY; on the C64
;                                     SCREEN_RAM is a variable, for a
;                                     program that moves the screen)
;   getkey() -> ubyte                 waits for a key: KEY_ codes or characters;
;                                     sets key_mods, and gives a letter typed
;                                     with C= or CTRL as the letter (below);
;                                     with USE_IDLE, calls idle() while it waits
;   pollkey() -> ubyte                the same, or 0 at once when there is no key;
;                                     with KEY_ROUTINE, routine_key()'s key first
;                                     (and getkey() goes through pollkey())
;   MENU_MODS                         the modifiers that open a menu by its
;                                     hotkey: MOD_CBM, or 0 without a C= key
;   MOD_CBM_LABEL                     the C= key's name in a menu: "c=",
;                                     "alt-" (X16, F256), "mega-" (MEGA65)
;   SHIFT_SELECTS, shift_cursor(key)  whether shift with the cursor keys
;                                     selects (not with the C64's two
;                                     cursor keys), and the cursor key a
;                                     shifted one is
;   fold_case(ch) -> ubyte            a letter in one case, for hotkeys
;   PC_KEYS                           true where the keyboard has End, Page
;                                     Up and Page Down (KEY_END ...)
;   XMEM_ALWAYS                       true where xmem should be in every
;                                     build (the default of USE_XMEM): the
;                                     screen is there, or every machine
;                                     has the memory
;   HAS_MOUSE                         true where there is a mouse (the X16)
;   mouse_show(on)                    shows or hides its pointer
;   mouse_read() -> ubyte, ubyte, ubyte, byte, ubyte
;                                     its buttons held (MOUSE_LEFT ...), the
;                                     text cell it is on (column, row), the
;                                     wheel's turn since the last read, and
;                                     the modifier keys held (MOD_ bits)
;   init_platform()                   what the machine needs, run by init()
;   done_platform()                   and when it is done with it, by done()
; and uilib_term_platform.p8 gives term_glyph(g) -> ubyte for the terminal
; (uilib_term.p8): the screen code of each of its glyphs (G_H ...), and
; uilib_files_platform.p8 gives list_files() and read_file() for the
; file picker.  For drive_choose() (uilib_files) each platform also gives
;   drive_present(device) -> bool     whether a drive answers to the number
; and for a program's buffers (such as uilib_edit's text)
;   ram_top() -> uword                the top of the main memory after the
;                                     program's end (sys.progend())
;
; The parts: windows (here), menus (uilib_menu.p8), input fields
; (uilib_input.p8), lists (uilib_list.p8), dialogs and message boxes
; (uilib_dialog.p8), the status line (uilib_status.p8), text views and
; buffers (uilib_text.p8), the file picker (uilib_files.p8, imported
; on its own because it needs diskio), and the editor and the terminal
; (uilib_edit.p8, uilib_term.p8, imported on their own).
;
; uilib_features.p8 has the switches of optional features, such as
; keeping the screen under menus in the REU (USE_XMEM); a program changes
; them with its own copy of the module (see there).
;
; Strings, such as a window's title, are ordinary strings in the program's
; encoding: the library converts them for the screen.
; Drawing is clipped to the screen; call init() after changing screen mode.
uilib {
    ; title justification
    enum Justify {
        center,
        left,
        right,
    }
    ; title vertical alignment
    enum Alignment {
        topline,
        above,
        below
    }

    ; the marks of check boxes, radio buttons and checked menu items, as
    ; screen codes of a font that has them (C64 OS's: [$6a, $6b, $6c, $6d,
    ; $71]).  With marks NULL (the default) they are text: "[ ]", "[x]",
    ; "( )", "(*)" and "*".
    struct Marks {
        ubyte check_off
        ubyte check_on
        ubyte radio_off
        ubyte radio_on
        ubyte checked   ; before a checked menu item
    }
    ^^Marks marks = NULL

    ; Window drop shadow
    struct Shadow {
        ubyte char
        ubyte color
    }

    ; box drawing characters, as screen codes
    struct Theme {
        ubyte ul    ; upper left
        ubyte ur    ; upper right
        ubyte ll    ; lower left
        ubyte lr    ; lower right
        ubyte tl    ; top line
        ubyte bl    ; bottom line
        ubyte ls    ; left side
        ubyte rs    ; right side
        ubyte md    ; mid line facing down
        ubyte mu    ; mid line facing up
        ubyte mr    ; mid line facing right
        ubyte ml    ; mid line facing left
        ubyte ma    ; mid line facing all directions
    }

    ; a Window title
    struct Title {
        str text
        ubyte filler        ; screen code on each side of the text; 0 for none
        ubyte justification ; Justify
        ubyte alignment     ; Alignment
        ubyte color
    }

    ; a UI window
    struct Window {
        ^^Theme theme       ; NULL for theme_default
        ^^Title title       ; NULL for none
        ubyte flags
        ubyte color
        ^^Shadow shadow     ; NULL for none
        ubyte start_col
        ubyte start_row
        ubyte width
        ubyte height
    }

    const uword NULL = $0000
    const ubyte SPACE = sc:' '

    ; the keys that getkey() returns: the Commodore's codes
    const ubyte KEY_ENTER = $0d
    const ubyte KEY_ESCAPE = $03        ; STOP, or ESC
    const ubyte KEY_UP = $91
    const ubyte KEY_DOWN = $11
    const ubyte KEY_LEFT = $9d
    const ubyte KEY_RIGHT = $1d
    const ubyte KEY_HOME = $13
    const ubyte KEY_CLR = $93           ; shift-Home (and CTRL-Home)
    ; the end of the text: CTRL-End, and C= with Home (or CLR) on every
    ; machine, for those without End.  No key of the Commodores' own.
    const ubyte KEY_BOTTOM = $8f
    const ubyte KEY_DELETE = $14
    const ubyte KEY_INSERT = $94
    const ubyte KEY_TAB = $09           ; on the C64 and others without it, CTRL-I
    const ubyte KEY_BACKTAB = $18       ; shift-TAB, on machines that have it
    const ubyte KEY_F1 = $85
    const ubyte KEY_F2 = $89
    const ubyte KEY_F3 = $86
    const ubyte KEY_F4 = $8a
    const ubyte KEY_F5 = $87
    const ubyte KEY_F6 = $8b
    const ubyte KEY_F7 = $88
    const ubyte KEY_F8 = $8c
    ; the X16's and the MEGA65's (their KERNALs' codes, which CTRL with a
    ; letter does not give: that comes as the letter, with MOD_CTRL); the
    ; F256 and the Picocomputer give them too
    const ubyte KEY_F9 = $10
    const ubyte KEY_F10 = $15
    const ubyte KEY_F11 = $16
    const ubyte KEY_F12 = $17
    ; the keys of a PC keyboard (the X16's codes): End, Page Up, Page Down.
    ; The X16 and the Picocomputer have them (the platform's PC_KEYS: the
    ; widgets' code for them is left out on the others); the Commodores'
    ; CTRL-B and CTRL-D, which give $02 and $04, come back as letters with
    ; MOD_CTRL.
    const ubyte KEY_END = $04
    const ubyte KEY_PAGE_UP = $82
    const ubyte KEY_PAGE_DOWN = $02

    ; ---- modifier keys ----
    ; getkey() sets key_mods to the modifier keys that were held, in the bit
    ; layout of C64 OS (its keymods, and the digit of a shortcut in its
    ; menu.m files): 2 is C=, 4 is CTRL, 6 both.  A letter typed with C= or
    ; CTRL comes back as the letter ('a' .. 'z', $41-$5a), not as its
    ; graphics or control code, so that C=-X and CTRL-S can be told from
    ; a graphics character and from Home.  CTRL-I (Tab) and CTRL-X
    ; (back-Tab) stay KEY_TAB and KEY_BACKTAB.  The MEGA65's and the
    ; C128's ROMs keep CTRL-S (pause) for themselves: getkey() never sees
    ; it there.
    ;   C64, C128, VIC-20, Plus/4   C=, CTRL, shift (the KERNAL's SHFLAG)
    ;   Commander X16               Alt counts as C=, Ctrl, shift
    ;   MEGA65                      the MEGA key counts as C=, CTRL, shift
    ;   F256                        Alt and FOENIX count as C=, CTRL, both
    ;                               shifts (the kernel's key events)
    ;   PET                         none: key_mods is 0
    ; Both shift keys are MOD_SHIFT: the KERNAL cannot tell them apart.
    ; MOD_RSHIFT is C64 OS's right shift, for a keyboard scanner that can.
    const ubyte MOD_SHIFT = 1
    const ubyte MOD_CBM = 2
    const ubyte MOD_CTRL = 4
    const ubyte MOD_RSHIFT = 8
    const ubyte MOD_COMMAND = MOD_CBM | MOD_CTRL    ; the ones that make a command
    ubyte key_mods

    ; a key command: a key with modifiers, and what it stands for.  key is a
    ; letter ('x') or a KEY_ constant; mods is MOD_ bits, the same as the
    ; digit of a C64 OS shortcut ("Cut:2xx" is ['x', MOD_CBM, ...]).
    struct KeyCommand {
        ubyte key
        ubyte mods
        ubyte command   ; what key_command() gives for it; not 0
    }

    ; the command of the key that getkey() returned last, or 0.  Its
    ; letter is compared in either case, and its modifiers must be
    ; exactly the ones of the key command (shift counts too).
    sub key_command(^^KeyCommand commands, ubyte count, ubyte key) -> ubyte {
        key = fold_case(key)
        ubyte mods = key_mods & (MOD_COMMAND | MOD_SHIFT)
        ^^KeyCommand kc = commands
        repeat count {
            if fold_case(kc.key) == key and kc.mods == mods
                return kc.command
            kc++
        }
        return 0
    }

    ; true when the key that getkey() returned last was typed with C= or
    ; CTRL: a command, not a character
    sub is_command_key() -> bool {
        return key_mods & MOD_COMMAND != 0
    }

    ; ---- widgets that are not modal ----
    ;
    ; A list, an input field and a text view can stay on the screen while
    ; the program goes on: the program reads the keys itself and gives
    ; each one to the widget that has the focus, with list_step(),
    ; input_step() or textview_step().  These say what the widget did with
    ; the key (STEP_UNUSED: a key for the program, such as Tab or a
    ; shortcut, or up at a list's first string).  list_open() and
    ; textview_open() draw the window and keep the screen under it, and
    ; list_close() and textview_close() put it back: in the opposite order
    ; to the opens, as the windows are a stack.  list_run(), input_run()
    ; and textview_run() are these with a loop of getkey().
    const ubyte STEP_USED = 0       ; the widget used the key
    const ubyte STEP_UNUSED = 1     ; not for the widget
    const ubyte STEP_DONE = 2       ; Return: the choice, the text
    const ubyte STEP_CANCEL = 3     ; STOP/ESC

    ; a routine of the program that getkey() calls again and again while
    ; it waits for a key (uilib_features.USE_IDLE), so that the program
    ; goes on with its work while a menu or a dialog waits: answering the
    ; network, say.  It must be short, and leave the screen alone.
    ; NULL: none.
    uword idle_routine = NULL

    sub idle() {
        if idle_routine != NULL
            void call(idle_routine)
    }

    ; a routine of the program that hands out keys before the keyboard
    ; (uilib_features.USE_KEY_ROUTINE): a test's control agent, which
    ; types keys that it gets over the network or a serial line, on any
    ; machine.  pollkey() calls it each time (and so getkey(), again and
    ; again while it waits): it returns a key in A, as getkey() gives one
    ; (a KEY_ constant or the character typed, in the program's encoding;
    ; a letter with C= or CTRL as the letter), with uilib.key_mods set to
    ; its MOD_ bits, or 0 for none, at once.  NULL: none.
    const bool KEY_ROUTINE = uilib_features.USE_KEY_ROUTINE
    uword key_routine = NULL

    ; (each platform's pollkey() first) key_routine's key, or 0
    sub routine_key() -> ubyte {
        if KEY_ROUTINE and key_routine != NULL
            return lsb(call(key_routine))
        return 0
    }

    ; the size of the screen, set by init()
    ubyte screen_width = txt.DEFAULT_WIDTH
    ubyte screen_height = txt.DEFAULT_HEIGHT

    ; call it first, and after changing screen mode: it reads the size of
    ; the screen.  On the Plus/4 it also makes the function keys give
    ; KEY_F1 .. KEY_F8.  In an extended memory build (USE_XMEM) the first
    ; call finds the extended memory (xmem.init()), and reserves
    ; "uilib_save" in it for the screen under menus; the program then calls
    ; xmem.require() and stops when it says no.
    sub init() {
        init_platform()
        screen_width = text_columns()
        screen_height = text_rows()
        if XMEM {
            if not save_open {
                save_open = true
                if not xmem.present()
                    void xmem.init()
                if SAVE_XMEM
                    void xrects.open(&save_xrects, "uilib_save", uilib_features.XMEM_SAVE_SIZE)
                else {
                    save_region = xmem.reserve("uilib_save", uilib_features.XMEM_SAVE_SIZE)
                    if save_region != 0
                        save_size = uilib_features.XMEM_SAVE_SIZE
                }
            }
        }
        ; a clipboard at the program's address has what was there before:
        ; empty, the first time
        if uilib_features.CLIPBOARD_AT != 0 and not clipboard_ready {
            clipboard[0] = 0
            clipboard_ready = true
        }
        if KEYBOARD
            keyboard.on()
        if MOUSE
            mouse_show(true)
    }
    bool clipboard_ready = false

    ; what a program calls before it ends (defer uilib.done() after init()):
    ; gives the keyboard back to the KERNAL when the scanner read it
    sub done() {
        if KEYBOARD
            keyboard.off()
        if MOUSE
            mouse_show(false)
        done_platform()
    }

    ; puts a screen code and colour on the screen, if it is on the screen.
    ; A position left of or above the screen wraps around to 255, so it is
    ; left out too.
    sub put(ubyte col, ubyte row, ubyte char, ubyte color) {
        pen_at(col, row)
        pen_style(color, false)
        out(char)
    }

    ; puts a screen code on the screen in reverse video when rev is true
    sub put_rev(ubyte col, ubyte row, ubyte char, ubyte color, bool rev) {
        pen_at(col, row)
        pen_style(color, rev)
        out(char)
    }

    ; puts count copies of a screen code in a row
    sub fill(ubyte col, ubyte row, ubyte count, ubyte char, ubyte color, bool rev) {
        pen_at(col, row)
        pen_style(color, rev)
        out_n(char, count)
    }

    ; ---- the pen ----
    ; The library draws with a pen: pen_at() puts it at a column and row,
    ; pen_style() gives it a colour and reverse video (pen_ink() changes
    ; only the colour), and out() draws a screen code where it is and moves
    ; it one column to the right.  What is off the screen is left out.
    ; (Fewer parameters for each character than put() has: smaller code.)
    ubyte pen_col
    ubyte pen_row
    ubyte pen_color         ; pen_style()'s colour
    ubyte pen_cell_color    ; the colour as set_cell() has it (reversed)
    ubyte pen_ink_color     ; pen_ink()'s colour, before it is reversed
    ubyte pen_bit           ; REVERSE_BIT when reversed, else 0
    bool pen_rev

    sub pen_at(ubyte col, ubyte row) {
        pen_col = col
        pen_row = row
    }

    sub pen_style(ubyte color, bool rev) {
        pen_color = color
        pen_rev = rev
        pen_bit = 0
        if rev
            pen_bit = REVERSE_BIT
        pen_ink(color)
    }

    ; the colour for what follows; pen_style()'s stays pen_color
    sub pen_ink(ubyte color) {
        pen_ink_color = color
        if pen_rev
            color = reverse_color(color)
        pen_cell_color = color
    }

    ; draws a screen code and moves the pen to the next column
    sub out(ubyte char) {
        if pen_col < screen_width and pen_row < screen_height
            set_cell(pen_col, pen_row, char | pen_bit, pen_cell_color)
        pen_col++
    }

    ; draws a character of a string (screen_char())
    sub out_char(ubyte ch) {
        out(screen_char(ch))
    }

    ; is ch one of the characters that look like a space but are not one:
    ; $a0 (PETSCII's shifted space, ISO's no-break space), and PETSCII's
    ; $e0, the same character?  Only with uilib_features.USE_SHOW_SPACES.
    sub hidden_space(ubyte ch) -> bool {
        if not uilib_features.USE_SHOW_SPACES
            return false
        return ch == SHIFT_SPACE or (not ISO and ch == $e0)
    }

    ; draws a character of a text that is edited (out_char()), with a
    ; hidden space (hidden_space()) as a space in the other video: reversed,
    ; or in a reversed selection not
    sub out_text_char(ubyte ch) {
        if hidden_space(ch) {
            ubyte ink = pen_ink_color
            pen_rev = not pen_rev
            pen_bit = if pen_rev REVERSE_BIT else 0
            pen_ink(ink)
            out(SPACE)
            pen_rev = not pen_rev
            pen_bit = if pen_rev REVERSE_BIT else 0
            pen_ink(ink)
            return
        }
        out(screen_char(ch))
    }

    ; draws count copies of a screen code
    sub out_n(ubyte char, ubyte count) {
        repeat count
            out(char)
    }

    ; draws a label in the pen's colour, the character after '&' in hot_color
    sub out_label(str label, ubyte hot_color) {
        ubyte i = 0
        while not label_end(label[i]) {
            if label[i] == '&'
                pen_ink(hot_color)
            else {
                out_char(label[i])
                pen_ink(pen_color)
            }
            i++
        }
    }

    ; draws at most width characters of a text, padded with spaces to width
    sub out_text(str text, ubyte width) {
        ubyte i = 0
        while i < width and text[i] != 0 {
            out_char(text[i])
            i++
        }
        out_n(SPACE, width - i)
    }

    ; A label is a string such as "&Open", whose character after '&' is its
    ; hotkey.  It ends at its 0 or at a '|', so that one string can hold
    ; several labels: "&Yes|&No".
    const ubyte LABEL_SEPARATOR = '|'

    sub label_end(ubyte ch) -> bool {
        return ch == 0 or ch == LABEL_SEPARATOR
    }

    ; the number of columns a label takes: its length without the '&'
    ; that marks its hotkey
    sub label_length(str label) -> ubyte {
        ubyte length = 0
        ubyte i = 0
        while not label_end(label[i]) {
            if label[i] != '&'
                length++
            i++
        }
        return length
    }

    ; the hotkey of a label, the character after its '&', in the case of
    ; fold_case; 0 if it has none
    sub label_hotkey(str label) -> ubyte {
        ubyte i = 0
        while not label_end(label[i]) {
            if label[i] == '&'
                return fold_case(label[i + 1])
            i++
        }
        return 0
    }

    ; the label after the one that label points to in a string of labels
    ; separated by '|', and NULL after the last one
    sub label_next(str label) -> uword {
        ubyte i = 0
        while label[i] != 0 {
            if label[i] == LABEL_SEPARATOR
                return label + i + 1
            i++
        }
        return NULL
    }

    ; draws a label; the character after '&' is drawn in hot_color.
    ; Returns the column after the label.
    sub draw_label(ubyte col, ubyte row, str label, ubyte color, ubyte hot_color, bool rev) -> ubyte {
        pen_at(col, row)
        pen_style(color, rev)
        out_label(label, hot_color)
        return pen_col
    }

    ; draws at most width characters of a text, padded with spaces to width
    sub draw_text(ubyte col, ubyte row, str text, ubyte width, ubyte color, bool rev) {
        pen_at(col, row)
        pen_style(color, rev)
        out_text(text, width)
    }

    ; the character a key types in an input field or the editor:
    ; shift-space ($a0) is a space, unless uilib_features.USE_SHIFT_SPACE
    ; is on.  (getkey() still returns $a0, with MOD_SHIFT in key_mods.)
    const ubyte SHIFT_SPACE = $a0
    sub typed_key(ubyte key) -> ubyte {
        if not uilib_features.USE_SHIFT_SPACE and key == SHIFT_SPACE
            return ' '
        return key
    }

    ; true for a key that types a character, false for a control key or a
    ; letter typed with C= or CTRL (the last key that getkey() returned)
    sub is_printable(ubyte key) -> bool {
        return (key & $60) != 0 and key != $7f and not is_command_key()
    }

    ; true in an extended memory build: the machine's library has extended
    ; memory and uilib_features.USE_XMEM is on.  A constant, so code under
    ; "if uilib.XMEM" is left out of the other builds.
    const bool XMEM = xmem.AVAILABLE and uilib_features.USE_XMEM
    ; the screen under menus is kept in extended memory, in an extended
    ; memory build.  Where the screen is in the CPU's memory
    ; (SCREEN_IN_MEMORY: the C64 and C128) xrects copies its rectangles
    ; there (SAVE_XMEM).  Where it is in the video chip (the X16, the
    ; MEGA65) the cells are read as without extended memory, a row at a
    ; time, and copied there through a row buffer (SAVE_COPY).
    const bool SAVE_XMEM = XMEM and SCREEN_IN_MEMORY
    const bool SAVE_COPY = XMEM and not SCREEN_IN_MEMORY
    ; the keyboard is read by the scanner (uilib_features.USE_KEYBOARD)
    const bool KEYBOARD = keyboard.AVAILABLE and uilib_features.USE_KEYBOARD

    ; ---- the mouse ----
    ; On a machine with one (the platform's HAS_MOUSE: the X16) and with
    ; uilib_features.USE_MOUSE, init() shows the pointer, and getkey() and
    ; pollkey() give a press of a button as KEY_MOUSE, with the text cell
    ; it was on in mouse_col and mouse_row, and the buttons pressed in
    ; mouse_buttons, and the modifier keys held in key_mods; the wheel
    ; comes as KEY_UP and KEY_DOWN.  While a button is held, a move to
    ; another cell comes as KEY_MOUSE_DRAG, with the cell in mouse_col and
    ; mouse_row: a widget that does not take it ignores it, as a key it
    ; does not know.  The widgets take a click (any button) as the key
    ; they would for it: a menu item or a button is chosen, a list's
    ; string selected (and chosen when it already was), a check box
    ; toggled, a dialog's control focused.  In an input field or the
    ; editor a click puts the cursor there, and a drag or a click with
    ; shift selects.
    ; menubar_find() gives the menu whose title was clicked, and
    ; statusline_command() the command of the item clicked.  A program
    ; that ignores KEY_MOUSE needs nothing more.
    const bool MOUSE = HAS_MOUSE and uilib_features.USE_MOUSE
    const ubyte KEY_MOUSE = $80
    const ubyte KEY_MOUSE_DRAG = $81
    const ubyte MOUSE_LEFT = 1
    const ubyte MOUSE_RIGHT = 2
    const ubyte MOUSE_MIDDLE = 4
    ubyte mouse_col
    ubyte mouse_row
    ubyte mouse_buttons
    ubyte mouse_held        ; the buttons held at the last read

    ; KEY_MOUSE for a button pressed since the last call, KEY_MOUSE_DRAG
    ; for a move to another cell with a button held, KEY_UP or KEY_DOWN
    ; for the wheel, or 0 (for pollkey())
    sub mouse_key() -> ubyte {
        ubyte buttons
        ubyte col
        ubyte row
        byte wheel
        ubyte mods
        buttons, col, row, wheel, mods = mouse_read()
        if wheel < 0
            return KEY_UP
        if wheel > 0
            return KEY_DOWN
        ubyte pressed = buttons & ~mouse_held
        bool held = buttons & mouse_held != 0
        mouse_held = buttons
        ubyte key = KEY_MOUSE
        if pressed != 0
            mouse_buttons = pressed
        else if held and (col != mouse_col or row != mouse_row)
            key = KEY_MOUSE_DRAG
        else
            return 0
        mouse_col = col
        mouse_row = row
        key_mods = mods
        return key
    }

    ; true when the last click was in the rectangle
    sub mouse_in(ubyte col, ubyte row, ubyte width, ubyte height) -> bool {
        return mouse_col >= col and mouse_col - col < width and mouse_row >= row and mouse_row - row < height
    }

    ; ---- saving and restoring the screen under menus and dialogs ----
    ; A stack: restore_rect() puts back the rectangle of the last
    ; save_rect() that is not yet restored.  Each one takes two bytes for
    ; each character cell, and four more.  The size is
    ; uilib_features.SAVE_SIZE (the platform's SAVE_SIZE unless the program
    ; gives another); in an extended memory build the stack is in extended
    ; memory instead (uilib_features.XMEM_SAVE_SIZE: xrects with
    ; SAVE_XMEM, the region save_region with SAVE_COPY), and SAVE_SIZE is
    ; not used.

    ; (one byte in an extended memory build, where it is not used)
    const uword SAVE_BYTES = if XMEM 1 else uilib_features.SAVE_SIZE
    ^^ubyte save_buffer = if uilib_features.SAVE_AT != 0 uilib_features.SAVE_AT else memory("uilib_save", if uilib_features.SAVE_AT != 0 1 else SAVE_BYTES, 1)
    uword save_top = 0
    ubyte[xrects.STATE] save_xrects     ; the stack in extended memory
    bool save_open = false
    ; SAVE_COPY: the stack's region in extended memory (0 without one),
    ; its size, and a row of cells on its way there
    long save_region = 0
    uword save_size = 0
    const ubyte ROW_CELLS = 40
    ^^ubyte save_row = memory("uilib_saverow", if SAVE_COPY ROW_CELLS * 2 else 1, 1)

    ; saves the characters and colours of a rectangle (the part that is on
    ; the screen).  Returns false if the buffer has no room for it: then
    ; nothing is saved and restore_rect() must not be called for it.
    sub save_rect(ubyte col, ubyte row, ubyte width, ubyte height) -> bool {
        if col >= screen_width or row >= screen_height
            width = 0
        else {
            width = min(width, screen_width - col)
            height = min(height, screen_height - row)
        }
        if width == 0
            height = 0
        if SAVE_XMEM
            return save_rect_xmem(col, row, width, height)
        if SAVE_COPY
            return save_rect_copy(col, row, width, height)
        if not XMEM {
            uword need = save_need(width, height)
            if save_top + need > SAVE_BYTES
                return false
            ^^ubyte p = save_buffer + save_top
            ubyte r, c
            if width != 0 {
                if SAVE_COLORS == 2 {
                    ; each character with its colour
                    for r in row to row + height - 1 {
                        save_ram(true)
                        for c in col to col + width - 1 {
                            p^^ = get_char(c, r)
                            p++
                            p^^ = get_color(c, r)
                            p++
                        }
                        save_ram(false)
                    }
                } else {
                    ; the characters, then the colours, two in a byte (or none)
                    ^^ubyte q = p + (width as uword) * height
                    bool high = false
                    for r in row to row + height - 1 {
                        save_ram(true)
                        for c in col to col + width - 1 {
                            p^^ = get_char(c, r)
                            p++
                            if SAVE_COLORS == 1 {
                                ubyte color = get_color(c, r) & 15
                                if high {
                                    q^^ |= color << 4
                                    q++
                                } else
                                    q^^ = color
                                high = not high
                            }
                        }
                        save_ram(false)
                    }
                    p = save_buffer + save_top + need - 4
                }
            }
            save_ram(true)
            p[0] = col
            p[1] = row
            p[2] = width
            p[3] = height
            save_ram(false)
            save_top += need
            return true
        }
        return false
    }

    ; the bytes that save_rect() takes for a rectangle: its characters,
    ; their colours (SAVE_COLORS) and the four bytes of its place
    sub save_need(ubyte width, ubyte height) -> uword {
        uword cells = (width as uword) * height
        if SAVE_COLORS == 2
            return cells * 2 + 4
        if SAVE_COLORS == 1
            return cells + (cells + 1) / 2 + 4
        return cells + 4
    }

    ; the same in extended memory: the characters, then the colours, as
    ; two rectangles of xrects
    sub save_rect_xmem(ubyte col, ubyte row, ubyte width, ubyte height) -> bool {
        if width == 0
            return false            ; nothing of it is on the screen
        uword offset = (row as uword) * screen_width + col
        if not xrects.save(&save_xrects, SCREEN_RAM + offset, width, height, screen_width)
            return false
        if not xrects.save(&save_xrects, COLOR_RAM + offset, width, height, screen_width) {
            void xrects.drop(&save_xrects)
            return false
        }
        return true
    }

    ; the same through extended memory, where the screen is not in the
    ; CPU's memory: each row's cells in pieces of up to ROW_CELLS, read
    ; into save_row and copied to the region, then the four bytes
    sub save_rect_copy(ubyte col, ubyte row, ubyte width, ubyte height) -> bool {
        long need = (width as long) * height * 2 + 4
        if save_top + need > save_size
            return false
        long at = save_region + save_top
        ubyte r, c
        if width != 0 {
            for r in row to row + height - 1 {
                c = col
                ubyte left = width
                while left != 0 {
                    ubyte piece = min(left, ROW_CELLS)
                    ^^ubyte p = save_row
                    repeat piece {
                        p^^ = get_char(c, r)
                        p++
                        p^^ = get_color(c, r)
                        p++
                        c++
                    }
                    xmem.stash(save_row, at, piece as uword * 2)
                    at += piece as uword * 2
                    left -= piece
                }
            }
        }
        save_row[0] = col
        save_row[1] = row
        save_row[2] = width
        save_row[3] = height
        xmem.stash(save_row, at, 4)
        save_top += lsw(need)
        return true
    }

    sub restore_rect_copy() {
        if save_top == 0
            return
        xmem.fetch(save_row, save_region + save_top - 4, 4)
        ubyte col = save_row[0]
        ubyte row = save_row[1]
        ubyte width = save_row[2]
        ubyte height = save_row[3]
        save_top -= (width as uword) * height * 2 + 4
        long at = save_region + save_top
        ubyte r, c
        if width != 0 {
            for r in row to row + height - 1 {
                c = col
                ubyte left = width
                while left != 0 {
                    ubyte piece = min(left, ROW_CELLS)
                    xmem.fetch(save_row, at, piece as uword * 2)
                    at += piece as uword * 2
                    ^^ubyte p = save_row
                    repeat piece {
                        restore_cell(c, r, p[0], p[1])
                        p += 2
                        c++
                    }
                    left -= piece
                }
            }
        }
    }

    ; puts back the last saved rectangle
    sub restore_rect() {
        if SAVE_XMEM {
            void xrects.restore(&save_xrects)     ; the colours
            void xrects.restore(&save_xrects)     ; the characters
            return
        }
        if SAVE_COPY {
            restore_rect_copy()
            return
        }
        if not XMEM {
            if save_top == 0
                return
            ^^ubyte p = save_buffer + save_top - 4
            save_ram(true)
            ubyte col = p[0]
            ubyte row = p[1]
            ubyte width = p[2]
            ubyte height = p[3]
            save_ram(false)
            save_top -= save_need(width, height)
            p = save_buffer + save_top
            ubyte r, c
            if width != 0 {
                if SAVE_COLORS == 2 {
                    for r in row to row + height - 1 {
                        save_ram(true)
                        for c in col to col + width - 1 {
                            restore_cell(c, r, p[0], p[1])
                            p += 2
                        }
                        save_ram(false)
                    }
                } else {
                    ^^ubyte q = p + (width as uword) * height
                    bool high = false
                    for r in row to row + height - 1 {
                        save_ram(true)
                        for c in col to col + width - 1 {
                            ubyte color = 0
                            if SAVE_COLORS == 1 {
                                color = q^^
                                if high {
                                    color >>= 4
                                    q++
                                }
                                color &= 15
                                high = not high
                            }
                            restore_cell(c, r, p^^, color)
                            p++
                        }
                        save_ram(false)
                    }
                }
            }
        }
    }

    ; the window of a menu, a list, a text view or a dialog (widget_open())
    Window widget_window
    Title widget_title = [NULL, SPACE, Justify::center, Alignment::topline, 0]

    ; draws the window of a list, a text view or a dialog in a style, with
    ; a title in its frame (NULL for none).  frame: its col, row, width
    ; and height, one after the other, as they are in the widget's struct.
    ; With keep it keeps the screen under it first (with the shadow's
    ; column and row): it returns true when it did, for restore_rect().
    sub widget_open(^^Style style, str title, ^^ubyte frame, bool keep) -> bool {
        ; start_col, start_row, width, height
        sys.memcopy(frame, &widget_window.start_col, 4)
        return widget_window_open(style, title, keep)
    }

    ; the same with the frame already in widget_window (a menu's).  Its
    ; theme is the style's, or theme_default.
    sub widget_window_open(^^Style style, str title, bool keep) -> bool {
        widget_window.theme = style.theme
        if widget_window.theme == NULL
            widget_window.theme = theme_default
        widget_window.color = style.color
        widget_window.shadow = style.shadow
        widget_window.title = NULL
        if title != NULL {
            widget_title.text = title
            widget_title.color = style.color
            widget_window.title = &&widget_title
        }
        bool saved = false
        if keep
            saved = save_rect(widget_window.start_col, widget_window.start_row, widget_window.width + 1, widget_window.height + 1)
        window(&&widget_window)
        return saved
    }

    ; draw a window defined by a ^^Window struct.
    sub window(^^Window w) {
        window_outline(w)
        window_clear(w)
        if w.title != NULL
            window_title(w)
        if w.shadow != NULL
            window_shadow(w)
    }

    ; clears *inside* the window outline
    ; can be used on drawn window unless title
    ; alignment is below, then you need to redraw the title.
    sub window_clear(^^Window w) {
        if w.width < 3 or w.height < 3
            return
        ubyte c1 = w.start_col + 1
        ubyte r1 = w.start_row + 1
        ubyte c2 = min(w.start_col + w.width - 2, screen_width - 1)
        ubyte r2 = min(w.start_row + w.height - 2, screen_height - 1)
        ubyte i

        if c1 > c2
            return
        pen_style(w.color, false)
        for i in r1 to r2 {
            pen_at(c1, i)
            out_n(SPACE, c2 - c1 + 1)
        }
    }

    sub window_outline(^^Window w) {
        if w.width < 2 or w.height < 2
            return
        ^^Theme t = w.theme
        if t == NULL
            t = theme_default
        ubyte c1 = w.start_col
        ubyte r1 = w.start_row
        ubyte c2 = w.start_col + w.width - 1
        ubyte r2 = w.start_row + w.height - 1
        ubyte inner = w.width - 2
        ubyte i

        pen_style(w.color, false)
        pen_at(c1, r1)
        out(t.ul)
        out_n(t.tl, inner)
        out(t.ur)
        pen_at(c1, r2)
        out(t.ll)
        out_n(t.bl, inner)
        out(t.lr)
        for i in r1 + 1 to r2 - 1 {
            pen_at(c1, i)
            out(t.ls)
            pen_col = c2
            out(t.rs)
        }
    }

    ; draw a drop shadow to the right of and below a window.
    sub window_shadow(^^Window w) {
        if w.width < 2 or w.height < 2
            return
        ubyte ds = w.shadow.char
        ubyte c3 = w.start_col + w.width       ; right of the window
        ubyte r2 = w.start_row + w.height - 1
        ubyte i

        pen_style(w.shadow.color, false)
        ; right side, from the second row to the bottom row
        for i in w.start_row + 1 to r2 {
            pen_at(c3, i)
            out(ds)
        }
        ; bottom, from the third column to the column right of the window
        pen_at(w.start_col + 2, r2 + 1)
        out_n(ds, w.width - 1)
    }

    ; draw a title on the top row of the window, or just above or below it.
    ; The text and its fillers have to fit between the corners, with
    ; a line character on each side; a title that doesn't is left out.
    sub window_title(^^Window w) {
        uword title = w.title.text
        ubyte title_length
        ubyte title_start
        ubyte max_title
        ubyte trow
        ubyte tfill
        ubyte i

        if w.width < 5 or title == NULL
            return
        title_length = strings.length(title)
        max_title = w.width - 4
        if title_length == 0 or title_length > max_title
            return

        trow = w.start_row
        when w.title.alignment {
            Alignment::above -> trow--
            Alignment::below -> trow++
        }

        ; the column of the first filler, relative to the window
        when w.title.justification {
            Justify::left -> title_start = 1
            Justify::right -> title_start = max_title - title_length + 1
            else -> title_start = (max_title - title_length) / 2 + 1
        }

        tfill = w.title.filler
        pen_at(w.start_col + title_start, trow)
        pen_style(w.title.color, false)
        if tfill != 0
            out(tfill)
        else
            pen_col++
        for i in 0 to title_length - 1
            out_char(title[i])
        if tfill != 0
            out(tfill)
    }
}
