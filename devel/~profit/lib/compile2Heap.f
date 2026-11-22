\ Компиляция кода в кучу. Память добирается блоками (кусками) по мере 
\ компиляции. Блоки сцепляются безусловными переходами. "Системный" 
\ кодофайл никак не задевается.

\ Создание виртуального кодофайла:
\ <действие-по-окончании-кодофайла> <размер-кусков> _CREATE-VC ( xt n -- v_codefile )
\ где <действие-по-окончании-кодофайла> выполняется после того как выполнятся 
\ все куски кода

\ v_codefile -- адрес "виртуального кодофайла", в дальнейшем просто vc

\ Если вы явно скомпилируете в кодофайл RET или другую аналогичную команду
\ выхода из определения то <действие-по-окончании-кодофайла> не выполнится.

\ Создание кодофайла со значениями по-умолчанию (рекомендуется):
\ CREATE-VC ( -- vc )
\ Размер блоков ставится в зависимости от настроек системы, обычно 
\ -- 4кб. Действие по окончании -- NOOP.

\ VC-, VC-COMPILE, VC-LIT, VC-RET, аналогичны
\ ,    COMPILE,    LIT,    RET,
\ только требуют дополнительный параметр -- vc
\ , то есть кодофайл куда идёт компиляция

\ Есть также слово VC-COMPILED ( addr u vc -- )
\ Которое _компилирует_ команды форта в виде строки addr u
\ в кодофайл vc.
\ Режим ставится на время компиляции и восстанавливается.

\ ВНИМАНИЕ: "рвать" куски определения со структурами
\ управления не получится, то есть например, сначала написать:
\ S" BEGIN ... WHILE " vc VC-COMPILED 
\ а потом:
\ S" ... REPEAT" vc VC-COMPILED
\ Так как стек структур управления не сохраняется.

\ TODO: Сохранять стек структур управления (control-flow stack)
\ отдельно для каждого кодофайла

\ TODO: CASE ... ENDCASE ?


\ Слово VC- ( vc --> \ <-- ) переключает все компилирующие слова,
\ идущие после него, на виртуальный кодофайл vc в пределах определения

\ Вызывать скомпилированный в кодофайл код можно так:
\ vc XT-VC EXECUTE
\ либо:
\ vc EXECUTE

\ Но если нужно посмотреть (SEE) код то смотреть надо его так
\ vc XT-VC REST
\ Впрочем, запускать vc EXECUTE проще.

\ После каждой компиляции в vc , его можно сразу запускать без 
\ дополнительных обработок. То есть:

\ CREATE-VC VALUE vc
\ 1 vc VC-LIT,
\ vc EXECUTE .
\ Вывод: 1

\ ' 1+ vc VC-COMPILE,
\ vc EXECUTE .
\ Вывод: 2

\ Все куски развязываются и освобождаются DESTROY-VC ( vc -- )

\ REQUIRE MemReport ~day/lib/memreport.f
REQUIRE [IF] lib/include/tools.f
REQUIRE PageSize ~profit/lib/get-system-info.f
REQUIRE /TEST ~profit/lib/testing.f
REQUIRE __ ~profit/lib/cellfield.f
REQUIRE CONT ~profit/lib/bac4th.f
REQUIRE REPLACE-WORD lib/ext/patch.f

MODULE: codepatches

PageSize CELL - CONSTANT MEM-PAGE

MM_SIZE 2 CELLS MAX 32 MAX 2* CONSTANT luft  \ сколько байт допуска

0
1 -- rlit     \ инструкция PUSH (0x68)
__ firstBlock \ первый блок занятый под кодофайл памяти
1 -- ret      \ инструкция RET (0xC3)
__ALIGN       \ выравниваем по ячейке
__ block      \ размер блоков, которыми надо брать память для кода
__ there      \ сохраняемый HERE в этом виртуальном кодофайле
__ lastBlock  \ последний кусок
__ limit      \ временная переменная, куда записывается граничный
              \ адрес, после пересечения которого надо начинать новый блок
