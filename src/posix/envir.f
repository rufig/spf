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


: HOST-ENVIRONMENT? ( sd.varname -- sd.value true | false )
  \ TODO: ensure that an ASCIIZ string is passed to the external call.
  OVER 1 <( )) getenv ?DUP IF NIP NIP ASCIIZ> TRUE EXIT THEN
  2DROP FALSE \ TODO: this definition should be refactored later
;

: HOST-ENVIRONMENT-STRING? ( sd.name -- sd.value true | false )
  \ sd.value is a non-empty trimmed character string
  HOST-ENVIRONMENT? IF TRIM-STRING DUP IF TRUE EXIT THEN 2DROP THEN FALSE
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
  S" LC_ALL"      HOST-ENVIRONMENT-STRING? IF EXIT THEN
  S" LC_CTYPE"    HOST-ENVIRONMENT-STRING? IF EXIT THEN
  S" LANG"        HOST-ENVIRONMENT-STRING? IF EXIT THEN
  0 0
;
: (LOCALE-LANGUAGE) ( -- sd.value | 0 0 )
  S" LC_ALL"      HOST-ENVIRONMENT-STRING? IF EXIT THEN
  S" LC_MESSAGES" HOST-ENVIRONMENT-STRING? IF EXIT THEN
  S" LANG"        HOST-ENVIRONMENT-STRING? IF EXIT THEN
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


\ ------------------------------

: PLATFORM ( -- a u ) S" Linux" ;
: OS-API   ( -- a u ) S" posix" ;


0 VALUE ARGC \ The number of command line parameter
0 VALUE ARGV \ The array of references to parameters (null-terminated strings)

CREATE (CMDLINE) 0 , 0 , \ could use `2VARIABLE`

2048 VALUE (COMMANDLINE-MAXLEN)

: (PREPARE-COMMANDLINE-OPTIONS) ( a-addr.argv u.argc -- )
  \ NB: the third parameter, `a-addr.env`, is under the S0 (the data stack bottom),
  \ see the `PROCESSPROC:` definition in the POSIX section of "src/tc_spf.F"
  TO ARGC TO ARGV
  \ concat argv for COMMANDLINE-OPTIONS
  (COMMANDLINE-MAXLEN) DUP ALLOCATE THROW  DUP >R  SWAP ( sd.buf ; R: addr.buf )
  ARGC 1 ?DO
    ( sd ) STRING-BLANK CROP-
    STRING-NUL CROP-  \ Rationale: 'foo "bar" baz' is a single parameter that can contain quote characters
    ARGV I CELLS + @ ASCIIZ> CROP-
    STRING-NUL CROP-  \ NB: one delimiter is skipped during scanning, see Forth-2012 3.4.1 Parsing
  LOOP
  ( sd.remain1 )
  OVER R> TUCK -  (CMDLINE) 2!
  STRING-NUL CROP- ( sd.remain2 )
  NIP 0= IF S" The commandline string is too long" THROW-ERRMSG THEN
;

: COMMANDLINE-OPTIONS ( -- a u ) (CMDLINE) 2@ ;
