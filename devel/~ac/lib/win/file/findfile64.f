\ SPF64: use UTF-8 paths, accepting either slash in a DOS search mask.
\ FIND-FILES passes a basename to xt. Each search owns its OS handle.
REQUIRE { lib/ext/locals.f
REQUIRE STR@ ~ac/lib/str5.f
REQUIRE WildCMP-U ~ac/lib/mask.f
REQUIRE \>/ ~ac/lib/string/slashes.f

[DEFINED] WINAPI64: [IF]
  [UNDEFINED] FindFirstFileW [IF] 2 WINAPI64P: FindFirstFileW KERNEL32.DLL [THEN]
  [UNDEFINED] FindNextFileW [IF] 2 WINAPI64: FindNextFileW KERNEL32.DLL [THEN]
  [UNDEFINED] FindClose [IF] 1 WINAPI64: FindClose KERNEL32.DLL [THEN]
  [UNDEFINED] MultiByteToWideChar [IF] 6 WINAPI64: MultiByteToWideChar KERNEL32.DLL [THEN]
  [UNDEFINED] WideCharToMultiByte [IF] 8 WINAPI64: WideCharToMultiByte KERNEL32.DLL [THEN]
  : FF64-WIDE { a u \ wide n -- wide }
    u 1+ 2* ALLOCATE THROW -> wide
    u 1+ wide u a 8 65001 MultiByteToWideChar -> n
    n 0= u 0<> AND IF GetLastError >R wide FREE DROP R> THROW THEN
    0 wide n 2* + W! wide
  ;
  : FF64-UTF8 { wide n \ a u -- a u }
    n 3 * 1+ ALLOCATE THROW -> a
    0 0 n 3 * a n wide 0 65001 WideCharToMultiByte -> u
    u 0= IF GetLastError >R a FREE DROP R> THROW THEN
    0 a u + C! a u
  ;
[ELSE]
  REQUIRE SO ~ac/lib/ns/so-xt.f
[THEN]

\ Native-cell fields for Forth callbacks, not an OS ABI structure.
\ Times are double cells in Windows units (100 ns from 1601).
[UNDEFINED] FILE_ATTRIBUTE_DIRECTORY [IF] 16 CONSTANT FILE_ATTRIBUTE_DIRECTORY [THEN]
0
CELL -- dwFileAttributes
2 CELLS -- ftCreationTime
2 CELLS -- ftLastAccessTime
2 CELLS -- ftLastWriteTime
CELL -- nFileSizeHigh
CELL -- nFileSizeLow
CELL -- dwReserved0
CELL -- dwReserved1
1024 -- cFileName
16 -- cAlternateFileName
CONSTANT /WIN32_FIND_DATA

: FF64-FIND-NAME { a u mask len xt -- }
  a u S" ." COMPARE 0= a u S" .." COMPARE 0= OR IF EXIT THEN
  mask len S" *.*" COMPARE IF a u mask len WildCMP-U IF EXIT THEN THEN
  a u xt EXECUTE
;
[DEFINED] WINAPI64: [IF]
  : FF64-NEXT-NAME { data h mask len xt \ a u n rc -- }
    BEGIN
      0 -> n BEGIN data 44 + n 2* + W@ WHILE n 1+ -> n REPEAT
      data 44 + n FF64-UTF8 -> u -> a
      a u mask len xt ['] FF64-FIND-NAME CATCH -> rc a FREE DROP rc THROW
      data h FindNextFileW 0=
    UNTIL GetLastError DUP 18 = IF DROP ELSE THROW THEN
  ;
  : FF64-FIND-DIR { path mask len xt \ pattern wide h rc data -- }
    path STR@ " {s}/*" -> pattern
    pattern STR@ FF64-WIDE -> wide pattern STRFREE
    600 ALLOCATE -> rc -> data rc IF wide FREE DROP rc THROW THEN
    data wide FindFirstFileW -> h
    h -1 = IF GetLastError -> rc THEN wide FREE DROP
    h -1 = IF data FREE DROP rc 2 = rc 3 = OR IF EXIT THEN rc THROW THEN
    data h mask len xt ['] FF64-NEXT-NAME CATCH -> rc
    h FindClose DROP data FREE DROP rc THROW
  ;
[ELSE]
  NS-ON
  [DEFINED] DLFN: [IF] ALSO SO NEW: libSystem.B.dylib [ELSE]
    [DEFINED] ?BIONIC [IF] ALSO SO NEW: libc.so [ELSE] ALSO SO NEW: libc.so.6 [THEN]
  [THEN]
  : FF64-NEXT-NAME { h mask len xt -- }
    BEGIN
      [DEFINED] DLFN: [IF] h 1 readdir [ELSE] h 1 readdir64 [THEN]
      DUP WHILE
      [DEFINED] DLFN: [IF] 21 [ELSE] 19 [THEN] + ASCIIZ> mask len xt FF64-FIND-NAME
    REPEAT DROP
  ;
  : FF64-FIND-DIR { path mask len xt \ h rc -- }
    path STR@ DROP 1 opendir -> h
    h 0= IF (errno) DUP 2 = IF DROP EXIT THEN THROW THEN
    h mask len xt ['] FF64-NEXT-NAME CATCH -> rc h 1 closedir DROP rc THROW
  ;
  PREVIOUS
[THEN]
: FF64-FIND-SPLIT { a u \ n -- mask len dir du }
  u -> n
  BEGIN n IF a n + 1- C@ DUP 92 <> SWAP 47 <> AND ELSE FALSE THEN WHILE n 1- -> n REPEAT
  a u n /STRING
  n 0= IF S" ." EXIT THEN
  n 3 = IF a 1+ C@ 58 = IF a n EXIT THEN THEN
  a n 1- 1 MAX
;
: FIND-FILES { a u xt \ path rc -- }
  a u FF64-FIND-SPLIT
  >STR -> path path STR@ \>/
  path -ROT xt ['] FF64-FIND-DIR CATCH -> rc path STRFREE rc THROW
;
