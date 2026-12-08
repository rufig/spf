\ $Id$
\

: is_path_delimiter ( c -- flag )
  [CHAR] / =
;

: ModuleName ( -- addr u )
  (( S" /proc/self/exe" DROP SYSTEM-PAD 1024 )) readlink
  DUP -1 = IF DROP 0 THEN
  SYSTEM-PAD SWAP
  \ NB: not asciiz!
  \ 2DUP + 0 SWAP C!
;
