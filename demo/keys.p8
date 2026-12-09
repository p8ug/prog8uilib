%import textio
%import uilib

; Shows what uilib.getkey() returns for each key, and the modifier keys it
; saw (uilib.key_mods): to check a machine's keys and its C= and CTRL.  A
; letter typed with C= or CTRL shows as the letter with "c=" or "ctrl".
; STOP (ESC) twice in a row ends it.
;
; In VICE (with -keymap 1, as in the Makefile) C= is the host's left
; Control key and CTRL is Tab.
main {
    sub start() {
        uilib.init()
        defer uilib.done()
        txt.lowercase()
        txt.cls()
        txt.print("keys: stop twice ends\n")
        bool stop = false
        repeat {
            ubyte key = uilib.getkey()
            txt.print("$")
            txt.print_ubhex(key, false)
            txt.spc()
            if key >= $20 and key < $7f or key >= $a0 {
                txt.chrout(key)
                txt.spc()
            }
            if uilib.key_mods & uilib.MOD_SHIFT != 0
                txt.print("shift ")
            if uilib.key_mods & uilib.MOD_RSHIFT != 0
                txt.print("rshift ")
            if uilib.key_mods & uilib.MOD_CBM != 0
                txt.print(uilib.MOD_CBM_LABEL)
            if uilib.key_mods & uilib.MOD_CTRL != 0
                txt.print(" ctrl")
            txt.nl()
            if key == uilib.KEY_ESCAPE {
                if stop
                    break
                stop = true
            }
            else
                stop = false
        }
        txt.cls()
    }
}
