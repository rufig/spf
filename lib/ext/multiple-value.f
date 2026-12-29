\ Simple constructs for simultaneously creating or assigning
\ multiple childs of `value` (value-flavored variables) at once.
\ Example:
\     value( a b c )
\     1 2 3 to( a b c )
\
\ 2024, 2026-12-15 ruv

REQUIRE-WORD [ignore-lettercase] lib/ext/lettercase.f   [ignore-lettercase]

[undefined] execute-parsing [if]
synonym execute-parsing evaluate-with
[then]

[undefined] ?interp [if]
: ?interp ( Comp: true -- never ;; Comp: false -- false )
  \ aka `?exec`
  \ see-also `?comp`
  compilation abort" not for compilation"
;
[then]

[undefined] value( [if]
: value( ( Comp: false ; "ccc" -- ;; Comp: true -- never ; )
  ?interp
  begin extract-lexeme 2dup s" )" string-equals invert while
  0 unrot ['] value execute-parsing
  repeat 2drop
; immediate
[then]

[undefined] to( [if]
: to( ( Comp: true ; "ccc" -- ;; Comp: false ; any "ccc" -- )
  extract-lexeme 2dup s" )" string-equals if 2drop exit then
  find-name ?found name>  >r recurse r>  translate-setter
; immediate
[then]
