REQUIRE ODBC64? ~ac/lib/win/odbc/odbc2.f
: ?ok 0= IF -773 THROW THEN ;
ODBC64? ?ok
DEPTH CONSTANT initial
0 SQL_OK? ?ok 1 SQL_OK? ?ok -1 SQL_OK? 0= ?ok
VARIABLE got-state
: remember-state NIP 5 > got-state ! ;
' remember-state TO vSQLDumpError
StartSQL ?ok CONSTANT db
db odbcEnv @ 0<> ?ok db odbcConn @ 0<> ?ok
: missing S" Driver={SPF64-missing-test-driver};" db ConnectFile db SQL_ConnError ;
' missing CATCH -1 = ?ok got-state @ ?ok
db FreeExec db StopSQL
DEPTH initial = ?ok
.( odbc64-ok ) CR
