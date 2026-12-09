; the text stores' byte scans and copies: in 6502 assembler (src/uilib_fastmem.p8)
%import uilib_fastmem

uilib_fastmem {
%option merge
    ; the stores use these routines (see uilib_fastmem.FAST in vic20)
    const bool FAST = true
}
