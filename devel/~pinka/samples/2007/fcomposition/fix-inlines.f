WARNING @ WARNING 0!

\ System-specific hacks for R-words
: >R       R> 2>R  ;
: R>       2R> >R  ;
: RDROP    R> RDROP >R ;
: 2R>      R> 2R> ROT >R ;
: 2>R      R> UNROT 2>R >R ;

\ Данные слова переопределены, т.к. они имеют собственные компиляторы,
\ и эти компиляторы откладывают код конкретно в штатное хранилище,
\ а нам надо откладывть в целевое, никак здесь со штатным не связанное.


\ These words are immediate NOPs in spf4
: CHARS    CHARS ;
: >CHARS   >CHARS ;

WARNING !
