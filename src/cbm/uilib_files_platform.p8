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
