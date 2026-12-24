\ SPF64 port of ODBC-txt2.f. SQL text is data, never Forth source.
REQUIRE ConnectFile ~ac/lib/win/odbc/odbc2.f
REQUIRE FIND-FILES-R ~ac/lib/win/file/findfile-r.f

USER ot-db
USER ot-table
USER ot-new
USER ot-bak
USER ot-copy
USER ot-sql
USER ot-select
USER ot-changes
USER ot-where
USER ot-where-len
USER ot-rowid
USER ot-update
USER ot-columns
USER ot-input
USER ot-output
USER ot-backup
USER ot-own-new
USER ot-own-copy
USER ot-buffer
1048576 CONSTANT OT-LINE-MAX
: OT-INVALID -7741 THROW ;

\ A cursor over the original SQL or over a single delimited line.
USER ot-p
USER ot-left
: OT-SOURCE ( a u -- ) ot-left ! ot-p ! ;
: OT-REST ot-p @ ot-left @ ;
: OT-PEEK ot-left @ IF ot-p @ C@ ELSE 0 THEN ;
: OT-ADVANCE ot-left @ 0= IF OT-INVALID THEN 1 ot-p +! -1 ot-left +! ;
: OT-SPACE BEGIN OT-PEEK DUP 0<> SWAP BL > 0= AND WHILE OT-ADVANCE REPEAT ;
: OT-QUOTE? DUP 34 = SWAP 39 = OR ;
: OT-UNTIL { ch \ start -- a u }
  ot-p @ -> start
  BEGIN ot-left @ OT-PEEK ch <> AND WHILE OT-ADVANCE REPEAT
  start ot-p @ start -
;
: OT-WORD { \ start -- a u }
  OT-SPACE ot-p @ -> start
  BEGIN OT-PEEK BL > WHILE OT-ADVANCE REPEAT start ot-p @ start -
;
: OT-EXPECT OT-WORD COMPARE IF OT-INVALID THEN ;
: OT-QUOTED OT-PEEK OT-ADVANCE OT-UNTIL OT-ADVANCE ;
: OT-VALUE { \ start -- a u }
  OT-SPACE OT-PEEK OT-QUOTE? IF OT-QUOTED EXIT THEN
  ot-p @ -> start
  BEGIN OT-PEEK BL > OT-PEEK 44 <> AND WHILE OT-ADVANCE REPEAT
  start ot-p @ start - DUP 0= IF OT-INVALID THEN
;
: OT-NAME { \ a u -- a u }
  OT-SPACE OT-PEEK OT-QUOTE? IF OT-QUOTED ELSE 61 OT-UNTIL -TRAILING THEN
  -> u -> a OT-SPACE OT-PEEK 61 <> u 0= OR IF OT-INVALID THEN OT-ADVANCE
  a u
;
\ SET values and names refer to the private copy of the query.
0
CELL -- ot.next
CELL -- ot.key
CELL -- ot.klen
CELL -- ot.val
CELL -- ot.vlen
CELL -- ot.index
CONSTANT /ot-change
: OT-SET { \ item -- }
  S" SET" OT-EXPECT
  BEGIN
    /ot-change ALLOCATE THROW -> item
    ot-changes @ item ot.next ! item ot-changes ! 0 item ot.index !
    OT-NAME item ot.klen ! item ot.key !
    OT-VALUE item ot.vlen ! item ot.val !
    OT-SPACE OT-PEEK 44 =
  WHILE OT-ADVANCE REPEAT
;
: OT-BIND { a u i \ item -- }
  ot-changes @ -> item
  BEGIN item WHILE
    a u item ot.key @ item ot.klen @ COMPARE 0= IF i item ot.index ! THEN
    item ot.next @ -> item
  REPEAT
;
: OT-CHANGE { i \ item -- a u true | false }
  ot-changes @ -> item
  BEGIN item WHILE
    item ot.index @ i = IF item ot.val @ item ot.vlen @ TRUE EXIT THEN
    item ot.next @ -> item
  REPEAT FALSE
;
: OT-PATH { a u \ s -- str }
  ot-table @ STR@ >STR -> s a u s STR+ s
