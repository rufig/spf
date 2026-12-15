( Case insensitivity for SP-FORTH )
( CASE-INS - case sensitivity switcher )
( After loading this module, case-insensitive mode is turned on by default, in ASCII charset only. )
\
\ API words:
\   lettercase-ignored ( -- flag ) \ check if case-insensitive mode is active
\   respect-lettercase ( -- )  \ switch to case-sensitive mode
\   ignore-lettercase ( -- )  \ switch to case-insensitive mode
\ Note: effect of these words is limited to the current thread only.


REQUIRE REPLACE-WORD lib/ext/patch.f
REQUIRE ON           lib/ext/onoff.f

REQUIRE string-ascii-ci  lib/ext/string/comparison-ascii-ci.f
\ It is case-insensitive only within ASCII charset (to avoid breaking UTF-8)

USER CASE-INS \ switcher  (do not use it directly, use the the getter and setters instead)

: lettercase-ignored ( -- flag ) CASE-INS @ 0<> ; \ flag is true iff case-insensitive mode is active
: respect-lettercase ( -- ) CASE-INS OFF ;
: ignore-lettercase ( -- ) CASE-INS ON ;


\ After loading this module, sensitivity-mode is turned off by default.
\ This was probably an unfortunate decision, but it cannot be changed due to backward compatibility requirements.

ignore-lettercase \ Initialize: switch to the case-insensitive mode

..: AT-THREAD-STARTING ignore-lettercase ;.. \ Default in each thread


: FIND-NAME-IN.MAYBE-INSENSITIVE ( sd.name wid -- nt|0 )
  lettercase-ignored INVERT IF \ original behavior
    [ ' FIND-NAME-IN BEHAVIOR COMPILE, ] EXIT
  THEN
  LATEST-NAME-IN ( sd.name nt|0 )
  BEGIN
    DUP
  WHILE
    >R 2DUP
    R@ NAME>STRING string-ascii-ci::equals
    IF 2DROP R> EXIT THEN
    R> NAME>NEXT-NAME
  REPEAT NIP NIP
;

' FIND-NAME-IN.MAYBE-INSENSITIVE TO FIND-NAME-IN

: UDIGIT ( char.digit u.base -- u.digit true | false )
  SWAP
  DUP [CHAR] 0 [CHAR] 9 1+ WITHIN
  IF \ within 0..9
     [CHAR] 0 -
  ELSE
     DUP [CHAR] A 1- >
     IF
       DUP [CHAR] a 1- >
       IF
         CASE-INS @ IF [CHAR] a ELSE 2DROP 0 EXIT THEN
       ELSE [CHAR] A THEN
       - 10 +
     ELSE 2DROP 0 EXIT THEN
  THEN
  TUCK > DUP 0= IF NIP THEN
;

' UDIGIT ' DIGIT REPLACE-WORD



\ Helper that can be used to load a file in a specific mode

: execute-respecting-lettercase ( any1 xt[ any1 -- any2 ] -- any2 )
  \ Execute xt in case-sensitive mode.
  \ NB: xt may affect the mode and this is visible to the caller.
  lettercase-ignored >r respect-lettercase
  ( xt ) catch
  r> if ignore-lettercase then
  throw
;
: execute-ignoring-lettercase ( any1 xt[ any1 -- any2 ] -- any2 )
  \ Execute xt in case-insensitive mode.
  \ NB: xt may affect the mode and this is visible to the caller.
  lettercase-ignored >r ignore-lettercase
  ( xt ) catch
  r> invert if respect-lettercase then
  throw
;