__ end-vc     \ действие, выполняемое после обработки всех блоков vc
CONSTANT codePatches

\ Поле firstBlock структуры виртуального кодофайла указывает на
\ другой, связанный список блоков кода. Каждый из них имеет в
\ начале структуру:
\ ---------------- начало блока
\ размер блока
\ ----------------
\ ... здесь идёт код блока
\ ... NOP'ы-заглушки
\ ---------------- отсюда начинается концевой набор полей блока
\ 0x68 маш. команда PUSH
\ nextBlock -- поле хранящее адрес следующего блока
\ 0xС3 маш. команда RET
\ ---------------- конец блока

\ Начальный набор полей блока
0
__ blockSize   \ размер блока
__ blocks'Code \ отсюда начинается код и идёт вплоть end-struc
DROP

\ Концевой набор полей блока
0
1 -- rlit0     \ инструкция PUSH (0x68)
__ nextBlock0  \ след. кусок кодофайла, поле связи
1 -- ret0      \ инструкция RET (0xC3)
CONSTANT end-struc

USER vc \ текущий виртуальный кодофайл

\ От адреса его начала блока вычислить адрес начала концевого набора полей блока
: end-struct-addr ( addr1 -- addr2 ) DUP blockSize @ + end-struc - ;

\ Слова для вычисления адресов полей в концевом блоке от адреса начала блока
: rlit1 ( addr1 -- addr2 ) end-struct-addr rlit0 ;
: ret1 ( addr1 -- addr2 ) end-struct-addr ret0 ;
: nextBlock ( addr1 -- addr2 ) end-struct-addr nextBlock0 ;

\ VARIABLE counter counter 0!

\ Взятие в кодофайл нового куска кода
: allocatePatch ( vc -- block ) >R
R@ block @ ALLOCATE-RWX THROW ( адрес-куска R: адрес-структуры-кодофайла )
\ counter 1+!  counter @ CR .  \ для контроля забора и отдачи памяти
DUP R@ lastBlock !             \ в структуре кодофайла указываем новый последний кусок кода
DUP R@ block @ 0x90 FILL       \ заполняем весь кусок маш. командами NOP
R@ block @ OVER blockSize !    \ у нового блока прописываем его размер
0x68 OVER rlit1 C!             \ вставляем в паз нужную маш. команду
0xC3 OVER ret1 C!              \ вставляем в паз нужную маш. команду
R@ end-vc @ OVER nextBlock !   \ последний кусок кода всегда указывает на конечное значение
DUP blocks'Code R@ there !     \ продвигаем локальный HERE кодофайла на начало нового куска кода
DUP R@ block @ + luft -        \ вычисляем конце нового блока в памяти и вводим некий "допуск", люфт
R@ limit !                     \ установка границы текущего блока кодофайла
RDROP ;

:NONAME  ( -- )       \ Обработчик компиляции
HERE vc @ limit @ < IF EXIT THEN \ Проверка на выход за границы текущего блока кодофайла
\ Если пред. проверка не выкинула нас, то нужно добавлять ещё кусок кода
\ HERE 1- C@ 0= IF 0 HERE 1- C! THEN

vc @ lastBlock @ end-struct-addr HERE - \ узнаём сколько нужно байтов нужно забить NOP'ами до конца блока
6 /MOD 0 ?DO SetOP I 1 AND IF 0x898D W, ELSE 0x9B8D W, THEN  0 , LOOP   \ пишем длинные NOP'ы (шестибайтовые) -- LEA ECX, 0 [ECX] / LEA EBX, 0 [EBX]
DUP 2/ 0 ?DO SetOP I 1 AND IF 0x098D W, ELSE 0x1B8D W, THEN LOOP        \ пишем средние NOP'ы (двухбайтовые) -- LEA ECX, [ECX] / LEA EBX, [EBX]
1 AND IF SetOP 0x90 C, THEN  \ и (если надо) ставим последний байт -- XCHG EAX, EAX