;
: OT-TABLE-NAME { \ a u c -- }
  OT-WORD -> u -> a
  u 2 > IF a C@ 91 = a u + 1- C@ 93 = AND IF a 1+ -> a u 2- -> u THEN THEN
  u 0= IF OT-INVALID THEN
  a C@ 46 = a u + 1- C@ 46 = OR IF OT-INVALID THEN
  u 0 DO
    a I + C@ -> c
    c 48 58 WITHIN c 32 OR 97 123 WITHIN OR c 127 > OR
    c 45 = OR c 46 = OR c 95 = OR 0= IF OT-INVALID THEN
  LOOP
  a u >STR ot-table !
  S" .New" OT-PATH ot-new ! S" .bak" OT-PATH ot-bak !
  S" .bak.New" OT-PATH ot-copy !
;
: OT-WHERE { \ n quote ch -- }
  S" WHERE" OT-EXPECT OT-SPACE
  OT-REST -TRAILING DUP IF 2DUP + 1- C@ 59 = IF 1- -TRAILING THEN THEN
  DUP 0= IF OT-INVALID THEN ot-where-len ! ot-where !
  ot-where @ ot-where-len @ OT-SOURCE
  0 -> quote
  BEGIN ot-left @ WHILE
    OT-PEEK -> ch
    quote IF ch quote = IF 0 -> quote THEN ELSE
      ch OT-QUOTE? IF ch -> quote THEN
      ch 59 = IF OT-INVALID THEN
    THEN OT-ADVANCE
  REPEAT quote IF OT-INVALID THEN
  ot-update @ 0= IF EXIT THEN
  ot-where @ ot-where-len @ OT-SOURCE
  OT-REST 5 MIN S" ROWID" COMPARE IF EXIT THEN
  5 0 DO OT-ADVANCE LOOP OT-SPACE OT-PEEK 61 <> IF EXIT THEN OT-ADVANCE
  0 0 OT-VALUE >NUMBER IF OT-INVALID THEN DROP IF OT-INVALID THEN -> n
  OT-SPACE ot-left @ n 1 < OR IF OT-INVALID THEN n ot-rowid !
;

\ Exclusive siblings guard concurrent writers. Never delete the original
\ before replacement, or remove a temporary file belonging to another call.
[DEFINED] WINAPI64: [IF]
  [UNDEFINED] CreateFileW [IF] 7 WINAPI64: CreateFileW KERNEL32.DLL [THEN]
  [UNDEFINED] MoveFileExW [IF] 3 WINAPI64: MoveFileExW KERNEL32.DLL [THEN]
  : OT-CREATE { s \ wide fd rc -- fd }
    s STR@ FF64-WIDE -> wide
    0 128 1 0 0 0x40000000 wide CreateFileW -> fd
    fd -1 = IF GetLastError ELSE 0 THEN -> rc wide FREE DROP rc THROW fd
  ;
  : OT-REPLACE { src dst \ a b rc -- }
    src STR@ FF64-WIDE -> a dst STR@ FF64-WIDE -> b
    1 b a MoveFileExW IF 0 ELSE GetLastError THEN -> rc
    a FREE DROP b FREE DROP rc THROW
  ;
[ELSE]
  NS-ON
  [DEFINED] DLFN: [IF]
    ALSO SO NEW: libSystem.B.dylib
    16779778 CONSTANT OT-EXCLUSIVE
  [ELSE]
    ALSO SO NEW: libc.so.6
    524482 CONSTANT OT-EXCLUSIVE
  [THEN]
  : OT-CREATE ( s -- fd )
    STR@ DROP 384 OT-EXCLUSIVE ROT 3 open
    DUP 0x80000000 AND IF DROP (errno) THROW THEN
  ;
  : OT-REPLACE ( src dst -- )
    STR@ DROP SWAP STR@ DROP 2 rename IF (errno) THROW THEN
  ;
  PREVIOUS
