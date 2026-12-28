%import textio
%import conv
%import uilib
%import uilib_term
%import emudbg
%zeropage basicsafe

; make test-term: the terminal (uilib_term.p8) on the X16's testbench,
; which has no keyboard or display to drive, so the cells are read back:
; a window with a frame and one without, the inside's size, the cursor's
; cell, and escape sequences with more than four parameters.  Prints
; "ok <name>" or "fail <name> <value>" for each (in ISO, on the host's
; standard output), and "done" at the end; tools/termtest.sh checks them.
main {
    uilib.Style style = [uilib.NULL, uilib.COLOR_LIGHT_GRAY, uilib.COLOR_RED, uilib.COLOR_DARK_GRAY, uilib.NULL]
    uilib.Terminal term
    ubyte failures = 0

    sub start() {
        uilib.init()
        txt.cls()

        ; with a frame: the text starts inside it
        open(0, 0, 12, 5, false)
        check(iso:"framed opens", uilib.term_open(&&term, &&style, false) as ubyte, 1)
        check(iso:"framed cols", term.cols, 10)
        check(iso:"framed rows", term.rows, 3)
        uilib.term_print(&&term, iso:"ab")
        check(iso:"framed text", uilib.get_char(1, 1), $01)
        ; the cursor after it: the cell in reverse video
        check(iso:"framed cursor", uilib.get_char(3, 1), $20 | uilib.REVERSE_BIT)
        uilib.term_close(&&term)

        ; without a frame: over all of the window, from its corner
        txt.cls()
        open(2, 3, 10, 3, true)
        check(iso:"frameless opens", uilib.term_open(&&term, &&style, false) as ubyte, 1)
        check(iso:"frameless cols", term.cols, 10)
        check(iso:"frameless rows", term.rows, 3)
        uilib.term_print(&&term, iso:"ab")
        check(iso:"frameless text", uilib.get_char(2, 3), $01)
        check(iso:"frameless cursor", uilib.get_char(4, 3), $20 | uilib.REVERSE_BIT)
        ; the last line's last cell, and a scroll (without the focus: the
        ; cursor waits on that cell, reversing it, until the next character)
        uilib.term_focus(&&term, false)
        uilib.term_print(&&term, iso:"\x1b[3;10Hz")
        check(iso:"frameless corner", uilib.get_char(11, 5), $1a)
        uilib.term_print(&&term, iso:"\r\x0a")
        check(iso:"frameless scroll", uilib.get_char(11, 4), $1a)
        uilib.term_close(&&term)

        ; the smallest windows
        open(0, 0, 1, 1, true)
        check(iso:"frameless 1x1", uilib.term_open(&&term, &&style, false) as ubyte, 1)
        open(0, 0, 2, 2, false)
        check(iso:"framed 2x2 refused", uilib.term_open(&&term, &&style, false) as ubyte, 0)

        ; more than four parameters: reverse as the fifth; a colour after
        ; 38;2;r;g;b (which takes five); twenty, which are more than are kept
        txt.cls()
        open(0, 0, 20, 3, true)
        void uilib.term_open(&&term, &&style, false)
        uilib.term_focus(&&term, false)
        uilib.term_print(&&term, iso:"\x1b[0;1;22;27;7mA\x1b[0m")
        ; (reverse on the X16: the colours swapped, light grey behind)
        check(iso:"fifth parameter", uilib.get_color(0, 0) >> 4, uilib.COLOR_LIGHT_GRAY)
        uilib.term_print(&&term, iso:"\x1b[38;2;1;2;3;31mB\x1b[0m")
        check(iso:"after 38;2;r;g;b", uilib.get_color(1, 0) & 15, uilib.COLOR_RED & 15)
        uilib.term_print(&&term, iso:"\x1b[1;1;1;1;1;1;1;1;1;1;1;1;1;1;1;1;1;1;1;1mC")
        check(iso:"twenty parameters", uilib.get_char(2, 0), $43)
        uilib.term_print(&&term, iso:"\x1b[2;5HD")
        check(iso:"and the next sequence", uilib.get_char(4, 1), $44)
        uilib.term_close(&&term)

        regions()
        replies()
        typed()
        smaller()
        other_screen()
        utf8()
        unknown()
        glyphs()
        accents()
        backgrounds()
        cell_background()
        petscii_wrap()
        jump_scroll()

        uilib.done()
        if failures == 0
            emudbg.console_write(iso:"done")
        else
            emudbg.console_write(iso:"failed")
        emudbg.console_nl()
        sys.poweroff_system()
    }

    ; the scrolling region (ESC [ t;b r): lines a to e in a window of five,
    ; the region lines 2 to 4
    sub regions() {
        txt.cls()
        open(0, 0, 4, 5, true)
        void uilib.term_open(&&term, &&style, false)
        uilib.term_focus(&&term, false)
        lines()
        ; a line feed on the region's last line scrolls only the region
        uilib.term_print(&&term, iso:"\x1b[2;4r\x1b[4;1H\x0a")
        column(iso:"region lf", iso:"acd e")
        ; ESC M on its first line scrolls it down
        lines()
        uilib.term_print(&&term, iso:"\x1b[2;1H\x1bM")
        column(iso:"region esc m", iso:"a bce")
        ; L and M from the cursor's line to the region's last
        lines()
        uilib.term_print(&&term, iso:"\x1b[3;1H\x1b[L")
        column(iso:"region insert line", iso:"ab ce")
        lines()
        uilib.term_print(&&term, iso:"\x1b[3;1H\x1b[M")
        column(iso:"region delete line", iso:"abd e")
        ; outside the region L does nothing
        lines()
        uilib.term_print(&&term, iso:"\x1b[5;1H\x1b[L")
        column(iso:"insert line below the region", iso:"abcde")
        ; S and T scroll the region
        lines()
        uilib.term_print(&&term, iso:"\x1b[2S")
        column(iso:"region scroll up", iso:"ad  e")
        lines()
        uilib.term_print(&&term, iso:"\x1b[T")
        column(iso:"region scroll down", iso:"a bce")
        ; ESC [ r makes the window the region again
        lines()
        uilib.term_print(&&term, iso:"\x1b[r\x1b[5;1H\x0a")
        column(iso:"region reset", iso:"bcde ")
        uilib.term_close(&&term)
    }

    ; the answers to the other end's questions (term_reply()), and BEL
    sub replies() {
        txt.cls()
        open(0, 0, 20, 5, true)
        void uilib.term_open(&&term, &&style, false)
        uilib.term_focus(&&term, false)
        check_text(iso:"no reply", uilib.term_reply(), iso:"")
        uilib.term_print(&&term, iso:"\x1b[3;5H\x1b[6n")
        check_text(iso:"cursor position", uilib.term_reply(), iso:"\x1b[3;5R")
        check_text(iso:"taken", uilib.term_reply(), iso:"")
        uilib.term_print(&&term, iso:"\x1b[5n\x1b[c")
        check_text(iso:"status and attributes", uilib.term_reply(), iso:"\x1b[0n\x1b[?6c")
        ; at the window's last cell, after its last column
        uilib.term_print(&&term, iso:"\x1b[5;20Hx\x1b[6n")
        check_text(iso:"cursor at the end", uilib.term_reply(), iso:"\x1b[5;20R")
        ; more than fit (seven of five bytes): the six that fit, whole
        uilib.term_print(&&term, iso:"\x1b[c\x1b[c\x1b[c\x1b[c\x1b[c\x1b[c\x1b[c")
        check(iso:"replies that fit", strings.length(uilib.term_reply()), 30)
        check(iso:"no bell", term.bell as ubyte, 0)
        uilib.term_print(&&term, iso:"\x07")
        check(iso:"bell", term.bell as ubyte, 1)
        uilib.term_close(&&term)
    }

    ; what keys send in ANSI (term_key()): the characters PETSCII has no
    ; key for on C64 OS's keys, shifted * + pound - and up arrow; and
    ; nothing changes in PETSCII
    sub typed() {
        open(0, 0, 10, 3, true)
        void uilib.term_open(&&term, &&style, false)
        uilib.key_mods = 0
        check_text(iso:"shift * sends `", uilib.term_key(&&term, $c0), iso:"`")
        check_text(iso:"shift + sends {", uilib.term_key(&&term, $db), iso:"{")
        check_text(iso:"shift pound sends |", uilib.term_key(&&term, $a9), iso:"|")
        check_text(iso:"shift - sends }", uilib.term_key(&&term, $dd), iso:"}")
        check_text(iso:"shift up arrow sends ~", uilib.term_key(&&term, $de), iso:"~")
        check_text(iso:"a letter", uilib.term_key(&&term, 'a'), iso:"a")
        check_text(iso:"an uppercase letter", uilib.term_key(&&term, 'A'), iso:"A")
        term.mode = uilib.TERM_PETSCII
        check(iso:"petscii: shift - itself", uilib.term_key(&&term, $dd)[0], $dd)
        uilib.term_close(&&term)
    }

    ; ESC [ n b, insert mode, the tab stops, no wrap, the cursor keys' ESC O,
    ; DEL's $7f, Meta, and bold in the default colour
    sub smaller() {
        txt.cls()
        open(0, 0, 20, 5, true)
        void uilib.term_open(&&term, &&style, false)
        uilib.term_focus(&&term, false)
        uilib.term_print(&&term, iso:"x\x1b[3b")
        row(iso:"repeat", 0, iso:"xxxx ")
        uilib.term_print(&&term, iso:"\x1b[2;1Habc\r\x1b[4hx\x1b[4ly")
        row(iso:"insert mode", 1, iso:"xybc ")
        uilib.term_print(&&term, iso:"\x1b[3;1H\x1b[2I")
        check(iso:"two tab stops", term.x, 16)
        uilib.term_print(&&term, iso:"\x1b[3;12H\x1b[Z")
        check(iso:"a tab stop back", term.x, 8)
        uilib.term_print(&&term, iso:"\x1b[3Z")
        check(iso:"tab stops back to the first column", term.x, 0)
        ; without wrap the last column takes what comes after it
        uilib.term_print(&&term, iso:"\x1b[4;1H\x1b[?7labcdefghijklmnopqrstuv\x1b[?7h")
        check(iso:"no wrap: the last column", uilib.get_char(19, 3), $16)
        check(iso:"no wrap: the same line", term.y, 3)
        uilib.key_mods = 0
        check_text(iso:"cursor key", uilib.term_key(&&term, uilib.KEY_UP), iso:"\x1b[A")
        uilib.term_print(&&term, iso:"\x1b[?1h")
        check_text(iso:"cursor key after ?1h", uilib.term_key(&&term, uilib.KEY_UP), iso:"\x1bOA")
        check_text(iso:"home after ?1h", uilib.term_key(&&term, uilib.KEY_HOME), iso:"\x1bOH")
        uilib.term_print(&&term, iso:"\x1b[?1l")
        check_text(iso:"cursor key after ?1l", uilib.term_key(&&term, uilib.KEY_LEFT), iso:"\x1b[D")
        check_text(iso:"f9", uilib.term_key(&&term, uilib.KEY_F9), iso:"\x1b[20~")
        check_text(iso:"f12", uilib.term_key(&&term, uilib.KEY_F12), iso:"\x1b[24~")
        check_text(iso:"del sends bs", uilib.term_key(&&term, uilib.KEY_DELETE), iso:"\x08")
        term.del_7f = true
        check_text(iso:"del sends 7f", uilib.term_key(&&term, uilib.KEY_DELETE), iso:"\x7f")
        uilib.key_mods = uilib.MOD_CBM
        check_text(iso:"c= x sends nothing", uilib.term_key(&&term, 'x'), iso:"")
        term.meta = true
        check_text(iso:"meta: c= x sends esc x", uilib.term_key(&&term, 'x'), iso:"\x1bx")
        ; CTRL-I and CTRL-X, which getkey() gives as Tab and back-Tab
        uilib.key_mods = uilib.MOD_CTRL
        check_text(iso:"ctrl-i sends 09", uilib.term_key(&&term, uilib.KEY_TAB), iso:"\x09")
        check_text(iso:"ctrl-x sends 18", uilib.term_key(&&term, uilib.KEY_BACKTAB), iso:"\x18")
        uilib.key_mods = 0
        check_text(iso:"tab sends 09", uilib.term_key(&&term, uilib.KEY_TAB), iso:"\x09")
        check_text(iso:"back-tab sends esc [ z", uilib.term_key(&&term, uilib.KEY_BACKTAB), iso:"\x1b[Z")
        uilib.term_print(&&term, iso:"\x1b[1m")
        check(iso:"bold: the bright colour", term.color, term.bright)
        check(iso:"the bright colour is not the normal one", (term.bright != term.normal) as ubyte, 1)
        uilib.term_print(&&term, iso:"\x1b[0m")
        check(iso:"not bold: the normal colour", term.color, term.normal)
        uilib.term_close(&&term)
    }

    ; ESC [ ? 1049 h and l: the other screen, and the first one's text and
    ; cursor back
    sub other_screen() {
        txt.cls()
        open(0, 0, 20, 5, true)
        void uilib.term_open(&&term, &&style, false)
        uilib.term_focus(&&term, false)
        long top = uilib.save_top
        uilib.term_print(&&term, iso:"main\x1b[1;3H\x1b[?1049h")
        row(iso:"other screen cleared", 0, iso:"     ")
        check(iso:"other screen: the text kept", term.alt_saved as ubyte, 1)
        uilib.term_print(&&term, iso:"\x1b[1;1Halt")
        row(iso:"other screen", 0, iso:"alt  ")
        uilib.term_print(&&term, iso:"\x1b[?1049l")
        row(iso:"first screen back", 0, iso:"main ")
        check(iso:"its cursor back", term.x, 2)
        check(iso:"save stack after", (uilib.save_top == top) as ubyte, 1)
        ; closed on the other screen: its save is dropped
        uilib.term_print(&&term, iso:"\x1b[?1049h")
        uilib.term_close(&&term)
        check(iso:"save stack after a close", (uilib.save_top == top) as ubyte, 1)
    }

    ; UTF-8 from the other end: a character a cell
    sub utf8() {
        txt.cls()
        open(0, 0, 20, 5, true)
        term.host = uilib.TERM_UTF8
        void uilib.term_open(&&term, &&style, false)
        uilib.term_focus(&&term, false)
        ; a snowman (3 bytes, no glyph), e acute (Latin-1: e on a PETSCII
        ; screen), one cut short, one byte alone
        uilib.term_print(&&term, iso:"a\xe2\x98\x83b\xc3\xa9c\xe2\x94x\x80")
        row(iso:"utf-8 a cell each", 0, iso:"a?bec?x? ")
        uilib.term_print(&&term, iso:"\x1b[2;1H\xc3\xa9")
        check(iso:"utf-8 latin-1: without its accent on a petscii screen", uilib.get_char(0, 1), $05)
        ; an emoji takes two cells, U+10000 one
        uilib.term_print(&&term, iso:"\x1b[3;1H\xf0\x9f\x98\x80z\xf0\x90\x80\x80y")
        row(iso:"utf-8 four bytes", 2, iso:"? z?y ")
        uilib.term_close(&&term)
        term.host = uilib.TERM_LATIN1
    }

    ; what fish 4 asks a terminal, which one that does not know it leaves
    ; out: ESC [ ? u (not u, the cursor back), ESC [ > 4;1 m (not bold),
    ; and a string, ESC P + q ... ESC \
    sub unknown() {
        txt.cls()
        open(0, 0, 20, 5, true)
        void uilib.term_open(&&term, &&style, false)
        uilib.term_focus(&&term, false)
        uilib.term_print(&&term, iso:"ab\x0d\x0acd\x1b[?u\x1b[>4;1m\x1bP+q61\x1b\\e")
        row(iso:"private sequences and strings left out", 1, iso:"cde ")
        row(iso:"the first line as it was", 0, iso:"ab ")
        check(iso:"not bold", term.bold as ubyte, 0)
        ; ESC * and the like: one more byte
        uilib.term_print(&&term, iso:"\x1b*0f\x1b%Gg")
        row(iso:"esc with a byte after it", 1, iso:"cdefg ")
        uilib.term_close(&&term)
    }

    ; lines and blocks: from UTF-8, DEC line drawing (ESC ( 0, and ESC ) 0
    ; with SO and SI), code page 437 (the host's, and ESC [ 11 m's), as the
    ; X16's PETSCII screen codes
    sub glyphs() {
        txt.cls()
        open(0, 0, 20, 5, true)
        term.host = uilib.TERM_UTF8
        void uilib.term_open(&&term, &&style, false)
        uilib.term_focus(&&term, false)
        ; ┌─┐ ═ █ π, a quote, and a wide character with a letter after it
        uilib.term_print(&&term, iso:"\xe2\x94\x8c\xe2\x94\x80\xe2\x94\x90\xe2\x95\x90\xe2\x96\x88\xcf\x80\xe2\x80\x9c\xe4\xb8\x80z")
        cells(iso:"utf-8 lines", 0, iso:"\x70\x40\x6e\x40\xa0\x2a\x22\x3f\x20\x1a")
        ; DEC: l q k, then q as itself; G1 with SO, and back with SI
        uilib.term_print(&&term, iso:"\x1b[2;1H\x1b(0lqk\x1b(Bq\x1b)0\x0eq\x0fq")
        cells(iso:"dec line drawing", 1, iso:"\x70\x40\x6e\x11\x40\x11")
        ; ESC [ 11 m: code page 437's ┌ ─ and ↑, then UTF-8 again
        uilib.term_print(&&term, iso:"\x1b[3;1H\x1b[11m\xda\xc4\x18\x1b[10m\xe2\x94\x80")
        cells(iso:"esc [ 11 m", 2, iso:"\x70\x40\x1e\x40")
        ; a host of code page 437: ┌ ─ ┐ █ ▀, and é (e on a petscii screen)
        term.host = uilib.TERM_CP437
        uilib.term_print(&&term, iso:"\x1b[4;1H\xda\xc4\xbf\xdb\xdf\x82")
        cells(iso:"code page 437", 3, iso:"\x70\x40\x6e\xa0\xe2\x05")
        ; ESC [ b repeats a glyph
        uilib.term_print(&&term, iso:"\x1b[5;1H\xc4\x1b[2b")
        cells(iso:"repeat a glyph", 4, iso:"\x40\x40\x40\x20")
        ; the program's own table (a font of its own): every glyph an x
        term.glyphs = &program_glyphs
        uilib.term_print(&&term, iso:"\x1b[5;1H\xc4\xdb")
        cells(iso:"the program's glyphs", 4, iso:"\x18\x18\x40")
        term.glyphs = uilib.NULL
        uilib.term_close(&&term)
        term.host = uilib.TERM_LATIN1
    }

    ubyte[uilib.TERM_GLYPHS + 1] program_glyphs = [$18] * (uilib.TERM_GLYPHS + 1)

    ; Latin-1's letters without their accents, on a PETSCII screen; the
    ; no-break space a space
    sub accents() {
        txt.cls()
        open(0, 0, 20, 5, true)
        void uilib.term_open(&&term, &&style, false)
        uilib.term_focus(&&term, false)
        uilib.term_print(&&term, iso:"caf\xe9 na\xefve \xc0[\xa0a\xa0]")
        row(iso:"accents", 0, iso:"cafe naive ")
        check(iso:"a capital", uilib.get_char(11, 0), $41)
        ; ([ and ] are #s to row())
        row(iso:"no-break space", 0, iso:"cafe naive ## a #")
        uilib.term_close(&&term)
    }

    ; ANSI's backgrounds on the X16, whose cells have one each (the colour
    ; byte's high nibble): drawn, erased in, reversed, and back to the
    ; window's
    sub backgrounds() {
        txt.cls()
        open(0, 0, 20, 5, true)
        void uilib.term_open(&&term, &&style, false)
        uilib.term_focus(&&term, false)
        ubyte window = uilib.get_color(19, 4) >> 4
        check(iso:"the window's background", term.default_paper, window)
        ; blue behind light grey
        uilib.term_print(&&term, iso:"\x1b[44ma")
        check(iso:"a background", uilib.get_color(0, 0), $6f)
        uilib.term_print(&&term, iso:"\x1b[K")
        check(iso:"erased in the background", uilib.get_color(5, 0), $6f)
        uilib.term_print(&&term, iso:"\x1b[7mb")
        check(iso:"reverse on a background", uilib.get_color(1, 0), $f6)
        uilib.term_print(&&term, iso:"\x1b[27;49mc")
        check(iso:"the window's again", uilib.get_color(2, 0), (window << 4) | $0f)
        uilib.term_print(&&term, iso:"\x1b[0;101md\x1b[48;5;2me\x1b[0mf")
        check(iso:"a bright background", uilib.get_color(3, 0) >> 4, uilib.COLOR_PINK)     ; (light red)
        check(iso:"48;5;n", uilib.get_color(4, 0) >> 4, uilib.COLOR_GREEN)
        check(iso:"0 ends it", uilib.get_color(5, 0) >> 4, window)
        ; a line scrolled in, in the background
        uilib.term_print(&&term, iso:"\x1b[45m\x1b[5;1H\x0a\x1b[0m")
        check(iso:"scrolled in the background", uilib.get_color(10, 4) >> 4, uilib.COLOR_PURPLE)
        ; exact and 256 colours: the nearest of the machine's 16 (yellow;
        ; 256's 196, pure red, is red; a grey of 128, the middle gray, which
        ; ANSI's 16 have not; fish's lime, 173;220;16, light green)
        uilib.term_print(&&term, iso:"\x1b[1;1H\x1b[38;2;255;204;0mg\x1b[48;5;196mh\x1b[48;2;128;128;128mi\x1b[48;2;173;220;16mj\x1b[0m")
        check(iso:"38;2: yellow", uilib.get_color(0, 0) & 15, uilib.COLOR_YELLOW)
        check(iso:"48;5;196: red", uilib.get_color(1, 0) >> 4, uilib.COLOR_RED)
        check(iso:"48;2 grey", uilib.get_color(2, 0) >> 4, uilib.COLOR_GRAY)
        check(iso:"48;2 lime", uilib.get_color(3, 0) >> 4, uilib.COLOR_LIGHT_GREEN)
        ; Powerline's arrow, U+E0B0
        term.host = uilib.TERM_UTF8
        uilib.term_print(&&term, iso:"\x1b[1;5H\xee\x82\xb0")
        check(iso:"powerline arrow", term.last, uilib.term_glyph_code(uilib.G_RIGHTA))
        term.host = uilib.TERM_LATIN1
        ; text in the window's background's colour, on it: as it is, or the
        ; program's term_instead; the default colour on a background of its
        ; own colour: in the window's background
        uilib.term_print(&&term, iso:"\x1b[0m\x1b[2;1H")
        ; (the ANSI colour that is the window's background's)
        ubyte same = 0
        ubyte a
        for a in 0 to 7 {
            if uilib.term_colors[uilib.term_ansi_colors[a]] == window
                same = a
        }
        uilib.term_print(&&term, iso:"\x1b[3")
        print_digit(same)
        uilib.term_print(&&term, iso:"mj")
        check(iso:"the background's colour on it", uilib.get_color(0, 1) & 15, window)
        ; (from the next ESC [ m)
        uilib.term_instead = uilib.COLOR_DARK_GRAY
        uilib.term_print(&&term, iso:"\x1b[3")
        print_digit(same)
        uilib.term_print(&&term, iso:"mk")
        check(iso:"term_instead", uilib.get_color(1, 1) & 15, uilib.COLOR_DARK_GRAY)
        uilib.term_instead = uilib.TERM_DEFAULT
        uilib.term_print(&&term, iso:"\x1b[0;47ml")
        check(iso:"the default on its own colour", uilib.get_color(2, 1), (uilib.COLOR_LIGHT_GRAY << 4) | window)
        uilib.term_print(&&term, iso:"\x1b[0m")
        uilib.term_close(&&term)
    }

    ; PETSCII after a line's last column, as the C64's KERNAL (tried in
    ; VICE): left, DEL, right, up and down from the next line's start,
    ; Return once; $0e and $8e; C= and a letter
    sub petscii_wrap() {
        txt.cls()
        open(0, 0, 10, 4, true)
        term.mode = uilib.TERM_PETSCII
        void uilib.term_open(&&term, &&style, false)
        uilib.term_focus(&&term, false)
        uilib.term_print(&&term, "\x93aaaaaaaaaa\x9db")
        check(iso:"left after the last column", uilib.get_char(9, 0), $02)
        uilib.term_print(&&term, "\x93aaaaaaaaaa\x14c")
        check(iso:"del after the last column", uilib.get_char(9, 0), $03)
        uilib.term_print(&&term, "\x93aaaaaaaaaa\x1dd")
        check(iso:"right after the last column", uilib.get_char(1, 1), $04)
        uilib.term_print(&&term, "\x93aaaaaaaaaa\x11e")
        check(iso:"down after the last column", uilib.get_char(0, 1), $05)
        uilib.term_print(&&term, "\x93\x11aaaaaaaaaa\x91f")
        check(iso:"up after the last column", uilib.get_char(0, 1), $06)
        uilib.term_print(&&term, "\x93aaaaaaaaaa\x0dg")
        check(iso:"return after the last column", uilib.get_char(0, 1), $07)
        ; the character sets
        check(iso:"lowercase", term.upper as ubyte, 0)
        uilib.term_print(&&term, "\x8e")
        check(iso:"uppercase", term.upper as ubyte, 1)
        check(iso:"uppercase changed", term.charset_changed as ubyte, 1)
        term.charset_changed = false
        uilib.term_print(&&term, "\x8e")
        check(iso:"uppercase again", term.charset_changed as ubyte, 0)
        uilib.term_print(&&term, "\x0e")
        check(iso:"lowercase again", term.upper as ubyte, 0)
        check(iso:"lowercase changed", term.charset_changed as ubyte, 1)
        ; a colour code of the window's background's colour: as it is, or
        ; the program's term_instead
        ubyte code = 0
        ubyte k
        for k in 0 to len(uilib.term_petscii_colors) - 1 {
            if uilib.term_colors[k] == term.paper
                code = uilib.term_petscii_colors[k]
        }
        ubyte[4] seq = [$13, 0, 'x', 0]
        seq[1] = code
        uilib.term_print(&&term, &seq)
        check(iso:"petscii: the background's colour", uilib.get_color(0, 0) & 15, term.paper)
        uilib.term_instead = uilib.COLOR_DARK_GRAY
        uilib.term_print(&&term, &seq)
        check(iso:"petscii: term_instead", uilib.get_color(0, 0) & 15, uilib.COLOR_DARK_GRAY)
        uilib.term_instead = uilib.TERM_DEFAULT
        ; C= and a letter: its graphics character, with cbm_graphics
        uilib.key_mods = uilib.MOD_CBM
        check(iso:"c= a without cbm_graphics: nothing", uilib.term_key(&&term, 'a')[0], 0)
        term.cbm_graphics = true
        check(iso:"c= a", uilib.term_key(&&term, 'a')[0], $b0)
        check(iso:"c= z", uilib.term_key(&&term, 'z')[0], $ad)
        uilib.key_mods = 0
        check(iso:"a without c=", uilib.term_key(&&term, 'a')[0], 'a')
        term.cbm_graphics = false
        uilib.term_close(&&term)
    }

    ; a cell drawn by set_cell() is on the screen's background, whatever
    ; was there (a terminal's background, under a menu)
    sub cell_background() {
        txt.setcc2(0, 0, $01, $5f)
        uilib.set_cell(0, 0, $02, uilib.COLOR_WHITE)
        check(iso:"set_cell's background", txt.getclr(0, 0), (uilib.background << 4) | uilib.COLOR_WHITE)
    }

    ; prints a digit to the terminal
    sub print_digit(ubyte d) {
        ubyte[2] s = [$30, 0]
        s[0] = $30 + d
        uilib.term_print(&&term, &s)
    }

    ; a row's first cells, as screen codes
    sub cells(str name, ubyte r, str wanted) {
        ubyte[21] got
        ubyte n = strings.length(wanted)
        ubyte c
        for c in 0 to n - 1
            got[c] = uilib.get_char(c, r)
        got[n] = 0
        bool same = strings.compare(&got, wanted) == 0
        if same
            emudbg.console_write(iso:"ok ")
        else {
            emudbg.console_write(iso:"fail ")
            failures++
        }
        emudbg.console_write(name)
        if not same {
            for c in 0 to n - 1 {
                emudbg.console_write(iso:" ")
                emudbg.console_write(conv.str_ubhex(got[c]))
            }
        }
        emudbg.console_nl()
    }

    ; a row's first cells as letters, '?' and spaces ('#' for the others)
    sub row(str name, ubyte r, str wanted) {
        ubyte[21] got
        ubyte n = strings.length(wanted)
        ubyte c
        for c in 0 to n - 1 {
            ubyte code = uilib.get_char(c, r)
            if code >= 1 and code <= 26
                got[c] = code + $60
            else if code == $20 or code == $3f
                got[c] = code
            else
                got[c] = $23
        }
        got[n] = 0
        check_text(name, &got, wanted)
    }

    ; the window's first column: lines a to e (with the region kept)
    sub lines() {
        uilib.term_print(&&term, iso:"\x1b[1;1Ha\x1b[2;1Hb\x1b[3;1Hc\x1b[4;1Hd\x1b[5;1He")
    }

    ; the first column of the window's five lines, as letters (a space
    ; for an empty cell)
    sub column(str name, str wanted) {
        ubyte[6] got
        ubyte r
        for r in 0 to 4 {
            ubyte c = uilib.get_char(0, r)
            if c >= 1 and c <= 26
                got[r] = c + $60
            else
                got[r] = $20
        }
        got[5] = 0
        check_text(name, &got, wanted)
    }

    sub check_text(str name, str got, str wanted) {
        if strings.compare(got, wanted) == 0
            emudbg.console_write(iso:"ok ")
        else {
            emudbg.console_write(iso:"fail ")
            failures++
        }
        emudbg.console_write(name)
        if strings.compare(got, wanted) != 0 {
            emudbg.console_write(iso:" ")
            emudbg.console_write(got)
            emudbg.console_write(iso:" not ")
            emudbg.console_write(wanted)
        }
        emudbg.console_nl()
    }

    ; jump scrolling (several line feeds at once) leaves what scrolling a
    ; line at a time does: the same text both ways in a window of 12 x 5,
    ; every cell compared
    ubyte[60] cells_smooth
    ubyte[60] colors_smooth
    sub jump_scroll() {
        jump_same(iso:"jump: lines", iso:"one\x0d\x0atwo\x0d\x0athree\x0d\x0afour\x0d\x0afive\x0d\x0asix\x0d\x0aseven\x0d\x0aeight\x0d\x0a", false)
        jump_same(iso:"jump: more than the window", iso:"a\x0ab\x0ac\x0ad\x0ae\x0af\x0ag\x0ah\x0ai\x0aj\x0ak\x0al\x0a", false)
        jump_same(iso:"jump: colours", iso:"\x1b[31mred\x1b[0m\x0d\x0a\x1b[1;32mgreen\x1b[m\x0d\x0ax\x0d\x0ay\x0d\x0az\x0d\x0aw\x0d\x0a", false)
        jump_same(iso:"jump: a long line wraps", iso:"1\x0d\x0a2\x0d\x0aabcdefghijklmnopqrstuvwxyz\x0d\x0a3\x0d\x0a4\x0d\x0a5\x0d\x0a", false)
        jump_same(iso:"jump: erase in line", iso:"xxxxxxxx\x0d\x0ayyyy\x1b[K\x0d\x0a\x1b[2Kz\x0d\x0a1\x0d\x0a2\x0d\x0a3\x0d\x0a", false)
        jump_same(iso:"jump: a background", iso:"\x1b[44mblue\x0d\x0ab\x0d\x0ac\x1b[0m\x0d\x0ad\x0d\x0ae\x0d\x0af\x0d\x0a", false)
        jump_same(iso:"jump: a cursor move", iso:"a\x0d\x0ab\x0d\x0ac\x0d\x0ad\x0d\x0ae\x1b[2;3Hq\x0d\x0af\x0d\x0ag\x0d\x0a", false)
        jump_same(iso:"jump: a region", iso:"\x1b[2;4r\x1b[4;1Ha\x0d\x0ab\x0d\x0ac\x0d\x0ad\x0d\x0a\x1b[r", false)
        jump_same(iso:"jump: petscii", "one\rtwo\r\x1cred\r\x12rev\x92\rx\ry\rz\r", true)
    }

    sub jump_same(str name, str text, bool petscii) {
        ubyte r, c
        ubyte i
        bool same = true
        ubyte pass
        for pass in 0 to 1 {
            txt.cls()
            open(0, 0, 12, 5, true)
            if petscii
                term.mode = uilib.TERM_PETSCII
            term.smooth = pass == 0
            void uilib.term_open(&&term, &&style, false)
            uilib.term_focus(&&term, false)
            uilib.term_print(&&term, iso:"\x1b[2J")
            uilib.term_print(&&term, text)
            i = 0
            for r in 0 to 4 {
                for c in 0 to 11 {
                    if pass == 0 {
                        cells_smooth[i] = uilib.get_char(c, r)
                        colors_smooth[i] = uilib.get_color(c, r)
                    } else if cells_smooth[i] != uilib.get_char(c, r) or colors_smooth[i] != uilib.get_color(c, r)
                        same = false
                    i++
                }
            }
            uilib.term_close(&&term)
        }
        check(name, same as ubyte, 1)
    }

    sub open(ubyte col, ubyte row, ubyte width, ubyte height, bool frameless) {
        term.title = uilib.NULL
        term.col = col
        term.row = row
        term.width = width
        term.height = height
        term.mode = uilib.TERM_ANSI
        term.frameless = frameless
        term.host = uilib.TERM_LATIN1
        term.del_7f = false
        term.meta = false
        term.cbm_graphics = false
        term.smooth = false
    }

    ; the wanted cells are screen codes of the lowercase set: a is $01, A $41
    sub check(str name, ubyte got, ubyte wanted) {
        if got == wanted
            emudbg.console_write(iso:"ok ")
        else {
            emudbg.console_write(iso:"fail ")
            failures++
        }
        emudbg.console_write(name)
        if got != wanted {
            emudbg.console_write(iso:" ")
            emudbg.console_write(conv.str_ubhex(got))
            emudbg.console_write(iso:" not ")
            emudbg.console_write(conv.str_ubhex(wanted))
        }
        emudbg.console_nl()
    }
}
