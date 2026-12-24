REQUIRE [IF] lib/include/tools.f
1 CELLS 8 = [IF]
1 CONSTANT VER_PLATFORM_WIN32_WINDOWS
2 CONSTANT VER_PLATFORM_WIN32_NT

0 VALUE WinNT?
0 VALUE WinVer

[DEFINED] WINAPI64: [IF]
  [UNDEFINED] GetVersionExA [IF] 1 WINAPI64: GetVersionExA KERNEL32.DLL [THEN]
  \ OSVERSIONINFOA contains DWORDs even on Win64. Keep the compatibility
  \ version reported by GetVersionExA, as in the original SPF4 library.
  CREATE winver-info 148 ALLOT ALIGN
  : InitWinNT ( -- )
    148 winver-info L!
    winver-info GetVersionExA IF
      winver-info 16 + L@ VER_PLATFORM_WIN32_NT = TO WinNT?
      winver-info 4 + L@ 10 * winver-info 8 + L@ + TO WinVer
    ELSE FALSE TO WinNT? 0 TO WinVer THEN
  ;
[ELSE]
  : InitWinNT ( -- ) FALSE TO WinNT? 0 TO WinVer ;
[THEN]
InitWinNT
[DEFINED] AT-PROCESS-STARTING [IF]
  ..: AT-PROCESS-STARTING InitWinNT ;..
[THEN]
[ELSE]
WINAPI: GetVersionExA KERNEL32.DLL

1 CONSTANT VER_PLATFORM_WIN32_WINDOWS
2 CONSTANT VER_PLATFORM_WIN32_NT

0 VALUE WinNT?
0 VALUE WinVer \ Win2000=50, XP=51, Win2003=52, Vista/2008=60, Windows7/2008R2=61

: InitWinNT ( -- )
  148 HERE !
  HERE GetVersionExA 0<>
  HERE 4 CELLS + @ VER_PLATFORM_WIN32_NT = AND TO WinNT?
  HERE CELL+ @ 10 * HERE CELL+ CELL+ @ + TO WinVer
; InitWinNT

..: AT-PROCESS-STARTING InitWinNT ;..
[THEN]
