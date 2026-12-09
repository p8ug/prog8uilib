; the text stores' byte scans and copies (src/store/uilib_fastmem.p8).  The F256
; is only compile tested so far: its gap buffer keeps its own Prog8 loops,
; like the VIC-20's (FAST false; the routines are left out then).
; (uilib's own file: p8vi has no F256 build.)
%import uilib_fastmem

uilib_fastmem {
%option merge
    const bool FAST = false
}