vc @ lastBlock @                 \ запоминаем текущий блок в который компилировали
vc @ allocatePatch ( block )     \ берём из кучи новый блок
blocks'Code SWAP nextBlock !     \ связываем новый блок кода с предыдущим
vc @ there @ DP !
; CONSTANT VC-CHECK

: firstBlock! ( xt vc -- ) SWAP blocks'Code SWAP firstBlock ! ;
: firstBlock@ ( vc -- xt ) firstBlock @ 0 blocks'Code - ;

EXPORT

' NOOP ->VECT ON-COMPILE-START ( xt -- xt )

[DEFINED] MACROOPT-WL [IF]
MACROOPT-WL ALSO CONTEXT !
: INLINE2, ( CFA --  ) ON-COMPILE-START  OPT_INIT  _INLINE, OPT_CLOSE ;
PREVIOUS
[ELSE]
\ Если оптимизатор не будет включён в ядро (BUILD-OPTIMIZER в src/spf_compileoptions.f),
\ то INLINE, определяется по-другому

: INLINE2, ( CFA --  ) 
ON-COMPILE-START
 BEGIN COUNT DUP 0xC3 <> 
 WHILE C, 
 REPEAT 2DROP ;
[THEN]

\ This no longer works after the macroopt update.
\ See: 2025-02-05 a7e4ce7d "FIX src -- compliance of `?DUP` and `EXECUTE`"
.( ERROR: the hacks in "devel/~profit/lib/compile2Heap.f" no longer work. Abort. )
CR ABORT

' INLINE2, ' INLINE, REPLACE-WORD \ заменяем системное действие прямой подстановки маш. кода

: COMPILE2,  \ 94 CORE EXT
    ON-COMPILE-START
    CON>LIT 
    IF  INLINE?
      IF     INLINE,
      ELSE   _COMPILE,
      THEN
    THEN
;
' COMPILE2, ' COMPILE,  REPLACE-WORD \ заменяем системное действие компиляции

\ Создать кодофайл (хранилище кода) где:
\ blockSize -- размер "кусков" которые создаются когда компиляция внутри этого кодофайла приближается к границе
\ end-vc -- действие выполняемое после исполнения всего кода из всех кусков внутри кодофайла 
\ (при условии что выход их определения EXIT не будет вызван явно)
: _CREATE-VC ( end-vc blockSize -- vc )
\ NB: vc is a subtype of xt and contains executable code in the first 6 bytes
codePatches ALLOCATE-RWX THROW >R
0x68 R@ rlit C!
0xC3 R@ ret C!
R@ block !
R@ end-vc !
R@ allocatePatch R@ firstBlock!
R> ;

