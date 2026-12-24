REQUIRE WinNT? ~ac/lib/win/winver.f
[DEFINED] WINAPI64: 1 CELLS 4 = OR CONSTANT WINVER-WINDOWS
DEPTH CONSTANT initial
: check-winver
  [ WINVER-WINDOWS ] [IF]
    WinNT? 0= WinVer 50 < OR IF -771 THROW THEN
  [ELSE]
    WinNT? WinVer OR IF -771 THROW THEN
  [THEN]
;
check-winver
FALSE TO WinNT? -1 TO WinVer InitWinNT check-winver
DEPTH initial <> -772 AND THROW
.( winver-ok ) CR
