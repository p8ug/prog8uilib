; uilib files for the Commodore machines: diskio lists the files, and
; read_file() and read_file_text() read one with the KERNAL (the PET's
; diskio has no f_read).
%import diskio

uilib {
%option merge
    ; fills buffer with the names of the files that match pattern (NULL for
    ; all), each with a 0 after it, and returns how many there are
    alias list_files = diskio.list_filenames

    const ubyte READ_FILE_CHANNEL = 12
    const ubyte WRITE_FILE_CHANNEL = 13

    ; is there a file of this name on the disk?
    alias file_exists = diskio.exists

    ; reads a file into buffer, at most size-1 bytes, with a 0 after them.
    ; Returns the number of bytes read; 0 if the file could not be read.
    sub read_file(str name, ^^ubyte buffer, uword size) -> uword {
        uword count = 0
        buffer[0] = 0
        if size < 2
            return 0
        read_file_open(name)
        while count < size - 1 {
            ubyte ch = cbm.CHRIN()
            ubyte status = cbm.READST()
            if status & $bf != 0 {
                ; an error, such as a file that is not there
                count = 0
                break
            }
            buffer[count] = ch
            count++
            if status & $40 != 0
                break           ; that was the last byte
        }
        read_file_close()
        buffer[count] = 0
        return count
    }

    ; reads a file into a text buffer (in main or in extended memory), as
    ; much of it as fits.  False if the file could not be read; the buffer
    ; is empty then.  (A byte at a time: the drive is far slower than that.)
    sub read_file_text(str name, ^^TextBuffer tb) -> bool {
        textbuf_clear(tb)
        read_file_open(name)
        bool ok = true
        ubyte[1] ch
        repeat {
            ch[0] = cbm.CHRIN()
            ubyte status = cbm.READST()
            if status & $bf != 0 {
                ok = false          ; an error, such as a file that is not there
                textbuf_clear(tb)
                break
            }
            if not textbuf_append(tb, &ch, 1)
                break               ; full: the rest is left out
            if status & $40 != 0
                break               ; that was the last byte
        }
        read_file_close()
        return ok
    }

    str file_command = "?" * 24

    ; writes a text buffer (in main or in extended memory) to a sequential
    ; file of that name, which it replaces.  False if it could not be
    ; written (no drive, a full or protected disk ...).
    sub write_file_text(str name, ^^TextBuffer tb) -> bool {
        ; scratch the old one: "s0:name" on the command channel
        void strings.copy("s0:", file_command)
        void strings.append(file_command, name)
        cbm.SETNAM(strings.length(file_command), file_command)
        cbm.SETLFS(15, diskio.drivenumber, 15)
        void cbm.OPEN()
        cbm.CLOSE(15)

        void strings.copy(name, file_command)
        void strings.append(file_command, ",s,w")
        cbm.SETNAM(strings.length(file_command), file_command)
        cbm.SETLFS(WRITE_FILE_CHANNEL, diskio.drivenumber, 2)
        void cbm.OPEN()
        void cbm.CHKOUT(WRITE_FILE_CHANNEL)
        bool ok = cbm.READST() == 0
        if ok {
            text_use(tb)
            uword pos = 0
            while pos < tb.length {
                cbm.CHROUT(text_byte(pos))
                pos++
            }
            ok = cbm.READST() == 0
        }
        cbm.CLRCHN()
        cbm.CLOSE(WRITE_FILE_CHANNEL)
        ; the drive says whether it went well: "00, ok"
        return ok and diskio.status_code() == 0
    }

    sub read_file_open(str name) {
        cbm.SETNAM(strings.length(name), name)
        cbm.SETLFS(READ_FILE_CHANNEL, diskio.drivenumber, 2)
        void cbm.OPEN()
        ; the PET's CHKIN does not say whether it worked: READST does
        void cbm.CHKIN(READ_FILE_CHANNEL)
    }

    sub read_file_close() {
        cbm.CLOSE(READ_FILE_CHANNEL)
        cbm.CLRCHN()
    }
}
