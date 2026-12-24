\ Shared by CONV.F and mail-decode.f. Arguments are writable slices.
: TIB,>BL ( addr u -- )
  0 ?DO DUP I + C@ DUP [CHAR] , =
                  OVER [CHAR] ; = OR
                  OVER [CHAR] ( = OR
                  SWAP [CHAR] ) = OR
        IF BL OVER I + C! THEN
    LOOP DROP
;
: ">BL ( addr u -- )
  0 ?DO DUP C@ DUP [CHAR] " = SWAP [CHAR] ' = OR
  IF BL OVER C! THEN 1+ LOOP DROP
;
: (Strip")
  SOURCE ">BL BL SKIP 1 PARSE -TRAILING
;
: (Strip')
  SOURCE ">BL BL SKIP 1 PARSE -TRAILING
;
CREATE _Quo CHAR " C,
: Strip"
  2DUP _Quo 1 SEARCH NIP NIP
  IF ['] (Strip") EVALUATE-WITH EXIT THEN
  2DUP S" '" SEARCH NIP NIP
  IF ['] (Strip') EVALUATE-WITH EXIT THEN
;
