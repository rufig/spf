\ Writable copies are required: both operations intentionally edit input.
REQUIRE TIB,>BL ~ac/lib/string/mail-fields.f
REQUIRE Strip" ~ac/lib/string/mail-fields.f
: ?same COMPARE IF -771 THROW THEN ;
CREATE sample 128 ALLOT
: writable DUP >R sample SWAP MOVE sample R> ;
DEPTH CONSTANT initial
S" a,b;(c) <d>" writable 2DUP TIB,>BL S" a b  c  <d>" ?same
S"  'Alice'  " writable Strip" S" Alice" ?same
S"   Alice " writable Strip" S"   Alice " ?same
S" .a.b." writable 34 sample C! 34 sample 2 + C! 34 sample 4 + C!
Strip" S" a b" ?same
S" " writable Strip" S" " ?same
DEPTH initial <> THROW
.( mail-fields-ok ) CR BYE
