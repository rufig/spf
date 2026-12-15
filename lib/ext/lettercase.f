\ This module can be safely included multiple times.
\ It does not change the initial and the current lettercase sensitivity mode.
\ 2026-12-15 ruv

REQUIRE-WORD [UNDEFINED]    lib/include/tools.f
REQUIRE-WORD [:             lib/include/quotations.f

[UNDEFINED] respect-lettercase-initially [IF]
  S" lib/ext/caseins.f" INCLUDED
  respect-lettercase respect-lettercase-initially \ by default, spf4 is case-sensitive
[THEN]


[UNDEFINED] [ignore-lettercase] [IF] \ only if not already defined (this module was not loaded before)

lettercase-ignored INVERT DUP [IF] ignore-lettercase [THEN] ( flag.was-lettercase-respected )


\ Helpers that can be used to load a file in a specific mode

: execute-respecting-lettercase ( any1 xt[ any1 -- any2 ] -- any2 )
  \ Execute xt in case-sensitive mode.
  \ NB: xt may affect the mode and this is visible to the caller.
  lettercase-ignored invert if execute exit then
  respect-lettercase  catch  ignore-lettercase  throw
;
: execute-ignoring-lettercase ( any1 xt[ any1 -- any2 ] -- any2 )
  \ Execute xt in case-insensitive mode.
  \ NB: xt may affect the mode and this is visible to the caller.
  lettercase-ignored if execute exit then
  ignore-lettercase  catch  respect-lettercase  throw
;

: execute-preserving-lettercase ( .a xt -- .b )
  \ Restore the current lettercase mode after the execution of xt
  lettercase-ignored >r  catch  r>
    if ignore-lettercase else respect-lettercase then
  throw
;

: [respect-lettercase] ( -- )
  \ the effect is limited to the current and nested input source only
  source-id 0= if respect-lettercase exit then \ Note: `quit` does not use `TranslateFlow`
  [: respect-lettercase TranslateFlow ;] execute-preserving-lettercase
; immediate

: [ignore-lettercase] ( -- )
  \ the effect is limited to the current and nested input source only
  source-id 0= if ignore-lettercase exit then \ Note: `quit` does not use `TranslateFlow`
  [: ignore-lettercase TranslateFlow ;] execute-preserving-lettercase
; immediate


0 [IF]
\ TODO #maybe
\   respect-lettercase{ ... }
\   ignore-lettercase{ ... }

: respect-lettercase{ ( "ccc" -- )
  [: respect-lettercase s" }" translate-input-till ;] execute-preserving-lettercase
; immediate

: ignore-lettercase{ ( "ccc" -- )
  [: ignore-lettercase s" }" translate-input-till ;] execute-preserving-lettercase
; immediate

[THEN]



( flag.was-lettercase-respected ) [IF] respect-lettercase [THEN]

[THEN]
