\ In a disposable cwd provide tree/a.sec (one byte), tree/sub/b.sec
\ (two bytes). Optional on SPF64: a symlink tree/sub/loop pointing to tree.
REQUIRE \>/ ~ac/lib/string/CONV.F
REQUIRE FIND-FILES-R ~ac/lib/win/file/findfile-r.f
REQUIRE FIND-FILES ~ac/lib/win/file/FINDFILE.F
DEPTH CONSTANT ff-depth
: ff-ok 0= IF -773 THROW THEN ;
ALP64 COUNT S" ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/" COMPARE 0= ff-ok
VARIABLE ff-files VARIABLE ff-dirs VARIABLE ff-returns VARIABLE ff-matches
: ff-name S" a.sec" COMPARE 0= ff-ok 1 ff-matches +! ;
: ff-dir cFileName ASCIIZ> S" sub" COMPARE 0= ff-ok 2DROP 1 ff-dirs +! ;
: ff-visit { a n data dir -- }
  dir IF data IF a n data ff-dir ELSE 1 ff-returns +! THEN EXIT THEN
  data cFileName ASCIIZ> S" ?.sec" WildCMP-U 0= ff-ok
  data nFileSizeLow @ ff-files +!
  data ftLastWriteTime 2@ OR 0<> ff-ok
  a n R/O OPEN-FILE THROW CLOSE-FILE THROW
;
: ff-walk S" tree" ['] ff-visit FIND-FILES-R ;
: ff-scan S" tree\*.sec" ['] ff-name FIND-FILES ;
TRUE FIND-FILES-USE-RET !
ff-walk ff-files @ 3 = ff-ok ff-dirs @ 1 = ff-ok ff-returns @ 1 = ff-ok
0 ff-dirs ! S" tree" ' ff-dir FIND-DIRS-R ff-dirs @ 1 = ff-ok
0 ff-files ! 1 FIND-FILES-DEPTH ! ff-walk ff-files @ 1 = ff-ok
0 FIND-FILES-DEPTH !
ff-scan ff-matches @ 1 = ff-ok
1 CELLS 8 = [IF]
: ff-interrupt IF DROP 2DROP EXIT THEN -774 THROW ;
: ff-error S" tree" ['] ff-interrupt FIND-FILES-R ;
' ff-error CATCH -774 = ff-ok FIND-FILES-RL @ 0= ff-ok
0 ff-files ! ff-walk ff-files @ 3 = ff-ok
S" tree/missing" ' ff-visit FIND-FILES-R
: ff-nested 2DROP ff-walk ;
S" tree/*.sec" ' ff-nested FIND-FILES ff-files @ 6 = ff-ok
[THEN]
DEPTH ff-depth = ff-ok
.( findfile-ok ) CR BYE
