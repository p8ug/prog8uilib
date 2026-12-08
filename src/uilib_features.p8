; Switches for optional features of uilib.
;
; These are the defaults.  A program that wants others puts its own
; uilib_features.p8 (with the same block name and every const) in a
; directory that comes before uilib's in -srcdirs: the compiler takes a
; module from the first directory that has it.  The switches are
; constants, so the code of a feature that is off is left out of the
; program.
%import xmem

uilib_features {
    %option ignore_unused

    ; Keep the screen under menus, dialogs and lists in extended memory
    ; (the REU on the C64 and the C128, through the compiler's xmem and
    ; xrects) instead of the SAVE_SIZE buffer in main memory.  The default
    ; is on when the program has overlays in extended memory
    ; (xmem.OVERLAYS): it needs the REU then anyway, and has xmem's code
    ; already.  Set it to true to use the REU without overlays; then the
    ; program checks with xmem.require() after uilib.init() and stops when
    ; it says no.  On a machine whose library has no extended memory
    ; (xmem.AVAILABLE false) it does nothing.
    const bool USE_XMEM = xmem.OVERLAYS

    ; bytes of extended memory for the screen under menus and dialogs:
    ; two for each character cell, and 12 more for each window
    const long XMEM_SAVE_SIZE = 16384
}
