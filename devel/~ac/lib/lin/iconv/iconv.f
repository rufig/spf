(  онвертаци€ строк между разными кодовыми таблицами

  ƒл€ компил€ции нужны следующие dll:
  iconv.dll - либо GNU libiconv [800Kb],
              либо win_iconv [32Kb] by Yukihiro Nakadaira
  —м. http://www.gtk.org/download-windows.html
)  
  
WARNING @ WARNING 0!
REQUIRE SO            ~ac/lib/ns/so-xt.f
REQUIRE STR@          ~ac/lib/str5.f
WARNING !

REQUIRE [IF]          lib/include/tools.f

OS_WINDOWS [IF]
  [DEFINED] ICONV-EXT-DLL [IF] ALSO SO NEW: ext/iconv.dll
  [ELSE] ALSO SO NEW: iconv.dll [THEN]
[ELSE]
  [DEFINED] DLFN: [IF] ALSO SO NEW: /usr/lib/libiconv.dylib [ELSE]
    [DEFINED] ?BIONIC [IF] ALSO SO NEW: libc.so [ELSE] ALSO SO NEW: libc.so.6 [THEN]
  [THEN]
  : libiconv_open iconv_open ; : libiconv iconv ; : libiconv_close iconv_close ;
[THEN]

: 0x98>BL ( addr u -- )
  \ libiconv - борец за чистоту русского €зыка :)
  \ в кодировке cp1251 на месте 0x98 - дырка
  0 ?DO DUP C@ 0x98 = IF BL OVER C! THEN 1+ LOOP DROP
;
-12130 CONSTANT ICONV-UNKNOWN
-12131 CONSTANT ICONV-INVALID

\ A charset name is a slice, often followed by '?' or a quote in a header.
\ Copy both names into the output workspace before opening the descriptor.
: ICONV-NAME { a u dest -- }
  u 1 128 WITHIN 0= IF ICONV-UNKNOWN THROW THEN
  u 0 ?DO a I + C@ 0= IF ICONV-UNKNOWN THROW THEN LOOP
  a dest u MOVE 0 dest u + C!
;
: (ICONV-BYTES) { a u cd out avail \ start -- n }
  out -> start
  ^ avail ^ out ^ u ^ a cd 5 libiconv
  -1 = u 0<> OR IF ICONV-INVALID THROW THEN
  \ Flush shift sequences for stateful destination encodings.
  ^ avail ^ out 0 0 cd 5 libiconv -1 = IF ICONV-INVALID THROW THEN
  out CELL ERASE out start -
;
: (ICONV-CHECKED) { a u fa fu ta tu buf cap \ cd rc -- n }
  fa fu buf ICONV-NAME ta tu buf 128 + ICONV-NAME
  buf buf 128 + 2 libiconv_open -> cd
  cd -1 = IF ICONV-UNKNOWN THROW THEN
  a u cd buf cap ['] (ICONV-BYTES) CATCH -> rc
  cd 1 libiconv_close rc IF DROP rc THROW THEN THROW
;
: ICONV-CHECKED { a u fa fu ta tu \ buf cap rc -- mem len }
  \ The caller owns the returned buffer. No allocation survives an error.
  u 0< u 536870900 > OR IF -11 THROW THEN
  u 4 * 32 + 256 MAX -> cap
  cap CELL+ ALLOCATE THROW -> buf
  a u fa fu ta tu buf cap ['] (ICONV-CHECKED) CATCH -> rc
  rc IF buf FREE DROP rc THROW THEN buf SWAP
;
: ICONV { a u fa fu ta tu \ rc buf -- mem len }
  \ Preserve SPF4's fallback for legacy callers, without reading past the slice.
  a u fa fu ta tu ['] ICONV-CHECKED CATCH -> rc
  rc IF
    rc ICONV-UNKNOWN <> rc ICONV-INVALID <> AND IF rc THROW THEN
    2DROP 2DROP 2DROP
    u CELL+ ALLOCATE THROW -> buf a buf u MOVE buf u + CELL ERASE buf u
  THEN
;
: BUNICODE> ( addr u -- addr2 u2 )
  S" UTF-16BE" S" CP1251" ICONV
;
: >BUNICODE ( addr u -- addr2 u2 )
  S" CP1251" S" UTF-16BE" ICONV
;

[UNDEFINED] >UNICODE [IF]

: >UNICODE ( addr u -- addr2 u2 )
  S" CP1251" S" UTF-16LE" ICONV
;
: UNICODE> ( addr u -- addr2 u2 )
  S" UTF-16LE" S" CP1251" ICONV
;
: UTF8>UNICODE ( addr u -- addr2 u2 )
  S" UTF-8" S" UTF-16LE" ICONV
;
: UNICODE>UTF8 ( addr u -- addr2 u2 )
  S" UTF-16LE" S" UTF-8" ICONV
;
: >UTF8  ( addr u -- addr2 u2 )
  2DUP 0x98>BL
  S" CP1251" S" UTF-8" ICONV
;
: UTF8> ( addr u -- addr2 u2 )
  S" UTF-8" S" CP1251" ICONV
;
[THEN]

: iso-8859-5>UNICODE ( addr u -- addr2 u2 )
\ специально дл€ чтени€ писем ~yz :)
  S" ISO-8859-5" S" UTF-16LE" ICONV
;
: UCS4> ( addr u -- addr2 u2 ) \ используетс€ в IDNA
  S" UTF-32LE" S" CP1251" ICONV
;
: >UCS4 ( addr u -- addr2 u2 )
  S" CP1251" S" UTF-32LE" ICONV
;
PREVIOUS

[UNDEFINED] UASCIIZ> [IF]
: UASCIIZ> ( addr -- addr u ) \ вариант ASCIIZ> дл€ Unicode
  0 OVER
  BEGIN
    DUP W@ 0<>
  WHILE
    2+ SWAP 1+ SWAP
  REPEAT DROP 2*
;
[THEN]

: 4ASCIIZ> ( addr -- addr u ) \ вариант ASCIIZ> дл€ UCS-4
  0 OVER
  BEGIN
    DUP @ 0<>
  WHILE
    4 + SWAP 1+ SWAP
  REPEAT DROP 4 *
;

\EOF
S" тест-123-abc" S" CP1251" S" UTF-8" ICONV 2DUP TYPE CR DROP FREE THROW
S" тест-123-abc" >UNICODE 2DUP DUMP CR UNICODE> ANSI>OEM TYPE CR
S" тест-123-abc" >UTF8 UTF8>UNICODE UNICODE> ANSI>OEM TYPE CR
