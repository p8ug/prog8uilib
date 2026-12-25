; The editor demo's overlays on the F256 (demo/edit.p8): there the
; program, uilib's xmem and the page store do not end below $a000 without
; them.  The overlays are segments of the program's own .pgz, in RAM
; blocks 8 and 9, and run in the window at $a000.
;
; As on the X16 (demo/edit-cx16/edit_overlays.p8, which says more), the
; page store uses its pages in the same window (xmem.MAPPED), so what
; reads or writes the text's bytes stays in main memory: the page store,
; the character set's translation, the file's bytes, edit_load and
; edit_save.  The lists are the X16's, without diskio.internal_next_entry
; and txt.setcc2, which the F256 does not have (p8analyze overlays
; build/edit-f256.asm: main memory 2.3 KB free, overlay 1 1 KB, overlay
; 2 4.2 KB).

%overlay 1, conv.str_ubhex, diskio.exists, diskio.f_close, diskio.f_open, diskio.lf_end_list, diskio.lf_next_entry, diskio.lf_start_list, diskio.reset_read_channel, diskio.status, diskio.status_code, files, strings.pattern_match, uilib.ask_replace, uilib.ask_save_changes, uilib.button_width, uilib.control_focus, uilib.dialog_click, uilib.dialog_default, uilib.dialog_hotkey, uilib.dialog_next, uilib.dialog_run, uilib.dialog_undo, uilib.file_error, uilib.file_pick, uilib.file_save, uilib.files_read, uilib.label_hotkey, uilib.label_length, uilib.list_close, uilib.list_files_far, uilib.list_open, uilib.list_run, uilib.list_step, uilib.msg_box, uilib.read_file_close, uilib.read_file_open, uilib.restore_rect, uilib.restore_rect_copy, uilib.save_files, uilib.save_rect, uilib.save_rect_copy, uilib.widget_open, uilib.widget_window_open, uilib.write_file_close, uilib.write_file_open
%overlay 2, conv.str2uword, conv.str_uw, search, uilib.drive_choose, uilib.drive_present, uilib.edit_click, uilib.edit_col, uilib.edit_count_lines, uilib.edit_find, uilib.edit_find_backward, uilib.edit_find_forward, uilib.edit_find_on, uilib.edit_find_set, uilib.edit_fold, uilib.edit_goto, uilib.edit_line, uilib.edit_match, uilib.edit_page, uilib.edit_place, uilib.edit_replace, uilib.input_revert, uilib.input_run, uilib.input_step
