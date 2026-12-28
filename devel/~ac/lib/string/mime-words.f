\ RFC 2047 encoded words. WH-WORD decodes one word at the start of a slice.
\ It returns the consumed length and UTF-8 bytes owned by the caller, or FALSE.
REQUIRE { lib/ext/locals.f
REQUIRE COMPARE-U ~ac/lib/string/compare-u.f
REQUIRE BASE64-STRICT-DECODE ~ac/lib/string/base64-strict.f
REQUIRE ICONV-CHECKED ~ac/lib/lin/iconv/iconv.f

: WH-HEX-VALUE ( c -- n )
  DUP 48 58 WITHIN IF 48 - EXIT THEN
  DUP 65 71 WITHIN IF 55 - EXIT THEN
  DUP 97 103 WITHIN IF 87 - EXIT THEN DROP -9965 THROW
;
: WH-SPACE? ( c -- flag ) DUP 32 = OVER 9 = OR OVER 13 = OR SWAP 10 = OR ;
: WH-SPACES? { a u -- flag }
  u 0 ?DO a I + C@ WH-SPACE? 0= IF FALSE UNLOOP EXIT THEN LOOP TRUE
;
: WH-HEX? ( c -- flag )
  DUP 48 58 WITHIN OVER 65 71 WITHIN OR SWAP 97 103 WITHIN OR
;
: WH-Q { a u \ n c mem pos -- mem len }
  0 -> n
  BEGIN n u < WHILE
    a n + C@ 61 = IF
      n 2 + u < 0= IF -9965 THROW THEN
      a n 1+ + C@ WH-HEX? a n 2 + + C@ WH-HEX? AND 0= IF -9965 THROW THEN
      n 2 + -> n
    THEN n 1+ -> n
  REPEAT
  u 1+ ALLOCATE THROW -> mem 0 -> n 0 -> pos
  BEGIN n u < WHILE
    a n + C@ -> c
    c 61 = IF
      a n 1+ + C@ WH-HEX-VALUE 16 * a n 2 + + C@ WH-HEX-VALUE + -> c
      n 2 + -> n
    ELSE c 95 = IF 32 -> c THEN THEN
    c mem pos + C! pos 1+ -> pos n 1+ -> n
  REPEAT 0 mem pos + C! mem pos
;
\ Pass only charset names to iconv, without paths or conversion modifiers.
: WH-CHARSET { a u \ c -- ca cu }
  u 1 65 WITHIN 0= IF ICONV-UNKNOWN THROW THEN
  a u S" _iso-2022-jp$ESC" COMPARE-U 0= IF S" ISO-2022-JP" EXIT THEN
  u 0 ?DO
    a I + C@ -> c
    c 48 58 WITHIN c 65 91 WITHIN OR c 97 123 WITHIN OR
    c 45 = OR c 95 = OR c 46 = OR c 58 = OR 0= IF ICONV-UNKNOWN THROW THEN
  LOOP
  a u S" cp-850" COMPARE-U 0= IF S" CP850" EXIT THEN
  a u S" dos-862" COMPARE-U 0= IF S" CP862" EXIT THEN
  a u S" utf8" COMPARE-U 0= IF S" UTF-8" EXIT THEN
  a u S" winndows1251" COMPARE-U 0= IF S" CP1251" EXIT THEN
  a u S" unicode-1-1-utf-7" COMPARE-U 0= IF S" UTF-7" EXIT THEN
  \ Mail clients commonly use these labels for the extended code pages.
  a u S" gb2312" COMPARE-U 0= IF S" GB18030" EXIT THEN
  a u S" ks_c_5601-1987" COMPARE-U 0= IF S" CP949" EXIT THEN
  a u
;
: WH-CONVERT { a u ca cu \ mem -- mem len }
  ca cu WH-CHARSET -> cu -> ca
  ca cu S" UTF-8" COMPARE-U 0= ca cu S" US-ASCII" COMPARE-U 0= OR IF
    u 1+ ALLOCATE THROW -> mem
    a mem u MOVE 0 mem u + C! mem u EXIT
  THEN
  a u ca cu S" UTF-8" ICONV-CHECKED
;
: WH-CHARSET-ERROR? ( rc -- flag ) DUP ICONV-UNKNOWN = SWAP ICONV-INVALID = OR ;
: WH-B64 { a u \ n pad fixed rc -- mem len }
  u -> n
  BEGIN n IF a n 1- + C@ [CHAR] = = ELSE FALSE THEN WHILE n 1- -> n REPEAT
  \ Recover complete bytes from encoders that leave one extra sextet.
  n 4 MOD 1 = IF
    n 5 < a n 1- + C@ BASE64-STRICT-VALUE 0< OR IF BASE64-INVALID THROW THEN
    n 1- -> n
  THEN
  n 0= IF BASE64-INVALID THROW THEN
  n NEGATE 3 AND -> pad
  n pad + u = IF a u BASE64-STRICT-DECODE EXIT THEN
  n pad + ALLOCATE THROW -> fixed
  a fixed n MOVE fixed n + pad [CHAR] = FILL
  fixed n pad + ['] BASE64-STRICT-DECODE CATCH -> rc
  fixed FREE DROP
  rc IF 2DROP rc THROW THEN
;
: WH-WORD { a u \ ca cu ta tu n xt used mem mu converted size ior -- used mem len true | false }
  u 9 < IF FALSE EXIT THEN
  a 2 S" =?" COMPARE IF FALSE EXIT THEN
  a 2 + -> ca
  ca u 2 - S" ?" SEARCH 0= IF 2DROP FALSE EXIT THEN DROP
  ca - -> cu
  cu 0= cu 64 > OR IF FALSE EXIT THEN
  cu 5 + u < 0= IF FALSE EXIT THEN
  ca cu + -> ta
  ta 2 + C@ 63 <> IF FALSE EXIT THEN
  0 -> xt
  ta 1+ C@ DUP 66 = SWAP 98 = OR IF ['] WH-B64 -> xt THEN
  ta 1+ C@ DUP 81 = SWAP 113 = OR IF ['] WH-Q -> xt THEN
  xt 0= IF FALSE EXIT THEN
  ta 3 + -> ta a u + ta - -> tu
  ta tu S" ?=" SEARCH 0= IF 2DROP FALSE EXIT THEN DROP
  DUP 2 + a - -> used ta - -> n
  n 0= n 8192 > OR IF FALSE EXIT THEN
  ta n xt CATCH DUP IF >R 2DROP R> DROP FALSE EXIT THEN DROP -> mu -> mem
  mem mu ca cu ['] WH-CONVERT CATCH -> ior
  ior IF
    2DROP 2DROP mem FREE THROW
    ior WH-CHARSET-ERROR? IF FALSE EXIT THEN ior THROW
  THEN -> size -> converted
  mem FREE THROW
  size 0 ?DO converted I + DUP C@ DUP 32 < SWAP 127 = OR IF 32 SWAP C! ELSE DROP THEN LOOP
  used converted size TRUE
;
