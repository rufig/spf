\ Ю. Жиловец, 7.04.2002
\ Небольшое расширение CASE:
\ 1. END-CASE не убирает число из стека
\ 2. Добавлены <OF< и =OF

REQUIRE CASE  lib/ext/case.f

( 10 20 <OF< входит ли число в диапазон 10..20 ?  )
: <OF<  
  \ Run-Time: ( n1 n2 n3 -- n1 never || n1 n2 n3 -- )
  POSTPONE 2>R POSTPONE DUP POSTPONE 2R> POSTPONE 1+ POSTPONE WITHIN
  [COMPILE] WHEN POSTPONE DROP
; IMMEDIATE

( OF вообще без проверки  5 < =OF )
: =OF 
  \ Run-Time: ( 0 -- never ;; x x\0 -- )
  [COMPILE] WHEN POSTPONE DROP
; IMMEDIATE

[UNDEFINED] END-CASE [IF]
: END-CASE
  \ Run-Time: ( -- )
  POSTPONE DUP
  [COMPILE] ENDCASE
; IMMEDIATE
[THEN]
