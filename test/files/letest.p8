%import uilib
%import uilib_edit
%import textio
%zeropage basicsafe

; the editor's files (make test-files, tools/filetest.sh): on the X16's
; testbench, with a host folder as the disk, it loads files with each line
; end, an ASCII file translated (uilib.edit_foreign), and saves them; it
; prints each one's line end, lines and first bytes.  The script compares
; what was saved with the files it made.
main {
    sub start() {
        uilib.init()
        if not uilib.edit_init(sys.progend(), uilib.ram_top()) {
            txt.print("no init\n")
            sys.poweroff_system()
        }
        test("lf.txt", "lf.out", false)
        test("cr.txt", "cr.out", false)
        test("crlf.txt", "crlf.out", false)
        test("none.txt", "none.out", false)
        test("endcr.txt", "endcr.out", false)
        test("big.txt", "big.out", false)
        test("ascii.txt", "ascii.out", true)
        uilib.edit_foreign = false
        ; LF to CR LF
        void uilib.edit_load("lf.txt")
        uilib.edit_set_line_end(uilib.EDIT_CRLF)
        void uilib.edit_save("lf2crlf.out")
        ; CR LF to LF
        void uilib.edit_load("crlf.txt")
        uilib.edit_set_line_end(uilib.EDIT_LF)
        void uilib.edit_save("crlf2lf.out")
        txt.print("done\n")
        sys.poweroff_system()
    }
    sub test(str name, str out, bool foreign) {
        uilib.edit_foreign = foreign
        bool ok = uilib.edit_load(name)
        txt.print(name)
        txt.print(" ok=")
        txt.print_bool(ok)
        txt.print(" end=")
        txt.print_ub(uilib.edit_line_end)
        txt.print(" eol=")
        txt.print_ubhex(uilib_store.eol, true)
        void uilib.edit_goto($ffff, 1)
        txt.print(" lines=")
        txt.print_uw(uilib.edit_line())
        txt.print(" len=")
        txt.print_uw(uilib_store.length())
        txt.print(" first=")
        ubyte i
        for i in 0 to 4 {
            txt.print_ubhex(uilib_store.get(i), false)
            txt.spc()
        }
        ; (the ASCII file's _ { | } ~)
        txt.print(" at12=")
        for i in 12 to 16 {
            txt.print_ubhex(uilib_store.get(i), false)
            txt.spc()
        }
        ok = uilib.edit_save(out)
        txt.print(" saved=")
        txt.print_bool(ok)
        txt.nl()
    }
}
