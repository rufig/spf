: />\ ( addr u -- )
  0 ?DO DUP I + C@ [CHAR] / = IF [CHAR] \ OVER I + C! THEN LOOP DROP
;
: \>/ ( addr u -- )
  0 ?DO DUP I + C@ [CHAR] \ = IF [CHAR] / OVER I + C! THEN LOOP DROP
;
