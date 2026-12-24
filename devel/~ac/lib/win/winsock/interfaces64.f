\ Native IPv4 interface walker shared with acTCP. The caller may filter
\ local addresses with accept ( ip -- flag ), or pass 0 for all.
\ With details set the callback receives ( ip mask ifindex -- ).
\ The simple SPF4 callback receives ( ip -- ). Both may use the data stack.
REQUIRE [IF] lib/include/tools.f
REQUIRE { lib/ext/locals.f
GET-CURRENT CONSTANT IP4-OWNER-WL
USER-CREATE ip4-prefix-mask 4 USER-ALLOT
: IP4-PREFIX>MASK { prefix \ whole rest -- mask }
  ip4-prefix-mask 4 ERASE
  prefix 0< IF 0 -> prefix THEN
  prefix 32 > IF 32 -> prefix THEN
  prefix 8 / -> whole
  prefix 8 MOD -> rest
  whole 0 ?DO 255 ip4-prefix-mask I + C! LOOP
  rest IF 255 8 rest - LSHIFT 255 AND ip4-prefix-mask whole + C! THEN
  ip4-prefix-mask L@ 0xFFFFFFFF AND
;

: IP4-CALL { ip mask index xt accept details -- }
  accept IF ip accept EXECUTE 0= IF EXIT THEN THEN
  ip details IF mask index THEN xt EXECUTE
;
[DEFINED] WINAPI64: [IF]
  USER ip4-size
  [UNDEFINED] GetAdaptersAddresses [IF]
    5 WINAPI64: GetAdaptersAddresses IPHLPAPI.DLL
  [THEN]
  IP4-OWNER-WL SET-CURRENT
  : IP4-EACH { xt accept details \ size buffer result adapter unicast sa ip mask ifindex -- ior }
    16384 -> size
    BEGIN
      size ALLOCATE THROW -> buffer
      size ip4-size !
      ip4-size buffer 0 14 2 GetAdaptersAddresses -> result
      result 111 =
      IF
        buffer FREE THROW
        ip4-size L@ -> size
        FALSE
      ELSE TRUE THEN
    UNTIL
    result IF buffer FREE THROW result EXIT THEN
    buffer -> adapter
    BEGIN adapter WHILE
      adapter 104 + L@ 1 =
      IF
        adapter 4 + L@ -> ifindex
        adapter 24 + @ -> unicast
        BEGIN unicast WHILE
          unicast 16 + @ -> sa
          sa IF
            sa W@ 2 =
            IF
              sa 4 + L@ -> ip
              unicast 56 + C@ IP4-PREFIX>MASK -> mask
              ip mask ifindex xt accept details ['] IP4-CALL CATCH ?DUP IF
                buffer FREE DROP THROW
              THEN
            THEN
          THEN
          unicast 8 + @ -> unicast
        REPEAT
      THEN
      adapter 8 + @ -> adapter
    REPEAT
    buffer FREE THROW
    0
  ;
[ELSE]
  USER ip4-list
  NS-ON
  [DEFINED] DLFN: [IF] ALSO SO NEW: libSystem.B.dylib [ELSE] ALSO SO NEW: libc.so.6 [THEN]
  IP4-OWNER-WL SET-CURRENT
  [DEFINED] DLFN: [IF]
    : IP4-FAMILY ( sa -- family ) 1+ C@ ;
  [ELSE]
    : IP4-FAMILY ( sa -- family ) W@ ;
  [THEN]
  : IP4-EACH { xt accept details \ result head node sa mask-sa ip mask -- ior }
    0 ip4-list !
    ip4-list 1 getifaddrs -> result
    result 0< IF (errno) EXIT THEN
    ip4-list @ DUP -> head -> node
    BEGIN node WHILE
      node 16 + L@ 1 AND
      IF
        node 24 + @ -> sa
        node 32 + @ -> mask-sa
        sa 0<> mask-sa 0<> AND
        IF
          sa IP4-FAMILY 2 =
          IF
            sa 4 + L@ -> ip
            mask-sa 4 + L@ -> mask
            ip mask 0 xt accept details ['] IP4-CALL CATCH ?DUP IF
              head 1 freeifaddrs DROP THROW
            THEN
          THEN
        THEN
      THEN
      node @ -> node
    REPEAT
    head 1 freeifaddrs DROP
    0
  ;
  PREVIOUS
[THEN]
IP4-OWNER-WL SET-CURRENT
