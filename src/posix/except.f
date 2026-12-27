\ $Id$
( Обработка аппаратных исключений [деление на ноль, обращение
  по недопустимым адресам, и т.д.] - путем перевода в THROW.
  Copyright [C] 1992-1999 A.Cherezov ac@forth.org
  Cентябрь 1999
)

   H-STDIN  VALUE  H-STDIN    \ хэндл файла - стандартного ввода
   H-STDOUT VALUE  H-STDOUT   \ хэндл файла - стандартного вывода
   H-STDERR VALUE  H-STDERR   \ хэндл файла - стандартного вывода ошибок
          0 VALUE  H-STDLOG

: AT-THREAD-FINISHING ( -- ) ... ;
: AT-PROCESS-FINISHING ( -- ) ... ;

: HALT ( ERRNUM -> ) \ выход с кодом ошибки
  SET-TERMINATION-STATUS
  AT-THREAD-FINISHING
  AT-PROCESS-FINISHING
  TERMINATION-STATUS
  FREE-THREAD-MEMORY \ Actually, this is not necessary
  1 <( )) exit
;
: BYE-STATUS ( char.status -- ) HALT ; \ See-also: https://github.com/ForthHub/discussion/discussions/162#discussioncomment-10350537
