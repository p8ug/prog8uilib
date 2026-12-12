; syntax highlighting: the editor's hook for a highlighter, as p8vi's
; (p8vi's docs/HIGHLIGHT.md has the interface; uilib's README, "Syntax
; highlighting", what differs).  This one does nothing: ENABLED is false,
; and no code for highlighting is in the program.  A program that
; highlights has its own uilib_highlight.p8 in a source directory before
; uilib's (p8lib.toml lets it replace this module), with ENABLED true and
; the same subroutines.
;
uilib_highlight {
    %option ignore_unused

    ; whether the editor colours the text
    const bool ENABLED = false

    ; give the n characters of a piece of a line at text their colours
    ; (0-15, one per character, to colours), starting in state: what the
    ; piece starts in the middle of (a comment, a string; 0: nothing).
    ; line_end is true if the piece ends its line (or the text), false if
    ; the line goes on in the next piece.  Returns the state the piece
    ; ends in.  (uilib.edit_plain is the window's colour, for plain text.)
    sub row(ubyte state, pointer text, ubyte n, bool line_end, pointer colours) -> ubyte {
        return state
    }

    ; the state the line that starts at position starts in, from the text
    ; before it (uilib_store.get(), uilib_store.copy_out())
    sub sync(uword position) -> ubyte {
        return 0
    }
}
