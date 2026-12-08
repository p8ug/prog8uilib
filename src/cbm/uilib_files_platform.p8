; uilib files for the Commodore machines: diskio lists the files, and
; read_file() reads one with the KERNAL (the PET's diskio has no f_read).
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
        cbm.SETNAM(strings.length(name), name)
        cbm.SETLFS(READ_FILE_CHANNEL, diskio.drivenumber, 2)
        void cbm.OPEN()
        ; the PET's CHKIN does not say whether it worked: READST does
        void cbm.CHKIN(READ_FILE_CHANNEL)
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
        cbm.CLOSE(READ_FILE_CHANNEL)
        cbm.CLRCHN()
        buffer[count] = 0
        return count
    }
}
