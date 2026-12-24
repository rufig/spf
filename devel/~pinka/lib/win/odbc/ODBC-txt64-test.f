REQUIRE ExecSQLTxt ~pinka/lib/win/odbc/ODBC-txt2.f
: ?ok 0= IF -773 THROW THEN ;
DEPTH CONSTANT initial
StartSQL ?ok CONSTANT db
\ Invalid statements must return an error before any file access.
S" UPDATE ../outside.csv SET a=1 WHERE ROWID=1" db ExecSQLTxt -7741 = ?ok
S" DELETE data.csv WHERE x=2" db ExecSQLTxt -7741 = ?ok
S" UPDATE data.csv SET a='x'" db ExecSQLTxt -7741 = ?ok
S" UPDATE data.csv SET a='x' WHERE ROWID=0" db ExecSQLTxt -7741 = ?ok
S" UPDATE data.csv SET a='x' WHERE ROWID=1; BYE" db ExecSQLTxt -7741 = ?ok
db StopSQL DEPTH initial = ?ok
.( txt64-ok ) CR
