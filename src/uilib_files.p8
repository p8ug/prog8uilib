; uilib file picker: a list of the files on the disk to choose from, and
; read_file() to read one (into a buffer for a text view, say).
; Not imported by uilib.p8, because it needs diskio: %import uilib_files.
; Each machine's uilib_files_platform.p8 gives list_files() and
; read_file().  The names are sorted, ignoring case, unless
; uilib_features.USE_FILES_SORT is off.
%import uilib
%import uilib_files_platform

uilib {
%option merge

    ; (uilib_features: smaller on the VIC-20)
    const uword FILES_BUFFER_SIZE = uilib_features.FILES_BUFFER_SIZE
    const ubyte FILES_MAX = uilib_features.FILES_MAX

    ; the names, and where each starts.  In an extended memory build (XMEM)
    ; both are there instead, in "uilib_files" (files_region): the lists of
    ; files are lists whose strings are in extended memory (list_far()).
    ^^ubyte files_names = memory("uilib_files", if XMEM 1 else FILES_BUFFER_SIZE, 1)
    uword[if XMEM 1 else FILES_MAX] @nosplit files_index
    long files_region
    ListBox files_list

    ; reads the names of the files that match pattern into files_names and
    ; files_index, and returns how many there are
    sub files_read(str pattern) -> ubyte {
        if XMEM {
            if files_region == 0
                files_region = xmem.reserve("uilib_files", FILES_MAX as long * 2 + FILES_BUFFER_SIZE + LIST_FAR_NAME)
            if files_region == 0
                return 0
            list_far_items = &&files_index
            list_far_region = files_region
            ubyte found = list_files_far(pattern, files_region, FILES_BUFFER_SIZE, FILES_MAX)
            if FILES_SORT
                files_sort(found)
            return found
        }
        ubyte count = list_files(pattern, files_names, FILES_BUFFER_SIZE)
        count = min(count, FILES_MAX)

        ; where each name starts: they are one after the other, each with its 0
        ^^ubyte name = files_names
        ubyte i
        if count != 0 {
            for i in 0 to count - 1 {
                files_index[i] = name
                name += strings.length(name) + 1
            }
        }
        if FILES_SORT
            files_sort(count)
        return count
    }

    const bool FILES_SORT = uilib_features.USE_FILES_SORT

    ; files_sort()'s second name, in an extended memory build (the first is
    ; in list_far_name), and its buffer for moving the index
    ubyte[if XMEM and FILES_SORT LIST_FAR_NAME + 1 else 1] files_sort_name

    ; sorts the count names by name, ignoring case (fold_case()): an
    ; insertion sort that finds each name's place by halving, so that
    ; each name is compared with only a few others.  The index is a word
    ; for each name: files_index's pointers, or in an extended memory
    ; build the offsets at the start of files_region, which are moved in
    ; pieces through files_sort_name.
    sub files_sort(ubyte count) {
        if count < 2
            return
        ubyte i
        for i in 1 to count - 1 {
            uword item
            ^^ubyte name
            if XMEM {
                xmem.fetch(&item, files_region + (i as uword) * 2, 2)
                name = &files_sort_name
                xmem.fetch(name, files_region + item, LIST_FAR_NAME)
                @(name + LIST_FAR_NAME) = 0
            } else {
                item = files_index[i]
                name = item
            }
            ; the first place whose name comes after this one (so that
            ; equal names keep their order)
            ubyte low = 0
            ubyte high = i
            while low < high {
                ubyte middle = (low + high) / 2
                ^^ubyte other
                if XMEM
                    other = list_far(middle)
                else
                    other = files_index[middle]
                if files_compare(other, name) <= 0
                    low = middle + 1
                else
                    high = middle
            }
            if low == i
                continue
            if XMEM {
                ; the words from low to i-1 one place up, the highest
                ; piece first (files_sort_name is free again: the name is
                ; not needed any more)
                uword top = (i as uword) * 2
                uword bottom = (low as uword) * 2
                while top > bottom {
                    uword piece = min(top - bottom, (LIST_FAR_NAME / 2) * 2)
                    top -= piece
                    xmem.fetch(&files_sort_name, files_region + top, piece)
                    xmem.stash(&files_sort_name, files_region + top + 2, piece)
                }
                xmem.stash(&item, files_region + bottom, 2)
            } else {
                ubyte j = i
                while j > low {
                    files_index[j] = files_index[j - 1]
                    j--
                }
                files_index[low] = item
            }
        }
    }

    ; <0, 0 or >0 as name a comes before b, is the same or comes after,
    ; ignoring case
    sub files_compare(^^ubyte a, ^^ubyte b) -> byte {
        repeat {
            ubyte ca = fold_case(@(a))
            ubyte cb = fold_case(@(b))
            if ca != cb
                return if ca < cb -1 else 1
            if ca == 0
                return 0
            a++
            b++
        }
    }

    ; lists the files of the disk in drive current_drive that match
    ; pattern (NULL for all of them, e.g. "*.p8") in a window, and returns
    ; the name of the one chosen, or NULL.  The name stays valid until
    ; file_pick() runs again (in an extended memory build, until a list of
    ; files is drawn again).
    sub file_pick(str title, str pattern, ^^Style style, ubyte col, ubyte row, ubyte width, ubyte height) -> uword {
        ubyte count = files_read(pattern)
        files_list.items = &&files_index
        files_list.count = count
        files_list.title = title
        files_list.col = col
        files_list.row = row
        files_list.width = width
        files_list.height = height
        ubyte chosen = list_run(&&files_list, style, 0)
        if chosen == 255
            return NULL
        if XMEM
            return list_far(chosen)
        return files_index[chosen]
    }

    ; ---- save as ----

    str files_label = "&Files on 8 "       ; the list's title, with the drive
    Control[6] save_controls = [
        [ControlKind::label, "&Name:", 2, 1, 0, 0, NULL, 0, 0],
        [ControlKind::input, NULL, 8, 1, 0, 0, NULL, 0, 0],
        [ControlKind::list, files_label, 2, 3, 0, 0, NULL, 0, 0],
        [ControlKind::button, "&Save", 2, 0, 0, 0, NULL, 0, 1],
        [ControlKind::button, "&Cancel", 11, 0, 0, 0, NULL, 0, 0],
        [ControlKind::button, "&Drive", 22, 0, 0, 0, NULL, 0, 2]
    ]
    Dialog save_dialog = [NULL, &&save_controls[0], len(save_controls), 0, 0, 0, 0, 1]

    ; "save as": a dialog with the file's name (name, size bytes with its 0,
    ; which it starts with and changes) and the files on the disk that match
    ; pattern (NULL for all): moving in the list puts a file's name in the
    ; field.  A name that is there already is replaced only after "replace
    ; name?".  Drive chooses another drive (drive_choose()).  Returns true
    ; with the name to save to (on drive current_drive), false when
    ; cancelled.
    sub file_save(str title, ^^ubyte name, ubyte size, str pattern, ^^Style style) -> bool {
        ubyte width = min(screen_width, 34)
        ubyte height = min(screen_height - 2, 16)
        save_dialog.title = title
        save_dialog.width = width
        save_dialog.height = height
        save_dialog.col = (screen_width - width) / 2
        save_dialog.row = (screen_height - height) / 2
        save_dialog.focus = 1
        save_controls[1].width = width - 10       ; the name
        save_controls[1].data = name
        save_controls[1].size = size
        save_controls[2].width = width - 4        ; the files
        save_controls[2].height = height - 7
        save_controls[2].data = &files_index
        save_controls[3].row = height - 3         ; the buttons
        save_controls[4].row = height - 3
        ; Drive after the others, or on the next row on a narrow screen
        save_controls[5].row = height - 3
        save_controls[5].col = 22
        if width < 34 {
            save_controls[5].row = height - 2
            save_controls[5].col = 2
        }
        bool saving = false
        dialog_follow = &&save_controls[1]
        dialog_follow_index = 1
        repeat {
            save_files(pattern)
            ubyte button = dialog_run(&&save_dialog, style)
            if button == 0
                break
            if button == 2 {
                void drive_choose(style)
                continue
            }
            if name[0] != 0 and (not file_exists(name) or ask_replace(name, style)) {
                saving = true
                break
            }
        }
        dialog_follow = NULL
        return saving
    }

    ; the files of the drive in the save dialog's list, and the drive in its
    ; title
    sub save_files(str pattern) {
        save_controls[2].size = files_read(pattern)
        save_controls[2].value = 0
        ubyte device = current_drive
        ; (no number where there are none: the Picocomputer's 0)
        files_label[6] = if device == 0 0 else ' '
        if device >= 10 {
            files_label[10] = '0' + device / 10
            files_label[11] = '0' + device % 10
        } else {
            files_label[10] = '0' + device
            files_label[11] = 0
        }
    }

    ; ---- drives ----

    ; the device numbers that drive_choose() looks at
    const ubyte DRIVE_FIRST = 8
    const ubyte DRIVE_LAST = 15
    const ubyte DRIVES = DRIVE_LAST - DRIVE_FIRST + 1

    ubyte[DRIVES * 9] drive_text            ; "drive 15" and its 0, for each
    uword[DRIVES] @nosplit drive_index
    ubyte[DRIVES] drive_number
    ListBox drive_list

    ; a list of the drives that are there (devices 8 to 15, drive_present()),
    ; and current_drive becomes the one chosen.  False for STOP, or
    ; when there is none.
    sub drive_choose(^^Style style) -> bool {
        ubyte count = 0
        ubyte selected = 0
        ^^ubyte p = &drive_text
        ubyte device
        for device in DRIVE_FIRST to DRIVE_LAST {
            if drive_present(device) {
                if device == current_drive
                    selected = count
                drive_index[count] = p
                drive_number[count] = device
                void strings.copy("drive ", p)
                p += 6
                if device >= 10 {
                    p^^ = '1'
                    p++
                }
                p^^ = '0' + device % 10
                p++
                p^^ = 0
                p++
                count++
            }
        }
        if count == 0 {
            void msg_box("Drive", "No drive found", "&Ok", style)
            return false
        }
        drive_list.items = &&drive_index
        drive_list.count = count
        drive_list.title = "Drive"
        drive_list.width = 12
        drive_list.height = count + 2
        drive_list.col = (screen_width - 12) / 2
        drive_list.row = (screen_height - drive_list.height) / 2
        ubyte chosen = list_run(&&drive_list, style, selected)
        if chosen == 255
            return false
        current_drive = drive_number[chosen]
        return true
    }
}
