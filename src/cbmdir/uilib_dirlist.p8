; uilib: the file picker's directory listing into extended memory, for
; the Commodore machines whose diskio reads a directory an entry at a time
; (lf_start_list()): every one but the PET, which has its own module of
; this name (src/pet32/), without it.  p8lib.toml puts src/cbmdir behind
; src/cbm for them.
%import diskio

uilib {
%option merge
    ; the names of the files that match pattern (NULL for all) into
    ; extended memory, at region (the file picker's, in an extended memory
    ; build): a word for each of up to most names, their place in the
    ; region, and after them the names, each with its 0, in size bytes.
    ; Returns how many there are.
    sub list_files_far(str pattern, long region, uword size, ubyte most) -> ubyte {
        ubyte count = 0
        uword offset = (most as uword) * 2
        uword limit = offset + size
        if diskio.lf_start_list(pattern) {
            while count < most and diskio.lf_next_entry() {
                if diskio.list_filetype != "dir" {
                    ubyte length = strings.length(diskio.list_filename) + 1
                    if offset + length > limit
                        break
                    xmem.stash(diskio.list_filename, region + offset, length)
                    xmem.stash(&offset, region + (count as uword) * 2, 2)
                    offset += length
                    count++
                }
            }
            diskio.lf_end_list()
        }
        return count
    }
}
