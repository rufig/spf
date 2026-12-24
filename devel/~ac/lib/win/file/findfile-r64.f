REQUIRE FIND-FILES ~ac/lib/win/file/FINDFILE.F
\ Metadata is copied before invoking user code. No links or special files
\ are followed by FIND-FILES-R. A callback may start another enumeration.
USER-CREATE ff64-stat 256 USER-ALLOT
: FF64-SIZE { size data -- }
  size 32 RSHIFT data nFileSizeHigh !
  size 4294967295 AND data nFileSizeLow !
;
[DEFINED] WINAPI64: [IF]
  [UNDEFINED] GetFileAttributesExW [IF] 3 WINAPI64: GetFileAttributesExW KERNEL32.DLL [THEN]
  : FF64-KIND { path \ wide attr ok -- kind }
    path STR@ FF64-WIDE -> wide
    ff64-stat 0 wide GetFileAttributesExW -> ok wide FREE THROW
    ok 0= IF 0 EXIT THEN
    ff64-stat L@ -> attr attr 1024 AND IF 0 EXIT THEN
    attr FILE_ATTRIBUTE_DIRECTORY AND IF 2 ELSE 1 THEN
  ;
  : FF64-META { data -- }
    ff64-stat L@ data dwFileAttributes !
    ff64-stat 4 + @ data ftCreationTime !
    ff64-stat 12 + @ data ftLastAccessTime !
    ff64-stat 20 + @ data ftLastWriteTime !
    ff64-stat 28 + L@ data nFileSizeHigh !
    ff64-stat 32 + L@ data nFileSizeLow !
  ;
[ELSE]
  : FF64-TICKS ( t -- ticks )
    DUP @ 11644473600 + 10000000 * SWAP 8 + L@ 100 / +
  ;
  NS-ON
  [DEFINED] DLFN: [IF] ALSO SO NEW: libSystem.B.dylib [ELSE]
    [DEFINED] ?BIONIC [IF] ALSO SO NEW: libc.so [ELSE] ALSO SO NEW: libc.so.6 [THEN]
  [THEN]
  : FF64-KIND ( path -- kind )
    STR@ DROP
    [DEFINED] DLFN: [IF]
      ff64-stat SWAP 2 lstat IF 0 EXIT THEN ff64-stat 4 + W@
    [ELSE]
      \ AT_SYMLINK_NOFOLLOW, STATX_BASIC_STATS | STATX_BTIME.
      >R ff64-stat 4095 256 R> -100 5 statx IF 0 EXIT THEN ff64-stat 28 + W@
    [THEN]
    61440 AND DUP 32768 = IF DROP 1 EXIT THEN 16384 = IF 2 ELSE 0 THEN
  ;
  PREVIOUS
  : FF64-META { data -- }
    [DEFINED] DLFN: [IF]
      ff64-stat 96 + @ data FF64-SIZE
      ff64-stat 80 + FF64-TICKS data ftCreationTime !
      ff64-stat 32 + FF64-TICKS data ftLastAccessTime !
      ff64-stat 48 + FF64-TICKS data ftLastWriteTime !
    [ELSE]
      ff64-stat 40 + @ data FF64-SIZE
      ff64-stat L@ 2048 AND IF ff64-stat 80 + FF64-TICKS data ftCreationTime ! THEN
      ff64-stat 64 + FF64-TICKS data ftLastAccessTime !
      ff64-stat 112 + FF64-TICKS data ftLastWriteTime !
    [THEN]
  ;
[THEN]

USER FIND-FILES-RL
USER FIND-FILES-DEPTH
USER FIND-FILES-U
USER FIND-FILES-USE-RET
USER ff64-dirs
USER ff64-find-base
USER ff64-find-xt
VECT FF64-FIND-CHILDREN
: FF64-FIND-VISIT { path data dir \ rc -- }
  ff64-dirs @ IF
    dir 0= IF EXIT THEN path STR@ data ff64-find-xt @ EXECUTE
  ELSE path STR@ data dir ff64-find-xt @ EXECUTE THEN
  dir 0= IF EXIT THEN
  FIND-FILES-RL @ 1+ FIND-FILES-DEPTH @ DUP 0= IF 2DROP ELSE < 0= IF EXIT THEN THEN
  1 FIND-FILES-RL +!
  path ff64-find-xt @ ['] FF64-FIND-CHILDREN CATCH -> rc
  -1 FIND-FILES-RL +! rc THROW
  FIND-FILES-USE-RET @ ff64-dirs @ 0= AND IF path STR@ 0 TRUE ff64-find-xt @ EXECUTE THEN
;
: FF64-FIND-ENTRY { a u \ path kind data rc -- }
  u 1024 < 0= IF -18 THROW THEN
  ff64-find-base @ STR@ >STR -> path
  path STR@ + 1- C@ 47 <> IF S" /" path STR+ THEN a u path STR+
  path FF64-KIND -> kind
  kind 1 < IF path STRFREE EXIT THEN
  /WIN32_FIND_DATA ALLOCATE -> rc -> data rc IF path STRFREE rc THROW THEN
  data /WIN32_FIND_DATA ERASE
  kind 2 = IF FILE_ATTRIBUTE_DIRECTORY data dwFileAttributes ! THEN
  data FF64-META
  a data cFileName u MOVE 0 data cFileName u + C!
  path data kind 2 = ['] FF64-FIND-VISIT CATCH -> rc
  data FREE DROP path STRFREE rc THROW
;
: FF64-FIND-LEVEL { path mask len xt \ parent saved rc -- }
  ff64-find-base @ -> parent ff64-find-xt @ -> saved
  path ff64-find-base ! xt ff64-find-xt !
  path mask len ['] FF64-FIND-ENTRY ['] FF64-FIND-DIR CATCH -> rc
  parent ff64-find-base ! saved ff64-find-xt ! rc THROW
;
:NONAME ( path xt -- ) >R S" *.*" R> FF64-FIND-LEVEL ; TO FF64-FIND-CHILDREN
: FF64-WALK { a u xt \ path mask len rc -- }
  FIND-FILES-RL @ 0= IF u FIND-FILES-U ! THEN
  a u S" *" SEARCH NIP NIP a u S" ?" SEARCH NIP NIP OR IF
    a u FF64-FIND-SPLIT 2SWAP -> len -> mask
  ELSE
    S" *.*" -> len -> mask a u
  THEN
  >STR -> path path STR@ \>/
  path FF64-KIND 2 = IF
    path mask len xt ['] FF64-FIND-LEVEL CATCH -> rc
  THEN path STRFREE rc THROW
;

: FF64-START { a u xt dirs \ saved rc -- }
  ff64-dirs @ -> saved dirs ff64-dirs !
  a u xt ['] FF64-WALK CATCH -> rc saved ff64-dirs ! rc THROW
;
: FIND-FILES-R ( a u xt -- ) FALSE FF64-START ;
: FIND-DIRS-R ( a u xt -- ) TRUE FF64-START ;
