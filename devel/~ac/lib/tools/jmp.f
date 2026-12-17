\ замена реализации слова OLD-WORD на NEW-WORD
\ без перекомпиляции
( в начало старого слова вставляется переход на новое)

BASE @ HEX
: JMP ( addr-to addr-from -- )
  >R
  0E9 R@ C!
  R@ 1+ 4 + - R> 1+ L!   \ 32->64: x86 JMP rel32 = 4-byte disp rel (addr-from+5)
;
BASE !

\ ' NEW-WORD ' OLD-WORD JMP
