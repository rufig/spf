\ 64-bit ODBC for the SPF4 ODBC.F and odbc2.f entry points.
\ Only compile bindings when the driver manager is available.
REQUIRE { lib/ext/locals.f
REQUIRE SO ~ac/lib/ns/so-xt.f
NS-ON
GET-CURRENT CONSTANT ODBC64-WL
[DEFINED] WINAPI64: [IF]
  ALSO SO NEW: ODBC32.DLL
[ELSE]
  [DEFINED] DLFN: [IF] ALSO SO NEW: libodbc.2.dylib
  [ELSE] ALSO SO NEW: libodbc.so.2 [THEN]
[THEN]
ODBC64-WL SET-CURRENT
[DEFINED] SQLAllocEnv CONSTANT ODBC64-BUILT?
ODBC64-BUILT? [IF]
\ SQLRETURN is a signed short. SQLLEN, SQLULEN and handles are 64 bits.
: O64-RC 65535 AND 32768 XOR 32768 - ;
: O64-ENV 1 SQLAllocEnv O64-RC ;
: O64-CONN 2 SQLAllocConnect O64-RC ;
: O64-CONNECT 8 SQLDriverConnect O64-RC ;
: O64-STMT 2 SQLAllocStmt O64-RC ;
: O64-EXEC 3 SQLExecDirect O64-RC ;
: O64-NCOLS 2 SQLNumResultCols O64-RC ;
: O64-DESC 9 SQLDescribeCol O64-RC ;
: O64-FETCH 1 SQLFetch O64-RC ;
: O64-DATA 6 SQLGetData O64-RC ;
: O64-DIAG 8 SQLGetDiagRec O64-RC ;
: O64-FREESTMT 2 SQLFreeStmt O64-RC ;
: O64-DISCONNECT 1 SQLDisconnect O64-RC ;
: O64-FREECONN 1 SQLFreeConnect O64-RC ;
: O64-FREEENV 1 SQLFreeEnv O64-RC ;
[THEN]
PREVIOUS
ODBC64-WL SET-CURRENT
ODBC64-BUILT? [IF]
\ A saved Linux image can be moved to a host without unixODBC.
\ Check before the first lazy call to the driver manager.
[DEFINED] WINAPI64: [IF]
  : ODBC64? TRUE ;
[ELSE]
  [DEFINED] DLFN: [IF]
    ALSO SO NEW: libSystem.B.dylib
    : O64-SONAME S" libodbc.2.dylib" DROP ;
  [ELSE]
    ALSO SO NEW: libc.so.6
    : O64-SONAME S" libodbc.so.2" DROP ;
  [THEN]
  : ODBC64? ( -- flag )
    1 O64-SONAME 2 dlopen ?DUP IF 1 dlclose DROP TRUE ELSE FALSE THEN
  ;
  PREVIOUS
[THEN]
[ELSE]
  : ODBC64? FALSE ;
[THEN]
ODBC64-BUILT? [IF]
: SQL_OK? ( rc -- flag ) 65535 AND 2 U< ;

: SQLFreeStmt ( option stmt -- rc ) O64-FREESTMT ;

0
CELL -- odbcEnv
CELL -- odbcConn
CELL -- odbcStat
CELL -- odbcResultCols
CELL -- odbcColsIndex
CONSTANT /ODBC
0
CELL -- o64-data
CELL -- o64-len
CELL -- o64-capacity
CELL -- o64-name-len
256 -- o64-name
CONSTANT /o64-col

USER-CREATE o64-message 2000 USER-ALLOT
: SQLDumpError ( a u -- ) TYPE CR ;
VECT vSQLDumpError
' SQLDumpError TO vSQLDumpError
: O64-ERROR { rc handle kind \ len -- }
  rc SQL_OK? IF EXIT THEN
  handle IF
    0 -> len
    ^ len 1000 o64-message 6 + o64-message 1900 + o64-message
    1 handle kind O64-DIAG SQL_OK? IF
      BL o64-message 5 + C! o64-message len 999 MIN 6 + vSQLDumpError
    THEN
  THEN rc THROW
;
: SQL_Error ( rc db -- ) odbcStat @ 3 O64-ERROR ;
: SQL_ConnError ( rc db -- ) odbcConn @ 2 O64-ERROR ;

: StartSQL ( -- db flag )
  ODBC64? 0= IF 0 FALSE EXIT THEN
  /ODBC ALLOCATE THROW DUP /ODBC ERASE
  DUP odbcEnv O64-ENV SQL_OK? IF
    DUP odbcConn OVER odbcEnv @ O64-CONN SQL_OK? IF TRUE EXIT THEN
    DUP odbcEnv @ O64-FREEENV DROP
  THEN FREE THROW 0 FALSE
;
: ConnectFile { a u db -- rc }
  u 32767 > IF -1 EXIT THEN
  0 0 0 0 u a 0 db odbcConn @ O64-CONNECT
;
: ResultCols odbcResultCols @ ;
: O64-COL { n db -- col | 0 }
  n 1 db ResultCols 1+ WITHIN IF db odbcColsIndex @ n 1- /o64-col * + ELSE 0 THEN
;
: ColName ( n db -- a u )
  O64-COL ?DUP IF DUP o64-name SWAP o64-name-len @ ELSE S" " THEN
;
: Col ( n db -- a u )
  O64-COL ?DUP IF DUP o64-data @ ?DUP IF SWAP o64-len @ EXIT THEN DROP THEN S" "
;
: UnbindCols { db \ cols -- }
  db odbcColsIndex @ -> cols
  cols IF
    db ResultCols 0 ?DO
      cols I /o64-col * + o64-data @ ?DUP IF FREE THROW THEN
    LOOP
    cols FREE THROW 0 db odbcColsIndex !
  THEN
  0 db odbcResultCols !
;
: FreeStmt { db -- }
  db UnbindCols
  db odbcStat @ ?DUP IF 1 SWAP SQLFreeStmt DROP 0 db odbcStat ! THEN
;
: FreeExec { db -- }
  db FreeStmt
  db odbcConn @ ?DUP IF DUP O64-DISCONNECT DROP O64-FREECONN DROP 0 db odbcConn ! THEN
;
: StopSQL { db -- }
  db 0= IF EXIT THEN
  db FreeExec db odbcEnv @ ?DUP IF O64-FREEENV DROP THEN db FREE THROW
;
: O64-DESCRIBE { n db \ col rc -- rc }
  n db O64-COL -> col
  0 0 0 0 col o64-name-len 256 col o64-name n db odbcStat @ O64-DESC -> rc
  rc SQL_OK? IF
    col o64-name-len @ 255 > IF -1 EXIT THEN
    col o64-name-len @ 2 < IF
      [CHAR] f col o64-name C!
      n 0 <# #S #> DUP 1+ col o64-name-len ! col o64-name 1+ SWAP MOVE
    THEN
  THEN rc
;
: O64-COLS { db \ size cols rc -- rc }
  db odbcResultCols db odbcStat @ O64-NCOLS -> rc
  rc SQL_OK? 0= IF 0 db odbcResultCols ! rc EXIT THEN
  db ResultCols 0= IF 0 EXIT THEN
  db ResultCols /o64-col * -> size
  size ALLOCATE THROW -> cols cols size ERASE cols db odbcColsIndex !
  db ResultCols 0 DO
    I 1+ db O64-DESCRIBE DUP SQL_OK? 0= IF UNLOOP EXIT THEN DROP
  LOOP 0
;
: ExecSQL { a u db \ rc -- rc }
  db FreeStmt
  db odbcStat db odbcConn @ O64-STMT DUP SQL_OK? 0= IF EXIT THEN DROP
  u a db odbcStat @ O64-EXEC -> rc
  rc SQL_OK? IF db O64-COLS DUP SQL_OK? 0= IF EXIT THEN DROP THEN rc
;
\ SQLGetData reads character data in column order. Keep each column
\ address valid until the next fetch, including a writable zero for NULL.
: O64-READ { n db \ col len buf size rc used room -- }
  n db O64-COL -> col 0 -> used
  col o64-capacity @ -> size col o64-data @ -> buf
  BEGIN
    size used - 2 < IF
      size 2* 4096 MAX -> size
      buf IF buf size RESIZE ELSE size ALLOCATE THEN THROW -> buf
      buf col o64-data ! size col o64-capacity !
    THEN
    0 buf used + C! 0 -> len
    size used - -> room
    ^ len room buf used + 1 n db odbcStat @ O64-DATA -> rc
    rc 100 = IF used col o64-len ! EXIT THEN
    rc db SQL_Error
    len -1 = IF 0 buf C! 0 col o64-len ! EXIT THEN
    buf used + ASCIIZ> NIP DUP 0= IF DROP used col o64-len ! EXIT THEN
    used + -> used
    rc 1 <> len -4 <> len room < AND OR IF used col o64-len ! EXIT THEN
  AGAIN
;
: NextRow { db \ rc -- flag }
  db odbcStat @ O64-FETCH -> rc
  rc 100 = IF FALSE EXIT THEN
  rc db SQL_Error
  db ResultCols 0 ?DO I 1+ db O64-READ LOOP TRUE
;
[THEN]
