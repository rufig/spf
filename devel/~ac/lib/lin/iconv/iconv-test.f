REQUIRE ICONV-CHECKED ~ac/lib/lin/iconv/iconv.f
DEPTH CONSTANT ic-depth
: ic-assert 0= IF -9988 THROW THEN ;
CREATE ic-cp 163 C, 243 C, 100 C, 159 C,
CREATE ic-result 197 C, 129 C, 195 C, 179 C, 100 C, 197 C, 186 C,
CREATE ic-bad 195 C, 0 C, 65 C,
: ic-check { \ p n -- }
  ic-cp 4 S" WINDOWS-1250?" 1- S" UTF-8!" 1- ICONV-CHECKED -> n -> p
  p n ic-result 7 COMPARE 0= ic-assert p n + C@ 0= ic-assert p FREE THROW
  ic-result 7 S" UTF-8" S" WINDOWS-1250" ICONV-CHECKED -> n -> p
  p n ic-cp 4 COMPARE 0= ic-assert p FREE THROW
  S" " S" UTF-8" S" UTF-8" ICONV-CHECKED 0= ic-assert FREE THROW
  ic-bad 1 S" UTF-8" S" UTF-8" ['] ICONV-CHECKED CATCH ICONV-INVALID = ic-assert 2DROP 2DROP 2DROP
  ic-bad 1 S" X-UNKNOWN-TEST" S" UTF-8" ['] ICONV-CHECKED CATCH ICONV-UNKNOWN = ic-assert 2DROP 2DROP 2DROP
  ic-bad 1 S" UTF-8" S" UTF-8" ICONV -> n -> p
  n 1 = ic-assert p C@ 195 = ic-assert p 1+ C@ 0= ic-assert p FREE THROW
;
: ic-loop 100 0 DO ic-check LOOP ;
ic-loop DEPTH ic-depth = ic-assert .( iconv tests passed) CR BYE
