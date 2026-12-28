%import textio
%import uilib
%import uilib_term

; A terminal (uilib_term.p8) with nothing at the other end: what is typed
; comes back, as it would from a computer that echoes it, and F3 and F5
; play what a BBS might send, in ANSI and in PETSCII.  F1 switches the
; terminal between the two, F7 leaves.  C=-M (Alt-M) brings up a menu bar
; over the terminal's first row, which goes away with its menu
; (menubar_popup()), as a full screen terminal would have it.  In
; PETSCII C= with a letter types its graphics character, and the other
; end's $8e and $0e switch the screen to the uppercase set and back; the
; menu is in the lowercase one.
main {
    uilib.Style style = [uilib.NULL, uilib.COLOR_LIGHT_GRAY, uilib.COLOR_RED, uilib.COLOR_DARK_GRAY, uilib.NULL]
    uilib.Terminal term

    const ubyte CMD_MENU = 1
    const ubyte CMD_ANSI = 2
    const ubyte CMD_PETSCII = 3
    const ubyte CMD_CLEAR = 4
    const ubyte CMD_QUIT = 5
    uilib.MenuItem[4] session_items = [
        ["&Ansi", CMD_ANSI, 0],
        ["&Petscii", CMD_PETSCII, 0],
        ["&Clear", CMD_CLEAR, 0],
        ["&Quit", CMD_QUIT, 0]
    ]
    uilib.Menu[1] menus = [["&Session", &&session_items[0], len(session_items), 0]]
    uilib.MenuBar bar = [&&menus[0], len(menus), 0, &&style]
    ; C=-M: the key and its modifier, as key_command() compares them
    uilib.KeyCommand[1] keys = [['m', uilib.MOD_CBM, CMD_MENU]]
    ; "c=-m menu", "alt-m menu": the C= key's name on this machine
    str menu_label = "????????????"

    ; the ANSI sample, in ASCII (iso:): colours, reverse, places, characters
    ; taken out and put in, a line erased, and a line that wraps.  (LF is
    ; \x0a: p8c makes "\n" the machine's new line, 13 on a Commodore, in
    ; an iso: string too.)
    str ansi_sample = iso:"\x1b[2J\x1b[Hansi: \x1b[31mred \x1b[32mgreen \x1b[1;34mbright blue\x1b[0m\r\x0a" +
        iso:"\x1b[7mreverse\x1b[0m normal\r\x0a" +
        iso:"\x1b[5;10Hat 5,10" +
        iso:"\x1b[7;1Hline 7: abcdef\x1b[7;9H\x1b[2P" +
        iso:"\x1b[8;1Hline 8: xyz\x1b[8;9H\x1b[3@123" +
        iso:"\x1b[9;1Herase this\x1b[9;6H\x1b[K" +
        iso:"\x1b[10;1Hwrap: 0123456789012345678901234567890123456789end\r\x0a"
    ; and after it (a string is up to 255 bytes) a box of DEC line drawing,
    ; and backgrounds: a status bar's black on white (reverse where cells
    ; have no background of their own), and blue
    str ansi_box = iso:"\x1b7\x1b[14;1H\x1b(0lqwqk\x1b[15;1Hx x x\x1b[16;1Hmqvqj\x1b(B lines" +
        iso:"\x1b[17;1H\x1b[30;47m status bar \x1b[0m \x1b[44m on blue \x1b[0m\x1b8"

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
        term.cbm_graphics = true
        void uilib.term_open(&&term, &&style, false)
        void strings.copy(uilib.MOD_CBM_LABEL, menu_label)
        void strings.append(menu_label, "m menu")
        help()

        repeat {
            ubyte key = uilib.getkey()
            if uilib.key_command(&&keys[0], len(keys), key) == CMD_MENU {
                if not menu()
                    break
                continue
            }
            when key {
                uilib.KEY_F1 -> {
                    term.mode ^= 1
                    uilib.term_clear(&&term)
                    help()
                }
                uilib.KEY_F3 -> {
                    term.mode = uilib.TERM_ANSI
                    uilib.term_print(&&term, ansi_sample)
                    uilib.term_print(&&term, ansi_box)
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
            charset()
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

    ; the menu bar over the terminal's first row, while it is used.  False
    ; for Quit.
    sub menu() -> bool {
        uilib.term_focus(&&term, false)
        if term.upper and not uilib.ISO
            txt.lowercase()
        ubyte command = uilib.menubar_popup(&&bar, 0)
        term.charset_changed = true
        charset()
        uilib.term_focus(&&term, true)
        when command {
            CMD_ANSI, CMD_PETSCII -> {
                term.mode = uilib.TERM_ANSI
                if command == CMD_PETSCII
                    term.mode = uilib.TERM_PETSCII
                uilib.term_clear(&&term)
                help()
            }
            CMD_CLEAR -> uilib.term_clear(&&term)
            CMD_QUIT -> return false
        }
        return true
    }

    ; the screen's character set, the other end's ($0e, $8e)
    sub charset() {
        ; (an ISO screen has one set: PETSCII is shown in it)
        if term.charset_changed and not uilib.ISO {
            term.charset_changed = false
            if term.upper
                txt.uppercase()
            else
                txt.lowercase()
        }
    }

    sub help() {
        ubyte h = uilib.screen_height
        uilib.draw_text(0, h - 1, "f1 ", 3, style.color, false)
        if term.mode == uilib.TERM_ANSI
            uilib.draw_text(3, h - 1, "ansi", 8, style.color, false)
        else
            uilib.draw_text(3, h - 1, "petscii", 8, style.color, false)
        uilib.draw_text(11, h - 1, "f3/f5 demo f7 quit", 18, style.color, false)
        if uilib.screen_width > 30
            uilib.draw_text(30, h - 1, menu_label, uilib.screen_width - 30, style.color, false)
    }
}
