; uilib on the PET: its diskio has no lf_start_list(), and the PET no
; extended memory, so the file picker never lists into it (src/cbmdir/
; has the other Commodore machines' module of this name).
uilib {
%option merge
    ; the file picker's names into extended memory: none
    sub list_files_far(str pattern, long region, uword size, ubyte most) -> ubyte {
        return 0
    }
}
