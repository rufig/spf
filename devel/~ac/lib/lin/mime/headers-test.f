REQUIRE CASE lib/ext/case.f
REQUIRE CASE lib/ext/case.f
REQUIRE STR@ ~ac/lib/str5.f
REQUIRE COMPARE-U ~ac/lib/string/compare-u.f
VARIABLE mh-allocations VARIABLE mh-attempt VARIABLE mh-fail
: ALLOCATE ( u -- a ior )
  1 mh-attempt +! mh-fail @ DUP IF mh-attempt @ = ELSE DROP FALSE THEN
  IF DROP 0 -59 EXIT THEN
  ALLOCATE DUP 0= IF 1 mh-allocations +! THEN
;
: FREE ( a -- ior ) FREE DUP 0= IF -1 mh-allocations +! THEN ;
REQUIRE ParseMessageHeaders ~ac/lib/lin/mime/mime.f
DEPTH CONSTANT mh-test-depth
: MH-ASSERT 0= IF -9989 THROW THEN ;
\ Fixture notation: ~ = CR, | = LF, ^ = HTAB; no dependency on acTCP's literals.
: MH-EXPAND { a u \ s p -- s }
  a u >STR -> s s STR@ DROP -> p
  u 0 ?DO p I + C@ CASE
    126 OF 13 p I + C! ENDOF 124 OF 10 p I + C! ENDOF 94 OF 9 p I + C! ENDOF
  ENDCASE LOOP s
;
: MH-CRLF ( -- a u ) S" Message-ID: <x@test>~|Subject: folded~|^value~|Content-Type: multipart/mixed; boundary=x~|~|body" ;
: MH-LF ( -- a u ) S" Message-ID: <x@test>|Subject: folded|^value||body" ;
: MH-CHECK { a u expected eu \ mp input wanted -- }
  a u MH-EXPAND -> input expected eu MH-EXPAND -> wanted
  input STR@ ParseMessageHeaders -> mp
  S" Message-ID" mp FindMimeHeader S" <x@test>" COMPARE 0= MH-ASSERT
  S" subject" mp FindMimeHeader wanted STR@ COMPARE 0= MH-ASSERT
  mp mpBodyAddr @ mp mpBodyLen @ S" body" COMPARE 0= MH-ASSERT
  mp mpParts @ 0= MH-ASSERT mp FreeMimeHeaders input STRFREE wanted STRFREE
