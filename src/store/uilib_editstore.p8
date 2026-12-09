; Which text store uilib_edit keeps its text in.  This one: the gap buffer,
; in main memory (src/store/uilib_gapbuffer.p8).
;
; A program that wants the page store, with the text in extended memory
; (the REU), puts a uilib_editstore.p8 of its own before uilib's in
; -srcdirs, with "%import uilib_pagestore" instead, as the demos' REU builds
; do (demo/xmem/uilib_editstore.p8).  The choice is a file, not a constant
; in uilib_features, because only one of the two stores can be imported:
; both are the block uilib_store.  uilib_store.PAGED says which it is.
%import uilib_gapbuffer
