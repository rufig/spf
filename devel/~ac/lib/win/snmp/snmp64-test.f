\ Local WinSNMP objects only. No listener or network traffic.
REQUIRE SNMP64-BUILT? ~ac/lib/win/snmp/snmp.f
: check 0= IF SOURCE TYPE CR 9 HALT THEN ;
SNMP64-BUILT? check
DEPTH CONSTANT initial-depth
\ No messages are requested. Only the four register arguments are used.
:NONAME 2DROP 2DROP 1 ; 4 CELLS CALLBACK: TestCallback
SNMPnRetransmitMode SNMPnTranslateMode SNMPnLevel
SNMPnMinorVersion SNMPnMajorVersion SnmpStartup 1 = check
0 ' TestCallback 0 0 SnmpCreateSession DUP 0<> check SNMPsession !
: read-vb ( syntax -- )
  SNMPoutoid 2 CELLS ERASE SNMPoutvalue 3 CELLS ERASE
  SNMPoutvalue SNMPoutoid 1 SNMPoutvbl @ SnmpGetVb check
  SNMPoutvalue L@ = check
;
: free-oid SNMP_SYNTAX_OID SnmpFreeDescriptor check ;
: number= ( n syntax -- )
  read-vb SNMPoutvalue CELL+ L@ = check SNMPoutoid free-oid
;
: oid= ( a u oid -- )
  PAD 256 ROT SnmpOidToStr check PAD ASCIIZ> COMPARE 0= check
;
: 1.3.6.1.2.1.1.4.0
  SNMPpdu_type @ SNMP_PDU_GETNEXT = check 123 SnmpSetGaugeReply
;
: exercise { \ request reply -- }
  S" 1.3.6.1.2.1.1.3.0" SnmpOidName
  0 OVER SNMPsession @ SnmpCreateVbl DUP 0<> check SNMPoutvbl ! free-oid
  SNMPoutvbl @ SnmpCountVbl 1 = check
  1 -12 SnmpSetIntReply 4294967284 SNMP_SYNTAX_INT number=
  1 4294967297 SnmpSetCounterReply 1 SNMP_SYNTAX_CNTR32 number=
  1 456 SnmpSetGaugeReply 456 SNMP_SYNTAX_GAUGE32 number=
  1 789 SnmpSetTimeReply 789 SNMP_SYNTAX_TIMETICKS number=
  1 S" 1.3.6.1.2.1.1.4.0xxx" 3 - SnmpSetReplyName
  1 S" ok" SnmpSetStrReply SNMP_SYNTAX_OCTETS read-vb
  S" 1.3.6.1.2.1.1.4.0" SNMPoutoid oid= SNMPoutoid free-oid
  SNMPoutvalue 2 CELLS + @ SNMPoutvalue CELL+ L@ S" ok" COMPARE 0= check
  SNMPoutvalue CELL+ SNMP_SYNTAX_OCTETS SnmpFreeDescriptor check
  1 S" 1.3.6.1.4.1.18474" SnmpSetOidReply SNMP_SYNTAX_OID read-vb
  S" 1.3.6.1.4.1.18474" SNMPoutvalue CELL+ oid=
  SNMPoutvalue CELL+ free-oid SNMPoutoid free-oid
  SNMPoutvbl @ 0 0 42 SNMP_PDU_GETNEXT SNMPsession @ SnmpCreatePdu DUP 0<> check SNMPoutpdu !
  SNMPoutvbl @ -> request 0 SNMPoutvbl !
  SnmpPrepareResponse
  SNMPrequest_id L@ 42 = check
  SNMPoutvbl @ -> reply
  SNMPoutvbl 0 0 0 SNMPpdu_type SNMPoutpdu @ SnmpGetPduData check
  123 SNMP_SYNTAX_GAUGE32 number=
  SNMPpdu_type L@ SNMP_PDU_RESPONSE = check
  SnmpFreeReceivedPdu SnmpFreeReceivedPdu
  reply SnmpFreeVbl check request SnmpFreeVbl check
  SNMPoutvbl @ SNMPoutpdu @ OR 0= check
;
exercise exercise
SNMPsession @ SnmpClose check 0 SNMPsession !
SnmpCleanup check
ALSO SO NEW: USER32.DLL
SNMP64-WL SET-CURRENT
: queue-test ( wp -- ) 0 SWAP S64-NOTIFY S64-window-handle @ 4 PostMessageA check ;
PREVIOUS
SNMP64-WL SET-CURRENT
VARIABLE notifications
:NONAME -1 SnmpWaitingPdu +! 1 notifications +! ; TO vSnmpOnRecv
SnmpInit SNMPsession @ DUP 0<> check SnmpInit SNMPsession @ = check
1 queue-test 0 queue-test SnmpPoll
notifications @ 1 = check SnmpWaitingPdu @ 0= check
SnmpShutdown SnmpShutdown SnmpPoll
S64-window-handle @ SNMPsession @ OR 0= check
SnmpInit 0 queue-test SnmpPoll notifications @ 2 = check SnmpShutdown
DEPTH initial-depth = check
.( WinSNMP tests passed ) CR BYE
