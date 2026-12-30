%import uilib
%import uilib_term_platform

; uilib terminals: a window that shows what a program receives as a
; terminal would, from a BBS, a serial port or another program: text with
; the control codes of PETSCII (the Commodore machines' screen editor) or
; of ANSI (a VT100's escape sequences).  Where the bytes come from is the
; program's: it hands them to term_write() or term_print(), and sends what
; term_key() makes of a key.  So the terminal knows nothing of modems or
; networks, and a test can feed it a file.
;
; term_open() draws its window (with its frame and title, as a text
; view's, or frameless: the text over all of it), term_close() puts back
; the screen under it.  It stays on the
; screen as the program's other widgets do (the comment at STEP_USED in
; uilib.p8): the program reads the keys with pollkey(), gives the
; terminal's to term_key(), and calls term_focus() when the focus moves,
; for the cursor.  The cursor is the cell under it in reverse video.
;
; The characters are in the terminal's character set, PETSCII or ASCII,
; whatever the program's is: they are converted for the screen, and the
; letters typed for the other end (term_key()).  PETSCII's graphics show
; only where the screen is PETSCII, and ASCII's {|}~ there as PETSCII's
; graphics; bytes above $7f in ANSI are Latin-1, UTF-8 or code page 437
; (Terminal.host; UTF-8 a character a cell).  Latin-1's characters show as
; ISO on an ISO screen; on a PETSCII one its letters without their
; accents, the others as '?'.  Lines and blocks of DEC line drawing
; (ESC ( 0, SO and SI), code page 437 (also ESC [ 11 m) and UTF-8 show as
; the platform's glyphs (term_glyph(), uilib_term_platform.p8), or as the
; program's (Terminal.glyphs).
;
; PETSCII: the colour codes, reverse on and off, the cursor keys, Home,
; CLR, DEL and INST, and Return (which also ends reverse).  After a line's
; last column the cursor moves as the KERNAL's does: left, DEL, right, up
; and down from the next line's start, Return and a character once.  $0e
; and $8e (the lowercase and the uppercase set) set Terminal.upper and
; charset_changed: the program switches the screen's set (txt.uppercase(),
; txt.lowercase()) and back to its own while a menu is up.  The others
; ($08, $09 ...) are left out.
; ANSI: CR, LF, BS, Tab; ESC [ with A-G, H, f, d, J, K, L, M, @, P, X,
; S, T, r (the scrolling region), s, u, m (bold, reverse, the eight
; colours and the bright ones, and the backgrounds where cells have them
; (HAS_CELL_BACKGROUND), elsewhere black on one as reverse in its colour;
; 38;5, 38;2, 48;5 and 48;2 as the nearest of the 16), b (the last
; character again), I and Z (tab
; stops), h/l with 4 (insert), ?1 (the cursor keys' ESC O), ?7 (wrap),
; ?25 (the cursor) and ?47, ?1047, ?1049 (the other screen), and 5 n,
; 6 n and c, which are answered (term_reply()); ESC 7, 8, D, M, E and c.
; BEL sets the terminal's bell.  The rest is read and left out.
;
; The window has to be on the screen, as a whole; it does not keep what
; scrolls out of it.  uilib_features.USE_TERM_ANSI and USE_TERM_PETSCII
; leave out one of the two.
uilib {
%option merge

    const ubyte TERM_PETSCII = 0
    const ubyte TERM_ANSI = 1

    struct Terminal {
        str title           ; NULL for none
        ubyte col           ; the window, with its frame
        ubyte row
        ubyte width
        ubyte height
        ubyte mode          ; TERM_PETSCII or TERM_ANSI
        bool frameless      ; no frame and no title: the text fills the window
        ubyte host          ; ANSI: the other end's bytes above $7f, TERM_LATIN1
                            ; (ISO 8859-1), TERM_UTF8 (a character a cell) or
                            ; TERM_CP437 (code page 437, as BBSes send)
        bool del_7f         ; ANSI: DEL sends $7f (linux's kbs), not BS
        bool meta           ; ANSI: C= (Alt) with a key sends ESC and the key
        bool cbm_graphics   ; PETSCII: C= with a letter sends its graphics
                            ; character, as a Commodore's keyboard types it
        bool smooth         ; each line scrolls on its own, not several at
                            ; once (jump scrolling)
        ^^ubyte glyphs      ; the lines' and blocks' screen codes, TERM_GLYPHS + 1
                            ; of them (G_ order); NULL for the platform's
        ; (the rest is the terminal's: term_open() sets it)
        ubyte cols          ; the inside's size: the window's, less the frame
        ubyte rows
        ubyte x             ; the cursor, in the window's inside; x is the
        ubyte y             ; inside's width after the line's last column
        ubyte color         ; the colour of what comes next
        ubyte normal        ; the style's colour: the first, and ANSI's default
        bool rev
        bool bold
        ubyte fg            ; ANSI's colour, 0-15, or TERM_DEFAULT
        ubyte bg            ; ANSI's background, 0-15, or TERM_DEFAULT
        ubyte paper         ; the background's ink, where cells have one
        ubyte default_paper ; and the window's (term_open())
        bool bg_rev         ; where they have not: black on it is reverse
        ubyte bright        ; bold in the default colour: term_open() makes it
                            ; ANSI's bright white, the program may change it
        ubyte last          ; the last cell drawn, a screen code (ESC [ b)
        bool has_last       ; and whether there is one
        bool g0_dec         ; ESC ( 0: G0 is DEC line drawing
        bool g1_dec         ; ESC ) 0: G1 is
        bool shift_out      ; SO: G1 is used, SI: G0
        bool cp437          ; ESC [ 11 m: the bytes above $7f are code page 437
        bool insert         ; ESC [ 4 h: characters put in, not over
        bool nowrap         ; ESC [ ? 7 l: no wrap after the last column
        bool app_keys       ; ESC [ ? 1 h: the cursor keys send ESC O A ...
        bool alt_screen     ; ESC [ ? 1049 h (47, 1047): the other screen
        bool alt_saved      ; and the first one's text kept (save_rect())
        ubyte utf8_left     ; the bytes still to come of a UTF-8 character
        ubyte utf8_lead     ; its first byte
        ubyte utf8_second   ; and its second, once there is one (0 before)
        ubyte region_top    ; the scrolling region (ESC [ t;b r): its first
        ubyte region_bottom ; and last line, in the inside
        ubyte saved_x       ; ESC 7, ESC [ s
        ubyte saved_y
        ubyte state         ; the escape sequence read so far (TS_)
        ubyte param         ; ESC [: the parameter being read
        ubyte[TERM_PARAMS] params
        uword number0       ; the first parameter, up to 65535 (?1049)
        bool private        ; ESC [ ?
        bool cursor         ; the other end shows the cursor (ESC [ ?25 h)
        bool focused        ; term_focus()
        bool shown          ; the cursor is on the screen, at shown_col, shown_row
        ubyte shown_col
        ubyte shown_row
        bool saved          ; term_open() kept the screen under it
        bool bell           ; a BEL came: the program's to sound, and to clear
        bool upper          ; PETSCII: the other end chose the uppercase set
                            ; ($8e), not the lowercase ($0e)
        bool charset_changed ; upper changed: the program's to switch the
                            ; screen's set, and to clear
    }

    const ubyte TERM_DEFAULT = 255
    const ubyte TERM_EXACT = 16         ; a colour by its C64 number, not ANSI's

    ; Terminal.host
    const ubyte TERM_LATIN1 = 0
    const ubyte TERM_UTF8 = 1
    const ubyte TERM_CP437 = 2

    ; the glyphs that DEC line drawing, code page 437 and UTF-8 have and the
    ; platform draws (term_glyph(), uilib_term_platform.p8): their numbers
    ; in the tables below, in which a value below $80 is a glyph (0 for
    ; none: '?') and one from $a0 a Latin-1 character (tools/termglyphs.py
    ; makes them)
    const ubyte G_H = 1
    const ubyte G_V = 2
    const ubyte G_DR = 3
    const ubyte G_DL = 4
    const ubyte G_UR = 5
    const ubyte G_UL = 6
    const ubyte G_VR = 7
    const ubyte G_VL = 8
    const ubyte G_HD = 9
    const ubyte G_HU = 10
    const ubyte G_VH = 11
    const ubyte G_DH = 12
    const ubyte G_DV = 13
    const ubyte G_DDR = 14
    const ubyte G_DDL = 15
    const ubyte G_DUR = 16
    const ubyte G_DUL = 17
    const ubyte G_DVR = 18
    const ubyte G_DVL = 19
    const ubyte G_DHD = 20
    const ubyte G_DHU = 21
    const ubyte G_DVH = 22
    const ubyte G_LIGHT = 23
    const ubyte G_MEDIUM = 24
    const ubyte G_DARK = 25
    const ubyte G_FULL = 26
    const ubyte G_UPPER = 27
    const ubyte G_LOWER = 28
    const ubyte G_LEFT = 29
    const ubyte G_RIGHT = 30
    const ubyte G_UP = 31
    const ubyte G_DOWN = 32
    const ubyte G_RIGHTA = 33
    const ubyte G_LEFTA = 34
    const ubyte G_DIAMOND = 35
    const ubyte G_BULLET = 36
    const ubyte G_PI = 37
    const ubyte G_LE = 38
    const ubyte G_GE = 39
    const ubyte G_NE = 40
    const ubyte G_SQUARE = 41
    const ubyte G_RDR = 42
    const ubyte G_RDL = 43
    const ubyte G_RUR = 44
    const ubyte G_RUL = 45
    const ubyte TERM_GLYPHS = 45
    ubyte[31] term_dec = [
        $23, $18, $00, $00, $00, $00, $b0, $b1, $00, $00, $06, $04, $03, $05, $0b, $01,
        $01, $01, $01, $01, $07, $08, $0a, $09, $02, $26, $27, $25, $28, $a3, $b7
    ]
    ubyte[128] term_cp437 = [
        $c7, $fc, $e9, $e2, $e4, $e0, $e5, $e7, $ea, $eb, $e8, $ef, $ee, $ec, $c4, $c5,
        $c9, $e6, $c6, $f4, $f6, $f2, $fb, $f9, $ff, $d6, $dc, $a2, $a3, $a5, $00, $00,
        $e1, $ed, $f3, $fa, $f1, $d1, $aa, $ba, $bf, $00, $ac, $bd, $bc, $a1, $ab, $bb,
        $17, $18, $19, $02, $08, $13, $13, $0f, $0f, $13, $0d, $0f, $11, $11, $11, $04,
        $05, $0a, $09, $07, $01, $0b, $12, $12, $10, $0e, $15, $14, $12, $0c, $16, $15,
        $15, $14, $14, $10, $10, $0e, $0e, $16, $16, $06, $03, $1a, $1c, $1d, $1e, $1b,
        $00, $df, $00, $25, $00, $00, $b5, $00, $00, $00, $00, $00, $00, $00, $00, $00,
        $00, $b1, $27, $26, $00, $00, $f7, $00, $b0, $00, $b7, $00, $00, $b2, $29, $a0
    ]
    ubyte[160] term_u2500 = [
        $01, $01, $02, $02, $01, $01, $02, $02, $01, $01, $02, $02, $03, $03, $03, $03,
        $04, $04, $04, $04, $05, $05, $05, $05, $06, $06, $06, $06, $07, $07, $07, $07,
        $07, $07, $07, $07, $08, $08, $08, $08, $08, $08, $08, $08, $09, $09, $09, $09,
        $09, $09, $09, $09, $0a, $0a, $0a, $0a, $0a, $0a, $0a, $0a, $0b, $0b, $0b, $0b,
        $0b, $0b, $0b, $0b, $0b, $0b, $0b, $0b, $0b, $0b, $0b, $0b, $01, $01, $02, $02,
        $0c, $0d, $0e, $0e, $0e, $0f, $0f, $0f, $10, $10, $10, $11, $11, $11, $12, $12,
        $12, $13, $13, $13, $14, $14, $14, $15, $15, $15, $16, $16, $16, $2a, $2b, $2d,
        $2c, $00, $00, $00, $01, $02, $01, $02, $01, $02, $01, $02, $01, $02, $01, $02,
        $1b, $1c, $1c, $1c, $1c, $1c, $1a, $1a, $1a, $1a, $1a, $1d, $1d, $1d, $1d, $1d,
        $1e, $17, $18, $19, $1b, $1e, $1c, $1c, $1b, $1a, $18, $1a, $1a, $1b, $18, $1a
    ]
    ; the parameters of an escape sequence that are kept: ESC [ 0;1;5;37;44 m
    ; has five, and a colour of 38;2;r;g;b five by itself.  More are dropped.
    const ubyte TERM_PARAMS = 16

    ; what was read of an escape sequence
    const ubyte TS_TEXT = 0
    const ubyte TS_ESC = 1      ; ESC
    const ubyte TS_CSI = 2      ; ESC [, and its parameters
    const ubyte TS_SKIP = 3     ; ESC ( and the like: one more byte
    const ubyte TS_OSC = 4      ; ESC ] (P X ^ _): up to BEL or ESC
    const ubyte TS_G0 = 5       ; ESC (: G0's character set
    const ubyte TS_G1 = 6       ; ESC ): G1's

    ; the terminal that term_write() works on, copied there and back (its
    ; fields at fixed addresses: smaller and quicker code than through the
    ; pointer), and its inside on the screen
    Terminal term_now
    ubyte term_left
    ubyte term_top
    ubyte term_cols
    ubyte term_rows

    ; the C64's sixteen colours as the machine has them, by the C64's numbers
    ubyte[16] term_colors = [
        COLOR_BLACK, COLOR_WHITE, COLOR_RED, COLOR_CYAN,
        COLOR_PURPLE, COLOR_GREEN, COLOR_BLUE, COLOR_YELLOW,
        COLOR_ORANGE, COLOR_BROWN, COLOR_PINK, COLOR_DARK_GRAY,
        COLOR_GRAY, COLOR_LIGHT_GREEN, COLOR_LIGHT_BLUE, COLOR_LIGHT_GRAY
    ]
    ; PETSCII's colour codes, in the same order
    ubyte[16] term_petscii_colors = [
        $90, $05, $1c, $9f, $9c, $1e, $1f, $9e, $81, $95, $96, $97, $98, $99, $9a, $9b
    ]
    ; ANSI's eight colours and their bright ones, as the C64's numbers
    ; (yellow is orange: on a Commodore screen brown can hardly be read)
    ; where cells have a background: the colour (a colour byte, as
    ; term_colors's) for text whose own is the window's background's, on
    ; that background, where it would not be seen; TERM_DEFAULT for none
    ; (it stays so).  From the next ESC [ ... m or PETSCII colour code.
    ubyte term_instead = TERM_DEFAULT
    ubyte[16] term_ansi_colors = [0, 2, 5, 8, 6, 4, 3, 15, 11, 10, 13, 7, 14, 4, 3, 1]

    ; draws the terminal's window, empty, with the cursor in its top left
    ; corner: with a frame and its title, or frameless, the text over all
    ; of it.  With keep it keeps the screen under it, for term_close().
    ; False when the window is too small (3x3 with a frame, 1x1 without)
    ; or not on the screen as a whole.
    sub term_open(^^Terminal t, ^^Style style, bool keep) -> bool {
        ubyte least = 3
        if t.frameless
            least = 1
        if t.width < least or t.height < least or t.col + t.width > screen_width or t.row + t.height > screen_height
            return false
        t.normal = style.color
        t.bright = term_colors[term_ansi_colors[15]]
        if t.frameless {
            t.saved = false
            if keep
                t.saved = save_rect(t.col, t.row, t.width, t.height)
        } else
            t.saved = widget_open(style, t.title, (t as ^^ubyte) + offsetof(Terminal.col), keep)
        t.shown = false
        t.focused = true
        ; the window's background: a space's in the normal colour
        ubyte frame = term_frame(t)
        pen_at(t.col + frame, t.row + frame)
        pen_style(t.normal, false)
        out(SPACE)
        t.default_paper = paper_of(get_color(t.col + frame, t.row + frame))
        term_load(t)
        term_reset()
        if t.frameless
            term_erase_rows(0, term_rows)
        term_store(t)
        t.cols = term_cols
        t.rows = term_rows
        term_cursor_show(t)
        return true
    }

    ; puts back the screen under the terminal
    sub term_close(^^Terminal t) {
        term_cursor_hide(t)
        if t.alt_saved
            restore_rect()          ; (on the save stack after the window's)
        t.alt_saved = false
        t.alt_screen = false
        if t.saved
            restore_rect()
        t.saved = false
    }

    ; whether the terminal has the focus: its cursor shows only then
    sub term_focus(^^Terminal t, bool focused) {
        t.focused = focused
        if focused
            term_cursor_show(t)
        else
            term_cursor_hide(t)
    }

    ; clears the window and puts the cursor in its top left corner
    sub term_clear(^^Terminal t) {
        term_cursor_hide(t)
        term_load(t)
        term_erase_rows(0, term_rows)
        term_now.x = 0
        term_now.y = 0
        term_store(t)
        term_cursor_show(t)
    }

    ; shows count bytes that came from the other end
    sub term_write(^^Terminal t, ^^ubyte bytes, uword count) {
        if count == 0
            return
        term_cursor_hide(t)
        term_load(t)
        while count != 0 {
            ; a run of printable characters at once, or a byte the long way
            ubyte n = term_run(bytes, count)
            if n == 0 {
                term_ahead = bytes + 1
                term_ahead_left = count - 1
                term_byte(@(bytes))
                n = 1
            }
            bytes += n
            count -= n
        }
        term_ahead_left = 0
        term_store(t)
        term_cursor_show(t)
    }

    ; draws the printable characters at bytes, up to count and the line's
    ; end, with the colours worked out once; how many (0: the first is not
    ; such a character, or the terminal is in the middle of something, and
    ; term_byte() takes it).  ANSI: ASCII's $20-$7e, not in DEC line
    ; drawing; PETSCII: all but the control codes.
    sub term_run(^^ubyte bytes, uword count) -> ubyte {
        if term_now.x >= term_cols or term_now.insert
            return 0
        bool ansi = term_ansi(term_now.mode)
        if ansi {
            if not uilib_features.USE_TERM_ANSI or term_now.state != TS_TEXT or term_now.utf8_left != 0
                return 0
            if term_now.g0_dec or term_now.g1_dec or term_now.shift_out
                return 0
        } else if not uilib_features.USE_TERM_PETSCII
            return 0
        ubyte room = min(term_cols - term_now.x, len(term_run_codes))
        if count < room
            room = lsb(count)
        ubyte n = 0
        while n < room {
            ubyte b = bytes[n]
            if ansi {
                if b < $20 or b >= $7f
                    break
            } else if b & $7f < $20
                break
            n++
        }
        if n == 0
            return 0
        ; the colour, and the reverse bit where there is no background
        ubyte color
        ubyte bit = 0
        if term_paper()
            color = term_cell_color(term_now.rev)
        else {
            pen_style(term_now.color, term_now.rev != term_now.bg_rev)
            color = pen_cell_color
            bit = pen_bit
        }
        ubyte code
        ubyte i
        if ansi and not ISO {
            ; ASCII's screen codes, from a table made the first time
            if not term_ascii_made {
                for i in 0 to len(term_ascii_codes) - 1
                    term_ascii_codes[i] = screen_char(term_to_petscii(i + $20))
                term_ascii_made = true
            }
            for i in 0 to n - 1 {
                code = term_ascii_codes[bytes[i] - $20]
                term_run_codes[i] = code | bit
            }
        } else {
            for i in 0 to n - 1 {
                code = bytes[i]
                if not ansi and ISO
                    code = term_to_ascii(code)
                code = screen_char(code)
                term_run_codes[i] = code | bit
            }
        }
        put_cells(term_left + term_now.x, term_top + term_now.y, &term_run_codes, n, color)
        term_now.last = code
        term_now.has_last = true
        term_now.x += n
        return n
    }
    ubyte[80] term_run_codes        ; term_run()'s screen codes
    ; ASCII's $20-$7e as screen codes on a PETSCII screen (term_run())
    ubyte[95] term_ascii_codes
    bool term_ascii_made = false

    ; the same for a string's bytes: in the terminal's character set
    ; (iso: and petscii: strings), not the program's
    sub term_print(^^Terminal t, str text) {
        term_write(t, text, strings.length(text))
    }

    ; what a key (getkey(), pollkey()) sends to the other end: a string of
    ; bytes in the terminal's character set, "" for none (it is overwritten
    ; by the next call).  ANSI: Return is CR, DEL is BS, STOP/ESC is ESC,
    ; the cursor keys, Home, End, Insert, Page Up and Down and F1 to F8 are
    ; a VT220's sequences, and CTRL with a letter is its control code.
    ; PETSCII: the key itself, which is PETSCII's code (End, Page Up and
    ; Down and KEY_BOTTOM are left out); CTRL with a letter too, and C= with
    ; one its graphics character with Terminal.cbm_graphics.
    str term_sent = "??????"

    sub term_key(^^Terminal t, ubyte key) -> str {
        term_sent[0] = 0
        if MOUSE and (key == KEY_MOUSE or key == KEY_MOUSE_DRAG)
            return term_sent
        ; CTRL and a letter: its control code, $01 for A
        ubyte letter = key & $1f
        if key_mods & MOD_CTRL != 0 and letter >= 1 and letter <= 26 and key & $40 != 0
            return term_sent1(letter)
        ; CTRL-I and CTRL-X, which getkey() gives as Tab and back-Tab: their
        ; codes are the same
        if key_mods & MOD_CTRL != 0 and (key == KEY_TAB or key == KEY_BACKTAB)
            return term_sent1(key)
        ; C= and a letter: its graphics character
        if t.cbm_graphics and not term_ansi(t.mode) {
            ubyte graphic = cbm_graphic(key)
            if graphic != 0
                return term_sent1(graphic)
        }
        if is_printable(key) {
            if term_ansi(t.mode) {
                key = term_ascii_key(key)
                if ISO and key >= $80 {
                    if t.host == TERM_UTF8 {
                        ; Latin-1's in UTF-8: two bytes
                        term_sent[0] = $c0 | (key >> 6)
                        term_sent[1] = $80 | (key & $3f)
                        term_sent[2] = 0
                        return term_sent
                    }
                    if t.host == TERM_CP437
                        key = term_to_cp437(key)
                }
            } else if ISO
                key = term_to_petscii(key)
            return term_sent1(key)
        }
        if is_command_key() {
            ; Meta: ESC and the key, for C= (Alt) and one the program did not take
            if t.meta and term_ansi(t.mode) and key_mods & MOD_CBM != 0 and (key & $60) != 0 and key != $7f {
                term_sent[0] = $1b
                term_sent[1] = term_ascii_key(key)
                term_sent[2] = 0
            }
            return term_sent
        }
        if not term_ansi(t.mode) {
            if key != KEY_END and key != KEY_PAGE_UP and key != KEY_PAGE_DOWN and key != KEY_BOTTOM
                void term_sent1(key)
            return term_sent
        }
        when key {
            KEY_ENTER -> return term_sent1($0d)
            KEY_DELETE -> {
                if t.del_7f
                    return term_sent1($7f)
                return term_sent1($08)
            }
            KEY_ESCAPE -> return term_sent1($1b)
            KEY_TAB -> return term_sent1($09)
            KEY_BACKTAB -> return term_csi($5a, 0)          ; ESC [ Z
            KEY_UP -> return term_cursor_key(t, $41)        ; A
            KEY_DOWN -> return term_cursor_key(t, $42)      ; B
            KEY_RIGHT -> return term_cursor_key(t, $43)     ; C
            KEY_LEFT -> return term_cursor_key(t, $44)      ; D
            KEY_HOME -> return term_cursor_key(t, $48)      ; H
            KEY_END -> return term_cursor_key(t, $46)       ; F
            KEY_INSERT -> return term_csi($7e, 2)   ; ~
            KEY_PAGE_UP -> return term_csi($7e, 5)
            KEY_PAGE_DOWN -> return term_csi($7e, 6)
            KEY_F1 -> return term_ss3($50)          ; ESC O P
            KEY_F2 -> return term_ss3($51)
            KEY_F3 -> return term_ss3($52)
            KEY_F4 -> return term_ss3($53)
            KEY_F5 -> return term_csi($7e, 15)
            KEY_F6 -> return term_csi($7e, 17)
            KEY_F7 -> return term_csi($7e, 18)
            KEY_F8 -> return term_csi($7e, 19)
            KEY_F9 -> return term_csi($7e, 20)
            KEY_F10 -> return term_csi($7e, 21)
            KEY_F11 -> return term_csi($7e, 23)
            KEY_F12 -> return term_csi($7e, 24)
        }
        return term_sent
    }

    ; a cursor key: ESC [ and its letter, or ESC O after ESC [ ? 1 h
    sub term_cursor_key(^^Terminal t, ubyte final) -> str {
        if t.app_keys
            return term_ss3(final)
        return term_csi(final, 0)
    }

    ; a Latin-1 character in code page 437, '?' where it has none
    sub term_to_cp437(ubyte c) -> ubyte {
        if uilib_features.USE_TERM_GLYPHS {
            ubyte i
            for i in 0 to len(term_cp437) - 1 {
                if term_cp437[i] == c
                    return i + $80
            }
        }
        return $3f
    }

    ; a typed key in the terminal's ASCII (ISO in an ISO program)
    sub term_ascii_key(ubyte key) -> ubyte {
        if ISO
            return key
        return term_typed_ascii(key)
    }

    sub term_sent1(ubyte b) -> str {
        term_sent[0] = b
        term_sent[1] = 0
        return term_sent
    }

    ; ESC [, a number (none for 0), and the final byte
    sub term_csi(ubyte final, ubyte number) -> str {
        term_sent[0] = $1b
        term_sent[1] = $5b      ; [
        ubyte i = 2
        if number >= 10 {
            term_sent[i] = $30 + number / 10
            i++
        }
        if number != 0 {
            term_sent[i] = $30 + number % 10
            i++
        }
        term_sent[i] = final
        term_sent[i + 1] = 0
        return term_sent
    }

    ; ESC O and a byte
    sub term_ss3(ubyte final) -> str {
        term_sent[0] = $1b
        term_sent[1] = $4f      ; O
        term_sent[2] = final
        term_sent[3] = 0
        return term_sent
    }

    ; what the terminal answers the other end (ESC [ 6 n, 5 n, c): the
    ; bytes term_write() put there since the last term_reply(), in the
    ; terminal's character set, "" for none.  The program sends them after
    ; each term_write().  Up to TERM_REPLY_SIZE bytes: an answer that does
    ; not fit is dropped, whole.
    const ubyte TERM_REPLY_SIZE = 32
    ubyte[TERM_REPLY_SIZE + 1] term_replies
    ubyte term_replies_len
    bool term_replies_taken = true

    sub term_reply() -> str {
        if term_replies_taken
            return ""
        term_replies_taken = true
        term_replies[term_replies_len] = 0
        return &term_replies
    }

    ; ESC [ row ; col R, put together
    str term_position = "??????????"
    ubyte term_position_len

    ; a number's decimal digits (ASCII's: the same in PETSCII), at the end
    sub term_position_number(ubyte n) {
        if n >= 100 {
            term_position[term_position_len] = $30 + n / 100
            term_position_len++
        }
        if n >= 10 {
            term_position[term_position_len] = $30 + (n / 10) % 10
            term_position_len++
        }
        term_position[term_position_len] = $30 + n % 10
        term_position_len++
    }

    ; adds an answer, in the terminal's character set, when it fits whole
    sub term_answer(str bytes) {
        if term_replies_taken {
            term_replies_len = 0
            term_replies_taken = false
        }
        ubyte length = strings.length(bytes)
        if term_replies_len + length > TERM_REPLY_SIZE
            return
        void strings.copy(bytes, &term_replies + term_replies_len)
        term_replies_len += length
    }

    ; ---- (on term_now) ----

    sub term_ansi(ubyte mode) -> bool {
        if not uilib_features.USE_TERM_PETSCII
            return true
        return uilib_features.USE_TERM_ANSI and mode == TERM_ANSI
    }

    sub term_load(^^Terminal t) {
        sys.memcopy(t, &term_now, sizeof(Terminal))
        ubyte frame = term_frame(t)
        term_left = t.col + frame
        term_top = t.row + frame
        term_cols = t.width - frame * 2
        term_rows = t.height - frame * 2
    }

    ; the frame's cells on each side: 1, or 0 frameless
    sub term_frame(^^Terminal t) -> ubyte {
        if t.frameless
            return 0
        return 1
    }

    sub term_store(^^Terminal t) {
        sys.memcopy(&term_now, t, sizeof(Terminal))
    }

    ; the colours, the cursor and the escape sequences as they start (ESC c)
    sub term_reset() {
        term_now.x = 0
        term_now.y = 0
        term_now.saved_x = 0
        term_now.saved_y = 0
        term_now.color = term_now.normal
        term_now.rev = false
        term_now.bold = false
        term_now.fg = TERM_DEFAULT
        term_now.bg = TERM_DEFAULT
        term_now.bg_rev = false
        term_now.paper = term_now.default_paper
        term_now.state = TS_TEXT
        term_now.cursor = true
        term_now.region_top = 0
        term_now.region_bottom = term_rows - 1
        term_now.bell = false
        term_set_upper(false)
        term_now.has_last = false
        term_now.g0_dec = false
        term_now.g1_dec = false
        term_now.shift_out = false
        term_now.cp437 = false
        term_now.insert = false
        term_now.nowrap = false
        term_now.app_keys = false
        term_now.alt_screen = false
        term_now.alt_saved = false
        term_now.utf8_left = 0
    }

    sub term_byte(ubyte b) {
        if term_ansi(term_now.mode)
            term_ansi_byte(b)
        else
            term_petscii_byte(b)
    }

    ; the cursor's column, on the line's last when it is after it
    sub term_col() -> ubyte {
        return min(term_now.x, term_cols - 1)
    }

    ; draws a character of the terminal's character set where the cursor
    ; is, and moves it on; after the line's last column, the character goes
    ; on the next line
    sub term_put(ubyte b) {
        if term_ansi(term_now.mode) {
            if not LATIN1 {
                if b >= $c0
                    b = term_latin1_letters[b - $c0]  ; without its accent
                else if b < $80 {
                    if not ISO
                        b = term_to_petscii(b)
                } else if b == $a0
                    b = ' '                 ; (no-break space)
                else
                    b = '?'
            }
        } else if ISO
            b = term_to_ascii(b)
        term_cell(screen_char(b))
    }

    ; a glyph's screen code: the terminal's table's, or the platform's
    sub term_glyph_code(ubyte g) -> ubyte {
        if term_now.glyphs != NULL
            return term_now.glyphs[g]
        return term_glyph(g)
    }

    ; Latin-1's letters from U+00C0 without their accents, for a screen
    ; that has none (× and ÷ as x and /)
    ubyte[64] term_latin1_letters = [
        'A', 'A', 'A', 'A', 'A', 'A', 'A', 'C', 'E', 'E', 'E', 'E', 'I', 'I', 'I', 'I',
        'D', 'N', 'O', 'O', 'O', 'O', 'O', 'x', 'O', 'U', 'U', 'U', 'U', 'Y', 'P', 's',
        'a', 'a', 'a', 'a', 'a', 'a', 'a', 'c', 'e', 'e', 'e', 'e', 'i', 'i', 'i', 'i',
        'd', 'n', 'o', 'o', 'o', 'o', 'o', '/', 'o', 'u', 'u', 'u', 'u', 'y', 'p', 'y'
    ]

    ; draws a value of the glyph tables: a glyph, or a Latin-1 character
    sub term_glyph_put(ubyte v) {
        if v >= $80
            term_put(v)
        else
            term_cell(term_glyph_code(v))
    }

    ; draws a screen code where the cursor is, and moves it on
    sub term_cell(ubyte code) {
        term_now.last = code
        term_now.has_last = true
        if term_now.x >= term_cols {
            if term_now.nowrap
                term_now.x = term_cols - 1
            else {
                term_now.x = 0
                term_down()
            }
        }
        if term_now.insert
            term_shift(1, true)
        if term_paper()
            restore_cell(term_left + term_now.x, term_top + term_now.y, code, term_cell_color(term_now.rev))
        else {
            pen_at(term_left + term_now.x, term_top + term_now.y)
            pen_style(term_now.color, term_now.rev != term_now.bg_rev)
            out(code)
        }
        term_now.x++
    }

    ; on a screen with a background per cell the cells are drawn with both
    ; colours, ANSI's background or the window's
    sub term_paper() -> bool {
        return HAS_CELL_BACKGROUND
    }

    ; the colour byte of a cell with a background, reversed or not
    sub term_cell_color(bool rev) -> ubyte {
        ubyte ink = ink_of(term_now.color)
        if rev
            return cell_color(term_now.paper, ink)
        return cell_color(ink, term_now.paper)
    }

    ; ASCII's letters in PETSCII: the capitals are shifted ($c1), the small
    ; ones not ($41)
    sub term_to_petscii(ubyte b) -> ubyte {
        if b >= $41 and b <= $5a
            return b | $80
        if b >= $61 and b <= $7a
            return b & $df
        return b
    }

    ; a typed key in ASCII: the characters that PETSCII has no key for are
    ; on the shifted keys that C64 OS has them on
    sub term_typed_ascii(ubyte key) -> ubyte {
        when key {
            $c0 -> return $60       ; shift *: `
            $db -> return $7b       ; shift +: {
            $a9 -> return $7c       ; shift pound: |
            $dd -> return $7d       ; shift -: }
            $de -> return $7e       ; shift up arrow: ~
        }
        return term_to_ascii(key)
    }

    ; PETSCII's letters in ASCII; its other characters above $7f are '?'
    sub term_to_ascii(ubyte b) -> ubyte {
        if b >= $41 and b <= $5a
            return b | $20
        if (b >= $c1 and b <= $da) or (b >= $61 and b <= $7a)
            return b & $5f
        if b >= $80
            return $3f
        return b
    }

    ; the cursor a line down; at the last line the lines scroll up
    ; the cursor a line down; on the scrolling region's last line the
    ; region scrolls up instead (below the region the cursor stops at the
    ; window's last line)
    ;
    ; Jump scrolling: the line feeds that come after it in what term_write()
    ; was given, with nothing between them that moves the cursor
    ; (term_ahead_lines()), scroll with it, at once; the cursor goes to the
    ; line where the next one's text goes.  What is on the screen at the
    ; end is the same.
    sub term_down() {
        if term_now.y == term_now.region_bottom {
            ubyte n = 1
            if not term_now.smooth {
                n = min(1 + term_ahead_lines(), term_now.region_bottom - term_now.region_top + 1)
                term_now.y -= n - 1
            }
            term_scroll(term_now.region_top, false, n)
        } else if term_now.y + 1 < term_rows
            term_now.y++
    }

    ; what term_write() has after the byte it is at, for term_ahead_lines()
    ^^ubyte term_ahead
    uword term_ahead_left = 0

    ; the line feeds ahead (PETSCII: Returns) up to the first thing that
    ; would move the cursor or erase otherwise: printable characters, CR,
    ; BS, Tab, BEL, and in ANSI ESC [ ... K and ESC [ ... m (not a
    ; background's, nor any with a background set: the lines scrolled in
    ; take it); PETSCII's colours and reverse
    sub term_ahead_lines() -> ubyte {
        ubyte lines = 0
        ^^ubyte p = term_ahead
        uword left = term_ahead_left
        bool ansi = term_ansi(term_now.mode)
        while left != 0 and lines < 255 {
            ubyte b = p^^
            p++
            left--
            if ansi {
                if b >= $20 and b != $7f
                    continue
                when b {
                    $0a, $0b, $0c -> lines++
                    $0d, $08, $09, $07 -> {
                    }
                    $1b -> {
                        ; ESC [ numbers m or K
                        if left == 0 or p^^ != $5b
                            break
                        p++
                        left--
                        bool background = false
                        ubyte number = 0
                        while left != 0 {
                            b = p^^
                            if b < $30 or b > $3b
                                break
                            p++
                            left--
                            if b == $3b {
                                number = 0
                                continue
                            }
                            number = number * 10 + b - $30
                            if (number >= 40 and number <= 49) or (number >= 100 and number <= 107)
                                background = true
                        }
                        if left == 0
                            break
                        p++
                        left--
                        if b == $4b
                            continue
                        if b != $6d or background or term_now.bg != TERM_DEFAULT
                            break
                    }
                    else -> break
                }
            } else {
                if b & $7f >= $20
                    continue
                when b {
                    $0d, $8d -> lines++
                    $12, $92, $07 -> {
                    }
                    else -> {
                        ; a colour code, else something that moves
                        bool color = false
                        ubyte i
                        for i in 0 to len(term_petscii_colors) - 1 {
                            if term_petscii_colors[i] == b
                                color = true
                        }
                        if not color
                            break
                    }
                }
            }
        }
        return lines
    }

    ; the cursor a line up; on the scrolling region's first line the region
    ; scrolls down instead
    sub term_up() {
        if term_now.y == term_now.region_top
            term_scroll(term_now.region_top, true, 1)
        else if term_now.y != 0
            term_now.y--
    }

    ; the lines from first to the scrolling region's last scroll a line up
    ; (down: down), and the line left free is cleared
    ; the lines from first to the region's last, n lines down or up, and
    ; the lines that come in cleared
    sub term_scroll(ubyte first, bool down, ubyte n) {
        ubyte last = term_now.region_bottom
        n = min(n, last - first + 1)
        if n == 0
            return
        ubyte r
        if down {
            r = last
            while r >= first + n {
                term_copy_row(r - n, r)
                r--
            }
            term_erase_rows(first, n)
        } else {
            r = first
            while r + n <= last {
                term_copy_row(r + n, r)
                r++
            }
            term_erase_rows(last - n + 1, n)
        }
    }

    ; a line of the window, its characters and colours, to another line
    sub term_copy_row(ubyte source, ubyte target) {
        copy_cells(term_left, term_top + source, term_top + target, term_cols)
    }

    ; a cell of the cursor's line to another column of it
    sub term_copy_cell(ubyte source, ubyte target) {
        ubyte row = term_top + term_now.y
        restore_cell(term_left + target, row, get_char(term_left + source, row), get_color(term_left + source, row))
    }

    ; count cells of a line cleared, from a column, in the colour of what
    ; comes next
    sub term_erase(ubyte row, ubyte col, ubyte count) {
        if term_paper() {
            ; in the background's colour
            ubyte color = term_cell_color(false)
            repeat count {
                restore_cell(term_left + col, term_top + row, SPACE, color)
                col++
            }
            return
        }
        pen_at(term_left + col, term_top + row)
        pen_style(term_now.color, false)
        out_n(SPACE, count)
    }

    sub term_erase_rows(ubyte first, ubyte count) {
        repeat count {
            term_erase(first, 0, term_cols)
            first++
        }
    }

    ; count cells at the cursor taken out of its line (the rest moves left)
    ; or, with insert, put in, cleared (the rest moves right, and its end
    ; is lost)
    sub term_shift(ubyte count, bool insert) {
        ubyte x = term_col()
        count = min(count, term_cols - x)
        ubyte moved = term_cols - x - count
        if insert {
            ubyte target = term_cols - 1
            repeat moved {
                term_copy_cell(target - count, target)
                target--
            }
            term_erase(term_now.y, x, count)
        } else {
            target = x
            repeat moved {
                term_copy_cell(target + count, target)
                target++
            }
            term_erase(term_now.y, target, count)
        }
    }

    ; ---- the cursor ----

    sub term_cursor_show(^^Terminal t) {
        if t.shown or not t.cursor or not t.focused
            return
        ubyte frame = term_frame(t)
        t.shown_col = t.col + frame + min(t.x, t.width - frame * 2 - 1)
        t.shown_row = t.row + frame + t.y
        term_invert(t.shown_col, t.shown_row)
        t.shown = true
    }

    sub term_cursor_hide(^^Terminal t) {
        if not t.shown
            return
        term_invert(t.shown_col, t.shown_row)
        t.shown = false
    }

    ; a cell in reverse video, or back again: the screen code's REVERSE_BIT,
    ; or where there is none, the colour's foreground and background
    ; swapped (as get_color() has them)
    sub term_invert(ubyte col, ubyte row) {
        ubyte char = get_char(col, row)
        ubyte color = get_color(col, row)
        if REVERSE_BIT != 0
            char ^= REVERSE_BIT
        else
            color = (color << 4) | (color >> 4)
        restore_cell(col, row, char, color)
    }

    ; ---- PETSCII ----

    sub term_petscii_byte(ubyte b) {
        if not uilib_features.USE_TERM_PETSCII
            return
        if b & $7f >= $20 {
            term_put(b)
            return
        }
        when b {
            $07 -> term_now.bell = true
            $0d, $8d -> {
                term_now.x = 0
                term_down()
                term_now.rev = false
            }
            ; (after a line's last column, as the KERNAL: from the next line's
            ; start, but down and Return only once)
            $11 -> {
                if term_now.x >= term_cols
                    term_now.x = 0
                term_down()
            }
            $91 -> {
                if term_now.x >= term_cols
                    term_now.x = 0
                else if term_now.y != 0
                    term_now.y--
            }
            $1d -> {
                if term_now.x >= term_cols {
                    term_now.x = 0
                    term_down()
                }
                term_now.x++
                if term_now.x == term_cols {
                    term_now.x = 0
                    term_down()
                }
            }
            $9d -> {
                if term_now.x >= term_cols
                    term_now.x = term_cols - 1
                else if term_now.x != 0
                    term_now.x--
                else if term_now.y != 0 {
                    term_now.y--
                    term_now.x = term_cols - 1
                }
            }
            $0e -> term_set_upper(false)
            $8e -> term_set_upper(true)
            $13 -> {
                term_now.x = 0
                term_now.y = 0
            }
            $93 -> {
                term_erase_rows(0, term_rows)
                term_now.x = 0
                term_now.y = 0
            }
            $12 -> term_now.rev = true
            $92 -> term_now.rev = false
            $14 -> {
                if term_now.x >= term_cols {
                    term_now.x = term_cols - 1
                    term_shift(1, false)
                } else if term_now.x != 0 {
                    term_now.x--
                    term_shift(1, false)
                }
            }
            $94 -> term_shift(1, true)
            else -> {
                ubyte i
                for i in 0 to len(term_petscii_colors) - 1 {
                    if term_petscii_colors[i] == b {
                        term_now.color = term_colors[i]
                        ; (as in term_sgr(): not seen on the background)
                        if HAS_CELL_BACKGROUND and term_instead != TERM_DEFAULT and ink_of(term_now.color) == term_now.paper
                            term_now.color = term_instead
                        return
                    }
                }
            }
        }
    }

    ; PETSCII's character set, $0e (lowercase) or $8e (uppercase)
    sub term_set_upper(bool upper) {
        if term_now.upper != upper {
            term_now.upper = upper
            term_now.charset_changed = true
        }
    }

    ; ---- ANSI ----

    sub term_ansi_byte(ubyte b) {
        if not uilib_features.USE_TERM_ANSI
            return
        when term_now.state {
            TS_TEXT -> term_ansi_text(b)
            TS_ESC -> term_ansi_esc(b)
            TS_CSI -> term_ansi_csi(b)
            TS_SKIP -> term_now.state = TS_TEXT
            TS_G0, TS_G1 -> {
                ; 0 is DEC line drawing, the others (B ...) ASCII
                if term_now.state == TS_G0
                    term_now.g0_dec = b == $30
                else
                    term_now.g1_dec = b == $30
                term_now.state = TS_TEXT
            }
            TS_OSC -> {
                if b == $07
                    term_now.state = TS_TEXT
                else if b == $1b
                    term_now.state = TS_ESC     ; (ESC \ ends it)
            }
        }
    }

    ; a byte in the text, not in an escape sequence
    sub term_ansi_text(ubyte b) {
        if b >= $80 {
            if term_now.cp437 or term_now.host == TERM_CP437 {
                term_utf8_cut()
                if uilib_features.USE_TERM_GLYPHS
                    term_glyph_put(term_cp437[b - $80])
                else
                    term_put($3f)
                return
            }
            if term_now.host == TERM_UTF8 {
                term_utf8(b)
                return
            }
        }
        term_utf8_cut()
        if b >= $20 and b != $7f {
            if uilib_features.USE_TERM_GLYPHS and b >= $60 and b < $7f {
                ; DEC line drawing in G0, or in G1 after SO
                bool dec = term_now.g0_dec
                if term_now.shift_out
                    dec = term_now.g1_dec
                if dec {
                    term_glyph_put(term_dec[b - $60])
                    return
                }
            }
            term_put(b)
            return
        }
        if uilib_features.USE_TERM_GLYPHS and term_now.cp437 {
            ; ESC [ 11 m: a few control codes are code page 437's glyphs
            ; (the ansi terminfo's arrows and diamond)
            ubyte g = 0
            when b {
                $04 -> g = G_DIAMOND
                $10 -> g = G_RIGHTA
                $11 -> g = G_LEFTA
                $18 -> g = G_UP
                $19 -> g = G_DOWN
            }
            if g != 0 {
                term_cell(term_glyph_code(g))
                return
            }
        }
        term_ansi_control(b)
    }

    ; a UTF-8 character cut short (by a byte that is not one of its own):
    ; it shows as '?'
    sub term_utf8_cut() {
        if term_now.utf8_left != 0 {
            term_now.utf8_left = 0
            term_put($3f)
        }
    }

    ; a byte of a UTF-8 character: the character takes a cell (two for the
    ; wide ones, '?' and a space), as term_unicode() draws it
    sub term_utf8(ubyte b) {
        if b < $c0 {
            ; a byte after the first
            if term_now.utf8_left == 0 {
                term_put($3f)
                return
            }
            term_now.utf8_left--
            if term_now.utf8_left == 0
                term_unicode(b)
            else if term_now.utf8_second == 0
                term_now.utf8_second = b
            return
        }
        term_utf8_cut()
        term_now.utf8_lead = b
        term_now.utf8_second = 0
        if b < $e0
            term_now.utf8_left = 1
        else if b < $f0
            term_now.utf8_left = 2
        else if b < $f8
            term_now.utf8_left = 3
        else
            term_put($3f)
    }

    ; a UTF-8 character, its last byte come: Latin-1's as themselves, the
    ; lines, blocks and arrows as the platform's glyphs, some punctuation
    ; as ASCII's, the others as '?'
    sub term_unicode(ubyte last) {
        ubyte lead = term_now.utf8_lead
        ubyte low = last & $3f
        if lead < $e0 {
            ; U+0080 to U+07FF
            if lead == $c2 or lead == $c3 {
                ubyte c = (lead << 6) | low
                if c >= $a0 {
                    term_put(c)
                    return
                }
            } else if uilib_features.USE_TERM_GLYPHS and lead == $cf and last == $80 {
                term_cell(term_glyph_code(G_PI))                     ; U+03C0
                return
            }
            term_put($3f)
            return
        }
        if lead < $f0 {
            ; U+0800 to U+FFFF
            ubyte g
            if uilib_features.USE_TERM_GLYPHS and lead == $e2 {
                ; U+2000 to U+2FFF: cp is past U+2000
                uword cp = mkword((term_now.utf8_second & $3f) >> 2, (term_now.utf8_second << 6) | low)
                if cp >= $500 and cp < $5a0 {
                    term_glyph_put(term_u2500[lsb(cp - $500)])
                    return
                }
                g = 0
                ubyte ascii = 0
                when cp {
                    $190, $5c0 -> g = G_LEFTA                   ; ← ◀
                    $191, $5b2 -> g = G_UP                      ; ↑ ▲
                    $192, $5b6 -> g = G_RIGHTA                  ; → ▶
                    $193, $5bc -> g = G_DOWN                    ; ↓ ▼
                    $022, $5cf -> g = G_BULLET                  ; • ●
                    $5c6 -> g = G_DIAMOND                       ; ◆
                    $5a0, $5aa -> g = G_SQUARE                  ; ■ ▪
                    $264 -> g = G_LE
                    $265 -> g = G_GE
                    $260 -> g = G_NE
                    $010, $011, $012, $013, $014, $015 -> ascii = $2d   ; dashes: -
                    $018, $019 -> ascii = $27                   ; ' '
                    $01c, $01d -> ascii = $22                   ; " "
                    $026 -> ascii = $2e                         ; ...: .
                    $76f, $79c -> ascii = $3e                   ; ❯ ➜ (prompts): >
                }
                if g != 0 {
                    term_cell(term_glyph_code(g))
                    return
                }
                if ascii != 0 {
                    term_put(ascii)
                    return
                }
            }
            if uilib_features.USE_TERM_GLYPHS and lead == $ee and term_now.utf8_second == $82 {
                ; Powerline's, in prompts: U+E0A0 (a branch) and U+E0B0 to
                ; U+E0B3 (arrows)
                g = 0
                when low {
                    $20 -> g = G_VR
                    $30, $31 -> g = G_RIGHTA
                    $32, $33 -> g = G_LEFTA
                }
                if g != 0 {
                    term_cell(term_glyph_code(g))
                    return
                }
            }
            term_put($3f)
            ; U+3000 to U+DFFF (CJK, Hangul) take two cells
            if lead >= $e3 and lead <= $ed
                term_put($20)
            return
        }
        ; U+10000 and up: U+1F000 to U+3FFFF (emoji, CJK) take two cells
        term_put($3f)
        if lead == $f0 and term_now.utf8_second >= $9f
            term_put($20)
    }

    ; to the next tab stop (every 8 columns), or the line's last column
    sub term_tab() {
        term_now.x = min((term_col() & $f8) + 8, term_cols - 1)
    }

    sub term_ansi_control(ubyte b) {
        when b {
            $07 -> term_now.bell = true
            $0d -> term_now.x = 0
            $0a, $0b, $0c -> term_down()
            $08 -> {
                term_now.x = term_col()
                if term_now.x != 0
                    term_now.x--
            }
            $09 -> term_tab()
            $1b -> term_now.state = TS_ESC
            $0e -> term_now.shift_out = true        ; SO: G1
            $0f -> term_now.shift_out = false       ; SI: G0
        }
    }

    sub term_ansi_esc(ubyte b) {
        term_now.state = TS_TEXT
        when b {
            $5b -> {                                ; [
                term_now.state = TS_CSI
                term_now.param = 0
                sys.memset(&term_now.params, TERM_PARAMS, 0)
                term_now.number0 = 0
                term_now.private = false
            }
            ; ] and the other strings, P X ^ _: read up to their end
            $5d, $50, $58, $5e, $5f -> term_now.state = TS_OSC
            $28 -> term_now.state = TS_G0           ; (
            $29 -> term_now.state = TS_G1           ; )
            ; * + # % and space: one more byte
            $2a, $2b, $23, $25, $20 -> term_now.state = TS_SKIP
            $37 -> term_save()                      ; 7
            $38 -> term_restore()                   ; 8
            $44 -> term_down()                      ; D
            $45 -> {                                ; E
                term_now.x = 0
                term_down()
            }
            $4d -> term_up()                        ; M
            $63 -> {                                ; c
                term_alt(false, false)
                term_reset()
                term_erase_rows(0, term_rows)
            }
        }
    }

    sub term_save() {
        term_now.saved_x = term_now.x
        term_now.saved_y = term_now.y
    }

    sub term_restore() {
        term_now.x = term_now.saved_x
        term_now.y = term_now.saved_y
    }

    sub term_ansi_csi(ubyte b) {
        if b >= $30 and b <= $39 {
            ; a digit: up to 255
            if term_now.param == 0 and term_now.number0 < 6553
                term_now.number0 = term_now.number0 * 10 + b - $30
            if term_now.param < len(term_now.params) {
                ubyte p = term_now.params[term_now.param]
                if p < 25 or (p == 25 and b <= $35)
                    term_now.params[term_now.param] = p * 10 + b - $30
                else
                    term_now.params[term_now.param] = 255
            }
        } else if b == $3b {
            ; ';'
            if term_now.param < len(term_now.params)
                term_now.param++
        } else if b >= $3c and b <= $3f
            term_now.private = true                 ; < = > ?
        else if b >= $40 and b <= $7e {
            term_now.state = TS_TEXT
            term_ansi_command(b)
        } else if b == $1b
            term_now.state = TS_ESC
        else if b < $20
            term_ansi_control(b)
    }

    ; a parameter, or when it is 0 or not there, a default
    sub term_arg(ubyte i, ubyte default) -> ubyte {
        if i > term_now.param or i >= len(term_now.params) or term_now.params[i] == 0
            return default
        return term_now.params[i]
    }

    sub term_ansi_command(ubyte final) {
        ; with < = > or ? only h and l are known: ESC [ ? u and ESC [ > 4;1 m
        ; are not the cursor's u and the colours' m
        if term_now.private and final != $68 and final != $6c
            return
        ubyte n = term_arg(0, 1)
        ubyte x = term_col()
        ubyte y = term_now.y
        ubyte last_col = term_cols - 1
        ubyte last_row = term_rows - 1
        when final {
            $41 -> term_now.y = y - min(n, y)                   ; A: up
            $42 -> term_now.y = min(n, last_row - y) + y        ; B: down
            $43 -> term_now.x = min(n, last_col - x) + x        ; C: right
            $44 -> term_now.x = x - min(n, x)                   ; D: left
            $45 -> {                                            ; E: lines down
                term_now.x = 0
                term_now.y = min(n, last_row - y) + y
            }
            $46 -> {                                            ; F: lines up
                term_now.x = 0
                term_now.y = y - min(n, y)
            }
            $47, $60 -> term_now.x = min(n - 1, last_col)       ; G `: column
            $64 -> term_now.y = min(n - 1, last_row)            ; d: line
            $48, $66 -> {                                       ; H f: line, column
                term_now.y = min(n - 1, last_row)
                term_now.x = min(term_arg(1, 1) - 1, last_col)
            }
            $4a -> {                                            ; J: erase in the window
                when term_arg(0, 0) {
                    0 -> {
                        term_erase(y, x, term_cols - x)
                        term_erase_rows(y + 1, last_row - y)
                    }
                    1 -> {
                        term_erase_rows(0, y)
                        term_erase(y, 0, x + 1)
                    }
                    else -> term_erase_rows(0, term_rows)
                }
            }
            $4b -> {                                            ; K: erase in the line
                when term_arg(0, 0) {
                    0 -> term_erase(y, x, term_cols - x)
                    1 -> term_erase(y, 0, x + 1)
                    else -> term_erase(y, 0, term_cols)
                }
            }
            $4c, $4d -> {                                       ; L M: insert, delete lines
                ; (in the scrolling region, from the cursor's line down)
                if y >= term_now.region_top and y <= term_now.region_bottom
                    term_scroll(y, final == $4c, n)
                term_now.x = 0
            }
            $53, $54 -> {                                       ; S T: scroll up, down
                if not term_now.private
                    term_scroll(term_now.region_top, final == $54, n)
            }
            $72 -> {                                            ; r: the scrolling region
                ubyte top = term_arg(0, 1) - 1
                ubyte bottom = min(term_arg(1, term_rows), term_rows) - 1
                if not term_now.private and top < bottom {
                    term_now.region_top = top
                    term_now.region_bottom = bottom
                    term_now.x = 0
                    term_now.y = 0
                }
            }
            $40 -> term_shift(n, true)                          ; @: insert characters
            $50 -> term_shift(n, false)                         ; P: delete characters
            $58 -> term_erase(y, x, min(n, term_cols - x))      ; X: erase characters
            $73 -> term_save()                                  ; s
            $75 -> term_restore()                               ; u
            $68, $6c -> term_modes(final == $68)                ; h l: modes
            $62 -> {                                            ; b: the last character again
                if term_now.has_last {
                    repeat n
                        term_cell(term_now.last)
                }
            }
            $49 -> {                                            ; I: tab stops on
                repeat n
                    term_tab()
            }
            $5a -> {                                            ; Z: tab stops back
                repeat n {
                    ubyte col = term_col()
                    if col == 0
                        break
                    term_now.x = (col - 1) & $f8
                }
            }
            $6d -> term_sgr()                                   ; m
            $6e -> {                                            ; n: status, the cursor's place
                if not term_now.private {
                    when term_arg(0, 0) {
                        5 -> term_answer(iso:"\x1b[0n")
                        6 -> {
                            ; (put together first: an answer goes in whole)
                            term_position[0] = $1b
                            term_position[1] = $5b              ; [
                            term_position_len = 2
                            term_position_number(y + 1)
                            term_position[term_position_len] = $3b      ; ;
                            term_position_len++
                            term_position_number(x + 1)
                            term_position[term_position_len] = $52      ; R
                            term_position[term_position_len + 1] = 0
                            term_answer(term_position)
                        }
                    }
                }
            }
            $63 -> {                                            ; c: what the terminal is
                if not term_now.private and term_arg(0, 0) == 0
                    term_answer(iso:"\x1b[?6c")            ; a VT102
            }
        }
    }

    ; ESC [ ... h and l: 4 (insert), ?1 (the cursor keys), ?7 (wrap), ?25
    ; (the cursor), ?47, ?1047 and ?1049 (the other screen)
    sub term_modes(bool on) {
        ubyte i = 0
        while i <= term_now.param and i < len(term_now.params) {
            uword m = term_now.params[i]
            if i == 0
                m = term_now.number0
            if term_now.private {
                when m {
                    1 -> term_now.app_keys = on
                    7 -> term_now.nowrap = not on
                    25 -> term_now.cursor = on
                    47, 1047, 1049 -> term_alt(on, m == 1049)
                }
            } else if m == 4
                term_now.insert = on
            i++
        }
    }

    ; the other screen on (cleared, with the window's text kept on the save
    ; stack when it has room) or off (the text back, or cleared); with
    ; cursor, the cursor kept as by ESC 7 and back as by ESC 8
    sub term_alt(bool on, bool cursor) {
        if on == term_now.alt_screen
            return
        term_now.alt_screen = on
        if on {
            if cursor
                term_save()
            term_now.alt_saved = save_rect(term_left, term_top, term_cols, term_rows)
            term_erase_rows(0, term_rows)
        } else {
            if term_now.alt_saved
                restore_rect()
            else
                term_erase_rows(0, term_rows)
            term_now.alt_saved = false
            if cursor
                term_restore()
        }
    }

    ; the sixteen colours' red, green and blue, 0-63, by the C64's numbers
    ; (as the X16 has them; the others' are much the same)
    ubyte[16] term_red =   [0, 63, 34, 42, 51,  0,  0, 59, 55, 25, 63, 12, 29, 42,  0, 46]
    ubyte[16] term_green = [0, 63,  0, 63, 17, 51,  0, 59, 34, 17, 29, 12, 29, 63, 34, 46]
    ubyte[16] term_blue =  [0, 63,  0, 59, 51, 21, 42, 29, 21,  0, 29, 12, 29, 25, 63, 46]
    uword term_grays = %1001100000000011        ; black, white and the grays

    ; the nearest of the sixteen to a red, green and blue (TERM_EXACT and
    ; its C64 number): by the differences of the three and of their hues.
    ; A clear colour does not become a gray, which is near to all of them.
    sub term_nearest(ubyte r, ubyte g, ubyte b) -> ubyte {
        r >>= 2
        g >>= 2
        b >>= 2
        ubyte most = max(max(r, g), b)
        ubyte chroma = most - min(min(r, g), b)
        bool clear = most >= 20 and chroma > most / 4 + most / 8
        if not HAS_CELL_BACKGROUND {
            ; a dark green is nearer to brown than to green, which is a light
            ; one: twice as light.  (With backgrounds it is mostly on a light
            ; green, where brown can be read and green cannot)
            if clear and most < 24 and g > r and g > b {
                r <<= 1
                g <<= 1
                b <<= 1
            }
        }
        uword least = $ffff
        ubyte best = 0
        uword grays = term_grays
        ubyte i
        for i in 0 to 15 {
            bool gray = lsb(grays) & 1 != 0
            grays >>= 1
            if gray and clear
                continue
            byte dr = (r - term_red[i]) as byte
            byte dg = (g - term_green[i]) as byte
            byte db = (b - term_blue[i]) as byte
            uword d = abs(dr) as uword + abs(dg) + abs(db) + abs(dr - dg) + abs(dg - db) + abs(db - dr)
            if d < least {
                least = d
                best = i
            }
        }
        return TERM_EXACT | best
    }

    ; the colour of an ANSI number or of term_nearest()
    sub term_ink(ubyte c) -> ubyte {
        if c >= TERM_EXACT
            return term_colors[c & 15]
        return term_colors[term_ansi_colors[c]]
    }

    ; and to a colour of the 256: the 16, a cube of 6 x 6 x 6, 24 greys
    sub term_nearest_256(ubyte n) -> ubyte {
        if n < 16
            return n
        if n >= 232 {
            n = (n - 232) * 10 + 8
            return term_nearest(n, n, n)
        }
        n -= 16
        return term_nearest(term_level(n / 36), term_level(n / 6 % 6), term_level(n % 6))
    }

    sub term_level(ubyte n) -> ubyte {
        if n == 0
            return 0
        return n * 40 + 55
    }

    ; ESC [ ... m: the colour and reverse video
    sub term_sgr() {
        ubyte i = 0
        while i <= term_now.param and i < len(term_now.params) {
            ubyte p = term_now.params[i]
            when p {
                0 -> {
                    term_now.bold = false
                    term_now.rev = false
                    term_now.fg = TERM_DEFAULT
                    term_now.bg = TERM_DEFAULT
                }
                1 -> term_now.bold = true
                22 -> term_now.bold = false
                7 -> term_now.rev = true
                10 -> term_now.cp437 = false
                11 -> term_now.cp437 = true                 ; (linux's, ansi's line drawing)
                27 -> term_now.rev = false
                39 -> term_now.fg = TERM_DEFAULT
                49 -> term_now.bg = TERM_DEFAULT
                38, 48 -> {
                    ; a colour of 256 (5;n) or of its red, green and blue
                    ; (2;r;g;b): the nearest of the 16
                    ubyte c16 = TERM_DEFAULT
                    ubyte kind = term_arg(i + 1, 0)
                    if kind == 5 {
                        c16 = term_nearest_256(term_arg(i + 2, 0))
                        i += 2
                    } else if kind == 2 {
                        c16 = term_nearest(term_arg(i + 2, 0), term_arg(i + 3, 0), term_arg(i + 4, 0))
                        i += 4
                    }
                    if p == 38
                        term_now.fg = c16
                    else
                        term_now.bg = c16
                }
                else -> {
                    if p >= 30 and p <= 37
                        term_now.fg = p - 30
                    else if p >= 90 and p <= 97
                        term_now.fg = p - 90 + 8
                    else if p >= 40 and p <= 47
                        term_now.bg = p - 40
                    else if p >= 100 and p <= 107
                        term_now.bg = p - 100 + 8
                }
            }
            i++
        }
        term_now.color = term_now.normal
        if term_now.fg != TERM_DEFAULT {
            ubyte c = term_now.fg
            if term_now.bold and c < 8
                c |= 8
            term_now.color = term_ink(c)
        } else if term_now.bold
            term_now.color = term_now.bright
        term_now.bg_rev = false
        term_now.paper = term_now.default_paper
        if term_now.bg != TERM_DEFAULT {
            ubyte bg_color = term_ink(term_now.bg)
            if HAS_CELL_BACKGROUND {
                term_now.paper = ink_of(bg_color)
                ; the default colour on itself: in the window's background
                if term_now.fg == TERM_DEFAULT and ink_of(term_now.color) == term_now.paper
                    term_now.color = ink_color(term_now.color, term_now.default_paper)
            } else if term_now.fg == 0 or term_now.fg == TERM_EXACT {
                ; black on a colour, which the screen cannot show: reverse
                ; in that colour (a status bar's ESC [ 30;47 m)
                term_now.color = bg_color
                term_now.bg_rev = true
            }
        } else if HAS_CELL_BACKGROUND {
            ; the host's colour on the window's background, which is the
            ; same: the program's instead (a host's black on a black screen)
            if term_instead != TERM_DEFAULT and term_now.fg != TERM_DEFAULT and ink_of(term_now.color) == term_now.paper
                term_now.color = term_instead
        }
    }
}
