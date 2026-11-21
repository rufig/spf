\ Pure (side-effect-free) functions on character strings

\ See-also
\   devel/~pinka/model/lib/string/match.f.xml
\   devel/~pinka/samples/2005/lib/split-white.f


: SUBSTRING-AFTER ( sd.input sd.key -- sd.right | 0 0 )
  DUP >R SEARCH IF SWAP R@ + SWAP R> - EXIT THEN RDROP 2DROP 0 0
;

: SUBSTRING-BEFORE ( sd.input sd.key -- sd.left | 0 0 )
  3 PICK >R  SEARCH IF DROP R> TUCK - EXIT THEN RDROP 2DROP 0 0
;

: SUBSTRING-AFTER-OR-SELF ( sd.input sd.key -- sd.right | sd.input )
  DUP >R SEARCH IF SWAP R@ + SWAP R> - EXIT THEN RDROP
;

: SUBSTRING-BEFORE-OR-SELF ( sd.input sd.key -- sd.left | sd.input )
  3 PICK >R  SEARCH IF DROP R> TUCK - EXIT THEN RDROP
;

: STRING-EQUALS ( sd.input sd.key -- flag )
  DUP 3 PICK <> IF 2DROP 2DROP FALSE EXIT THEN
  COMPARE 0=
; \ #maybe: SYNONYM EQUALS STRING-EQUALS \ the old name for compatibility with old programs

: STARTS-WITH ( sd.input sd.key -- flag )
  ROT OVER U< IF  2DROP DROP FALSE EXIT THEN
  TUCK STRING-EQUALS
;
: ENDS-WITH ( sd.input sd.key -- flag )
  DUP >R 2SWAP DUP R@ U< IF  2DROP 2DROP RDROP FALSE EXIT THEN
  R@ - + R> STRING-EQUALS
;

: MATCH-HEAD ( sd.input sd.key -- sd.right true | sd.input false )
  2 PICK OVER U< IF  2DROP FALSE EXIT THEN
  DUP >R
  3 PICK R@ STRING-EQUALS INVERT IF  RDROP FALSE EXIT THEN
  SWAP R@ + SWAP R> - TRUE
;

: MATCH-TAIL ( sd.input sd.key -- sd.left true | sd.input false )
  2 PICK OVER U< IF  2DROP FALSE EXIT THEN
  DUP >R
  2OVER R@ - + R@ STRING-EQUALS INVERT IF  RDROP FALSE EXIT THEN
  R> - TRUE
;

: TRIM-STRING ( sd.input -- sd.trimmed )
  BEGIN DUP WHILE OVER C@ BL 1+ U< WHILE 1 /STRING REPEAT THEN \ Exclude leading whitespace characters
  \ NB: `-TRAILING` excludes only trailing spaces
  BEGIN DUP WHILE 1- 2DUP + C@ BL U> UNTIL 1+ THEN \ Exclude trailing whitespace characters
;

: STRING-CONTAINS ( sd.input sd.key -- flag )
  SEARCH NIP NIP
; \ #maybe: SYNONYM CONTAINS STRING-CONTAINS \ the old name for compatibility with old programs

: STRING-CONTAINS? ( sd.input sd.key -- sd.input false | true )
  SEARCH IF 2DROP TRUE EXIT THEN FALSE
;

: STRING-EQUALS? ( sd.input sd.key -- sd.input false | true )
  2OVER STRING-EQUALS IF 2DROP TRUE EXIT THEN FALSE
;
