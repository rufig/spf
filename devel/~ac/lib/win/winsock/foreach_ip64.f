REQUIRE IP4-EACH ~ac/lib/win/winsock/interfaces64.f
\ Like Eserv's final foreach_ip6.f with IPv6 mode off, visit active
\ adapters first. External NAT addresses are never listener candidates.
VARIABLE ExternIP
VARIABLE ExternIPs
: ForEachLocalIP ( xt -- ior ) 0 FALSE IP4-EACH ;
: ForEachIP { xt \ p -- ior }
  xt ForEachLocalIP ?DUP IF EXIT THEN
  ExternIP @ ?DUP IF xt EXECUTE THEN
  ExternIPs @ -> p
  p IF BEGIN p @ ?DUP WHILE xt EXECUTE p CELL+ -> p REPEAT THEN
  0
;
\ Keep the bounded acWEB64 numeric list format for DNS and rule input.
\ Publish full cells with a terminating zero as required by ExternIPs.
: IP4-READ-LIST { a u list \ n ip part digits c -- }
  0 list ! 0 -> ip 0 -> part 0 -> n 0 -> digits
  u 1+ 0 DO
    I u = IF BL ELSE a I + C@ THEN -> c
    c [CHAR] , = c BL = OR c 9 = OR IF
      digits part OR IF
        part 3 <> digits 0= OR list @ 16 < 0= OR IF -12202 THROW THEN
        ip n 24 LSHIFT OR list CELL+ list @ 4 * + L! 1 list +!
        0 -> ip 0 -> part 0 -> n 0 -> digits
      THEN
    ELSE c [CHAR] . = IF
      digits 0= part 3 < 0= OR IF -12202 THROW THEN
      ip n part 8 * LSHIFT OR -> ip part 1+ -> part 0 -> n 0 -> digits
    ELSE
      c [CHAR] 0 [CHAR] 9 1+ WITHIN 0= IF -12202 THROW THEN
      n 10 * c [CHAR] 0 - + -> n digits 1+ -> digits
      n 255 > digits 3 > OR IF -12202 THROW THEN
    THEN THEN
  LOOP
;
CREATE ip4-external 17 CELLS ALLOT
USER-CREATE ip4-parsed 72 USER-ALLOT
: ExternIPlist { a u \ count -- }
  a u ip4-parsed IP4-READ-LIST 0 -> count
  ip4-parsed @ 0 ?DO
    ip4-parsed CELL+ I 4 * + L@ ?DUP IF
      ip4-external count CELLS + ! count 1+ -> count
    THEN
  LOOP
  0 ip4-external count CELLS + !
  ip4-external ExternIPs !
;
: ExternIPs: SOURCE >IN @ /STRING ExternIPlist SOURCE NIP >IN ! ;
: ExternIP:
  PARSE-NAME ip4-parsed IP4-READ-LIST
  ip4-parsed @ 1 <> IF -12202 THROW THEN
  ip4-parsed CELL+ L@ ExternIP !
;
: IsLocalhost 255 AND 127 = ;
: IsLanIP ( ip -- flag )
  DUP 0x0100007F = IF DROP TRUE EXIT THEN
  DUP 255 AND 10 = IF DROP TRUE EXIT THEN
  DUP 0xFFFF AND 0xA8C0 = IF DROP TRUE EXIT THEN
  0xF0FF AND 0x10AC =
;
: IP4-MATCH { found ip addr -- flag ip } found ip addr = OR ip ;
VECT IP4-LOCAL? ( ip -- flag )
:NONAME FALSE SWAP ['] IP4-MATCH ForEachLocalIP 2DROP ; TO IP4-LOCAL?
: IsMyIP { ip \ p -- flag }
  ip IsLocalhost IF TRUE EXIT THEN
  ExternIP @ ?DUP IF ip = IF TRUE EXIT THEN THEN
  ExternIPs @ -> p
  p IF BEGIN p @ ?DUP WHILE ip = IF TRUE EXIT THEN p CELL+ -> p REPEAT THEN
  ip IP4-LOCAL?
;
[DEFINED] GetHostIP [IF]
  : IsMyHostname GetHostIP IF DROP FALSE EXIT THEN IsMyIP ;
  : IsMyHostnameAndNotLocalhost
    GetHostIP IF DROP FALSE EXIT THEN DUP IsLocalhost IF DROP FALSE EXIT THEN IsMyIP
  ;
[THEN]
