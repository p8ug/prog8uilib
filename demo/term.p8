%import textio
%import uilib
%import uilib_term

; A terminal (uilib_term.p8) with nothing at the other end: what is typed
; comes back, as it would from a computer that echoes it, and F3 and F5
; play what a BBS might send, in ANSI and in PETSCII.  F1 switches the
; terminal between the two, F7 leaves.
main {
    uilib.Style style = [uilib.NULL, uilib.COLOR_LIGHT_GRAY, uilib.COLOR_RED, uilib.COLOR_DARK_GRAY, uilib.NULL]
    uilib.Terminal term

    ; the ANSI sample, in ASCII (iso:): colours, reverse, places, characters
    ; taken out and put in, a line erased, and a line that wraps.  (LF is
    ; \x0a: p8c makes "\n" the machine's new line, 13 on a Commodore, in
    ; an iso: string too.).  (LF is
    ; \x0a: p8c makes "\n" the machine's new line, 13 on a Commodore, in
    ; an iso: string too.)
    str ansi_sample = iso:"\x1b[2J\x1b[Hansi: \x1b[31mred \x1b[32mgreen \x1b[1;34mbright blue\x1b[0m\r\x0a" +
        iso:"\x1b[7mreverse\x1b[0m normal\r\x0a" +
        iso:"\x1b[5;10Hat 5,10" +
        iso:"\x1b[7;1Hline 7: abcdef\x1b[7;9H\x1b[2P" +
        iso:"\x1b[8;1Hline 8: xyz\x1b[8;9H\x1b[3@123" +
        iso:"\x1b[9;1Herase this\x1b[9;6H\x1b[K" +
        iso:"\x1b[10;1Hwrap: 0123456789012345678901234567890123456789end\r\x0a"

    ; the PETSCII sample: colours, reverse, the cursor keys and DEL
    str petscii_sample = petscii:"\x93petscii: \x1cred \x1egreen \x9alight blue\x05\r" +
        petscii:"\x12reverse\x92 normal\r" +
        petscii:"\x11\x1d\x1d\x1dmoved\r" +
        petscii:"abcdef\x9d\x9d\x9d\x14\r"

    sub start() {
        uilib.init()
        defer uilib.done()
        txt.lowercase()
        txt.cls()
        ubyte w = uilib.screen_width
        ubyte h = uilib.screen_height

        term.title = "Terminal"
        term.col = 0
        term.row = 0
        term.width = w
        term.height = h - 1
        term.mode = uilib.TERM_ANSI
        void uilib.term_open(&&term, &&style, false)
        help()

        repeat {
            ubyte key = uilib.getkey()
            when key {
                uilib.KEY_F1 -> {
                    term.mode ^= 1
                    uilib.term_clear(&&term)
                    help()
                }
                uilib.KEY_F3 -> {
                    term.mode = uilib.TERM_ANSI
                    uilib.term_print(&&term, ansi_sample)
                    help()
                }
                uilib.KEY_F5 -> {
                    term.mode = uilib.TERM_PETSCII
                    uilib.term_print(&&term, petscii_sample)
                    help()
                }
                uilib.KEY_F7 -> break
                else -> echo(key)
            }
        }
        uilib.term_close(&&term)
        txt.cls()
    }

    ; what the other end would send back for a key: the key's bytes, and
    ; in ANSI a new line after CR and the character before the cursor
    ; erased after BS
    sub echo(ubyte key) {
        ^^ubyte sent = uilib.term_key(&&term, key)
        if term.mode == uilib.TERM_ANSI {
            if sent[0] == $0d and sent[1] == 0 {
                uilib.term_print(&&term, iso:"\r\x0a")
                return
            }
            if sent[0] == $08 and sent[1] == 0 {
                uilib.term_print(&&term, iso:"\x08 \x08")
                return
            }
        }
        uilib.term_print(&&term, sent)
    }

    sub help() {
        ubyte h = uilib.screen_height
        uilib.draw_text(0, h - 1, "f1 ", 3, style.color, false)
        if term.mode == uilib.TERM_ANSI
            uilib.draw_text(3, h - 1, "ansi", 8, style.color, false)
        else
            uilib.draw_text(3, h - 1, "petscii", 8, style.color, false)
        uilib.draw_text(11, h - 1, "f3/f5 samples f7 quit", uilib.screen_width - 11, style.color, false)
    }
}
