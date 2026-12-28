; The editor demo's overlays for its MEGA65 attic RAM build
; (build/edit-mega65xmem.prg), in place of demo/edit_overlays.p8.  The
; MEGA65's window is at $a000, so the program has 32 KB below it, and the
; page store wants room above the program for its pages in main RAM (1 KB
; each): this layout leaves two.  It is what p8analyze (p8p8's
; tools/p8analyze.py) suggested with --margin 2400: the file commands and
; Find and Go to as on the C64, and with them what runs once (the start,
; finding the attic RAM) or for one command (undo, the status line), but
; nothing that runs for each key.
;
;   make build/edit-mega65xmem.prg PCCARGS=-map   (it may not fit: the map is written)
;   p8analyze overlays build/edit-mega65xmem.asm --suggest --margin 2400

%overlay 1, conv.internal_ubyte2hex, conv.str_ubhex, diskio.exists, diskio.f_close, diskio.f_open, diskio.lf_next_entry, diskio.reset_read_channel, diskio.status, diskio.status_code, files, uilib.ask_replace, uilib.ask_save_changes, uilib.button_width, uilib.dialog_run, uilib.dialog_undo, uilib.drive_choose, uilib.drive_present, uilib.edit_cr_or_crlf, uilib.edit_drop_first, uilib.edit_find_line_end, uilib.edit_load, uilib.edit_save, uilib.edit_write_pieces, uilib.file_error, uilib.file_keep_status, uilib.file_pick, uilib.file_save, uilib.file_status_close, uilib.file_status_command, uilib.file_status_open, uilib.file_status_read, uilib.files_read, uilib.label_length, uilib.list_close, uilib.list_files_far, uilib.list_open, uilib.list_run, uilib.list_step, uilib.msg_box, uilib.read_file_bytes, uilib.read_file_close, uilib.read_file_open, uilib.restore_rect, uilib.save_files, uilib.write_file_bytes, uilib.write_file_close, uilib.write_file_open, uilib.write_open_mode, uilib_charset.crlf_to_cr, uilib_charset.translate, uilib_store.chunk_read, uilib_store.chunks, uilib_store.read_done, uilib_store.read_room
%overlay 2, conv.internal_uword2decimal, conv.str2uword, conv.str_uw, search, txt.height, txt.nl, txt.print_uw, txt.width, uilib.edit_col, uilib.edit_count_lines, uilib.edit_find, uilib.edit_find_backward, uilib.edit_find_forward, uilib.edit_find_on, uilib.edit_find_set, uilib.edit_fold, uilib.edit_goto, uilib.edit_init, uilib.edit_line, uilib.edit_match, uilib.edit_place, uilib.edit_replace, uilib.init, uilib.init_platform, uilib.input_revert, uilib.input_run, uilib.input_step, uilib.statusline_draw, uilib_pagemem.init, uilib_store.can_undo, uilib_store.change_reset, uilib_store.init, uilib_store.line_number, uilib_store.line_offset, uilib_store.prev_line, uilib_store.set, uilib_store.set_text_max, uilib_store.undo, uilib_store.undo_record, xdev.alternative, xdev.detect, xdev.fill, xdev.first, xdev.forced, xdev.pages, xdev.prefers_alternative, xdev.reserved, xdev.say_full, xdev.say_needs, xmem.drop_scratch, xmem.fill, xmem.free, xmem.init, xmem.keep, xmem.present, xmem.read_header, xmem.require, xmem.signed, xpages.aligned, xpages.forget, xpages.make
