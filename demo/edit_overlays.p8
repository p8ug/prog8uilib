; The editor demo's overlays (demo/edit.p8), on the C64 with an REU: the
; file commands in overlay 1, Find and Go to in overlay 2.  A machine whose
; extended memory build wants another layout has its own copy of this file
; in demo/xmem/<machine>/ (the MEGA65's), which comes first in -srcdirs.
; The plain builds are made with -nooverlays, so there the lines do nothing.

%overlay 1, files, uilib.file_pick, uilib.file_save, uilib.ask_save_changes, uilib.edit_load, uilib.edit_save, uilib.edit_write_pieces, uilib.edit_find_line_end, uilib.edit_cr_or_crlf, uilib.edit_drop_first, uilib_charset.translate, uilib_charset.crlf_to_cr
%overlay 2, search, uilib.edit_find, uilib.edit_find_set, uilib.edit_find_on, uilib.edit_replace, uilib.edit_find_forward, uilib.edit_find_backward, uilib.edit_match, uilib.edit_fold, uilib.edit_goto, uilib.edit_place, uilib.edit_line, uilib.edit_col, uilib.edit_count_lines, uilib.input_run, uilib_store.line_offset, uilib_store.line_number, uilib_store.prev_line
