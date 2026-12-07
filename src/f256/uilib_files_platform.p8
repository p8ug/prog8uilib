; uilib file picker for the F256.  Its diskio has no directory listing yet
; (and in p8c 14 does not compile), so the list is empty.
uilib {
%option merge
    ; fills buffer with the names of the files that match pattern (NULL for
    ; all), each with a 0 after it, and returns how many there are
    sub list_files(str pattern, uword buffer, uword size) -> ubyte {
        @(buffer) = 0
        return 0
    }
}
