\ Forth Test Lexicon
\ An implementation for the well-known syntax: `t{ ... -> ... }t`
\ Example:
\   t{ 2 3 + -> 5 }t
\
\ 2023, 2024, 2026-12-14 ruv

REQUIRE-WORD [ignore-lettercase] lib/ext/lettercase.f   [ignore-lettercase]

require-word 2value lib/include/double.f
require-word value( lib/ext/multiple-value.f


module: tester-support

[undefined] ndrop [if]
: ndrop ( u1*x u1 -- )
  0 ?do drop loop
;
[then]

[undefined] nfdrop [if]
: nfdrop ( F: u1*r ; S: u1 -- )
  0 ?do fdrop loop
;
[then]

[undefined] execute-balance2 [if]
: execute-balance2 ( .a xt[ .a -- .b ] -- .b n.change n.fchange )
  fdepth >r depth 1- >r  execute  depth r> - fdepth r> -
;
[then]


synonym eq =
synonym ne <>
synonym lt <
synonym gt >
: le gt invert ;
: ge lt invert ;

synonym feq f=
: fne ( F: r1 r2 -- ; S: -- flag ) feq invert ;


value( actual-size expected-size actual-fsize expected-fsize )

value( total-tests succeeded-tests )

: inc-total-tests ( -- ) total-tests 1+ to( total-tests ) ;
: inc-succeeded-tests ( -- ) succeeded-tests 1+ to( succeeded-tests ) ;
: failed-tests ( -- u ) total-tests succeeded-tests - ;


0. 2value checkpoint-name

: ?balance ( n.ds n.fs -- n.ds n.fs )
  over 0 lt abort" data stack underflow"
  dup 0 lt abort" floating-point stack underflow"
  dup 4 gt abort" floating-point stack overflow"
;
: ?stack ( -- )
  depth fdepth ?balance 2drop
;
: check-results-size ( -- )
  ?stack
  actual-size actual-fsize ?balance
  expected-size expected-fsize ?balance
;
: set-checkpoint ( sd.name -- )
  to checkpoint-name  \ 0 save-err
  compilation abort" Unexpected compilation state before a checkpoint"
  ?stack
;

: set-actual-results ( any n.ds n.fs -- )
  ?balance to( actual-size actual-fsize )
;
: set-expected-results ( any n.ds n.fs -- )
  ?balance to( expected-size expected-fsize )
;
: cleanup ( -- )
  0 0 set-actual-results
  0 0 set-expected-results
  fdepth nfdrop
;


value( eos )  2 to( eos )

: translate-input-till-eos ( . "ccc" -- . )
  0 to eos
  begin extract-lexeme translate-lexeme eos until
;
: input-actual-results ( "ccc" -- any ; )
  inc-total-tests
  s" generating-actual-results" set-checkpoint
  ['] translate-input-till-eos execute-balance2 set-actual-results
  eos 1 <> abort" expected `->`"
;
: input-expected-results ( "ccc" -- any ; )
  s" generating-expected-results" set-checkpoint
  ['] translate-input-till-eos execute-balance2 set-expected-results
  eos 2 <> abort" expected `}t`"
;

: (verify-results) ( any -- )
  s" verifying-size" set-checkpoint
  actual-size expected-size <> abort" wrong result size on the data stack"
  actual-fsize expected-fsize <> abort" wrong result size on the floating-point stack"
  s" verifying-value" set-checkpoint
  ( S: u.actual-size*x  u.expected-size*x )
  actual-size 0 ?do
    expected-size i + pick  \ actual value
    1 i +   pick  \ expected value
    ne abort" wrong result value on the data stack"
  loop
  s" verifying-fvalue" set-checkpoint
  ( F: u.actual-fsize*r  u.expected-fsize*r )
  actual-fsize 0 ?do
    expected-fsize i + fpick  \ actual value
    1 i +   fpick  \ expected value
    fne abort" wrong result value on the floating-point stack"
  loop
  s" verifying-done" set-checkpoint
;
: verify-results ( any -- )
  ['] (verify-results) catch dup if error else drop inc-succeeded-tests then
  expected-size actual-size + ndrop
  expected-fsize actual-fsize + nfdrop
;

export

: t{ ( "ccc" -- )
  cleanup
  input-actual-results
  input-expected-results
  verify-results
; immediate

: -> ( -- )
  eos 2 = abort" missing `t{`"
  1 to eos
; immediate

: }t ( -- )
  eos 2 = abort" missing `t{`"
  2 to eos
; immediate

warning @ warning off
  synonym T{ t{
  synonym }T }t
warning !

: print-testing-summary ( -- )
  total-tests . ." tests run" cr
  failed-tests 0= if
    ." All tests PASSED" cr
  else
    failed-tests .
    ." tests FAILED" cr
  then
;

[defined] at-process-finishing [if]
..: at-process-finishing
  total-tests if
    print-testing-summary
    failed-tests if
      termination-status 0= if 1 set-termination-status then \ Process exit code: 1
    then
  then
;..
[then]

;module
