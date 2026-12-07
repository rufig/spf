\ $Id$

WORDLIST DUP >VIRT CONSTANT ENVIRONMENT-WORDLIST
  ( wid ) \ запишем адрес имени словаря
  LATEST-NAME NAME>CSTRING SWAP VOC-NAME!
  \ имя слова аналогично FORTH-WORDLIST

: (ENVIR?) ( addr u -- false | i*x true )
   BEGIN
     REFILL
   WHILE
     2DUP PARSE-NAME COMPARE
     0= IF 2DROP INTERPRET TRUE EXIT THEN
   REPEAT 2DROP FALSE
;

: ENVIRONMENT? ( c-addr u -- false | i*x true ) \ 94
\ c-addr и u - адрес и длина строки, содержащей ключевое слово
\ для запроса атрибутов присутствующего окружения.
\ Если системе запрашиваемые атрибуты неизвестны, возвращается флаг
\ "ложь", иначе "истина" и i*x - запрашиваемые атрибуты определенного
\ в таблице запросов типа.
  NUMERIC-OUTPUT-LENGTH SYSTEM-PAD 2OVER DROP GetEnvironmentVariableA
  DUP IF NIP NIP SYSTEM-PAD SWAP TRUE EXIT THEN DROP
  \ расширение spf370: если в windows environment есть
  \ запрашиваемая строка, то возвращаем её - c-addr u true

  2DUP ENVIRONMENT-WORDLIST
  SEARCH-WORDLIST IF NIP NIP EXECUTE TRUE EXIT THEN


  S" lib/ENVIR.SPF" +ModuleDirName 2DUP FILE-EXIST 0=
  IF
    2DROP
    S" ENVIR.SPF" +ModuleDirName
  THEN

  R/O OPEN-FILE-SHARED 0=
  IF  DUP >R
      ['] (ENVIR?) ['] RECEIVE-WITH EXECUTE-INTERPRETING  ( ior|0 )  \ TODO: it must not depend on the search order
      R> CLOSE-FILE THROW
      ( i*x true 0 | false 0 | ior2\0 ) THROW  ( i*x true | false )
  ELSE
    2DROP DROP 0 THEN
;

: ENVIRONMENT-STRING? ( sd.name -- sd.value true | false )
  \ sd.value is a non-empty trimmed character string
  DEPTH 2 - >R ENVIRONMENT? INVERT IF RDROP FALSE EXIT THEN
  DEPTH R> - DUP 2 <> IF 0 ?DO DROP LOOP FALSE EXIT THEN DROP \ TODO: use `NDROP` once it is available
  ( c-addr u )
  DUP 1 65535 WITHIN IF TRIM-STRING DUP IF TRUE EXIT THEN THEN
  2DROP FALSE
; \ The same implementation as in "../posix/envir.f"

\ Win32 API Constants
0x400 CONSTANT LOCALE_USER_DEFAULT \ https://learn.microsoft.com/en-us/windows/win32/intl/locale-user-default
0x59 CONSTANT LOCALE_SISO639LANGNAME \ https://learn.microsoft.com/en-us/windows/win32/intl/locale-siso-constants
\ https://learn.microsoft.com/en-us/windows/win32/api/winnls/nf-winnls-getlocaleinfoa

: LOCALE-LANGUAGE ( -- sd.iso639-1-code | 0 0 )
\ Returns the lowercase two-letter ISO 639-1 code (e.g., "en", "fr", "de")
\ if it exists for the locale, or three-letter code otherwise.
  16 SYSTEM-PAD LOCALE_SISO639LANGNAME LOCALE_USER_DEFAULT
  GetLocaleInfoA ( 0.error | u.length[nz] )
  SYSTEM-PAD SWAP DUP IF 1- THEN
;

: LOCALE-ENCODING ( -- sd.charset-encoding | 0 0 )
  GetConsoleOutputCP ( 0.error | u.codepage[nz] )
  DUP 866 = IF DROP S" ibm866" EXIT THEN
  DUP 1251 = IF DROP S" windows-1251" EXIT THEN
  DUP 65001 = IF DROP S" utf-8" EXIT THEN
  DROP 0 0
;


: LIB-ERROR1 ( addr_winapi_structure )
    CELL+ @ ASCIIZ>
    S" Forth: Can't load a library " (PREPEND-ERRMSG)
    THROW-ERRMSG
;


: PROC-ERROR1 ( addr_winapi_structure )
    DUP
    CELL+ @ ASCIIZ> ROT
    CELL+ CELL+ @ ASCIIZ>
    S" Forth: Can't find a proc " (PREPEND-ERRMSG)
    S"  in a library " 2SWAP (PREPEND-ERRMSG) (PREPEND-ERRMSG)
    THROW-ERRMSG
;

: ANSI>OEM ( addr u -- addr u )
  DUP NUMERIC-OUTPUT-LENGTH >
  IF
    S" Buffer overrun in ANSI>OEM" THROW-ERRMSG
  THEN
  DUP ROT ( u u addr )
  SYSTEM-PAD SWAP CharToOemBuffA DROP
  SYSTEM-PAD SWAP
;

: OEM>ANSI ( addr u -- addr u )
  DUP NUMERIC-OUTPUT-LENGTH >
  IF
    S" Buffer overrun in OEM>ANSI" THROW-ERRMSG
  THEN

  DUP ROT ( u u addr )
  SYSTEM-PAD SWAP OemToCharBuffA DROP
  SYSTEM-PAD SWAP
;
