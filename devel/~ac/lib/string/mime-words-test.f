REQUIRE WH-WORD ~ac/lib/string/mime-words.f

DEPTH CONSTANT mime-test-depth
: mime-assert ( flag -- ) 0= IF -771 THROW THEN ;
: mime-test-word { a u used expected n \ consumed mem len -- }
  a u WH-WORD mime-assert -> len -> mem -> consumed
  consumed used = mime-assert
  mem len expected n COMPARE 0= mime-assert
  mem len + C@ 0= mime-assert
  mem FREE THROW
;
: mime-test-whole ( a u expected n -- )
  2OVER NIP -ROT mime-test-word
;
: mime-test-invalid ( a u -- ) WH-WORD 0= mime-assert ;
: base64-test-strict ( a u -- )
  ['] BASE64-STRICT-DECODE CATCH BASE64-INVALID = mime-assert 2DROP
;

S" =?windows-1251?B?0uXs4CDv6PH87OA=?=" S" Тема письма" mime-test-whole
S" =?windows-1251?q?=D2=E5=EC=E0_=EF=E8=F1=FC=EC=E0?=" S" Тема письма" mime-test-whole
S" =?windows-1251?B?yuLo8uDt9uj/IOfgIDEyLjIwMjY==?=" S" Квитанция за 12.2026" mime-test-whole
S" =?windows-1251?B?yuLo8uDt9uj/IOfgIPLl8fIucGRmi?=" S" Квитанция за тест.pdf" mime-test-whole
S" =?UTF-8?B?YQ?=" S" a" mime-test-whole
S" =?UTF-8?B?YWJj?= (suffix)" 16 S" abc" mime-test-word
S" =?UTF-8?Q?bad=Z0?=" mime-test-invalid
S" =?UTF-8?B?YWJj!?=" mime-test-invalid
S" =?unknown?B?YWJj?=" mime-test-invalid
S" =?UTF-8//IGNORE?B?YWJj?=" mime-test-invalid
S" =?UTF-8?B?YWJj" mime-test-invalid
S" yuLo8uDt9uj/IOfgIDEyLjIwMjY==" base64-test-strict
S" YWJji" base64-test-strict
DEPTH mime-test-depth = mime-assert
.( MIME encoded-word tests passed ) CR BYE
