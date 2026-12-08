\ $Id$


: HOST-ENVIRONMENT? ( sd.name -- sd.value true | false )
  \ TODO: ensure that an ASCIIZ string is passed to the external call.
  NUMERIC-OUTPUT-LENGTH SYSTEM-PAD 2OVER DROP GetEnvironmentVariableA
  DUP IF NIP NIP SYSTEM-PAD SWAP TRUE EXIT THEN DROP
  2DROP FALSE \ TODO: this definition should be refactored later
;

: HOST-ENVIRONMENT-STRING? ( sd.name -- sd.value true | false )
  \ sd.value is a non-empty trimmed character string
  HOST-ENVIRONMENT? IF TRIM-STRING DUP IF TRUE EXIT THEN 2DROP THEN FALSE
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


: PLATFORM ( -- a u ) S" Win9x/Me/NT/2k/XP/Vista/7/10/11" ;
: OS-API   ( -- a u ) S" windows" ;

: (quot)  ( -- sd.double-quote-character )
  [ CHAR | PARSE "| TC-SLIT, ]  \ alternative to `S\" \""` or `"\""`
;
: (blank) ( -- sd.space-character )
  S"  "
;
: COMMANDLINE-OPTIONS ( -- c-addr u )
\ дать опции командной строки запуска
  GetCommandLineA ASCIIZ> TRIM-STRING
  (quot) MATCH-HEAD IF (quot) ELSE (blank) THEN  SUBSTRING-AFTER
;
