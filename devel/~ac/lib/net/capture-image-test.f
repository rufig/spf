\ Run with dsForth64 in an empty scratch directory, then run the saved
\ capture-test.exe (ELF on Linux) there to check both default file names.
REQUIRE { lib/ext/locals.f
REQUIRE SWARM-DTLS-SERVE ~ac/lib/net/dtls-net.f
: ?CAPTURE ( f -- ) 0= IF -2951 THROW THEN ;
: CHECK-DEFAULTS ( -- )
   BADPKT-PFX 2@ S" swarm-badpkt-" COMPARE 0= ?CAPTURE
   FCERT-PFX 2@ S" swarm-foreigncert-" COMPARE 0= ?CAPTURE ;
: CHECK-SETTERS ( -- )
   S" temp-" PAD SWAP MOVE
   PAD 5 SET-BADPKT-FILE PAD 5 SET-FCERT-FILE
   PAD 5 ERASE
   BADPKT-PFX 2@ S" temp-" COMPARE 0= ?CAPTURE
   FCERT-PFX 2@ S" temp-" COMPARE 0= ?CAPTURE
   PAD 256 ['] SET-BADPKT-FILE CATCH -18 = ?CAPTURE 2DROP
   PAD 256 ['] SET-FCERT-FILE CATCH -18 = ?CAPTURE 2DROP ;
: CAPTURE-TEST ( -- )
   CHECK-DEFAULTS
   S" abc" 0 42 SAVE-BADPKT S" def" SAVE-FCERT
   BADPKT-N @ 1 = FCERT-N @ 1 = AND ?CAPTURE
   CHECK-SETTERS ." capture image test passed" CR BYE ;
CHECK-DEFAULTS
' CAPTURE-TEST TO <MAIN>
S" capture-test.exe" SAVE BYE
