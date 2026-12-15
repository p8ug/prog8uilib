; uilib files for the F256.  Its diskio has no directory listing yet
; (and in p8c 14 does not compile), so the list is empty and no file can
; be read.
uilib {
%option merge
    ; fills buffer with the names of the files that match pattern (NULL for
    ; all), each with a 0 after it, and returns how many there are
    sub list_files(str pattern, uword buffer, uword size) -> ubyte {
        @(buffer) = 0
        return 0
    }

    ; the same into extended memory (an extended memory build): none
    sub list_files_far(str pattern, long region, uword size, ubyte most) -> ubyte {
        return 0
    }

    ; reads a file into buffer, at most size-1 bytes, with a 0 after them.
    ; Returns the number of bytes read; 0 if the file could not be read.
    sub read_file(str name, ^^ubyte buffer, uword size) -> uword {
        buffer[0] = 0
        return 0
    }

    ; the drive that files are read from and written to
    ubyte current_drive = 0

    ; no files yet: none is there, and none can be written
    sub file_exists(str name) -> bool {
        return false
    }
    sub write_file_text(str name, ^^TextBuffer tb) -> bool {
        return false
    }

    ; reading and writing a piece at a time: no file opens yet
    const ubyte READ_MORE = 0
    const ubyte READ_END = 1
    const ubyte READ_ERROR = 2
    const ubyte read_file_status = READ_ERROR
    sub read_file_open(str name) {
    }
    sub read_file_bytes(^^ubyte bytes, uword count) -> uword {
        return 0
    }
    sub read_file_close() {
    }
    sub write_file_open(str name) {
    }
    sub write_file_bytes(^^ubyte bytes, uword count) {
    }
    sub write_file_close() -> bool {
        return false
    }
    sub file_error() -> str {
        return "no disk writing yet"
    }

    ; reads a file into a text buffer: not yet, the buffer stays empty
    sub read_file_text(str name, ^^TextBuffer tb) -> bool {
        textbuf_clear(tb)
        return false
    }
}
