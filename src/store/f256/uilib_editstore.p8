; Which text store uilib_edit keeps its text in, on the F256: the page
; store (src/store/uilib_pagestore.p8), its pages in the RAM beyond the
; program's 64 KB, which every F256 has, through xmem (uilib.XMEM_ALWAYS),
; so that the text does not take the main memory.  The pages are used
; where they are, in the window at $a000 (xmem.MAPPED), where a program's
; overlays run too, as on the X16 (src/store/cx16/uilib_editstore.p8).
; The other machines have the gap buffer (src/store/uilib_editstore.p8).
; A variant (p8lib.toml's variants): p8lib takes this one for the F256,
; and a program can still choose with a uilib_editstore.p8 of its own
; (replaceable).
%import uilib_pagestore
