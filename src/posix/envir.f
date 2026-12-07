\ $Id$
\
\ Мелкие, зависящие от ОС, вещи
\ Ю. Жиловец, 13.05.2007

: dl-no-library ( z )
    DROP
    DLERROR ASCIIZ> THROW-ERRMSG
;

: dl-no-symbol ( z -- )
    ASCIIZ>
    S" : undefined symbol" 2SWAP
    (PREPEND-ERRMSG) THROW-ERRMSG
;


WORDLIST DUP >VIRT CONSTANT ENVIRONMENT-WORDLIST
  ( wid ) \ запишем адрес имени словаря
  LATEST-NAME NAME>CSTRING SWAP VOC-NAME!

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
  OVER 1 <( )) getenv ?DUP IF NIP NIP ASCIIZ> TRUE EXIT THEN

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
      ['] (ENVIR?) ['] RECEIVE-WITH EXECUTE-INTERPRETING  ( ior2 )  \ TODO: it must not depend on the search order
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
; \ The same implementation as in "../win/spf_win_envir.f"

: (NORMALIZE-ENCODING) ( sd.encoding -- sd.normalized | sd.encoding )
  S" 1251"    STRING-CONTAINS?  IF S" windows-1251"   EXIT THEN
  S" 866"     STRING-CONTAINS?  IF S" ibm866"         EXIT THEN
  S" UTF-8"   STRING-EQUALS?    IF S" utf-8"          EXIT THEN
  S" UTF8"    STRING-EQUALS?    IF S" utf-8"          EXIT THEN
  S" utf8"    STRING-EQUALS?    IF S" utf-8"          EXIT THEN
  \ See-also: https://encoding.spec.whatwg.org/#names-and-labels
  ( sd.encoding )
;

: (LOCALE-ENCODING) ( -- sd.value | 0 0 )
  S" LC_ALL"      ENVIRONMENT-STRING? IF EXIT THEN
  S" LC_CTYPE"    ENVIRONMENT-STRING? IF EXIT THEN
  S" LANG"        ENVIRONMENT-STRING? IF EXIT THEN
  0 0
;
: (LOCALE-LANGUAGE) ( -- sd.value | 0 0 )
  S" LC_ALL"      ENVIRONMENT-STRING? IF EXIT THEN
  S" LC_MESSAGES" ENVIRONMENT-STRING? IF EXIT THEN
  S" LANG"        ENVIRONMENT-STRING? IF EXIT THEN
  0 0
;

\ Locale string format: language[_territory][.codeset][@modifier]

: LOCALE-LANGUAGE ( -- sd.iso639-1-code )
  \ Returns the lowercase two-letter ISO 639-1 code (e.g., "en", "fr", "de")
  (LOCALE-LANGUAGE)
  S" ." SUBSTRING-BEFORE-OR-SELF
  S" _" SUBSTRING-BEFORE-OR-SELF
;
: LOCALE-ENCODING ( -- sd.charset-encoding )
  (LOCALE-ENCODING)
  S" ." SUBSTRING-AFTER
  S" @" SUBSTRING-BEFORE-OR-SELF
  (NORMALIZE-ENCODING)
;
\ An alternative option is to use the `setlocale` and `nl_langinfo` functions
\ from the standard C library (libc).


\ --------------------------------------------
\ Слова для компиляции вызовов внешних функций

: USE ( "name" -- )
  PARSE-NAME 2DUP SYSTEM-PAD CZMOVE
  SYSTEM-PAD dlopen2 TRUE name-lookup DROP
;

\ see lib/include/facil.f
\ : extern ( "name" -- )
\   PARSE-NAME 2DUP [T] SHEADER [I]
\   CREATE-CODE COMPILE,
\   symbol-lookup ,
\   (DOES1) (DOES2)
\   @ symbol-address
\ ;

: compile-call ( n -- )
  [COMPILE] LITERAL
  ['] symbol-address COMPILE,
  (__ret2) @ IF
    ['] C-CALL2
  ELSE
    ['] C-CALL
  THEN COMPILE,
  (__ret2) 0!
;

: )) ( "name" -- )
  PARSE-NAME symbol-lookup
  STATE @ IF
    ['] ())) COMPILE,
    compile-call
  ELSE
    ())) 1- SWAP symbol-call
  THEN
; IMMEDIATE

: (()) ( "name" -- )
  PARSE-NAME symbol-lookup
  STATE @ IF
    0 [COMPILE] LITERAL
    compile-call
  ELSE
    0 SWAP symbol-call
  THEN
; IMMEDIATE

\ ------------------------------

: system ( z -- )
  1 <( )) system DROP
;

: #! ( ->eol; -- ) [COMPILE] \ ;
