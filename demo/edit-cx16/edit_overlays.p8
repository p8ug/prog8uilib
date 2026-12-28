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
; Overlay 1: the dialogs, the file picker, the file commands and saving
; the screen under a window; overlay 2: Find, Go to, the drive, Page Up
; and Page Down, and the mouse's clicks in the text.  From p8analyze's
; layouts (p8analyze overlays build/edit-cx16.asm --suggest), without
; those.  txt.setcc2 stays in main memory: set_cell() calls it for each
; cell, and from an overlay that would be two changes of bank a cell.

%overlay 1, conv.str_ubhex, diskio.exists, diskio.f_close, diskio.f_open, diskio.internal_next_entry, diskio.lf_end_list, diskio.lf_next_entry, diskio.lf_start_list, diskio.reset_read_channel, diskio.status, diskio.status_code, files, strings.pattern_match, uilib.ask_replace, uilib.ask_save_changes, uilib.button_width, uilib.control_focus, uilib.dialog_click, uilib.dialog_hotkey, uilib.dialog_next, uilib.dialog_run, uilib.dialog_undo, uilib.file_error, uilib.file_keep_status, uilib.file_pick, uilib.file_save, uilib.file_status_close, uilib.file_status_command, uilib.file_status_open, uilib.file_status_read, uilib.files_read, uilib.label_hotkey, uilib.label_length, uilib.list_close, uilib.list_files_far, uilib.list_open, uilib.list_run, uilib.list_step, uilib.msg_box, uilib.read_file_close, uilib.read_file_open, uilib.restore_rect, uilib.restore_rect_copy, uilib.save_files, uilib.save_rect, uilib.save_rect_copy, uilib.widget_open, uilib.widget_window_open, uilib.write_file_close, uilib.write_file_open, uilib.write_open_mode
%overlay 2, conv.str2uword, conv.str_uw, search, uilib.drive_choose, uilib.drive_present, uilib.edit_click, uilib.edit_col, uilib.edit_count_lines, uilib.edit_find, uilib.edit_find_backward, uilib.edit_find_forward, uilib.edit_find_on, uilib.edit_find_set, uilib.edit_fold, uilib.edit_goto, uilib.edit_line, uilib.edit_match, uilib.edit_page, uilib.edit_place, uilib.edit_replace, uilib.input_revert, uilib.input_run, uilib.input_step
