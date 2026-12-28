\ Target compiler
( Целевой компилятор для компиляции SP-Forth v3.7x
  Copyright [C] 1992-2000 A.Cherezov ac@forth.org

  Компиляция в виртуальные адреса
  Ю. Жиловец, 1.05.2007
)

\ ----------------------------------------------------

0 VALUE [BUILDING-TARGET] IMMEDIATE  ( -- flag ) \  are we building the target system

0 VALUE virt-offset

TARGET-POSIX [IF]
: >VIRT ( a -- va) virt-offset + ;
: VIRT> ( va -- a) virt-offset - ;
: >VIRT! ( a -- ) virt-offset SWAP +! ;
[ELSE]
: >VIRT ;
: VIRT> ;
[THEN]

: assume-image-start ( a-addr -- )
  \ TODO: refactor this definition, the input a-addr is redundant
  DUP HERE <> ABORT" Assertion failed: `HERE` does not match `TC-IMAGE-BASE`"
  DUP TO TC-IMAGE-BASE
  NEGATE TC-IMAGE-START +  TO virt-offset
  TRUE TO [BUILDING-TARGET]
;
: *DP@ ( -- va) DP @ >VIRT ;

\ ----------------------------------------------------
\ building-time helpers for "src/posix/save.f"

: ASCIIZ" ( "ccc<quote>" -- )
  STATE @ IF -29 THROW THEN \ "compiler nesting" since it is only for interpretation
  [CHAR] " PARSE
  HERE OVER ALLOT SWAP CMOVE 0 C,
; IMMEDIATE

0 VALUE elf-offset

: +elf-offset ( n -- ) elf-offset + TO elf-offset ;
: offset,size, ( n -- ) elf-offset , DUP , +elf-offset ;

\ ----------------------------------------------------

TARGET-POSIX [IF]
  S" src/tc-dl.f" INCLUDED
[ELSE]
  HEX
  IMAGE-BASE 1034 + CONSTANT AddrOfLoadLibrary      \ адреса процедур в spf-stub.exe
  IMAGE-BASE 1038 + CONSTANT AddrOfGetProcAddress
  DECIMAL
[THEN]

