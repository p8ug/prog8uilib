# The text store

These files are p8vi's text store, its gap buffer and its page store,
copied from p8vi (`src/`, commit `0b2f311`; the same up to `fc17bf0`,
which added the highlighting hook to p8vi's editor, not to the store) and
renamed for p8lib, whose rules say that a library's files and blocks are
named after it:

| p8vi                   | uilib                        | block           |
|------------------------|------------------------------|-----------------|
| `buffer.p8`            | `uilib_store.p8`             | `uilib_store`   |
| `gapbuffer.p8`         | `uilib_gapbuffer.p8`         | `uilib_store`   |
| `pagestore.p8`         | `uilib_pagestore.p8`         | `uilib_store`   |
| `c64xmem/pagemem_platform.p8` | `uilib_pagemem.p8`    | `uilib_pagemem` |
| `postype.p8`           | `uilib_postype.p8`           | `uilib_pos`     |
| `fastmem.p8`           | `uilib_fastmem.p8`           | `uilib_fastmem` |
| `charset.p8`           | `uilib_charset.p8`           | `uilib_charset` |
| `<machine>/fastmem_platform.p8` | `<machine>/uilib_fastmem_platform.p8` | `uilib_fastmem` |

The code is otherwise p8vi's, except:

- the number of marks is `uilib.EDIT_MARKS` (the editor's) instead of
  the program's `main.BUFFER_MARKS`;
- `uilib_charset.p8` (p8vi's `charset.p8`, which the editor's file
  reading and writing use: line ends and the character set) has p8vi's
  plain pair table only, not its font build's, and with
  `uilib_features.CHARSET_OSCII` no pairs (the letters only); its pairs
  are C64 OS's keys for `` _ ` { | } ~ `` ($a4 $c0 $db $a9 $dd $de, as
  uilib's terminal types them), where p8vi's has `_ | ~` only, with `|`
  on $dd: copying p8vi's again keeps uilib's table;
- `uilib_store.usable` (in `uilib_store.p8`): the page store sets it to
  false, and returns from `init()`, when it gets no pages;
- `uilib_pagemem.p8`, which is p8vi's xmem test build's, works on any
  machine with p8c's `xmem` (portable, so not in a machine's directory).
  Its region's name (`region_name`) and size (`pages_wanted`, at most
  `MAX_PAGES`, 80 instead of 255) are settings, it sets `xmem` up only
  when the program has not (`uilib.init()` does in an extended memory
  build: again would drop its regions), it returns 0 pages instead of
  ending the program, and it recovers no texts (`persistent` false).
  Page 0 is at `xpages.aligned()` behind the headers, so that on the X16
  (`xmem.MAPPED`) no page lies across two banks wherever the region
  starts; the region is one page larger there for it.

Only `f256/uilib_fastmem_platform.p8` and `uilib_editstore.p8` (which store
`uilib_edit` imports: the gap buffer here) are uilib's own.  p8vi's
`docs/TEXT-STORE.md` describes the rest, with p8vi's names.

They are in a directory of their own so that they can become a p8lib
library of their own later, which uilib and p8vi would both depend on.
Until then, change them in p8vi and copy them here again, with the names
and changes above.