[THEN]
: OT-CLOSE ( slot -- ) DUP @ SWAP -1 SWAP ! CLOSE-FILE THROW ;
: OT-BACKUP
  ot-table @ FF64-KIND 1 <> IF OT-INVALID THEN
  ot-new @ OT-CREATE ot-output ! TRUE ot-own-new !
  ot-table @ STR@ R/O OPEN-FILE-SHARED THROW ot-input !
  ot-copy @ OT-CREATE ot-backup ! TRUE ot-own-copy !
  BEGIN ot-buffer @ OT-LINE-MAX ot-input @ READ-FILE THROW DUP WHILE
    ot-buffer @ SWAP ot-backup @ WRITE-FILE THROW
  REPEAT DROP
  ot-input OT-CLOSE ot-backup OT-CLOSE
  ot-copy @ ot-bak @ OT-REPLACE FALSE ot-own-copy !
;
: OT-WRITE ot-output @ WRITE-FILE THROW ;
: OT-EOL CRLF OT-WRITE ;
: OT-FIELD! { a u i -- }
  i 1 <> IF S" ;" OT-WRITE THEN
  u IF
    u 0 DO a I + C@ DUP 34 = OVER 13 = OR SWAP 10 = OR IF OT-INVALID THEN LOOP
    S' "' OT-WRITE a u OT-WRITE S' "' OT-WRITE
  THEN
;
: OT-FIELD ( -- a u )
  OT-SPACE
  OT-PEEK OT-QUOTE? IF OT-QUOTED OT-SPACE ELSE 59 OT-UNTIL -TRAILING THEN
  ot-left @ IF OT-PEEK 59 <> IF OT-INVALID THEN OT-ADVANCE THEN
;
\ Keep unread bytes between calls. Some SPF64 file backends report a
\ zero-length line at the buffer limit. Never treat that as an empty row.
USER ot-start
USER ot-end
: OT-LINE { a u -- flag }
  u IF a u + 1- C@ 13 = IF u 1- -> u THEN THEN
  u OT-LINE-MAX < 0= IF OT-INVALID THEN
  a u OT-SOURCE TRUE
;
: OT-READ { \ buf pos n -- flag }
  ot-buffer @ -> buf ot-start @ -> pos
  BEGIN
    BEGIN pos ot-end @ < WHILE
      buf pos + C@ 10 = IF
        buf ot-start @ + pos ot-start @ - pos 1+ ot-start ! OT-LINE EXIT
      THEN
      pos 1+ -> pos
    REPEAT
    ot-end @ ot-start @ - -> pos
    pos OT-LINE-MAX > IF OT-INVALID THEN
    ot-start @ IF buf ot-start @ + buf pos MOVE THEN
    0 ot-start ! pos ot-end !
    buf pos + OT-LINE-MAX 2 + pos - ot-input @ READ-FILE THROW -> n
    n 0= IF
      pos 0= IF FALSE EXIT THEN
      pos ot-start ! buf pos OT-LINE EXIT
    THEN
    n ot-end +!
  AGAIN
;
: OT-SELECT { \ s -- }
  S" SELECT * FROM [" >STR -> s s ot-select !
  ot-table @ STR@ s STR+ S" ] WHERE " s STR+
  ot-update @ 0= IF S" NOT(" s STR+ THEN
  ot-where @ ot-where-len @ s STR+
  ot-update @ 0= IF S" )" s STR+ THEN
  s STR@ ot-db @ ExecSQL ot-db @ SQL_Error
  ot-db @ ResultCols 0= IF OT-INVALID THEN
;
: OT-DELETE { \ db -- }
  ot-db @ -> db OT-SELECT
  db ResultCols 0 DO I 1+ db ColName I 1+ OT-FIELD! LOOP OT-EOL
  BEGIN db NextRow WHILE
    db ResultCols 0 DO I 1+ db Col I 1+ OT-FIELD! LOOP OT-EOL
  REPEAT
;
: OT-HEADER { \ count item -- }
  OT-READ 0= IF OT-INVALID THEN OT-REST OT-WRITE OT-EOL
  0 -> count
  BEGIN ot-left @ WHILE
    count 1+ -> count OT-FIELD count OT-BIND
  REPEAT
  count ot-columns !
  ot-changes @ -> item
  BEGIN item WHILE
    item ot.index @ 0= IF OT-INVALID THEN item ot.next @ -> item
  REPEAT