: LOAD-BUILD-NUMBER ( -- n )
  S" src/version.spf" ['] INCLUDED CATCH IF 2DROP 0 THEN
;

: SAVE-BUILD-NUMBER ( n -- )
  H-STDOUT >R
  S" src/version.spf" R/W CREATE-FILE THROW TO H-STDOUT
  . CR
  H-STDOUT CLOSE-FILE THROW
  R> TO H-STDOUT
;

\ The root wordlist of the target system.
\ Note: in this TC, target:datatype:wid is a subtype of host:datatype:wid
VOCABULARY TC-TRG    LATEST-NAME NAME> ( xt ) XTVOC>WID  CONSTANT TC-TRG-WL


: TC-TAKE-XT ( "<spaces>name" -- xt ) \ it is a parsing word
  \ xt is in the real address space
  TAKE-LEXEME  2DUP TC-TRG-WL SEARCH-WORDLIST
  IF NIP NIP EXIT THEN
  SFIND IF
    DUP ['] [BUILDING-TARGET] U< INVERT IF EXIT THEN
    TRUE ABORT" Word is found in the host system only"
  THEN
  -13 THROW
;


VARIABLE SAVED-CURRENT

: [T] GET-CURRENT SAVED-CURRENT ! ALSO TC-TRG   DEFINITIONS ;
: [I] PREVIOUS    SAVED-CURRENT @ SET-CURRENT ;

0 VALUE THROW-CODE
0 VALUE CREATE-CODE
0 VALUE CONSTANT-CODE
0 VALUE TOVALUE-CODE
0 VALUE VECT-CODE
0 VALUE NOOP-CODE
0 VALUE SLITERAL-CODE
0 VALUE CLITERAL-CODE
0 VALUE USER-CODE
0 VALUE (.")-CODE
0 VALUE USER-VALUE-CODE
0 VALUE USER-VECT-CODE
0 VALUE TOUSER-VALUE-CODE
0 VALUE DOES-CODE \ it is initialized in "./compiler/spf_defwords.f"

0 VALUE WINAPI-CODE
0 VALUE WNDPROC-CODE
0 VALUE TC-FORTH-INSTANCE>
0 VALUE TC-<FORTH-INSTANCE

0 VALUE DO-OFF
0 VALUE ?DO-OFF

0 VALUE OFF-LOOP
0 VALUE OFF-+LOOP

0 VALUE ()))-adr
0 VALUE symbol-call-adr
0 VALUE symbol-call2-adr

VARIABLE TC-WINAPLINK
VARIABLE TC-USER-OFFS 16 TC-USER-OFFS ! \ 16 байт зарезервировано

: TC-USER-ALLOT ( n -- )
  TC-USER-OFFS +!
;
: TC-USER-HERE ( -- n )
  TC-USER-OFFS @
;

: TC-USER-ALIGNED ( addr n )
   TC-USER-HERE ALIGNED DUP
   TC-USER-HERE -
;

WARNING 0!

ONLY FORTH DEFINITIONS

\ ~mak\listing3.f

HEX

: ALIGN-CODE-TO ( u.alignment -- )
\ выровнять на n и заполнить NOP
  DP @ DUP ROT 2DUP
  MOD ?DUP IF - + ELSE DROP THEN
  OVER - DUP ALLOT 90 FILL
;


\ -----
\ Helpers for macroopt

\ These values are initialized in "./spf_forthproc.f"
0 VALUE  'DUP_V
0 VALUE 'DROP_V
:  'DUP  ( -- xt ) 'DUP_V ;
: 'DROP  ( -- xt ) 'DROP_V ;

: M\  POSTPONE \ ; IMMEDIATE
: OS\ POSTPONE \ ; IMMEDIATE

: [>T] POSTPONE >VIRT ; IMMEDIATE
:  >T   ; IMMEDIATE

TRUE VALUE J_OPT?

USE-OPTIMIZER [IF]
S" src/macroopt.f"                   INCLUDED
[ELSE]
S" src/noopt.f"                      INCLUDED
[THEN]

TRUE TO ?C-JMP
0    TO ?C-JMP

\ : [TTO] TRUE TO OPT? ; IMMEDIATE   \ only for debugging macroopt
M\ ' DROP TO DTST

\ End of helpers for macroopt
\ -----


: TC-CALL, ( addr -- )
  \ так компилируется вызов слова в СП-Форте 3.0
  ?SET
  SetOP
  0E8 C,              \ машинная команда CALL
  DP @ CELL+ - ,
  DP @ TO LAST-HERE
;

: MCOMPILE, ( CFA -- )
\ Note: after applying `SET-XT-COMPILER` to this word,
\ the host `COMPILE,` uses this definition to compile an xt.
    DUP 0= ABORT" TC: 0 is passed to `COMPILE,`" \ CFA cannot be 0
    DUP  TC-IMAGE-BASE TC-IMAGE-SIZE OVER +  WITHIN INVERT ABORT" TC: An xt from the host system is passed to `COMPILE,`"
    CON>LIT
    IF INLINE?
      IF     INLINE,
      ELSE   TC-CALL,
      THEN
    THEN
;


: TC-FINDOUT ( sd.lexeme -- xt )
  \ xt from the target system; this xt should not be executed on the host system
  2DUP TC-TRG-WL SEARCH-WORDLIST IF NIP NIP EXIT THEN
  ." (Missing in TC-TRG-WL: `" TYPE ." `)" CR
  TRUE ABORT" A word is not found in TC-TRG-WL"
;

: TC-INLINE(  ( "ccc<rparen>" -- )
  ?COMP
  BEGIN EXTRACT-LEXEME  2DUP S" )" COMPARE WHILE \ The lexeme is not equal to ")"
    SLIT, POSTPONE TC-FINDOUT POSTPONE INLINE,
  REPEAT 2DROP
; IMMEDIATE

: TC[  ( -- tc-state-sys )
  \ Set the default search order, enter interpretation state, and translate the following input up to `]TC`.
  \ Then, restore the state and search order.
  GET-ORDER   COMPILATION   LATEST-NAME \ "nt" at the top acts as a simple integrity check marker
  LEAVE-COMPILATION  ONLY FORTH
; IMMEDIATE

: ]TC ( tc-state-sys -- )
  LATEST-NAME <> ABORT" Control structure mismatch in `TC[ ... ]TC`"
  \ NB: "nt" from `LATEST-NAME` as a marker also ensures that the compilation wordlist remains unchanged.
  COMPILATION ABORT" Expected interpretation state before `]TC`"
  IF ENTER-COMPILATION THEN \ Restore compilation state (if it was active before `TC[`)
  SET-ORDER \ Restore the search order
; IMMEDIATE

: TC-LIT, ( x -- )
  TC-INLINE( DUP )
  OPT_INIT
  SetOP 0B8 C,  , OPT  \ MOV EAX, #
  OPT_CLOSE ;


: TC-2LIT, ( xd --)
  SWAP
  TC-LIT,
  TC-LIT,
;

: TC-SCLIT, ( sd1 -- )
  \ append the run-time semantics ( -- c-addr2 )
  \ where the counted string at c-addr2 is equal to the character string sd1
  CLITERAL-CODE COMPILE,
  DUP C,
  DP @ SWAP DUP ALLOT MOVE 0 C,
;

: TC-SLIT, ( sd1 -- )
  \ append the run-time semantics ( -- sd2 )
  \ where the character string sd2 is equal to the character string sd1
  SLITERAL-CODE COMPILE,
  DUP C,
  DP @ SWAP DUP ALLOT MOVE 0 C,
;

: TC-?BRANCH,
  ?SET
  084 TO J_COD
  ???BR-OPT
  SetJP  SetOP
  J_COD    \  JX без 0x0F
  0x0F     \  кусок от JX
  C, C,
  DUP IF DP @ CELL+ - THEN , DP @ TO LAST-HERE
;

: TC-BRANCH, ( ADDR -> ) \ скомпилировать инструкцию ADDR JMP
  ?SET SetOP SetJP E9 C,
  DP @ CELL+ - ,    DP @ TO LAST-HERE
;

: TC>RESOLVE1 ( A -> )
  DUP
    DP @ DUP TO :-SET
    OVER - CELL-
    SWAP !
\   J_OPT? IF ." R=" BASE @ HEX LAST-HERE U. DP @ U. BASE ! THEN
  RESOLVE_OPT
;

: TC>RESOLVE ( A, N -- )
  DUP 1 = IF   DROP TC>RESOLVE1
          ELSE 2 <> IF -2007 THROW THEN \ ABORT" Control structures mismatch" \ It should be `-22 THROW`
               TC>RESOLVE1
          THEN
;

DECIMAL

: TC-LITERAL \ 94 CORE
\ Интерпретация: семантика неопределена.
\ Компиляция: ( x -- )
\ Добавить семантику времени выполнения, данную ниже, к текущему определению.
\ Время выполнения: ( -- x )
\ Положить x на стек.
  STATE @ IF TC-LIT, THEN
; IMMEDIATE

: TC-2LITERAL \ 94 DOUBLE
\ Интерпретация: семантика неопределена.
\ Компиляция: ( x1 x2 -- )
\ Добавить семантику времени выполнения, данную ниже, к текущему определению.
\ Время выполнения: ( -- x1 x2 )
\ Положить пару ячеек x1 x2 на стек.
  STATE @ IF TC-2LIT, THEN
; IMMEDIATE

: HEX-TC-LITERAL ( c-addr u -> ... )
  BASE @ >R HEX
  0. 2SWAP 2- SWAP 2+ SWAP >NUMBER 2DROP D>S [COMPILE] TC-LITERAL
  R> BASE !
;

: TC-?SLITERAL ( c-addr u -> ... )
  \ преобразовать строку в число
  2DUP 2 MIN S" 0x" COMPARE 0=
  IF HEX-TC-LITERAL EXIT THEN

  0. 2SWAP
  OVER C@ [CHAR] - = IF 1- SWAP 1+ SWAP TRUE ELSE FALSE THEN >R
  >NUMBER
  DUP 1 > IF -2001 THROW THEN \ ABORT" -?"
  IF C@ [CHAR] . <> IF -2002 THROW THEN \ ABORT" -??"
       R> IF DNEGATE THEN
       [COMPILE] TC-2LITERAL
  ELSE DROP D>S
       R> IF NEGATE THEN
       [COMPILE] TC-LITERAL
  THEN
;



VECT VOC-LIST
VARIABLE _VOC-LIST ' _VOC-LIST TO VOC-LIST


: S", ( addr u -- ) \ компиляция строки, заданной addr u, в виде строки со счетчиком
  DUP C, DP @ SWAP DUP ALLOT CMOVE
;

: +SWORD ( addr u wid -> ) \ добавление заголовка статьи с именем,
         \ заданным строкой addr u, к списку, заданному wid.
         \ Формирует только поля имени и связи с
         \ отведением памяти по ALLOT.
  HERE LAST !
  HERE 2SWAP S", SWAP DUP @ , !
;


TC-ALIGNMENT  SET-ALIGNMENT


: SHEADER ( addr u -- )
  HERE 0 , ( cfa )
\  DUP LAST-CFA !
  0 C,     ( flags )
  UNROT WARNING @
  IF 2DUP GET-CURRENT SEARCH-WORDLIST
     IF DROP 2DUP TYPE ."  isn't unique" CR THEN
  THEN
  GET-CURRENT +SWORD
  ALIGN
  HERE SWAP ! ( заполнили cfa )
;

: HEADER
   PARSE-NAME SHEADER
;

: NAME>CSTRING ( nt -- c-addr ) ;


ALSO ASSEMBLER ALSO ASM-HIDDEN
: CODE-ORIG
     HEADER HIDE !CSP INIT-ASM
;
PREVIOUS PREVIOUS

VOCABULARY TC     \ слова, работающие в режиме интерпретации при ЦК
VOCABULARY TC-IMM \ immediate-слова для режима компиляции при ЦК,
                  \ вынесены в отдельный словарь, т.к. их нельзя
                  \ переопределять словами из TC-TRG

ALSO TC DEFINITIONS PREVIOUS
\ NB: TC is absent in the search order


: CODE ( "<spaces>name" -- )
  TRUE StartColonHelp
  [T] CODE-ORIG
  POP-ORDER SET-ORDER-TOP \ the function like `NIP-ORDER`
;
: _END-CODE2
  EndColonHelp
  [ ALSO ASSEMBLER  ACTION-OF END-CODE  COMPILE,  PREVIOUS ]
  [I] ALSO TC
;
LATEST-NAME NAME>  ALSO ASSEMBLER  IS END-CODE  PREVIOUS

: CODE1 ( "<spaces>name" -- )
  CODE-ORIG
  \ NB: заканчивать определение через ";C"
;

5 CONSTANT CFL \ Code Field Length - the length of a "call" element of a threaded code element

: >BODY ( xt.having-data-field -- a-addr.data-field ) CFL + ;

: CREATE ( "<spaces>name" -- ) \ 94
  [T] HEADER [I]
  CREATE-CODE COMPILE,
;
: VARIABLE ( "<spaces>name" -- ) \ 94
  [T] HEADER [I]
  CREATE-CODE COMPILE,
  0 ,
;
: ->VARIABLE ( x "<spaces>name" -- ) \ 94
  [T] HEADER [I]
  CREATE-CODE COMPILE,
  ,
;
: USER ( "<spaces>name" -- ) \ локальные переменные потока
  [T] HEADER [I]
  USER-CODE COMPILE,
  TC-USER-ALIGNED SWAP ,
  CELL+ TC-USER-ALLOT
;
: USER-CREATE ( "<spaces>name" -- )
  [T] HEADER [I]
  USER-CODE COMPILE,
  TC-USER-ALIGNED SWAP ,
  TC-USER-ALLOT
;
: CONSTANT ( x "<spaces>name" -- ) \ 94
  [T] HEADER [I]
  CONSTANT-CODE COMPILE, ,
;
: VALUE ( x "<spaces>name" -- ) \ 94 CORE EXT
  [T] HEADER [I]
  CONSTANT-CODE COMPILE, ,
  TOVALUE-CODE COMPILE,
;
: USER-VALUE ( "<spaces>name" -- ) \ 94 CORE EXT
  [T] HEADER [I]
  USER-VALUE-CODE COMPILE,
  TC-USER-ALIGNED SWAP ,
  CELL+ TC-USER-ALLOT
  TOUSER-VALUE-CODE COMPILE,
;

: USER-VECT ( "<spaces>name" -- ) \ 94 CORE EXT
  [T] HEADER [I]
  USER-VECT-CODE COMPILE,
  TC-USER-ALIGNED SWAP ,
  CELL+ TC-USER-ALLOT
  TOUSER-VALUE-CODE COMPILE,
;

: VECT ( -> )
  [T] HEADER [I]
  VECT-CODE COMPILE, NOOP-CODE >VIRT ,
  TOVALUE-CODE COMPILE,
;
: ->VECT ( x -> )
  [T] HEADER [I]
  VECT-CODE COMPILE, ,
  TOVALUE-CODE COMPILE,
;

: WORDLIST
\ This definition must match the definition in "./compiler/spf_wordlist.f"
\ Note: in this TC, target:datatype:wid must be a subtype of host:datatype:wid
  ALIGN
  HERE VOC-LIST @ , VOC-LIST !
  HERE 0 , \ здесь будет указатель на имя последнего слова списка
       0 , \ здесь будет указатель на имя списка для именованых
       0 , \ wid словаря-предка
       0 , \ класс словаря = wid словаря, определяющего свойства данного
       0 , \ reserved, для расширений
;

: VOC-NAME! ( c-addr wid --   )  CELL+ ! ;

: -- ( u.field-offset u.field-size "field-name" -- u.next-field-offset )
  OVER >R +
  [T] HEADER [I]
  OPT_INIT
  SetOP  05 C, R> , OPT  \ add eax, # xxx
  OPT_CLOSE
  RET,
;

TARGET-POSIX [IF]

S" src/tc-dl-tc.f" INCLUDED

[ELSE]

ALSO TC

: WINAPI: ( "ИмяПроцедуры" "ИмяБиблиотеки" -- )
  >IN @ [T] HEADER [I]  >IN !
  WINAPI-CODE COMPILE,
  HERE >R
  0 , \ address of winproc
  0 , \ address of library name
  0 , \ address of function name
  -1 , \ # of parameters
  HERE TC-WINAPLINK @ , TC-WINAPLINK ! ( связь )
  HERE DUP R@ CELL+ CELL+ !
  PARSE-NAME HERE SWAP DUP ALLOT MOVE 0 C, \ имя функции
  HERE DUP R> CELL+ !
  PARSE-NAME HERE SWAP DUP ALLOT MOVE 0 C, \ имя библиотеки
  LoadLibraryA DUP 0= ABORT" Library not found"
  GetProcAddress 0= ABORT" Procedure not found"
;

PREVIOUS

[THEN]

(  Отличие от WNDPROC - на выходе не вызываем USER-EXIT,
   потому что при завершении процесса нет необходимости вызывать AT-THREAD-FINISHING,
   AT-PROCESS-FINISHING вызовется в BYE в конце INIT
   ~day  )

TARGET-POSIX [IF]
: PROCESSPROC: ( xt "name" -- )
  HERE
  2 CELLS LIT,
[ELSE]
: PROCESSPROC: ( xt "name" -- )
  HERE
  0 CELLS LIT,
[THEN]
  TC-FORTH-INSTANCE> COMPILE,
  SWAP COMPILE,
  RET,
  [T] HEADER [I]
  WNDPROC-CODE COMPILE,
  >VIRT ,
;

: TC-CALLBACK: ( xt n "name" -- )
  HERE
  SWAP 2* 2* LIT,
  TC-FORTH-INSTANCE> COMPILE,
  SWAP COMPILE,
  TC-<FORTH-INSTANCE COMPILE,
  RET,
  HEADER
  WNDPROC-CODE COMPILE,
  >VIRT ,
;

: ' ( "<spaces>name" -- xt )
  TC-TAKE-XT
;

\ This word is placed in the TC vocabulary to allow its use outside of definitions
: [']  \ Search TC-TRG-WL only, return xt-virt
  \ Interpretation: ( -- xt-virt )
  \ Compilation: ( "<spaces>name" -- )
  \ Runtime: ( -- xt )
  \ xt-virt is an execution token in the virtual address space
  TAKE-LEXEME  TC-TRG-WL SEARCH-WORDLIST
  0= ABORT" Word is not found in TC-TRG-WL"
  >VIRT  STATE @ IF  TC-LIT,  THEN
; IMMEDIATE

: TC-TO(  ( Input: "<sp>name<sp><rparen>" -- ;; Compil: false ; x -- ;; Compil: true ; -- never ; )
  STATE @ ABORT" Only for interpretation"
  TC-TAKE-XT
  >BODY CELL+
  EXECUTE
  TAKE-LEXEME S" )" COMPARE ABORT" Expected ')'"
; IMMEDIATE

: TC-VECT! ( xt xt-vect -- )
  >R >VIRT R>
  >BODY CELL+
  EXECUTE
;
: TC-ADDR! ( addr xt-variable -- )
  >R >VIRT R>
  EXECUTE  !
;

: TC-IS(  ( Input: "<sp>name<sp><rparen>" -- ;; Compil: false ; xt.non-virual -- ;; Compil: true ; -- never ; )
  STATE @ ABORT" Only for interpretation"
  >VIRT \ see `TC-VICT!`
  TC-TAKE-XT
  >BODY CELL+
  EXECUTE
  TAKE-LEXEME S" )" COMPARE ABORT" Expected ')'"
; IMMEDIATE

: SYNONYM ( "<spaces>name.new" "<spaces>name.old" -- ) \ 2012 TOOLS-EXT
  [T]
  TAKE-LEXEME 2>R
  TAKE-LEXEME TC-TRG-WL SEARCH-WORDLIST  DUP 0= ABORT" Word is not found in TC-TRG-WL"
  1 =  ( xt flag.imm )
  2R> SHEADER  IF IMMEDIATE THEN
  LATEST-NAME NAME>C !
  [I]
;

: LATEST-NAME ( -- nt ) [T] LATEST-NAME [I] ;

: IMMEDIATE [T] IMMEDIATE [I] ;

: :: : ;

: ;; POSTPONE ; ; IMMEDIATE

: :  [T] : ALSO TC-IMM ;

: :NONAME ( -- xt.non-virtual colon-sys )
  [T] :NONAME  ALSO TC-IMM
;

(
 Во время компиляции "двоеточечного" определения в ЦК порядок поиска
 представляет собой такой пирог:

  TC-IMM    \ imm-слова управления, которые опасно переопределять
  TC-TRG     \ создаваемый целевой список слов, он же в CURRENT
  TC        \ словарь определяющих слов ЦК - ":", CREATE, CONSTANT, etc
  FORTH     \ основной словарь инструментальной форт-системы
)

ALSO TC-IMM DEFINITIONS PREVIOUS
\ NB: TC-IMM is absent in the search order

: ."
  ?COMP
  [CHAR] " PARSE
  TC-SCLIT, \ counted string
  (.")-CODE COMPILE,
; IMMEDIATE

: SLITERAL  \ 94 STRING
  STATE @ IF
             TC-SLIT,
          ELSE
             2DUP + 0 SWAP C!
          THEN
; IMMEDIATE

: CLITERAL ( addr -- )
  STATE @ IF COUNT TC-SCLIT, THEN ( addr | )
; IMMEDIATE

: S"   \ 94+FILE
  [CHAR] " PARSE [ ALSO TC-IMM ] [COMPILE] SLITERAL [ PREVIOUS ]
; IMMEDIATE

: C"   \ 94 CORE EXT
  TRUE ABORT" Counted string literals are unsupported in TC"
; IMMEDIATE

C" SHERE-TAB-CUR" FIND NIP
[IF]
: ; PREVIOUS
  ?SET SetOP  POSTPONE ; [I] OPT OPT_CLOSE
  DP @ SHERE-TAB-CUR @ CELL- !  ; IMMEDIATE
[ELSE]
: ; PREVIOUS
  ?SET SetOP  POSTPONE ; [I] OPT OPT_CLOSE  ; IMMEDIATE
[THEN]


' SYNONYM \ Use the word from the host system instead of the word from the TC vocabulary
ALSO TC
\ SYNONYM ['] [']  \ this will work incorrectly
EXECUTE ['] [']  \ A synonym of `[']` in the TC-IMM vocabulary from the TC vocabulary
PREVIOUS


: TO ALSO TC-TRG [COMPILE] TO PREVIOUS ; IMMEDIATE

: POSTPONE \ 94
  \ see the updated implementation in
  \   - "./compiler/spf_translate.f"
  \   - "./compiler/spf_immed_transl.f"
  ?COMP
  TAKE-LEXEME TC-TRG-WL SEARCH-WORDLIST
  DUP 0= ABORT" Word is not found in TC-TRG-WL"
  1 = IF COMPILE,
  ELSE >VIRT TC-LIT, S" COMPILE," TC-FINDOUT COMPILE, THEN
; IMMEDIATE

: [COMPILE]  \ 94 CORE EXT
  TC-TAKE-XT
  COMPILE,
; IMMEDIATE

: \ [COMPILE] \ ; IMMEDIATE
: ( [COMPILE] ( ; IMMEDIATE
: [ [COMPILE] [ ; IMMEDIATE

: EXIT
 ?SET SetOP 0xC3 C, OPT OPT_CLOSE   ; IMMEDIATE

: LITERAL
    STATE @ IF TC-LIT, THEN
; IMMEDIATE

: [CHAR]  \ 94
  ?COMP
  TAKE-LEXEME DROP C@ TC-LIT,
; IMMEDIATE

: IF  \ 94
  ?COMP 0 TC-?BRANCH, >MARK 1
; IMMEDIATE

: UNTIL \ 94
  ?COMP 3 <> IF -2004 THROW THEN \ ABORT" `UNTIL` does not match `BEGIN`"
  TC-?BRANCH,
  0xFFFFFF80  DP @ 4 - @  U<
  IF  DP @ 5 - W@ 0x3F0 + DP @ 6 - W!   -4 ALLOT
  THEN DP @ TO :-SET
; IMMEDIATE

: WHILE \ 94
  ?COMP 0 TC-?BRANCH, >MARK 1
  2SWAP
; IMMEDIATE

: M_WL  2DUP [ ALSO TC-IMM ]
  [ ' WHILE COMPILE, ] \ Note: at this stage, `POSTPONE` from TC-IMM cannot be used.
 [ PREVIOUS ] ; IMMEDIATE

: ELSE
  ?COMP 0 TC-BRANCH,
  TC>RESOLVE
  >MARK 2
; IMMEDIATE

: THEN  ?COMP  TC>RESOLVE ; IMMEDIATE

: REPEAT
\ Продолжить выполнение с позиции, заданной dest.
  ?COMP
  3 <> IF -2005 THROW THEN \ ABORT" `REPEAT` does not match `BEGIN`"
  DUP DP @ 2+ - DUP
  SHORT?
  IF SetJP 0xEB C, C, DROP
  ELSE DROP TC-BRANCH, THEN
  >RESOLVE
; IMMEDIATE

: AGAIN  POSTPONE AGAIN DP @ TO :-SET ; IMMEDIATE
: RECURSE POSTPONE RECURSE ; IMMEDIATE
: BEGIN  POSTPONE BEGIN  DP @ TO :-SET  ; IMMEDIATE
\ : ORDER  ORDER ;

HEX

: DO   \ 94
  ?COMP
  TC-INLINE( C-DO )
  SetOP  0x68 C, DP @ 4 ALLOT  \ PUSH #
  SetOP  0x52 C,               \ PUSH EDX
  SetOP  0x53 C,               \ PUSH EBX
  4 ALIGN-CODE-TO
  DP @ DUP TO :-SET
; IMMEDIATE

: ?DO   \ 94 CORE EXT
  ?COMP
  OP0 @ :-SET  UMAX TO :-SET
  TC-INLINE( NIP NIP )
  0xBB C, DP @ 4 ALLOT
  TC-INLINE( C-?DO )
  DP @ DUP TO :-SET
; IMMEDIATE

: LOOP   \ 94
  ?COMP
  24 04FF W, C, \ inc dword [esp]
  042444FF , \ inc dword 4 [esp]
  HERE 2+ - DUP SHORT?   SetOP SetJP
  IF
    71 C, C, \ jno short
  ELSE
    4 - 0F C, 81 C, , \ jno near
  THEN    SetOP
  0C24648D , \ lea esp, 0c [esp]
  *DP@ SWAP !
; IMMEDIATE

: +LOOP    \ 94
  ?COMP
  1 C, 4 C, 24 C, SetOP \ ADD     [ESP], EAX
  04244401 , \ ADD     4 [ESP] , EAX
  'DROP INLINE,
  HERE 2+ - DUP SHORT?   SetOP SetJP
  IF
    71 C, C, \ jno short
  ELSE
    4 - 0F C, 81 C, , \ jno near
  THEN    SetOP
  0C24648D , \ lea esp, 0xC [esp]
  *DP@ SWAP !
; IMMEDIATE

: I  ?COMP TC-INLINE( C-I ) ;  IMMEDIATE

: UNLOOP  \ 94
  ?COMP
  SetOP  0C24648D , \ lea esp, 0c [esp]
; IMMEDIATE

: LEAVE    \ 94
  ?COMP
  SetOP 0824648D , \ lea esp, 08 [esp]
  SetOP C3 C,  \ ret
; IMMEDIATE

: >R      ?COMP  TC-INLINE( C-(>R) ) ;  IMMEDIATE
: R>      ?COMP  TC-INLINE( C-(R>) ) ;  IMMEDIATE
: RDROP   ?COMP  TC-INLINE( C-(RDROP) ) ;  IMMEDIATE

: 2>R     ?COMP  TC-INLINE( SWAP C-(>R) C-(>R) )  ; IMMEDIATE
: 2R>     ?COMP  TC-INLINE( C-(R>) C-(R>) SWAP )  ; IMMEDIATE
: 2RDROP  ?COMP  TC-INLINE( C-(RDROP) C-(RDROP) ) ; IMMEDIATE


: EXECUTE
\ NB: This implementation is used only by TC when translating code for the target system
  TC-INLINE( C-EXECUTE )
; IMMEDIATE


: ?DUP ( 0 -- 0 | x1\0 -- x1 x1 )
\ NB: This implementation is used only by TC when translating code for the target system
  STATE @
                 IF   HERE TO :-SET
                      TC-INLINE( C-?DUP )
                      HERE TO :-SET
                 ELSE ?DUP
                 THEN ;   IMMEDIATE

: THROW
     STATE @ IF
     OPT_INIT OP0 @ C@ 0xB8 = 0 AND
     IF  0xE9 C,              \ машинная команда JMP
         THROW-CODE  DP @ CELL+ - ,
\          DP @ TO LAST-HERE
         EXIT
     THEN
     OPT_CLOSE
     0x850FC00B , \  or eax, eax \  jnz near
     THROW-CODE DP @ CELL+ - ,
     'DROP    INLINE,
     ELSE THROW
     THEN ; IMMEDIATE


\ Set a translator for numbers in TC-IMM vocabulary.
\ This way, it is only effective when translating a target definition body.
: NOTFOUND ( a u -- )  TC-?SLITERAL ;

: ... 0 TC-BRANCH, >MARK DUP >VIRT , 1 >RESOLVE ; IMMEDIATE
GET-CURRENT ' TC XTVOC>WID SET-CURRENT \ `..:` must be in the same wordlist as `CREATE`
: ..: ( "name" -- scatt-sys ) [T] ALSO TC-IMM  TC-TAKE-XT  >BODY DUP @  VIRT> TC>RESOLVE1  ] ;
SET-CURRENT
: ;.. ( scatt-sys -- ) DUP CELL+ TC-BRANCH, >MARK >VIRT SWAP ! [COMPILE] [  PREVIOUS [I] ; IMMEDIATE

: _@    8B C, 00 C, ; IMMEDIATE

TARGET-POSIX [IF]
S" src/tc-dl-imm.f" INCLUDED
[THEN]

\ ( Order: Forth ; Current: TC-IMM )
DEFINITIONS \ End of TC-IMM definitions


HERE 10000 + 10000 / 10000 * 2000 + DP !    \ выравнивание
DECIMAL

HERE assume-image-start  \ t{ HERE >VIRT -> TC-IMAGE-START }t
\ Note: this should match the `.forth` setting in "./spf.f"

\ *** поехали! ***
ONLY FORTH DEFINITIONS ALSO TC

\ Note: TC-?LITERAL is taken into account via NOTFOUND in TC-IMM
' MCOMPILE, SET-XT-COMPILER
