%import textio
%import conv
%import uilib
%import uilib_term
%import emudbg
%zeropage basicsafe

; make bench-term: how quick the terminal (uilib_term.p8) is on the X16's
; testbench, in the CPU's cycles (emudbg.cpu_cycles(): 8 MHz): a full
; screen frameless terminal, characters written on a line without a
; scroll, and scrolls of the whole window.
main {
    uilib.Style style = [uilib.NULL, uilib.COLOR_LIGHT_GRAY, uilib.COLOR_RED, uilib.COLOR_DARK_GRAY, uilib.NULL]
    uilib.Terminal term
    str line = iso:"the quick brown fox jumps over the lazy dog 0123456789"

    sub start() {
        uilib.init()
        txt.cls()
        term.title = uilib.NULL
        term.col = 0
        term.row = 0
        term.width = uilib.screen_width
        term.height = uilib.screen_height
        term.mode = uilib.TERM_ANSI
        term.frameless = true
        void uilib.term_open(&&term, &&style, false)
        uilib.term_focus(&&term, false)
        report(iso:"columns", term.cols)
        report(iso:"rows", term.rows)

        ; characters: the line, again and again at the top, no scroll
        long start = emudbg.cpu_cycles()
        repeat 20 {
            uilib.term_print(&&term, iso:"\x1b[H")
            uilib.term_print(&&term, line)
        }
        long cycles = emudbg.cpu_cycles() - start
        report_long(iso:"cycles a character", cycles / (20 * (strings.length(line) as uword)))

        ; scrolls: at the last line, a line feed
        uilib.term_print(&&term, iso:"\x1b[999;1H")
        start = emudbg.cpu_cycles()
        repeat 20
            uilib.term_print(&&term, iso:"\x0a")
        cycles = emudbg.cpu_cycles() - start
        report_long(iso:"cycles a scroll", cycles / 20)

        uilib.done()
        sys.poweroff_system()
    }

    sub report(str name, ubyte v) {
        emudbg.console_write(name)
        emudbg.console_write(iso:" ")
        emudbg.console_write(conv.str_ub(v))
        emudbg.console_nl()
    }

    sub report_long(str name, long v) {
        emudbg.console_write(name)
        emudbg.console_write(iso:" ")
        emudbg.console_write(conv.str_ulhex(v))
        emudbg.console_nl()
    }
}
