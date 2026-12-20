REQUIRE STR@          ~ac/lib/str5.f
REQUIRE COMPARE-U     ~ac/lib/string/compare-u.f

VECT vParseMime
USER MimePart           \ временный указатель на текущую mime-часть
USER CurrentHeader      \ временный указатель на текущее поле заголовка
USER NestingLevel       \ текущий уровень вложенности
USER uBodySectionHeader \ модификатор. Если TRUE, то GetMimePart отдаст заголовок
USER Rfc822MessageSize

0
CELL -- mhNextHeader
CELL -- mhNameAddr
CELL -- mhNameLen
CELL -- mhValueAddr
CELL -- mhValueLen
CONSTANT /MimeHeader

0
CELL -- mpNextPart
CELL -- mpHeaderList
CELL -- mpPartAddr
CELL -- mpPartLen
CELL -- mpHeaderAddr
CELL -- mpHeaderLen
CELL -- mpBodyAddr
CELL -- mpBodyLen
CELL -- mpBoundaryAddr
CELL -- mpBoundaryLen
CELL -- mpCharsetAddr
CELL -- mpCharsetLen
CELL -- mpNameAddr
CELL -- mpNameLen
CELL -- mpLevel
CELL -- mpIndex
CELL -- mpIsMultipart
CELL -- mpIsMessage
CELL -- mpTypeAddr
CELL -- mpTypeLen
CELL -- mpSubTypeAddr
CELL -- mpSubTypeLen
CELL -- mpCdispAddr
CELL -- mpCdispLen
CELL -- mpFnameAddr
CELL -- mpFnameLen
CELL -- mpCidAddr
CELL -- mpCidLen
CELL -- mpParts
CELL -- mpChilds#
CONSTANT /MimePart

: EnumMimeHeaders { mp xt -- }
  mp mpHeaderList @
  BEGIN
    DUP
  WHILE
    DUP xt EXECUTE
    mhNextHeader @
  REPEAT DROP
;
: FindMimeHeader { addr u mp -- addr2 u2 }
  mp 0= IF 0 0 EXIT THEN \ неверный формат письма = multipart, но части не распознаны
  mp mpHeaderList @
  BEGIN
    DUP
  WHILE
    DUP mhNameAddr @
    OVER mhNameLen @ addr u COMPARE-U 0=
    IF DUP mhValueAddr @ SWAP mhValueLen @ EXIT THEN
    mhNextHeader @
  REPEAT DROP
  \ S" "
  0 0 ( =NIL, а не "" )
;

: ParseHeaderLineNew
  /MimeHeader ALLOCATE THROW DUP /MimeHeader ERASE DUP CurrentHeader @ mhNextHeader !
  CurrentHeader !
  TIB CurrentHeader @ mhNameAddr !
  [CHAR] : PARSE CurrentHeader @ mhNameLen ! DROP
  SkipDelimiters
  TIB >IN @ + CurrentHeader @ mhValueAddr !
  1 PARSE CurrentHeader @ mhValueLen ! DROP
;
: ParseHeaderLineCont
  SOURCE + CurrentHeader @ mhValueAddr @ - CurrentHeader @ mhValueLen !
;
: ParseHeaderLine  ( -- ) \ на входе в TIB строка заголовка
  TIB C@ IsDelimiter
  IF ParseHeaderLineCont ELSE ParseHeaderLineNew THEN
;
WORDLIST CONSTANT CP-PARAMS
GET-CURRENT CP-PARAMS SET-CURRENT
: charset MimePart @ mpCharsetLen ! MimePart @ mpCharsetAddr ! ;
: boundary MimePart @ mpBoundaryLen ! MimePart @ mpBoundaryAddr ! ;
: name MimePart @ mpNameLen ! MimePart @ mpNameAddr ! ;
: filename MimePart @ mpFnameLen ! MimePart @ mpFnameAddr ! ;
GET-ORDER CP-PARAMS SWAP 1+ SET-ORDER
: Charset charset ;
: Boundary boundary ;
: Name name ;
: Filename filename ;
: CHARSET charset ;
: BOUNDARY boundary ;
: NAME name ;
: FILENAME filename ;
PREVIOUS
SET-CURRENT

