\ Checked Base64 decoding. The caller frees the returned buffer.
REQUIRE { lib/ext/locals.f

-9965 CONSTANT BASE64-INVALID

: BASE64-STRICT-VALUE ( c -- n )
  DUP [CHAR] A [CHAR] Z 1+ WITHIN IF [CHAR] A - EXIT THEN
  DUP [CHAR] a [CHAR] z 1+ WITHIN IF [CHAR] a - 26 + EXIT THEN
  DUP [CHAR] 0 [CHAR] 9 1+ WITHIN IF [CHAR] 0 - 52 + EXIT THEN
  DUP [CHAR] + = IF DROP 62 EXIT THEN
  DUP [CHAR] / = IF DROP 63 EXIT THEN
  [CHAR] = = IF -2 ELSE -1 THEN
;

: BASE64-STRICT-DECODE { addr u \ out pos index v0 v1 v2 v3 -- out len }
  u 0< u 4 MOD 0<> OR IF BASE64-INVALID THROW THEN
  u 4 / 3 * 1+ ALLOCATE THROW -> out out -> pos 0 -> index
  BEGIN index u < WHILE
    addr index + C@ BASE64-STRICT-VALUE -> v0
    addr index 1+ + C@ BASE64-STRICT-VALUE -> v1
    addr index 2 + + C@ BASE64-STRICT-VALUE -> v2
    addr index 3 + + C@ BASE64-STRICT-VALUE -> v3
    v0 0< v1 0< OR v2 -1 = OR v3 -1 = OR
    IF out FREE THROW BASE64-INVALID THROW THEN
    v2 -2 = v3 -2 = OR index 4 + u <> AND
    IF out FREE THROW BASE64-INVALID THROW THEN
    v0 2 LSHIFT v1 4 RSHIFT OR pos C! pos 1+ -> pos
    v2 -2 <>
    IF
      v1 15 AND 4 LSHIFT v2 2 RSHIFT OR pos C! pos 1+ -> pos
      v3 -2 <>
      IF v2 3 AND 6 LSHIFT v3 OR pos C! pos 1+ -> pos THEN
    ELSE v3 -2 <> IF out FREE THROW BASE64-INVALID THROW THEN THEN
    index 4 + -> index
  REPEAT
  0 pos C! out pos out -
;
