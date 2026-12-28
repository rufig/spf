\ $Id$

( Парсер строки с исходным текстом программы на Форте.
  Copyright [C] 1992-1999 A.Cherezov ac@forth.org
  Сентябрь 1999: PARSE и SKIP преобразованы из CODE
  в высокоуровневые определения. Переменные преобразованы в USER.
)

USER #TIB ( -- a-addr ) \ 94 CORE EXT
\ a-addr - адрес ячейки, содержащей число символов в буфере TIB.

USER >IN ( -- a-addr ) \ 94
\ a-addr - адрес ячейки, содержащей смещение очередной литеры во входном
\ текстовом буфере.

1024  VALUE  C/L \ максимальный размер строки, которую можно ввести в TIB

USER-VALUE  TIB ( -- c-addr ) \ 94 CORE EXT
\ Адрес терминального входного буфера.

USER-CREATE ATIB
\ исходное значение TIB
2048 TC-USER-ALLOT
\ C/L +2 должно быть не более размера данного буфера,
\ т.к. REFILL-STDIN (и QUIT) по умолчанию принимает именно в него

: SOURCE ( -- c-addr u ) \ 94
\ c-addr - адрес входного буфера. u - количество символов в нем.
  TIB #TIB @
;
: SOURCE! ( c-addr u -- )
\ установить  c-addr u входным буфером (точнее, областью разбора - PARSE-AREA)
  #TIB ! TO TIB >IN 0!
;
: SOURCE-FOLLOWING ( -- sd )
  \ Return the parse area
  \ TODO: maybe we should choose a better name
  SOURCE >IN @ /STRING
;

: EndOfChunk ( -- flag )
  >IN @ SOURCE NIP < 0=        \ >IN не меньше, чем длина чанка
;

: CharAddr ( -- c-addr )
  SOURCE DROP >IN @ +
;

: PeekChar ( -- char )
  CharAddr C@       \ символ из текущего значения >IN
;

: IsDelimiter1 ( char -- flag )
  BL 1+ <
;
VECT IsDelimiter
' IsDelimiter1 ' IsDelimiter TC-VECT!

: GetChar ( -- char flag )
  EndOfChunk
  IF 0 FALSE
  ELSE PeekChar TRUE THEN
;

: OnDelimiter ( -- flag )
  GetChar SWAP IsDelimiter AND
;

: SkipDelimiters ( -- ) \ пропустить пробельные символы
  BEGIN
    OnDelimiter
  WHILE
    >IN 1+!
  REPEAT
;

: OnNotDelimiter ( -- flag )
  GetChar SWAP IsDelimiter 0= AND
;

: SkipWord ( -- ) \ пропустить непробельные символы
  BEGIN
    OnNotDelimiter
  WHILE
    >IN 1+!
  REPEAT
;
: SkipUpTo ( char -- ) \ пропустить до символа char
  BEGIN
    DUP GetChar >R <> R> AND
  WHILE
    >IN 1+!
  REPEAT DROP
;

: ParseWord ( -- c-addr u )
  CharAddr >IN @
  SkipWord
  >IN @ - NEGATE
;

: NextWord ( -- c-addr u )
  SkipDelimiters ParseWord
\  >IN 1+! \ пропустили разделитель за словом
  >IN @ 1+ #TIB @ MIN >IN !   \ для совместимости с spf3.16
;

\ This implementation has 3.5 times better performance than "NextWord"
: PLUCK-LEXEME ( "<spaces>ccc<space>" -- sd[.\0 u] )
  SOURCE >IN @ ( OVER UMIN ) /STRING DUP 0= IF EXIT THEN  ( sd.parse-area )
  BEGIN DUP WHILE OVER C@ BL 1+ U< WHILE 1 /STRING REPEAT THEN \ Skip delimiters
  DUP 0= IF SOURCE NIP >IN ! EXIT THEN   OVER >R
  BEGIN 1 /STRING DUP WHILE OVER C@ BL 1+ U< UNTIL THEN \ Skip non-delimiters
  DUP IF 1- THEN ( addr.lexeme-end u.remainder ) NEGATE SOURCE NIP + >IN !
  R> ( addr.lexeme-end addr.lexeme-start ) TUCK -
;
: ?LEXEME ( sd1[. u\0] -- sd1  ;;  sd[. 0] -- never )
  DUP IF EXIT THEN  -16 THROW \ "attempt to use a zero-length string as a lexeme"
;
: TAKE-LEXEME ( "<spaces>ccc<space>" -- sd.lexeme[. u\0] ) PLUCK-LEXEME ?LEXEME ;

\ http://www.complang.tuwien.ac.at/forth/ansforth/parse-name.html
SYNONYM PARSE-NAME PLUCK-LEXEME ( -- sd )


: PARSE ( char "ccc<char>" -- c-addr u ) \ 94 CORE EXT
\ Выделить ccc, ограниченное символом char.
\ c-addr - адрес (внутри входного буфера), и u - длина выделенной строки.
\ Если разбираемая область была пуста, результирующая строка имеет нулевую
\ длину.
  CharAddr >IN @
  ROT SkipUpTo
  >IN @ - NEGATE
  >IN @ 1+ SOURCE NIP UMIN >IN !
;

: PSKIP ( char "ccc<char>" -- )
\ Пропустить разделители char.
  BEGIN
    DUP GetChar >R = R> AND
  WHILE
    >IN 1+!
  REPEAT DROP
;

: SKIP \ это временно, конфликт с
\ https://forthhub.github.io/forth-sf-net/mirror/toolbelt-ext/#SKIP  ( sd1 char -- sd2 )
 PSKIP ;

\ PARSE и SKIP оставлены для совместимости, больше не используются
\ при трансляции исходного текста

: SKIP1 ( addr u -- addr+1 u-1 )
   DUP 0 >
   IF 1 - SWAP CHAR+ SWAP THEN
;

: WORD ( char "<chars>ccc<char>" -- c-addr ) \ 94
\ Пропустить ведущие разделители. Выбрать символы, ограниченные
\ разделителем char.
\ Исключительная ситуация возникает, если длина извлеченной строки
\ больше максимальной длины строки со счетчиком.
\ c-addr - адрес переменной области, содержащей извлеченное слово
\ в виде строки со счетчиком.
\ Если разбираемая область пуста или содержит только разделители,
\ результирующая строка имеет нулевую длину.
\ В конец строки помещается пробел, не включаемый в длину строки.
\ Программа может изменять символы в строке.
  DUP BL = IF DROP TAKE-LEXEME ELSE DUP SKIP PARSE THEN 255 UMIN
  DUP SYSTEM-PAD C! SYSTEM-PAD CHAR+ SWAP CMOVE
  0 SYSTEM-PAD COUNT CHARS + C!
  SYSTEM-PAD
;
