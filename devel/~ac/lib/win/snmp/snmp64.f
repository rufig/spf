\ WinSNMP x64, agent data and variable bindings. The SPF4 API uses
\ reverse argument order. smiUINT32 is still 4 bytes, HANDLE is a cell.
REQUIRE { lib/ext/locals.f
REQUIRE SO ~ac/lib/ns/so-xt.f
NS-ON
GET-CURRENT CONSTANT SNMP64-WL
ALSO SO NEW: Wsnmp32.dll
SNMP64-WL SET-CURRENT
[DEFINED] SnmpStartup CONSTANT SNMP64-BUILT?
SNMP64-BUILT? [IF]
: SnmpStartup 5 SnmpStartup ;
: SnmpCleanup 0 SnmpCleanup ;
: SnmpCreateSession 4 SnmpCreateSession ;
: SnmpOpen 2 SnmpOpen ;
: SnmpClose 1 SnmpClose ;
: SnmpGetLastError 1 SnmpGetLastError ;
: SnmpStrToEntity 2 SnmpStrToEntity ;
: SnmpSetPort 2 SnmpSetPort ;
: SnmpListen 2 SnmpListen ;
: SnmpFreeEntity 1 SnmpFreeEntity ;
: SnmpStrToContext 2 SnmpStrToContext ;
: SnmpContextToStr 2 SnmpContextToStr ;
: SnmpFreeContext 1 SnmpFreeContext ;
: SnmpRecvMsg 5 SnmpRecvMsg ;
: SnmpCreatePdu 6 SnmpCreatePdu ;
: SnmpGetPduData 6 SnmpGetPduData ;
: SnmpSetPduData 6 SnmpSetPduData ;
: SnmpSendMsg 5 SnmpSendMsg ;
: SnmpFreePdu 1 SnmpFreePdu ;
: SnmpCreateVbl 3 SnmpCreateVbl ;
: SnmpCountVbl 1 SnmpCountVbl ;
: SnmpGetVb 4 SnmpGetVb ;
: SnmpSetVb 4 SnmpSetVb ;
: SnmpFreeVbl 1 SnmpFreeVbl ;
: SnmpStrToOid 2 SnmpStrToOid ;
: SnmpOidToStr 3 SnmpOidToStr ;
: SnmpFreeDescriptor 2 SnmpFreeDescriptor ;
[THEN]
PREVIOUS
SNMP64-WL SET-CURRENT

SNMP64-BUILT? [IF]
VARIABLE SNMPnMajorVersion
VARIABLE SNMPnMinorVersion
VARIABLE SNMPnLevel
VARIABLE SNMPnTranslateMode
VARIABLE SNMPnRetransmitMode
VARIABLE SNMPsession
VARIABLE SNMPentity
VARIABLE SnmpWaitingPdu
VECT vSnmpOnRecv ' NOOP TO vSnmpOnRecv

\ A received packet and the buffers used for its reply belong to one worker.
USER SNMPoutpdu
USER SNMPoutcontext
USER SNMPdstentity
USER SNMPsrcentity
USER SNMPoutvbl
USER SNMPerror_index
USER SNMPerror_status
USER SNMPrequest_id
USER SNMPpdu_type
USER-CREATE SNMPoutoid 2 CELLS USER-ALLOT
USER-CREATE SNMPoutvalue 3 CELLS USER-ALLOT
USER-CREATE SnmpOutValue 3 CELLS USER-ALLOT

0xA0 CONSTANT SNMP_PDU_GET
0xA1 CONSTANT SNMP_PDU_GETNEXT
0xA2 CONSTANT SNMP_PDU_RESPONSE
0x02 CONSTANT SNMP_SYNTAX_INT
0x04 CONSTANT SNMP_SYNTAX_OCTETS
0x05 CONSTANT SNMP_SYNTAX_NULL
0x06 CONSTANT SNMP_SYNTAX_OID
0x41 CONSTANT SNMP_SYNTAX_CNTR32
0x42 CONSTANT SNMP_SYNTAX_GAUGE32
0x43 CONSTANT SNMP_SYNTAX_TIMETICKS
0x47 CONSTANT SNMP_SYNTAX_UINT32

: S64-FreeVbl ( -- )
  SNMPoutvbl @ ?DUP IF SnmpFreeVbl 0= THROW 0 SNMPoutvbl ! THEN
;
: SnmpFreeReceivedPdu ( -- )
  S64-FreeVbl
  SNMPoutpdu @ ?DUP IF SnmpFreePdu 0= THROW 0 SNMPoutpdu ! THEN
  SNMPoutcontext @ ?DUP IF SnmpFreeContext 0= THROW 0 SNMPoutcontext ! THEN
  SNMPsrcentity @ ?DUP IF SnmpFreeEntity 0= THROW 0 SNMPsrcentity ! THEN
  SNMPdstentity @ ?DUP IF SnmpFreeEntity 0= THROW 0 SNMPdstentity ! THEN
;

\ Win64 smiVALUE has syntax at +0 and the aligned union at +8.
\ smiOCTETS and smiOID have a DWORD length and a pointer at +8.
: S64-Value ( syntax -- addr )
  SnmpOutValue DUP 3 CELLS ERASE TUCK L!
;
: SnmpStrValue ( addr u -- value )
  SNMP_SYNTAX_OCTETS S64-Value DUP >R CELL+ TUCK L! CELL+ ! R>
;
: S64-Number ( n syntax -- value ) S64-Value TUCK CELL+ L! ;
: SnmpIntValue     SNMP_SYNTAX_INT S64-Number ;
: SnmpUintValue    SNMP_SYNTAX_UINT32 S64-Number ;
: SnmpGaugeValue   SNMP_SYNTAX_GAUGE32 S64-Number ;
: SnmpCounterValue SNMP_SYNTAX_CNTR32 S64-Number ;
: SnmpTimeValue    SNMP_SYNTAX_TIMETICKS S64-Number ;

\ The incoming string can be a slice without a terminating zero.
: S64-Oid! { a u dest \ z -- }
  u 1 1537 WITHIN 0= IF -24 THROW THEN
  u 1+ ALLOCATE THROW -> z a z u MOVE 0 z u + C!
  dest z SnmpStrToOid z FREE THROW 0= THROW
;
: SnmpOidValue ( a u -- value )
  SNMP_SYNTAX_OID S64-Value DUP >R CELL+ S64-Oid! R>
;
: SnmpOidName ( a u -- oid )
  0 S64-Value DUP >R S64-Oid! R>
;
: S64-Reply ( index value -- ) 0 ROT SNMPoutvbl @ SnmpSetVb 0= THROW ;
: SnmpSetStrReply     SnmpStrValue S64-Reply ;
: SnmpSetGaugeReply   SnmpGaugeValue S64-Reply ;
: SnmpSetIntReply     SnmpIntValue S64-Reply ;
: SnmpSetUintReply    SnmpUintValue S64-Reply ;
: SnmpSetCounterReply SnmpCounterValue S64-Reply ;
: SnmpSetTimeReply    SnmpTimeValue S64-Reply ;

\ SnmpSetVb copies the descriptor. Release it even if the update fails.
: S64-ReleaseOid ( status oid -- )
  SNMP_SYNTAX_OID SnmpFreeDescriptor 0= THROW 0= THROW
;
: SnmpSetOidReply { index a u \ value -- }
  a u SnmpOidValue -> value
  value 0 index SNMPoutvbl @ SnmpSetVb value CELL+ S64-ReleaseOid
;
: SnmpSetReplyName { index a u \ oid -- }
  a u SnmpOidName -> oid
  0 oid index SNMPoutvbl @ SnmpSetVb oid S64-ReleaseOid
;

\ The provider returns a newly allocated name. Requesting only the name
\ avoids allocating a second copy of an unused incoming value.
USER-CREATE S64-name 1536 USER-ALLOT
CREATE SNMPresp SNMP_PDU_RESPONSE ,
: S64-Dispatch { index -- }
  SNMPoutoid 2 CELLS ERASE
  0 SNMPoutoid index SNMPoutvbl @ SnmpGetVb 0= THROW
  S64-name 1536 SNMPoutoid SnmpOidToStr
  SNMPoutoid SNMP_SYNTAX_OID SnmpFreeDescriptor 0= THROW 0= THROW
  S64-name ASCIIZ> SFIND IF index SWAP EXECUTE ELSE 2DROP THEN
;
: SnmpPrepareResponse ( -- )
  S64-FreeVbl
  SNMPoutvbl SNMPerror_index SNMPerror_status SNMPrequest_id SNMPpdu_type
  SNMPoutpdu @ SnmpGetPduData 0= THROW
  SNMPpdu_type L@ DUP SNMP_PDU_GET = SWAP SNMP_PDU_GETNEXT = OR 0= IF -24 THROW THEN
  SNMPoutvbl @ SnmpCountVbl 1+ 1 ?DO I S64-Dispatch LOOP
  \ SnmpGetPduData returns a copy. Replace the PDU's bindings explicitly.
  SNMPoutvbl 0 0 0 SNMPresp SNMPoutpdu @ SnmpSetPduData 0= THROW
;
: SnmpExecReceivedPdu ( -- )
  SnmpPrepareResponse
  SNMPoutpdu @ SNMPoutcontext @ SNMPsrcentity @ SNMPentity @ SNMPsession @ SnmpSendMsg 0= THROW
;

\ Receive notifications on the owner thread, never on a WinSNMP thread
\ without a Forth USER area. HWND_MESSAGE also works in a service.
ALSO SO NEW: USER32.DLL
SNMP64-WL SET-CURRENT
: S64-Window 0 0 0 -3 0 0 0 0 0 0 S" STATIC" DROP 0 12 CreateWindowExA ;
: S64-Peek 5 PeekMessageA ;
: S64-Destroy 1 DestroyWindow ;
PREVIOUS
SNMP64-WL SET-CURRENT
0x8041 CONSTANT S64-NOTIFY
VARIABLE S64-window-handle
VARIABLE S64-started
CREATE S64-msg 48 ALLOT

: SnmpShutdown ( -- )
  SNMPsession @ ?DUP IF SnmpClose DROP 0 SNMPsession ! THEN
  0 SNMPentity ! 0 SnmpWaitingPdu !
  0 SNMPoutvbl ! 0 SNMPoutpdu ! 0 SNMPoutcontext !
  0 SNMPsrcentity ! 0 SNMPdstentity !
  S64-window-handle @ ?DUP IF S64-Destroy DROP 0 S64-window-handle ! THEN
  S64-started @ IF SnmpCleanup DROP FALSE S64-started ! THEN
;
: S64-Start ( -- )
  SNMPnRetransmitMode SNMPnTranslateMode SNMPnLevel
  SNMPnMinorVersion SNMPnMajorVersion SnmpStartup 1 <> THROW
  TRUE S64-started !
  SNMPnLevel L@ 2 <> THROW
  S64-Window DUP S64-window-handle ! 0= THROW
  S64-NOTIFY S64-window-handle @ SnmpOpen DUP SNMPsession ! 0= THROW
;
: SnmpInit ( -- )
  SNMPsession @ IF EXIT THEN
  ['] S64-Start CATCH ?DUP IF SnmpShutdown THROW THEN
;
: SnmpPoll ( -- )
  S64-window-handle @ 0= IF EXIT THEN
  32 0 DO
    1 S64-NOTIFY S64-NOTIFY S64-window-handle @ S64-msg S64-Peek 0= IF LEAVE THEN
    S64-msg 8 + L@ S64-NOTIFY = S64-msg 16 + @ 0= AND IF
      1 SnmpWaitingPdu +! vSnmpOnRecv
    THEN
  LOOP
;
[THEN]