;
: MH-BAD { a u code \ input -- }
  a u MH-EXPAND -> input
  input STR@ ['] ParseMessageHeaders CATCH code = MH-ASSERT 2DROP input STRFREE
  MimePart @ 123 = MH-ASSERT CurrentHeader @ 456 = MH-ASSERT
  mh-allocations @ 0= MH-ASSERT
;
CREATE mh-long 1100 ALLOT
: MH-LIMITED { \ input mp rc -- }
  123 MimePart ! 456 CurrentHeader !
  S" Subject: " >STR -> input
  mh-long 1100 65 FILL mh-long 1100 input STR+
  S" ~|~|body" MH-EXPAND >R R@ STR@ input STR+ R> STRFREE
  input STR@ 2048 4096 ParseMessageHeadersLimited -> mp
  S" Subject" mp FindMimeHeader NIP 1100 = MH-ASSERT mp FreeMimeHeaders
  input STR@ ['] ParseMessageHeaders CATCH MIME-HEADERS-LIMIT = MH-ASSERT 2DROP
  input STR@ 2048 512 ['] ParseMessageHeadersLimited CATCH -> rc
  rc MIME-HEADERS-LIMIT = MH-ASSERT 2DROP 2DROP input STRFREE
  MimePart @ 123 = MH-ASSERT CurrentHeader @ 456 = MH-ASSERT
  mh-allocations @ 0= MH-ASSERT
;
: MH-LEGACY { \ input mp -- }
  S" From: a@test~|Content-Type: text/plain; Charset=utf-8~|Subject: folded~|^value~|~|body" MH-EXPAND -> input
  input STR@ ParseMessageText -> mp
  mp mpParts @ 0= MH-ASSERT
  mp mpCharsetAddr @ mp mpCharsetLen @ S" utf-8" COMPARE 0= MH-ASSERT
  S" Subject" mp FindMimeHeader S" folded~|^value" MH-EXPAND >R R@ STR@ COMPARE 0= MH-ASSERT R> STRFREE
  mp FreeMimeHeaders input STRFREE
;
\ Whole-message tests. Check slices of the original bytes, not just CATCH.
: MH-BODY { mp a u -- }
  mp mpBodyAddr @ mp mpBodyLen @ a u COMPARE 0= MH-ASSERT
;
: MH-MULTI ( -- a u )
  S" Content-Type: multipart/mixed; boundary=part42~|~|preface~|--part42~|~|not part42 or --part42x~|--part42-extra~|--part42~|Content-Type: message/rfc822~|~|From: a@b~|~|inner~|--part42-- ^~|epilogue"
;
: MH-NESTED { \ s m a b t -- }
  MH-MULTI MH-EXPAND -> s s STR@ ParseMimeBuffer -> m
  m mpChilds# @ 2 = MH-ASSERT m mpParts @ -> a
  S" not part42 or --part42x~|--part42-extra" MH-EXPAND -> t
  a t STR@ MH-BODY t STRFREE
  a mpNextPart @ -> b b mpIndex @ 2 = MH-ASSERT b mpNextPart @ 0= MH-ASSERT
  b mpParts @ S" inner" MH-BODY
  b mpParts @ mpLevel @ 2 = MH-ASSERT
  m FreeMimeTree s STRFREE
;
: MH-FAIL-TREE { \ s n rc -- }
  MH-MULTI MH-EXPAND -> s
  0 mh-attempt ! s STR@ ParseMimeBuffer FreeMimeTree mh-attempt @ -> n
  n 1+ 1 DO
    0 mh-attempt ! I mh-fail !
    s STR@ ['] ParseMimeBuffer CATCH -> rc
    rc -59 = MH-ASSERT 2DROP 0 mh-fail !
    mh-allocations @ 0= MH-ASSERT
    MimePart @ 123 = CurrentHeader @ 456 = AND MH-ASSERT
  LOOP s STRFREE
;
: MH-ARCHIVE { \ s m -- }
  S" Content-Type: multipart/mixed; boundary=abc||--abc||one|--abc||two" MH-EXPAND -> s
  s STR@ ParseMimeBuffer -> m m mpChilds# @ 2 = MH-ASSERT
  m mpParts @ S" one" MH-BODY m mpParts @ mpNextPart @ S" two" MH-BODY
  m FreeMimeTree s STRFREE
  S" Content-Type: multipart/mixed; boundary=abc||--abc||one|--abc|" MH-EXPAND -> s
  s STR@ ParseMimeBuffer -> m m mpChilds# @ 2 = MH-ASSERT
  m mpParts @ mpNextPart @ mpBodyLen @ 0= MH-ASSERT m FreeMimeTree s STRFREE
  S" From: a@b~|~|hello~|.~|" MH-EXPAND -> s
  s STR@ ParseMimeBuffer -> m m mpBodyLen @ 10 = MH-ASSERT m FreeMimeTree
  s STR@ ParseMessageText -> m m mpBodyLen @ 7 = MH-ASSERT m FreeMimeTree s STRFREE
  S" Content-Type: multipart/mixed; name=`note;x`; BoUnDaRy=`A-1`~|~|--A-1~|~|--A-1~|Content-Type: text/plain~|no separator~|--A-1--" MH-EXPAND -> s
  s STR@ 0 ?DO DUP I + DUP C@ 96 = IF 34 SWAP C! ELSE DROP THEN LOOP DROP
  s STR@ ParseMimeBuffer -> m m mpChilds# @ 2 = MH-ASSERT
  m mpNameAddr @ m mpNameLen @ S" note;x" COMPARE 0= MH-ASSERT
  m mpParts @ mpBodyLen @ 0= MH-ASSERT
  m mpParts @ mpNextPart @ S" no separator" MH-BODY
  m FreeMimeTree s STRFREE
  S" Content-Type: multipart/digest||--d||From: a@b||first|--d--" MH-EXPAND -> s
  s STR@ ParseMimeBuffer -> m m mpParts @ 0= MH-ASSERT m FreeMimeTree s STRFREE
  S" Content-Type: multipart/digest; boundary=d||--d||From: a@b||first|--d--" MH-EXPAND -> s
  s STR@ ParseMimeBuffer -> m m mpParts @ mpParts @ S" first" MH-BODY
  m FreeMimeTree s STRFREE
  S" Content-Type: message/rfc822|Content-Disposition: attachment||From: a@b||first|next|" MH-EXPAND -> s
  s STR@ ParseMimeBuffer -> m m mpParts @ mpBodyLen @ 11 = MH-ASSERT
  m mpBodyAddr @ m mpBodyLen @ Lines# 4 = MH-ASSERT m FreeMimeTree s STRFREE
  S" Content-Type: message/rfc822||" MH-EXPAND -> s
  s STR@ ParseMimeBuffer -> m m mpParts @ 0= MH-ASSERT m FreeMimeTree s STRFREE
  S" Content-Type: message/rfc822|Content-Transfer-Encoding: base64||YWJj" MH-EXPAND -> s
  s STR@ ParseMimeBuffer -> m m mpParts @ 0= MH-ASSERT m FreeMimeTree s STRFREE
  S" X-Long: " >STR -> s
  10 0 DO mh-long 1100 s STR+ LOOP
  S" ~|Content-Type: multipart/mixed; boundary=XXX~|~|--XXX~|~|" MH-EXPAND >R
  R@ STR@ s STR+ R> STRFREE
  10 0 DO mh-long 1100 s STR+ LOOP
  S" tail~|--XXX--" MH-EXPAND >R R@ STR@ s STR+ R> STRFREE
  s STR@ ParseMimeBuffer -> m
  S" X-Long" m FindMimeHeader NIP 11000 = MH-ASSERT
  m mpParts @ mpBodyLen @ 11004 = MH-ASSERT
  m mpParts @ mpBodyAddr @ 11000 + 4 S" tail" COMPARE 0= MH-ASSERT
  m FreeMimeTree s STRFREE
;
: MH-TREE-LIMIT { \ s line -- }
  S" " >STR -> s
  S" Content-Type: message/rfc822~|~|" MH-EXPAND -> line
  16 0 DO line STR@ s STR+ LOOP
  s STR@ ParseMimeBuffer FreeMimeTree
  line STR@ s STR+ S" Subject: end" s STR+ line STRFREE
  s STR@ ['] ParseMimeBuffer CATCH MIME-HEADERS-LIMIT = MH-ASSERT 2DROP
  s STRFREE
  S" Content-Type: multipart/mixed; boundary=b||" MH-EXPAND -> s
  S" --b||part|" MH-EXPAND -> line
  255 0 DO line STR@ s STR+ LOOP
  s STR@ ParseMimeBuffer DUP mpChilds# @ 255 = MH-ASSERT FreeMimeTree
  line STR@ s STR+ line STRFREE
  s STR@ ['] ParseMimeBuffer CATCH MIME-HEADERS-LIMIT = MH-ASSERT 2DROP
  s STRFREE
  MimePart @ 123 = MH-ASSERT CurrentHeader @ 456 = MH-ASSERT
  mh-allocations @ 0= MH-ASSERT
;
: MH-TEST { \ saved-mp saved-header saved-ltl -- }
  MimePart @ -> saved-mp CurrentHeader @ -> saved-header LTL @ -> saved-ltl
  123 MimePart ! 456 CurrentHeader !
  1000 0 DO
    1 LTL ! MH-CRLF S" folded~|^value" MH-CHECK
    2 LTL ! MH-LF S" folded|^value" MH-CHECK
    mh-allocations @ 0= MH-ASSERT
  LOOP
  MimePart @ 123 = MH-ASSERT CurrentHeader @ 456 = MH-ASSERT
  S" " MIME-INVALID-HEADERS MH-BAD
  S" orphan~|~|" MIME-INVALID-HEADERS MH-BAD
  S"  orphan~|~|" MIME-INVALID-HEADERS MH-BAD
  S" Subject: unterminated" MIME-INVALID-HEADERS MH-BAD
  S" Bad Name: value||" MIME-INVALID-HEADERS MH-BAD
  mh-long 1100 65 FILL mh-long 1100 MIME-HEADERS-LIMIT MH-BAD
  5 1 DO 0 mh-attempt ! I mh-fail ! MH-CRLF -59 MH-BAD LOOP 0 mh-fail !
  MH-LEGACY
  MH-LIMITED
  MH-FAIL-TREE MH-TREE-LIMIT MH-NESTED MH-ARCHIVE
  mh-allocations @ 0= MH-ASSERT
  saved-ltl LTL ! saved-mp MimePart ! saved-header CurrentHeader !
;
MH-TEST DEPTH mh-test-depth = MH-ASSERT .( MIME header tests passed) CR BYE
