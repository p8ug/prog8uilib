; uilib files for the Commodore machines: diskio lists the files, and
; read_file() and read_file_text() read one with the KERNAL (the PET's
; diskio has no f_read).
%import diskio
%import conv
%import uilib_dirlist

uilib {
%option merge
    ; fills buffer with the names of the files that match pattern (NULL for
    ; all), each with a 0 after it, and returns how many there are
    alias list_files = diskio.list_filenames


    const ubyte READ_FILE_CHANNEL = 12
    const ubyte WRITE_FILE_CHANNEL = 13

    ; is there a file of this name on the disk?
    alias file_exists = diskio.exists
    ; the drive that files are read from and written to
    alias current_drive = diskio.drivenumber

    ; reads a file into buffer, at most size-1 bytes, with a 0 after them.
    ; Returns the number of bytes read; 0 if the file could not be read.
    sub read_file(str name, ^^ubyte buffer, uword size) -> uword {
        buffer[0] = 0
        if size < 2
            return 0
        read_file_open(name)
        uword count = read_file_bytes(buffer, size - 1)
        read_file_close()
        if read_file_status == READ_ERROR
            count = 0
        buffer[count] = 0
        return count
    }

    ; reading a file a piece at a time: read_file_open(name), then
    ; read_file_bytes() until read_file_status is not READ_MORE, then
    ; read_file_close()
    const ubyte READ_MORE = 0       ; there is more to read
    const ubyte READ_END = 1        ; the file's last byte was read
    const ubyte READ_ERROR = 2      ; it could not be read (not there ...)
    ubyte read_file_status
    ; read_file_open() opened the file and made it the input
    bool read_file_opened
    const ubyte READ_STATUS_CHANNEL = 14

    ; reads up to count bytes of the open file into bytes; returns how many
    ; (0 and READ_ERROR when it could not be opened)
    sub read_file_bytes(^^ubyte bytes, uword count) -> uword {
        uword n = 0
        if not read_file_opened {
            read_file_status = READ_ERROR
            return 0
        }
        read_file_status = READ_MORE
        while n < count {
            ubyte ch = cbm.CHRIN()
            ubyte status = cbm.READST()
            if status & $bf != 0 {
                read_file_status = READ_ERROR
                break
            }
            bytes[n] = ch
            n++
            if status & $40 != 0 {
                read_file_status = READ_END
                break
            }
        }
        return n
    }

    ; reads a file into a text buffer (in main or in extended memory), as
    ; much of it as fits.  False if the file could not be read; the buffer
    ; is empty then.  (A byte at a time: the drive is far slower than that.)
    sub read_file_text(str name, ^^TextBuffer tb) -> bool {
        textbuf_clear(tb)
        read_file_open(name)
        ubyte[1] ch
        repeat {
            if read_file_bytes(&ch, 1) == 0 or not textbuf_append(tb, &ch, 1)
                break               ; an error, or full: the rest is left out
            if read_file_status != READ_MORE
                break
        }
        read_file_close()
        if read_file_status == READ_ERROR {
            textbuf_clear(tb)       ; such as a file that is not there
            return false
        }
        return true
    }

    str file_command = "?" * 24

    ; writes a text buffer (in main or in extended memory) to a sequential
    ; file of that name, which it replaces.  False if it could not be
    ; written (no drive, a full or protected disk ...).
    sub write_file_text(str name, ^^TextBuffer tb) -> bool {
        write_file_open(name)
        if write_ok {
            text_use(tb)
            uword pos = 0
            while pos < tb.length {
                cbm.CHROUT(text_byte(pos))
                pos++
            }
            write_ok = cbm.READST() == 0
        }
        return write_file_close()
    }

    ; writing a file a piece at a time: write_file_open(name) (it replaces
    ; a file of that name), write_file_bytes() for each piece, then
    ; write_file_close(), which says whether all of it was written.  Nothing
    ; else may be printed in between: the output goes to the file.
    bool write_ok
    sub write_file_open(str name) {
        ; scratch the old one: "s:name" on the command channel, as diskio's
        ; delete() has it (nk found "s0:" losing another file on an X16).
        ; The DOS's commands are PETSCII, in an ISO program too (the name
        ; is as given)
        void strings.copy(petscii:"s:", file_command)
        void strings.append(file_command, name)
        cbm.SETNAM(strings.length(file_command), file_command)
        cbm.SETLFS(15, diskio.drivenumber, 15)
        void cbm.OPEN()
        cbm.CLOSE(15)

        void strings.copy(name, file_command)
        void strings.append(file_command, petscii:",s,w")
        cbm.SETNAM(strings.length(file_command), file_command)
        cbm.SETLFS(WRITE_FILE_CHANNEL, diskio.drivenumber, 2)
        void cbm.OPEN()
        void cbm.CHKOUT(WRITE_FILE_CHANNEL)
        write_ok = cbm.READST() == 0
    }

    sub write_file_bytes(^^ubyte bytes, uword count) {
        if not write_ok
            return
        while count != 0 {
            cbm.CHROUT(bytes^^)
            bytes++
            count--
        }
        write_ok = cbm.READST() == 0
    }

    sub write_file_close() -> bool {
        ubyte st = cbm.READST()
        cbm.CLRCHN()
        cbm.CLOSE(WRITE_FILE_CHANNEL)
        ; the drive says whether it went well: "00, ok"
        ubyte code = diskio.status_code()
        if write_ok and code == 0
            return true
        ; keep what went wrong for file_error(): the drive's message and the
        ; KERNAL's status byte
        void strings.copy(diskio.status(), file_message)
        if not write_ok {
            void strings.append(file_message, " st $")
            void strings.append(file_message, conv.str_ubhex(st))
        }
        return false
    }

    ; what went wrong in the last write that failed
    str file_message = "?" * 48
    sub file_error() -> str {
        return file_message
    }

    ; opens a file for read_file_bytes().  The drive is asked whether it
    ; opened (its status: 0) before it is made the input: told to send a
    ; file that is not there, a 1541 sometimes never answers, and the
    ; KERNAL waits for it for ever (TKSA; 1 start in 20 in VICE, with true
    ; drive emulation).  The PET's CHKIN does not say whether it worked:
    ; READST does, in read_file_bytes().
    sub read_file_open(str name) {
        read_file_opened = false
        ; (closing the command channel closes all of the drive's files, so
        ; it stays open as long as the file)
        cbm.SETNAM(0, name)
        cbm.SETLFS(READ_STATUS_CHANNEL, diskio.drivenumber, 15)
        void cbm.OPEN()
        cbm.SETNAM(strings.length(name), name)
        cbm.SETLFS(READ_FILE_CHANNEL, diskio.drivenumber, 2)
        void cbm.OPEN()
        if_cs
            return
        ; the status, from the channel opened before the file
        void cbm.CHKIN(READ_STATUS_CHANNEL)
        bool found = cbm.CHRIN() == '0'
        if cbm.CHRIN() != '0'
            found = false
        while cbm.READST() == 0
            void cbm.CHRIN()
        cbm.CLRCHN()
        if not found
            return
        void cbm.CHKIN(READ_FILE_CHANNEL)
        read_file_opened = true
    }

    sub read_file_close() {
        cbm.CLOSE(READ_FILE_CHANNEL)
        cbm.CLOSE(READ_STATUS_CHANNEL)
        cbm.CLRCHN()
        read_file_opened = false
    }
}
