REQUIRE ", lib/include/counted-string.f
: ?counted 0= IF -774 THROW THEN ;
DEPTH CONSTANT initial
CREATE first S" sample" S",
CREATE second first ",
first COUNT second COUNT COMPARE 0= ?counted
second COUNT S" sample" COMPARE 0= ?counted
CREATE empty-counted S" " S",
empty-counted C@ 0= ?counted
CREATE counted-data 256 ALLOT
counted-data 256 97 FILL
CREATE maximum counted-data 255 S",
maximum COUNT counted-data 255 COMPARE 0= ?counted
: too-long counted-data 256 S", ;
HERE ' too-long CATCH -18 = ?counted HERE = ?counted
DEPTH initial = ?counted
.( counted-string-ok ) CR
