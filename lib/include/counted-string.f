\ Compatibility with src/compiler/spf_compile.f for SPF64 images built
\ without the counted string compilers. Keep native definitions when present.
REQUIRE [IF] lib/include/tools.f

[UNDEFINED] S", [IF]
: S", ( a u -- )
  DUP 255 U> IF -18 THROW THEN
  DUP C, HERE SWAP DUP ALLOT MOVE
;
[THEN]

[UNDEFINED] ", [IF]
: ", ( c-addr -- ) COUNT S", ;
[THEN]
