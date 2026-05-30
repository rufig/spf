\ 23.Dec.2006 Sat 16:08
\ This module provides three additional fields in the wordlist structure
\ that are accessed via the following words in the `WidExtraSupport` vocabulary:
\   WID-CACHEA ( wid -- a-addr[+ x.cache-id] )
\   WID-STORAGEA ( wid -- a-addr[+ x.storage-id] )
\   WID-OBJA ( wid -- a-addr[+ x.obj-id] ) \ it's used by methods in the wordlist in the CLASS slot.

S" devel/~pinka/spf/wid-extra2.f" INCLUDED
