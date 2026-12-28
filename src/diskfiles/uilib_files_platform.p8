; uilib files for the machines whose diskio is the system's own calls,
; not a Commodore drive's channels: the Picocomputer 6502 and the F256
; (p8lib.toml puts src/diskfiles behind their own directories).  The
; files of the current directory; a name is a path of the machine
; ("notes.txt", "MSC0:/src/game.p8" on the Picocomputer, "dir/notes.txt"
; on the F256's SD card).  There are no Commodore drive numbers, so
; drive_choose() finds none.  (diskio.lf_start_list("") lists the
; current directory on both: on the Picocomputer its argument is a
; directory, on the F256 a pattern.)
%import diskio
%import conv

uilib {
%option merge
    ; fills buffer with the names of the files (not the directories) of
    ; the current directory that match pattern (NULL for all: "*.p8", with
    ; * and ?), each with a 0 after it, and returns how many there are
    sub list_files(str pattern, uword buffer, uword size) -> ubyte {
        ubyte count = 0
        uword used = 0
        if diskio.lf_start_list("") {
            while count < 255 and diskio.lf_next_entry() {
                if not diskio.list_is_dir and (pattern == NULL or strings.pattern_match(&diskio.list_filename, pattern)) {
                    ubyte length = strings.length(&diskio.list_filename) + 1
                    if used + length > size
                        break
                    void strings.copy(&diskio.list_filename, buffer + used)
                    used += length
                    count++
                }
            }
            diskio.lf_end_list()
        }
        return count
    }

    ; the same into extended memory (an extended memory build), as the
    ; Commodores have it
    sub list_files_far(str pattern, long region, uword size, ubyte most) -> ubyte {
        ubyte count = 0
        uword offset = (most as uword) * 2
        uword limit = offset + size
        if diskio.lf_start_list("") {
            while count < most and diskio.lf_next_entry() {
                if not diskio.list_is_dir and (pattern == NULL or strings.pattern_match(&diskio.list_filename, pattern)) {
                    ubyte length = strings.length(&diskio.list_filename) + 1
                    if offset + length > limit
                        break
                    xmem.stash(&diskio.list_filename, region + offset, length)
                    xmem.stash(&offset, region + (count as uword) * 2, 2)
                    offset += length
                    count++
                }
            }
            diskio.lf_end_list()
        }
        return count
    }

    ; is there a file of this name?
    alias file_exists = diskio.exists
    ; the drive that files are read from and written to: none here (the
    ; F256's diskio.drivenumber stays 0, the SD card)
    ubyte current_drive = 0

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

    sub read_file_open(str name) {
        read_file_status = READ_MORE
        if not diskio.f_open(name)
            read_file_status = READ_ERROR
    }

    ; reads up to count bytes of the open file into bytes; returns how many
    sub read_file_bytes(^^ubyte bytes, uword count) -> uword {
        if read_file_status != READ_MORE
            return 0
        uword n = diskio.f_read(bytes, count)
        if diskio.status_code() != 0
            read_file_status = READ_ERROR
        else if n < count or diskio.f_eof()
            read_file_status = READ_END
        return n
    }

    sub read_file_close() {
        diskio.f_close()
    }

    ; reads a file into a text buffer (in main or in extended memory), as
    ; much of it as fits.  False if the file could not be read; the buffer
    ; is empty then.
    sub read_file_text(str name, ^^TextBuffer tb) -> bool {
        textbuf_clear(tb)
        read_file_open(name)
        ubyte[64] piece
        while read_file_status == READ_MORE {
            uword n = read_file_bytes(&piece, len(piece))
            if n != 0 and not textbuf_append(tb, &piece, lsb(n))
                break               ; full: the rest is left out
        }
        read_file_close()
        if read_file_status == READ_ERROR {
            textbuf_clear(tb)       ; such as a file that is not there
            return false
        }
        return true
    }

    ; writes a text buffer (in main or in extended memory) to a file of
    ; that name, which it replaces.  False if it could not be written.
    sub write_file_text(str name, ^^TextBuffer tb) -> bool {
        write_file_open(name)
        if write_ok {
            text_use(tb)
            uword pos = 0
            ubyte[64] piece
            while pos < tb.length and write_ok {
                ubyte n = 0
                while n < len(piece) and pos < tb.length {
                    piece[n] = text_byte(pos)
                    n++
                    pos++
                }
                write_file_bytes(&piece, n)
            }
        }
        return write_file_close()
    }

    ; writing a file a piece at a time: write_file_open(name) (it replaces
    ; a file of that name) or write_file_append(name) (it adds to one, or
    ; makes it), write_file_bytes() for each piece, then write_file_close(),
    ; which says whether all of it was written.  write_ok says whether it
    ; is going well.  Between two pieces the program may do other things.
    bool write_ok
    sub write_file_open(str name) {
        write_ok = diskio.f_open_w(name)
        if not write_ok
            keep_error()
    }

    ; as write_file_open(), but at the end of the file (the platform's
    ; open_append(): not on the F256, whose kernel does not append yet)
    sub write_file_append(str name) {
        write_ok = open_append(name)
        if not write_ok
            keep_error()
    }

    ; whether the file is going well: each piece says so here
    sub write_file_check() -> bool {
        return write_ok
    }

    sub write_file_bytes(^^ubyte bytes, uword count) {
        if write_ok and count != 0 {
            write_ok = diskio.f_write(bytes, count)
            if not write_ok
                keep_error()
        }
    }

    sub write_file_close() -> bool {
        diskio.f_close_w()
        if write_ok and diskio.status_code() != 0 {
            write_ok = false
            keep_error()
        }
        return write_ok
    }

    ; what went wrong in the last write that failed
    str file_message = "?" * 24
    sub keep_error() {
        void strings.copy(diskio.status(), file_message)
    }

    sub file_error() -> str {
        return file_message
    }
}
