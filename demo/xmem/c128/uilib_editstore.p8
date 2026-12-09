; The C128's REU build of the editor demo keeps the gap buffer: with the
; page store (about 6 KB more) the program does not fit below $c000 (nor
; below the C128's overlay window at $b000), and the Makefile builds it
; with -nooverlays.  See src/store/uilib_editstore.p8.
%import uilib_gapbuffer
