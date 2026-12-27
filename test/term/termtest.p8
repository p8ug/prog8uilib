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
        check(iso:"fifth parameter", uilib.get_char(0, 0), $41 | uilib.REVERSE_BIT)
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

    sub open(ubyte col, ubyte row, ubyte width, ubyte height, bool frameless) {
        term.title = uilib.NULL
        term.col = col
        term.row = row
        term.width = width
        term.height = height
        term.mode = uilib.TERM_ANSI
        term.frameless = frameless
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