;
: OT-MATCH? { \ a u -- flag }
  OT-REST -> u -> a
  ot-columns @ 0 DO
    I 1+ ot-db @ Col OT-FIELD -TRAILING COMPARE IF a u OT-SOURCE FALSE UNLOOP EXIT THEN
  LOOP a u OT-SOURCE TRUE
;
: OT-UPDATE-ROW { \ a u -- }
  ot-columns @ 0 DO
    OT-FIELD -> u -> a
    I 1+ OT-CHANGE 0= IF
      ot-rowid @ IF a u ELSE I 1+ ot-db @ Col THEN
    THEN I 1+ OT-FIELD!
  LOOP ot-left @ IF OT-INVALID THEN OT-EOL
;
: OT-UPDATE { \ row more match -- }
  ot-bak @ STR@ R/O OPEN-FILE-SHARED THROW ot-input !
  0 ot-start ! 0 ot-end !
  OT-HEADER 0 -> row FALSE -> more
  ot-rowid @ 0= IF
    OT-SELECT ot-db @ ResultCols ot-columns @ <> IF OT-INVALID THEN
    ot-db @ NextRow -> more
  THEN
  BEGIN OT-READ WHILE
    row 1+ -> row
    ot-rowid @ IF row ot-rowid @ = ELSE more IF OT-MATCH? ELSE FALSE THEN THEN -> match
    match IF
      OT-UPDATE-ROW
      ot-rowid @ 0= IF ot-db @ NextRow -> more THEN
    ELSE OT-REST OT-WRITE OT-EOL THEN
  REPEAT
  more IF OT-INVALID THEN ot-input OT-CLOSE
;

: OT-REWRITE
  \ FreeStmt may release the buffer that supplied the original SQL.
  OT-REST >STR DUP ot-sql ! STR@ OT-SOURCE
  ot-update @ 0= IF S" FROM" OT-EXPECT THEN
  OT-TABLE-NAME ot-update @ IF OT-SET THEN OT-WHERE
  \ Allow room for a CRLF at the end of the last data row.
  OT-LINE-MAX 2 + ALLOCATE THROW ot-buffer !
  ot-db @ FreeStmt OT-BACKUP
  ot-update @ IF OT-UPDATE ELSE OT-DELETE THEN
  ot-db @ FreeStmt ot-output OT-CLOSE
  ot-new @ ot-table @ OT-REPLACE FALSE ot-own-new !
;
: OT-FREE-STR ( slot -- ) DUP @ ?DUP IF STRFREE THEN 0 SWAP ! ;
: OT-CLEAN
  ot-select @ IF ot-db @ FreeStmt THEN
  ot-input @ -1 <> IF ot-input @ CLOSE-FILE DROP THEN
  ot-output @ -1 <> IF ot-output @ CLOSE-FILE DROP THEN
  ot-backup @ -1 <> IF ot-backup @ CLOSE-FILE DROP THEN
  ot-own-new @ IF ot-new @ STR@ DELETE-FILE DROP THEN
  ot-own-copy @ IF ot-copy @ STR@ DELETE-FILE DROP THEN
  ot-table OT-FREE-STR ot-new OT-FREE-STR ot-bak OT-FREE-STR
  ot-sql OT-FREE-STR ot-copy OT-FREE-STR ot-select OT-FREE-STR
  BEGIN ot-changes @ ?DUP WHILE DUP ot.next @ ot-changes ! FREE DROP REPEAT
  ot-buffer @ ?DUP IF FREE DROP THEN 0 ot-buffer ! 0 ot-db !
;
: ExecSQLTxt { a u db \ op n -- rc }
  ot-db @ IF -7741 EXIT THEN
  a u OT-SOURCE OT-WORD -> n -> op
  op n S" UPDATE" COMPARE 0= ot-update !
  ot-update @ 0= op n S" DELETE" COMPARE 0<> AND IF a u db ExecSQL EXIT THEN
  db ot-db ! 0 ot-rowid ! FALSE ot-own-new ! FALSE ot-own-copy !
  -1 ot-input ! -1 ot-output ! -1 ot-backup !
  ['] OT-REWRITE CATCH DUP IF DUP SQL_OK? IF DROP -7741 THEN THEN OT-CLEAN
;
