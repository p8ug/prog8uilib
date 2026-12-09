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

    ; reads a file into buffer, at most size-1 bytes, with a 0 after them.
    ; Returns the number of bytes read; 0 if the file could not be read.
    sub read_file(str name, ^^ubyte buffer, uword size) -> uword {
        buffer[0] = 0
        return 0
    }

    ; no files yet: none is there, and none can be written
    sub file_exists(str name) -> bool {
        return false
    }
    sub write_file_text(str name, ^^TextBuffer tb) -> bool {
        return false
    }

    ; reads a file into a text buffer: not yet, the buffer stays empty
    sub read_file_text(str name, ^^TextBuffer tb) -> bool {
        textbuf_clear(tb)
        return false
    }
}
