; uilib's switches for the demos' extended memory builds (build/<demo>-c64reu.prg,
; build/<demo>-c128reu.prg): the Makefile puts demo/xmem first in -srcdirs, so
; this module is used instead of src/uilib_features.p8.  It has every const
; of that one.
uilib_features {
    %option ignore_unused

    const bool USE_XMEM = true
    const long XMEM_SAVE_SIZE = 16384
}
