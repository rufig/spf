\ Libraries for spf4e

\ Include all avaialble standard words (except the BLOCK word set)
\ Include some other useful words
\ Turn on the case-insensitivity (in ASCII charset) dictionary search

\ When including a file from "lib/" or "devel/", lettercase is respected
\ regardless of the current lettercase mode.
\ If ignoring lettercase is required for a file located in any of these directories,
\ the `[ignore-lettercase]` directive should be explicitly specified in the file.
\ Rationale: most source files there rely on respecting lettercase.

\ In `included` (and other words that use `included`),
\ if the file name starts with "./", resolve it against the current source-path


S" lib/include/ansi.f" INCLUDED
S" lib/ext/lettercase.f" INCLUDED

REQUIRE-WORD SEE-XT         lib/ext/disasm.f
REQUIRE-WORD FCONSTANT      lib/include/float2.f
REQUIRE-WORD [:             lib/include/quotations.f


ignore-lettercase-initially \ change the default
ignore-lettercase \ change the current mode


true value lettercase-respected-for-legacy

: is-path-for-legacy ( sd.resolved-path -- flag )
  \ NB: `ModuleDirName` uses the `system-pad` area, therefore `sd.resolved-path` must not be located there.
  ModuleDirName match-head drop ( sd.tail )
  s" lib/" match-head invert if
  s" devel/" match-head invert if
    2drop false exit
  then then 2drop true
;

\ If the included file seems legacy, translate it respecting lettercase
:noname ( . sd.resolved-path -- . )
  lettercase-ignored lettercase-respected-for-legacy and  dup if
    drop  2dup is-path-for-legacy
  then ( sd.filename flag )
  [ action-of (included) lit, ] swap ( sd.filename xt flag )
  if ['] execute-respecting-lettercase then  execute
;  is (included)



\ Correct processing of -1 throw code
:noname ( 0|ior -- )
  dup -1 = if drop ." (aborted)" cr exit then
  [ action-of error compile, ]
; is error



[undefined] filename-exists [if]
synonym filename-exists file-exist
\ Rationale:
\   1. The filename-* words do not return ior (but throw an exception).
\   2. It is cleare that this word refers only to the name; the file type does not matter.
[then]

[undefined] execute-parsing [if]
synonym execute-parsing evaluate-with
[then]


\ If a file name starts with "./", resolve it against the current source-basepath
:noname ( sd.filename1 -- sd.filename2.transient )
  s" ./" match-head 0= if [ action-of find-fullname compile, ] exit then
  source-basepath dup 0= if 2drop -2 /string \ revert "./"
  else \ resolve sd.filename1 against the source-basepath
    ( sd1 sd.basepath )
    path-prefix (prepend-errmsg) 2dup + 0 swap c!
  then
  2dup filename-exists if exit then -38 throw \ "non-existent file"
; is find-fullname \ spf4-specific


' refill behavior ( xt ) s" (original-refill)" enlist


options-wl dup push-order exchange-complist ( wid.prev )

: --batch ( -- ) option-batchrepl-id enable-option  option-forcerepl-id disable-option ;
synonym -b --batch

: --no-stdin ( -- )
  \ prevent reading from stdin
  [: source-id 0= if false exit then (original-refill) ;]
  is refill
;
synonym -n --no-stdin

: --stdin ( -- )
  ['] (original-refill) is refill
;

: --force-repl ( -- ) --stdin option-forcerepl-id enable-option  option-batchrepl-id disable-option ;
synonym -f --force-repl

( wid.prev ) exchange-complist drop  drop-order

option-forcerepl-id disable-option \ spf4e will terminate on error in the command-line
\ NB: `SAVE` will inherit the current value of `option-flags`.


options-wl dup push-order exchange-complist ( wid.prev )

: --case-sensitive ( -- ) respect-lettercase ;
: --ignore-case ( -- ) ignore-lettercase ;
synonym -s --case-sensitive
synonym -i --ignore-case

( wid.prev ) exchange-complist drop  drop-order


align here bl c, 0 c, here over - 2constant posix-param-prefix

: take-sliteral ( "ccc" -- sd.string )
  source-following posix-param-prefix starts-with if
    \ see `(PREPARE-COMMANDLINE-OPTIONS)` in "src/posix/envir.f"
    0 parse 2drop  0 parse  exit
  then
  take-lexeme  ( sd.lexeme[ c-addr1 u1\0 ] )
  over c@  ( sd.lexeme pchar.first )
  dup [char] " <> if
  dup [char] ' <> if
    drop exit  \ return a whitespace delimited string
  then then  ( sd.lexeme pchar.first )
  >r over >r ( S: sd.lexeme ; R: pchar.first c-addr1[+ pchar.first] )
  1 /string \ skip the first char that is a delimiter
  r> 1 match-tail if rdrop exit then \ a literal without spaces, such as "foobar", is already entirely taken
  ( S: sd.head ; R: pchar.first )
  drop  r> parse +  over -
;

: execute-under-order-top ( .a xt[.a -- .b] -- .b )
  pop-order >r  ( xt ) execute  r> push-order
;
: include-under-order-top ( .a sd.filename -- .b )
  ['] included execute-under-order-top
;

options-wl dup push-order exchange-complist ( wid.prev )

: --include   ( . "ccc" -- . ) take-sliteral include-under-order-top ;
: --eval      ( . "ccc" -- . ) take-sliteral ['] evaluate execute-under-order-top ;
synonym -e --eval

: notfound ( . sd.lexeme -- . )
  s" -i:" match-head if
    [: ignore-lettercase include-under-order-top ;] execute-preserving-lettercase
    exit
  then
  s" -s:" match-head if
    [: respect-lettercase include-under-order-top ;] execute-preserving-lettercase
    exit
  then
  notfound
;

( wid.prev ) exchange-complist drop  drop-order



options-wl dup push-order exchange-complist ( wid.prev )

: --help
  (TITLE) \ display the title regardless of other options
  ." Supported options:" options-wl nlist cr
  ." See the option definitions in " s" lib/ext/spf4e.f" +ModuleDirName type cr
  ." Type help to load Help" cr
  option-forcerepl-id is-option-disabled if bye then
;
synonym -h --help

( wid.prev ) exchange-complist drop  drop-order


: help ( "wordname" -- )
  warning @ >r warning off
  [ complist lit, ] exchange-complist >r get-order n>r
    only complist push-order
    [: respect-lettercase s" lib/ext/help.f" included ;] ['] execute-preserving-lettercase catch
  nr> set-order r> exchange-complist drop
  r> warning !   throw
  pluck-lexeme dup 0= if 2drop exit then
  s" help" [ complist lit, ] find-name-in ?found name> execute-parsing
;



options-wl dup push-order exchange-complist ( wid.prev )

: --test ( -- )
  --batch
  s" lib/ext/test-lex.f" include-under-order-top
;
synonym -t --test

( wid.prev ) exchange-complist drop  drop-order