\ Создать кодофайл со значениями по умолчанию
: CREATE-VC (  -- vc ) ['] NOOP MEM-PAGE _CREATE-VC ; \ по-умолчанию блоки по размеру памяти минимально забираемой из кучи


\ Уничтожить кодофайл и память занятую под его "куски"
: DESTROY-VC ( vc -- )
DUP end-vc @ SWAP DUP firstBlock@ blocks'Code ( end-vc vc xt )
SWAP FREE-RWX THROW \ освобождаем управляющую структуру кодофайла
BEGIN
0 blocks'Code - \ от xt переходим к адресу блока кода, для этого отходим назад
DUP nextBlock @
SWAP FREE-RWX THROW
\ -1 counter +!  counter @ CR . \ для контроля забора и отдачи памяти
2DUP = UNTIL 2DROP ;

\ vc является и хэндлом-указателем на структуру, и одновременно исполняемым адресом
\ Т.е. значение vc можно дать на вход EXECUTE в любое время
\ Вначале это структуры расположены маш. инструкции делающие переход в первый кусок
\ кодофайла
\ Но если нужен именно адрес кода первого куска, а не адрес перехода (например для 
\ дизассемблирования), то это делается словом:
: XT-VC ( vc -- xt ) firstBlock@ blocks'Code ;

\ Слово-"шаблон" задающее начальные (до CONT) и конечные действия (после CONT) для 
\ группы слов VC-... которые имеют дело с компиляцией в кучу
: VC- ( ... vc --> \ <-- ) PRO
DUP vc KEEP! \ сохраняем текущий вирт. кодофайл в глобальной скрытой переменной
there @ DP KEEP! \ запись в переменную DP с восстановлением старого значения при откате
ClearJpBuff \ так как мы теперь находимся уже в другом кодофайле, то
\ переходы старого нам не нужны ("исправление" для J_@ которое не
\ учитывает возможность переключения DP )
\ ещё немножко придушим оптимизатор:
\ 10 0 DO SetOP LOOP \ выставляем отметки предыдущих операций на один и тот же текущий HERE
\ HERE DUP TO LAST-HERE DUP TO :-SET TO J-SET \ выставляем отметки условных и безусловных переходов на текущий HERE
['] ON-COMPILE-START CFL + KEEP \ сохраняем старое значение контроля
VC-CHECK TO ON-COMPILE-START \ включаем контроль компиляции на время активности виртуального кодофайла
\ BACK TO MM_SIZE TRACKING MM_SIZE BDROP  0 TO MM_SIZE \ окончательно глушим оптимизатор, запрещая ему инлайн
CONT \ "нырок" -- здесь выполняется код идущий после VC-
HERE MM_SIZE CELL+ 2 CELLS MAX 0x90 FILL \ лом против оптимизатора которые "схлопывая" маш. инструкцию, заполняет образующиеся пустоты 0x00
HERE vc @ there ! ; \ сохранение HERE виртуального кодофайла после компиляции в него

: VC-COMPILE, ( xt vc -- ) VC- COMPILE, ;
: VC-COMPILE-NAME ( nt vc -- ) VC- COMPILE-NAME ;
: VC-POSTPONE
  \ Interpretation: ( -- never )
  \ Compilation: ( "wordname" -- )
  \ RunTime: ( any vc -- any )
  ?COMP  TAKE-NAME ( nt ) LIT,  POSTPONE SWAP POSTPONE VC-COMPILE-NAME
; IMMEDIATE
: VC-, ( n vc -- ) VC- , ;
: VC-LIT, ( n vc -- ) VC- LIT, ;
: VC-DLIT, ( du vc -- ) >R SWAP R@ VC-LIT, R> VC-LIT, ;
: VC-RET, ( vc -- ) VC- POSTPONE EXIT ;

\ Скомпилировать команды форта, заданные в виде строки addr u,
\ в кодофайл vc
: VC-COMPILED ( addr u vc -- )
VC- TRUE STATE KEEP! EVALUATE ;

;MODULE


/TEST

REQUIRE TYPE>STR ~ygrek/lib/typestr.f
REQUIRE TESTCASES ~ygrek/lib/testcase.f


0 VALUE t


: numb3rs  S" 1 2 3 4 5 6" EVALUATE ;

: simple-numb3rs  numb3rs ;

: numb3rs-in-heap
CREATE-VC TO t
START{ t VC- numb3rs }EMERGE
t VC-RET,
t XT-VC EXECUTE
t DESTROY-VC ;



: loop ;

: simple-loop  1000 0 DO  10 1 DO I DUP * . LOOP  LOOP ;

: compile-loop-in-heap
CREATE-VC TO t
1000 0 DO
S" 10 1 DO I DUP * . LOOP " t VC-COMPILED
LOOP
t VC-RET,
t XT-VC EXECUTE
t DESTROY-VC ;

TESTCASES compile to heap test

(( numb3rs-in-heap -> simple-numb3rs ))

' simple-loop TYPE>STR
' compile-loop-in-heap TYPE>STR
2DUP
STR@ ROT STR@ TEST-ARRAY

STRFREE STRFREE


END-TESTCASES