: EvalParams ( valuea valueu namea nameu -- )
  \ MIME parameter names are case insensitive, even in a mixed spelling.
  2DUP S" boundary" COMPARE-U 0= IF 2DROP S" boundary" THEN
  2DUP S" charset" COMPARE-U 0= IF 2DROP S" charset" THEN
  2DUP S" name" COMPARE-U 0= IF 2DROP S" name" THEN
  2DUP S" filename" COMPARE-U 0= IF 2DROP S" filename" THEN
  CP-PARAMS SEARCH-WORDLIST IF EXECUTE ELSE 2DROP THEN
;
: SetContentType { addr u \ a -- }
  addr u S" /" SEARCH
  IF OVER -> a 1- MimePart @ mpSubTypeLen ! 1+ MimePart @ mpSubTypeAddr !
     addr a OVER -
  THEN
  2DUP S" multipart" COMPARE-U 0= MimePart @ mpIsMultipart !
  2DUP S" message" COMPARE-U 0= MimePart @ mpIsMessage !
  MimePart @ mpTypeLen ! MimePart @ mpTypeAddr !

  MimePart @ mpSubTypeAddr @ MimePart @ mpSubTypeLen @
  S" rfc822" COMPARE-U IF MimePart @ mpIsMessage 0! THEN
;
: SetContentDisposition ( addr u -- )
  MimePart @ mpCdispLen ! MimePart @ mpCdispAddr !
;
: SetContentID ( addr u -- )
  DUP 0= IF 2DROP EXIT THEN
  DUP 1 > IF OVER C@ [CHAR] < = ELSE FALSE THEN IF 2- 0 MAX SWAP 1+ SWAP THEN
  MimePart @ mpCidLen ! MimePart @ mpCidAddr !
;
: ParseParamsWith { xtp -- }
  [CHAR] = PARSE -TRAILING
  SkipDelimiters
  >IN @ SOURCE NIP < IF PeekChar [CHAR] " = ELSE FALSE THEN IF >IN 1+! [CHAR] " ELSE 1 THEN PARSE
  2SWAP xtp EXECUTE
;
: MimeNextParam { \ start quoted escaped c -- a u }
  CharAddr -> start
  BEGIN >IN @ SOURCE NIP < WHILE
    PeekChar -> c
    escaped IF FALSE -> escaped ELSE
      quoted c 92 = AND IF TRUE -> escaped THEN
      c 34 = IF quoted 0= -> quoted THEN
      c 59 = quoted 0= AND IF start CharAddr OVER - >IN 1+! EXIT THEN
    THEN >IN 1+!
  REPEAT start CharAddr OVER -
;
USER uPhParamNum

