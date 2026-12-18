; The editor demo's overlays on the X16 (demo/edit.p8), in its banked RAM:
; there the program, uilib's xmem and the page store do not fit in the
; main memory without them.  The X16's builds are made with their
; overlays: the program is in build/edit-cx16.non, which the loader,
; build/edit-cx16.prg, reads from the disk it was loaded from.
;
; An X16 overlay runs where it is, in the window at $a000, so a call into
; one is a change of bank, not a copy.  But the page store uses its pages
; there too (xmem.MAPPED): a page's address is good only while its bank
; is chosen, and an overlay's code has its own bank chosen.  So what
; reads or writes the text's bytes stays in main memory: the page store
; (uilib_store), the character set's translation (uilib_charset), the
; file's bytes (read_file_bytes, write_file_bytes), and edit_load and
; edit_save, which hand a page's address from the store to them.  A call
; from an overlay into main memory is fine: the way back chooses the
; overlay's bank again.
;
; Overlay 1: the dialogs, the file picker and the file commands; overlay
; 2: Find, Go to and the drive.  From p8analyze's layout (p8analyze
; overlays build/edit-cx16.asm --free 3000), without those.

%overlay 1, conv.str_ubhex, diskio.exists, diskio.f_close, diskio.f_open, diskio.lf_next_entry, diskio.status, diskio.status_code, files, txt.setcc2, uilib.ask_replace, uilib.ask_save_changes, uilib.button_width, uilib.dialog_run, uilib.dialog_undo, uilib.file_error, uilib.file_pick, uilib.file_save, uilib.files_read, uilib.list_close, uilib.list_files_far, uilib.list_open, uilib.list_run, uilib.list_step, uilib.msg_box, uilib.read_file_close, uilib.read_file_open, uilib.restore_rect, uilib.restore_rect_copy, uilib.save_files, uilib.widget_open, uilib.widget_window_open, uilib.write_file_close, uilib.write_file_open
%overlay 2, conv.str2uword, conv.str_uw, search, uilib.drive_choose, uilib.drive_present, uilib.edit_col, uilib.edit_count_lines, uilib.edit_find, uilib.edit_find_backward, uilib.edit_find_forward, uilib.edit_find_on, uilib.edit_find_set, uilib.edit_fold, uilib.edit_goto, uilib.edit_line, uilib.edit_match, uilib.edit_place, uilib.edit_replace, uilib.input_revert, uilib.input_run, uilib.input_step
