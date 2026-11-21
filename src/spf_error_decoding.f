\ Error-code decoding. Shared by POSIX and Windows.

0 CONSTANT FORTH_ERROR

: (DECODE-ERROR) ( n -- c-addr u )
  STATE @ >R STATE 0!
  BEGIN
    REFILL
  WHILE ( n )
    PARSE-NAME ['] ?SLITERAL CATCH
    IF 2DROP DROP S" Error while error decoding!" R> STATE ! EXIT THEN
    OVER = IF ( n )
      DROP >IN 0! [CHAR] \ PARSE
      TUCK SYSTEM-PAD SWAP CHARS MOVE
      SYSTEM-PAD SWAP   R> STATE ! EXIT
    THEN
  REPEAT ( n )
  <# SOURCE SWAP CHAR+ SWAP 1 - HOLDS  DUP 0< IF DUP S>D #(SIGNED) 2DROP THEN U>D #S #> \ Unknown error
  R> STATE !
;


\ Properties of the "SPF.ERR" file
: ERR-CATALOG-LANGUAGE ( -- sd ) S" ru" ;
: ERR-CATALOG-ENCODING ( -- sd ) S" ibm866" ;

: ERR-CATALOG-ACCEPTED ( -- flag )
  LOCALE-LANGUAGE ERR-CATALOG-LANGUAGE COMPARE IF FALSE EXIT THEN
  LOCALE-ENCODING ERR-CATALOG-ENCODING COMPARE IF FALSE EXIT THEN
  TRUE
;

: SELECTED-ERR-CATALOG ( -- sd.filename )
  ERR-CATALOG-ACCEPTED IF
    S" lib/SPF.ERR"
  ELSE
    S" lib/SPF.eng.ERR"
  THEN
  +ModuleDirNameExists IF EXIT THEN
  S" lib/" SUBSTRING-AFTER +ModuleDirName
;

: DECODE-ERROR ( n u -- c-addr u )
\ Возвратить строку, содержащую расшифровку кода
\ ошибки n при условии u.
\ Scattered Colon.
  ... DROP
  SELECTED-ERR-CATALOG DUP IF
    R/O OPEN-FILE-SHARED
  ELSE ( 0 0 )
    DROP -38 \ non-existent file
  THEN ( fileid 0 | 0 ior )
  IF DROP DUP >R ABS 0 <# #S R> SIGN S" ERROR #" HOLDS #>
     TUCK SYSTEM-PAD SWAP CHARS MOVE SYSTEM-PAD SWAP
  ELSE
    DUP >R
    ['] (DECODE-ERROR) RECEIVE-WITH DROP
    R> CLOSE-FILE THROW
    2DUP -TRAILING + 0 SWAP C!
  THEN
;

: ERROR2 ( ERR-NUM -> ) \ показать расшифровку ошибки
  DUP 0= IF DROP EXIT THEN
  PRINT-LAST-WORD
  DUP -2 = IF DROP LAST-ERRMSG TYPE CR EXIT THEN
  BASE @ >R DECIMAL
  FORTH_ERROR DECODE-ERROR TYPE
  R> BASE !
  CR
;