: (ParseHeaderWith) { xt xtp -- }
  SkipDelimiters [CHAR] ; PARSE -TRAILING
  xt EXECUTE
  uPhParamNum 0!
  BEGIN
    SkipDelimiters MimeNextParam -TRAILING DUP
  WHILE
    uPhParamNum 1+!
    xtp ROT ROT ['] ParseParamsWith EVALUATE-WITH
  REPEAT 2DROP
;
: ParseHeaderWith { addr u xt xtp mp -- }
  addr u mp FindMimeHeader
  xt xtp 2SWAP ['] (ParseHeaderWith) EVALUATE-WITH
;
: ParseContentType
  S" Content-Type" ['] SetContentType ['] EvalParams MimePart @
  ParseHeaderWith
  MimePart @ mpTypeLen @ 0=
  IF S" text/plain" SetContentType THEN
;
: ParseContentDisposition
  S" Content-Disposition" ['] SetContentDisposition ['] EvalParams MimePart @
  ParseHeaderWith
;
: ParseContentID
  S" Content-ID" ['] SetContentID ['] EvalParams MimePart @
  ParseHeaderWith
;
-12120 CONSTANT MIME-INVALID-HEADERS
-12121 CONSTANT MIME-HEADERS-LIMIT

: FreeMimeHeaders { mp \ header next -- }
  mp 0= IF EXIT THEN mp mpHeaderList @ -> header
  BEGIN header WHILE
    header mhNextHeader @ -> next header FREE THROW next -> header
  REPEAT mp FREE THROW
;
: FreeMimeTree { mp \ next -- }
  BEGIN mp WHILE
    mp mpNextPart @ -> next
    mp mpParts @ ?DUP IF RECURSE THEN
    mp FreeMimeHeaders next -> mp
  REPEAT
;

USER mime-nodes
USER mime-header-total
: MimeField? { a u -- flag }
  u 0 ?DO
    a I + C@ DUP 58 = IF DROP I 0<> UNLOOP EXIT THEN
    33 127 WITHIN 0= IF FALSE UNLOOP EXIT THEN
  LOOP FALSE
;
: MimeReadHeaders { \ count line -- }
  BEGIN >IN @ SOURCE NIP < WHILE
    >IN @ -> line 10 PARSE
    BEGIN DUP IF 2DUP + 1- C@ 13 = ELSE FALSE THEN WHILE 1- REPEAT
    DUP 0= IF 2DROP EXIT THEN
    OVER C@ IsDelimiter IF
      MimePart @ mpHeaderList @ 0= IF 2DROP line >IN ! EXIT THEN
    ELSE
      \ A damaged archive may lack the empty line before its first body line.
      2DUP MimeField? 0= IF 2DROP line >IN ! EXIT THEN
      count 1+ -> count count 2048 > IF 2DROP MIME-HEADERS-LIMIT THROW THEN
    THEN
    >IN @ 1048576 > IF 2DROP MIME-HEADERS-LIMIT THROW THEN
    ['] ParseHeaderLine EVALUATE-WITH
  REPEAT
;
USER mime-digest-child
: ParseHeader
  /MimePart ALLOCATE THROW DUP /MimePart ERASE
  DUP MimePart !
  mpHeaderList CurrentHeader ! \ псевдозаголовок, указатель на список
  NestingLevel @ MimePart @ mpLevel !
  1 MimePart @ mpIndex ! \ перезапишется при выходе, если была рекурсия
  SOURCE MimePart @ mpPartLen ! MimePart @ mpPartAddr !

  TIB MimePart @ mpHeaderAddr !
  MimeReadHeaders
  >IN @ mime-header-total +! mime-header-total @ 1048576 > IF MIME-HEADERS-LIMIT THROW THEN
  >IN @ MimePart @ mpHeaderLen !
  mime-digest-child @ S" Content-Type" MimePart @ FindMimeHeader NIP 0= AND IF
    S" message/rfc822" SetContentType
  ELSE ParseContentType THEN
  \ An encoded forwarded message needs decoding before a second MIME parse.
  MimePart @ mpIsMessage @ IF
    S" Content-Transfer-Encoding" MimePart @ FindMimeHeader -TRAILING
    2DUP S" base64" COMPARE-U 0= -ROT S" quoted-printable" COMPARE-U 0= OR
    IF MimePart @ mpIsMessage 0! THEN
  THEN
  ParseContentDisposition
  ParseContentID
;
\ A delimiter occupies a complete line. Look for its value in the input
\ buffer, then verify both sides. A matching substring is ordinary data.
: MimeBoundaryEnd { p end \ kind -- after kind }
  1 -> kind
  end p - 1 > IF p 2 S" --" COMPARE 0= IF 2 -> kind p 2 + -> p THEN THEN
  BEGIN p end < IF p C@ DUP 32 = SWAP 9 = OR ELSE FALSE THEN WHILE p 1+ -> p REPEAT
  p end = IF p kind EXIT THEN
  p C@ 13 = IF p 1+ -> p THEN
  p end < IF p C@ 10 = IF p 1+ kind EXIT THEN THEN
  0 0
;
: PartBoundary { \ first end ba bu p line after kind -- stop kind }
  CharAddr -> first SOURCE + -> end
  MimePart @ mpBoundaryAddr @ -> ba MimePart @ mpBoundaryLen @ -> bu
  bu 0= IF end 0 EXIT THEN
  first -> p
  BEGIN p end p - ba bu SEARCH WHILE
    DROP -> p
    p first - 1 > IF
      p 2 - -> line
      line 2 S" --" COMPARE 0= IF
        line first = IF TRUE ELSE line 1- C@ 10 = THEN IF
          p bu + end MimeBoundaryEnd -> kind -> after
          kind IF
            after TIB - >IN !
            line first > IF
              line 1- -> line
              line first > IF line 1- C@ 13 = IF line 1- -> line THEN THEN
            THEN line kind EXIT
          THEN
        THEN
      THEN
    THEN
    p 1+ -> p
  REPEAT 2DROP end 0
;

: ParseMimeX { addr u i \ mp ch rc child digest -- mp }
  CurrentHeader @ -> ch MimePart @ -> mp
  mime-digest-child @ -> digest
  FALSE NestingLevel @ 0< 0= mp 0<> AND IF
    mp mpIsMultipart @ IF DROP mp mpSubTypeAddr @ mp mpSubTypeLen @ S" digest" COMPARE-U 0= THEN
  THEN mime-digest-child !
  CurrentHeader 0! MimePart 0! NestingLevel 1+!
  addr u ['] vParseMime ['] EVALUATE-WITH CATCH -> rc
  rc IF DROP 2DROP MimePart @ FreeMimeTree ELSE -> child THEN
  digest mime-digest-child ! -1 NestingLevel +! ch CurrentHeader ! mp MimePart ! rc THROW
  i child mpIndex ! child
;

: ParseMessagePart
  CharAddr SOURCE NIP >IN @ - DUP 0= IF 2DROP EXIT THEN
  1 ParseMimeX MimePart @ mpParts ! 1 MimePart @ mpChilds# !
;
: ParseMultipartBody { \ i slot start stop kind -- }
  PartBoundary NIP 1 <> IF EXIT THEN
  MimePart @ mpParts -> slot
  BEGIN
    CharAddr -> start PartBoundary -> kind -> stop
    \ Keep empty entities (including the blank header separator). They
    \ still occupy a part number. No closing delimiter means EOF.
    i 1+ -> i
    start stop start - i ParseMimeX DUP slot ! mpNextPart -> slot
    i MimePart @ mpChilds# !
    kind 1 <>
  UNTIL
;
: ParsePlainBody
;
: Lines# { addr u \ n -- n }
  u 0 ?DO addr I + C@ 10 = IF n 1+ -> n THEN LOOP n
;
: GetMimePartMp { addr u mp \ n mp1 -- mp }
  mp -> mp1
  mp mpIsMultipart @ IF addr u " 1.{s}" STR@ -> u -> addr THEN
  BEGIN
    mp 0= IF mp1 EXIT THEN
    u 0 >
  WHILE
    0 0 addr u >NUMBER -> u -> addr D>S -> n
    BEGIN
      mp 0= IF mp1 EXIT THEN
      mp mpIndex @ n <>
    WHILE
      mp mpNextPart @ -> mp
    REPEAT
    u 0 > IF addr 1+ -> addr 
             u 1- -> u
             mp mpParts @ -> mp
          THEN
  REPEAT
  mp
;
: GetMimePart { addr u mp \ n -- addr2 u2 }
  addr u mp GetMimePartMp -> mp
  uBodySectionHeader @
  IF mp mpHeaderAddr @ mp mpHeaderLen @
  ELSE mp mpBodyAddr @ mp mpBodyLen @ THEN
;
: ParseBody
  CharAddr MimePart @ mpBodyAddr ! 
  #TIB @ >IN @ - 0 MAX MimePart @ mpBodyLen !
  MimePart @ mpIsMultipart @
  IF ParseMultipartBody 
  ELSE MimePart @ mpIsMessage @
       IF ParseMessagePart
       ELSE ParsePlainBody THEN
  THEN
;
: ParseMime ( -- mp ) \ на входе в TIB сообщение
  NestingLevel @ 0= IF mime-nodes 0! mime-header-total 0! THEN
  1 mime-nodes +!
  NestingLevel @ 16 > mime-nodes @ 256 > OR IF MIME-HEADERS-LIMIT THROW THEN
  ParseHeader
  ParseBody
  MimePart @
;
' ParseMime TO vParseMime

\ Bounded header-only entry point; body/multipart bytes are never parsed or changed.
\ Returned fields borrow the input buffer, which must outlive the returned part.
: MimeHeaderName? ( a u -- ) MimeField? 0= IF MIME-INVALID-HEADERS THROW THEN ;
: (ParseMessageHeaders) { a u max-line max-total \ start len line line-u count -- }
  a -> start a MimePart @ mpPartAddr ! u MimePart @ mpPartLen !
  a MimePart @ mpHeaderAddr ! 1 MimePart @ mpIndex ! 0 -> count
  BEGIN u WHILE
    a -> line 0 -> len
    BEGIN len u < IF a len + C@ 10 <> ELSE FALSE THEN WHILE
      len max-line 2 + < 0= IF MIME-HEADERS-LIMIT THROW THEN len 1+ -> len
    REPEAT
    len u = IF MIME-INVALID-HEADERS THROW THEN
    a len 1+ + -> a u len 1+ - -> u
    a start - max-total > IF MIME-HEADERS-LIMIT THROW THEN
    len -> line-u line-u IF line line-u + 1- C@ 13 = IF line-u 1- -> line-u THEN THEN
    line-u max-line > IF MIME-HEADERS-LIMIT THROW THEN
    line-u 0= IF
      a start - MimePart @ mpHeaderLen ! a MimePart @ mpBodyAddr ! u MimePart @ mpBodyLen ! EXIT
    THEN
    line-u 0 ?DO
      line I + C@ DUP 32 < OVER 9 <> AND SWAP 127 = OR IF MIME-INVALID-HEADERS THROW THEN
    LOOP
    line C@ DUP 32 = SWAP 9 = OR IF
      MimePart @ mpHeaderList @ 0= IF MIME-INVALID-HEADERS THROW THEN
    ELSE
      line line-u MimeHeaderName? count 1+ -> count
      count 2048 > IF MIME-HEADERS-LIMIT THROW THEN
    THEN
    line line-u ['] ParseHeaderLine EVALUATE-WITH
  REPEAT MIME-INVALID-HEADERS THROW
;
: ParseMessageHeadersLimited { a u max-line max-total \ old-mp old-header mp ior -- mp }
  max-line 1 1048577 WITHIN max-total 1 1048577 WITHIN AND 0= IF MIME-HEADERS-LIMIT THROW THEN
  MimePart @ -> old-mp CurrentHeader @ -> old-header
  /MimePart ALLOCATE THROW -> mp mp /MimePart ERASE
  mp MimePart ! mp mpHeaderList CurrentHeader !
  a u max-line max-total ['] (ParseMessageHeaders) CATCH -> ior ior IF 2DROP 2DROP THEN
  old-mp MimePart ! old-header CurrentHeader !
  ior IF mp FreeMimeHeaders ior THROW THEN mp
;
: ParseMessageHeaders ( a u -- mp ) 998 65536 ParseMessageHeadersLimited ;

\ The caller owns the buffer. Its exact length is already known, including
\ any literal dot line. Restore the caller's parser context even on failure.
: ParseMimeBuffer { a u \ mp ch level nodes total -- root }
  MimePart @ -> mp CurrentHeader @ -> ch NestingLevel @ -> level
  mime-nodes @ -> nodes mime-header-total @ -> total
  -1 NestingLevel !
  a u 1 ['] ParseMimeX CATCH
  level NestingLevel ! nodes mime-nodes ! total mime-header-total !
  ch CurrentHeader ! mp MimePart ! THROW
;
: ParseMessageText ( addr u -- mp )
  DUP 4 > IF
    2DUP + 5 - 5 " {CRLF}.{CRLF}" DUP >R STR@ COMPARE 0= R> STRFREE
    IF 3 - THEN
  THEN DUP Rfc822MessageSize !
  ParseMimeBuffer
;

: ParseMessageFile { addr u -- mp }
  addr u FILE 

  2DUP MimeField? 0=
  IF 2DROP LastFileFree \ DROP FREE THROW _LASTFILE 0!
    addr u
  " From: message_parser
To: you
Subject: {s} - not a valid message file
Message-Id: <error.stub@localhost>

not a valid message file
" STR@
  THEN

  ParseMessageText
;
: ParseMessageHandle { f -- mp }

  0 0 f REPOSITION-FILE THROW
  f FFILEO
  0 0 f REPOSITION-FILE THROW

  2DUP MimeField? 0=
  IF 2DROP LastFileFree \ DROP FREE THROW _LASTFILE 0!
  " From: message_parser
To: you
Subject: not a valid message file
Message-Id: <error.stub@localhost>

not a valid message file
" STR@
  THEN

  ParseMessageText
;
