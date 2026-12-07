\ General implementation for `ENVIRONMENT?`


WORDLIST DUP >VIRT CONSTANT ENVIRONMENT-WORDLIST
( wid ) LATEST-NAME NAME>CSTRING SWAP VOC-NAME!
\ the word name is similar to `FORTH-WORDLIST`


: (ENVIR?) ( sd.varname -- i*x true | false )
  BEGIN
    REFILL
  WHILE
    2DUP PARSE-NAME COMPARE
    0= IF 2DROP INTERPRET TRUE EXIT THEN
  REPEAT 2DROP FALSE
;


: ENVIRONMENT? ( sd.varname -- i*x true | false ) \ 94

  2DUP HOST-ENVIRONMENT? IF ( sd.varname sd.varvalue ) 2SWAP 2DROP TRUE EXIT THEN  \ use `2NIP` once available
  \ spf370 extension: check the process environment first

  2DUP ENVIRONMENT-WORDLIST
  SEARCH-WORDLIST IF NIP NIP EXECUTE TRUE EXIT THEN

  S" ENVIR.SPF" +ModuleDirNameExists INVERT IF 2DROP
    S" lib/ENVIR.SPF" +ModuleDirName
  THEN ( sd.variablename sd.filename )
  R/O OPEN-FILE-SHARED IF ( sd.varname x ) \ cannot open
    DROP 2DROP FALSE EXIT
  THEN ( sd.varname fileid1 )

  DUP >R  GET-ORDER N>R  ONLY FORTH
    ( sd.varname fileid1 )
    ['] (ENVIR?) ['] RECEIVE-WITH EXECUTE-INTERPRETING  ( i*x true 0 | false 0 | ior\0 )
  NR> SET-ORDER  R> ( ior fileid1 )
  CLOSE-FILE ( ior ior ) SWAP THROW THROW
;


65535 VALUE (ENVIR-STRING-MAXLEN)

: ENVIRONMENT-STRING? ( sd.name -- sd.value true | false )
  \ sd.value is a non-empty trimmed character string
  DEPTH 2 - >R ENVIRONMENT? INVERT IF RDROP FALSE EXIT THEN
  DEPTH R> - DUP 2 <> IF 0 ?DO DROP LOOP FALSE EXIT THEN DROP \ TODO: use `NDROP` once it is available
  ( c-addr u )
  DUP 1 (ENVIR-STRING-MAXLEN) 1+ WITHIN IF TRIM-STRING DUP IF TRUE EXIT THEN THEN
  2DROP FALSE
;
