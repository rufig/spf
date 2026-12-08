\ Справка к сп-форту. После подключения наберите HELP

REQUIRE-WORD [IF] lib/include/tools.f
REQUIRE-WORD OFF  lib/ext/onoff.f


LOCALE-ENCODING ERR-CATALOG-ENCODING STRING-EQUALS INVERT [IF]
  .(  File: ) SOURCE-FILE-PATH TYPE CR
  .(  WARNING: The locale encoding does not match the help file encoding ) ERR-CATALOG-ENCODING TYPE CR
  .(  WARNING: Only English-language help sections are available.) CR
[THEN]


MODULE: SupportForHelp

USER-CREATE SlotHelpWord   2 CELLS USER-ALLOT
USER SlotHelpFound
USER SlotHelpGroup
USER SlotHelpCounter
USER SlotTopic

: ***g: ( "ccc" -- )  ['] \ EXECUTE ;   \ skip the line

: Omit***
    BEGIN
       SOURCE S" *** " STARTS-WITH INVERT IF EXIT THEN
       REFILL INVERT
    UNTIL
;

: While*** ( f -- )
  \ If the flag is false, all input lines up to (but not including)
  \ a line starting with "***" are skipped, otherwise they are displayed.
  BEGIN
    REFILL
  WHILE
    SlotHelpGroup @ IF Omit*** SlotHelpGroup OFF THEN
    SOURCE S" ***" STARTS-WITH IF DROP EXIT THEN
    DUP IF CR SOURCE TYPE
              SlotHelpCounter @
              15 > IF SlotHelpCounter 0! CR ." more?" KEY
                      DUP [CHAR] q =
                      OVER [CHAR] Q = OR
                      SWAP 27 = OR IF -1 THROW THEN
                   THEN
           SlotHelpCounter 1+!
        THEN
  REPEAT DROP
  ['] \ EXECUTE  \ skip the last line content in the input source
;

: ***
  PLUCK-LEXEME SlotHelpWord 2@ STRING-EQUALS
  DUP IF
    SlotHelpFound ON
    SlotHelpGroup ON
  THEN
  While***
;

: TO-UPPER ( addr u -- addr u )
  2DUP
  OVER + SWAP
  ?DO
    I C@ DUP [CHAR] A 1- >
    OVER [CHAR] z 1+ < AND
    IF
      [ CHAR A CHAR a XOR INVERT ] LITERAL AND
      I C!
    ELSE DROP
    THEN
   LOOP
;

: (RENDERED-HELP) ( -- flag )
  COMPILATION ( flag ) ABORT" Only for interpretation"
  SlotHelpFound OFF
  SlotHelpCounter OFF
  S" help.fhlp" +ModuleDirNameExists INVERT IF 2DROP
  S" spf4root/help.fhlp" +ModuleDirNameExists INVERT IF ( sd.filename )
    ."  ERROR: help file is not found: " TYPE CR
    ABORT
  THEN THEN ( sd.filename )
  ALSO SupportForHelp
    ['] INCLUDED CATCH
  PREVIOUS
    THROW
  SlotHelpFound @
;

: (HELP) ( "name" -- )
  PLUCK-LEXEME  SlotHelpWord 2!
  (RENDERED-HELP) IF EXIT THEN
  \ Try in capital letters
  SlotHelpWord 2@ TO-UPPER  SlotHelpWord 2!
  (RENDERED-HELP)
  INVERT IF ." Not found in the help" CR THEN
;

EXPORT

: HELP  SlotTopic OFF (HELP) ;
: help HELP ;
: TOPIC SlotTopic ON (HELP) ;
: topic TOPIC ;


: CLR
\ Очистить экран
  50 0 DO CR LOOP
;

;MODULE

.( Type "help <wordname>" for help) CR
