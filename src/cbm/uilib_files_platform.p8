; uilib file picker for the Commodore machines: diskio lists the files.
%import diskio

uilib {
%option merge
    ; fills buffer with the names of the files that match pattern (NULL for
    ; all), each with a 0 after it, and returns how many there are
    alias list_files = diskio.list_filenames
}
