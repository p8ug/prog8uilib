# The text store

These files are p8vi's text store, its gap buffer, copied from p8vi
(`src/`, commit `0b2f311`) and renamed for p8lib, whose rules say that a
library's files and blocks are named after it:

| p8vi                   | uilib                        | block           |
|------------------------|------------------------------|-----------------|
| `buffer.p8`            | `uilib_store.p8`             | `uilib_store`   |
| `gapbuffer.p8`         | `uilib_gapbuffer.p8`         | `uilib_store`   |
| `postype.p8`           | `uilib_postype.p8`           | `uilib_pos`     |
| `fastmem.p8`           | `uilib_fastmem.p8`           | `uilib_fastmem` |
| `<machine>/fastmem_platform.p8` | `<machine>/uilib_fastmem_platform.p8` | `uilib_fastmem` |

The code is otherwise p8vi's, except that the number of marks is
`uilib.EDIT_MARKS` (the editor's) instead of the program's
`main.BUFFER_MARKS`.  Only `f256/uilib_fastmem_platform.p8` is uilib's
own (p8vi has no F256 build).  p8vi's `docs/TEXT-STORE.md` describes
them, with p8vi's names.

They are in a directory of their own so that they can become a p8lib
library of their own later, which uilib and p8vi would both depend on.
Until then, change them in p8vi and copy them here again, with the names
above.
