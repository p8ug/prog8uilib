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

    ; reads up to count bytes of the open file into bytes; returns how many
    ; (0 and READ_ERROR when it could not be opened)
    sub read_file_bytes(^^ubyte bytes, uword count) -> uword {
        uword n = 0
        if not read_file_opened {
            read_file_status = READ_ERROR
            return 0
        }
        read_file_status = READ_MORE
        void cbm.CHKIN(READ_FILE_CHANNEL)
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
        cbm.CLRCHN()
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
            void cbm.CHKOUT(WRITE_FILE_CHANNEL)
            while pos < tb.length {
                cbm.CHROUT(text_byte(pos))
                pos++
            }
            write_st = cbm.READST()
            cbm.CLRCHN()
            write_ok = write_st == 0
        }
        return write_file_close()
    }

    ; writing a file a piece at a time: write_file_open(name) (it replaces
    ; a file of that name) or write_file_append(name) (it adds to one, or
    ; makes it), write_file_bytes() for each piece, then write_file_close(),
    ; which says whether all of it was written.  write_ok says whether it
    ; is going well: false when the file could not be opened, or after an
    ; error.  Between two pieces the program may do other things: draw,
    ; read keys, read or write another file (each piece is sent to the
    ; drive on its own, CHKOUT and CLRCHN), and write_file_check() asks the
    ; drive whether all is well (a full disk).
    bool write_ok
    sub write_file_open(str name) {
        file_status_open()
        ; scratch the old one: "s:name" on the command channel, as diskio's
        ; delete() has it (nk found "s0:" losing another file on an X16).
        ; The DOS's commands are PETSCII, in an ISO program too (the name
        ; is as given).  (On the channel that stays open: closing one
        ; closes the drive's other files.)
        void strings.copy(petscii:"s:", file_command)
        void strings.append(file_command, name)
        file_status_command(file_command)
        void file_status_read()
        write_ok = write_open_mode(name, petscii:",s,w") == 0
        if not write_ok
            file_keep_status()
    }

    ; as write_file_open(), but at the end of the file; it is made when
    ; there is none
    sub write_file_append(str name) {
        file_status_open()
        ubyte code = write_open_mode(name, petscii:",s,a")
        if code == 62 {
            ; (62: file not found)
            cbm.CLOSE(WRITE_FILE_CHANNEL)
            code = write_open_mode(name, petscii:",s,w")
        }
        write_ok = code == 0
        if not write_ok
            file_keep_status()
    }

    ; opens the file with ",s,w" or ",s,a"; the drive's status
    sub write_open_mode(str name, str mode) -> ubyte {
        void strings.copy(name, file_command)
        void strings.append(file_command, mode)
        cbm.SETNAM(strings.length(file_command), file_command)
        cbm.SETLFS(WRITE_FILE_CHANNEL, diskio.drivenumber, 3)     ; (2 is reading's)
        void cbm.OPEN()
        if_cs
            return 255
        return file_status_read()
    }

    sub write_file_bytes(^^ubyte bytes, uword count) {
        if not write_ok or count == 0
            return
        void cbm.CHKOUT(WRITE_FILE_CHANNEL)
        while count != 0 {
            cbm.CHROUT(bytes^^)
            bytes++
            count--
        }
        write_st = cbm.READST()
        cbm.CLRCHN()
        write_ok = write_st == 0
        if not write_ok {
            void file_status_read()
            file_keep_status()
        }
    }
    ubyte write_st      ; the KERNAL's status after the last piece

    ; asks the drive whether the file is going well (a full disk is not in
    ; the KERNAL's status); false if not, and write_ok is false
    sub write_file_check() -> bool {
        if write_ok and file_status_read() != 0 {
            write_ok = false
            file_keep_status()
        }
        return write_ok
    }

    sub write_file_close() -> bool {
        cbm.CLOSE(WRITE_FILE_CHANNEL)
        ; the drive says whether it went well: "00, ok"
        ubyte code = file_status_read()
        file_status_close()
        if write_ok and code == 0
            return true
        ; what went wrong, for file_error(): the drive's message when it
        ; went wrong and the KERNAL's status byte
        if write_ok
            file_keep_status()
        else if write_st != 0 {
            void strings.append(file_message, " st $")
            void strings.append(file_message, conv.str_ubhex(write_st))
        }
        write_ok = false
        return false
    }

    ; the drive's command channel, open as long as a file is (closing it
    ; closes all of the drive's files): read and write share it
    const ubyte FILE_STATUS_CHANNEL = 14
    ubyte file_status_users = 0
    sub file_status_open() {
        if file_status_users == 0 {
            cbm.SETNAM(0, file_command)
            cbm.SETLFS(FILE_STATUS_CHANNEL, diskio.drivenumber, 15)
            void cbm.OPEN()
        }
        file_status_users++
    }

    sub file_status_close() {
        if file_status_users != 0 {
            file_status_users--
            if file_status_users == 0
                cbm.CLOSE(FILE_STATUS_CHANNEL)
        }
    }

    ; sends a command to the drive
    sub file_status_command(str command) {
        void cbm.CHKOUT(FILE_STATUS_CHANNEL)
        ubyte i = 0
        while command[i] != 0 {
            cbm.CHROUT(command[i])
            i++
        }
        cbm.CLRCHN()
    }

    ; the drive's status ("00, ok,00,00"), into file_status_text; its
    ; number, 255 when there is no answer (no drive)
    str file_status_text = "?" * 40
    sub file_status_read() -> ubyte {
        ubyte n = 0
        ; to its very end (EOI), not to the Return: an X16's Calypso has a 0
        ; after that, which would be the next status's first byte
        bool ended = false
        void cbm.CHKIN(FILE_STATUS_CHANNEL)
        if_cc {
            repeat {
                ubyte ch = cbm.CHRIN()
                ubyte status = cbm.READST()
                if status & $bf != 0
                    break
                if ch == $0d
                    ended = true
                if not ended and n < len(file_status_text) - 1 {
                    file_status_text[n] = ch
                    n++
                }
                if status != 0
                    break
            }
        }
        file_status_text[n] = 0
        cbm.CLRCHN()
        if n < 2 or file_status_text[0] < '0' or file_status_text[0] > '9'
            return 255
        return (file_status_text[0] - '0') * 10 + file_status_text[1] - '0'
    }

    ; the drive's last status, for file_error()
    sub file_keep_status() {
        if file_status_text[0] == 0
            void strings.copy("no drive", file_message)
        else
            void strings.copy(file_status_text, file_message)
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
        file_status_open()
        cbm.SETNAM(strings.length(name), name)
        cbm.SETLFS(READ_FILE_CHANNEL, diskio.drivenumber, 2)
        void cbm.OPEN()
        if_cs
            return
        ; the status, from the channel opened before the file
        if file_status_read() != 0
            return
        read_file_opened = true
    }

    sub read_file_close() {
        cbm.CLOSE(READ_FILE_CHANNEL)
        file_status_close()
        read_file_opened = false
    }
}
