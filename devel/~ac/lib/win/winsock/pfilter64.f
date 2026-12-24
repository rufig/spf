\ Eserv/5 packet filters. Keep the SPF4 DLL spelling for callers and
\ marshal cell fields into the layout of the Win64 SDK fltdefs.h.
REQUIRE { lib/ext/locals.f
REQUIRE STR@ ~ac/lib/str5.f
REQUIRE SO ~ac/lib/ns/so-xt.f
[UNDEFINED] GetHostIP [IF]
1 WINAPI64P: gethostbyname WSOCK32.DLL
1 WINAPI64: inet_addr WSOCK32.DLL
0 WINAPI64: WSAGetLastError WSOCK32.DLL
REQUIRE GetHostIP ~ac/lib/win/winsock/sockets.f
[THEN]
NS-ON
GET-CURRENT CONSTANT PF64-WL
ALSO SO NEW: IPHLPAPI.DLL
PF64-WL SET-CURRENT
[DEFINED] PfCreateInterface [DEFINED] PfBindInterfaceToIPAddress AND
[DEFINED] PfAddFiltersToInterface AND [DEFINED] PfRemoveFiltersFromInterface AND
[DEFINED] PfDeleteInterface AND [DEFINED] PfUnBindInterface AND CONSTANT PF64-BUILT?
PF64-BUILT? [IF]
: PF64-Create 6 PfCreateInterface ;
: PF64-Bind 3 PfBindInterfaceToIPAddress ;
: PF64-Add 6 PfAddFiltersToInterface ;
: PF64-Remove 5 PfRemoveFiltersFromInterface ;
: PF64-Unbind 1 PfUnBindInterface ;
: PF64-Delete 1 PfDeleteInterface ;
[THEN]
PREVIOUS
PF64-WL SET-CURRENT

PF64-BUILT? [IF]
VECT _PfCreateInterface@24 ' PF64-Create TO _PfCreateInterface@24
VECT _PfBindInterfaceToIPAddress@12 ' PF64-Bind TO _PfBindInterfaceToIPAddress@12
VECT PF64-ADD-FILTERS ' PF64-Add TO PF64-ADD-FILTERS
VECT PF64-REMOVE-FILTERS ' PF64-Remove TO PF64-REMOVE-FILTERS
VECT PF64-UNBIND-IF ' PF64-Unbind TO PF64-UNBIND-IF
VECT PF64-DELETE-IF ' PF64-Delete TO PF64-DELETE-IF

0 CONSTANT PF_ACTION_FORWARD
1 CONSTANT PF_ACTION_DROP

1 CONSTANT FD_FLAGS_NOSYN

0 CONSTANT PF_IPV4

   0 CONSTANT FILTER_PROTO_ANY
   1 CONSTANT FILTER_PROTO_ICMP
   6 CONSTANT FILTER_PROTO_TCP
0x11 CONSTANT FILTER_PROTO_UDP



0
CELL -- dwFilterFlags
CELL -- dwRule
CELL -- pfatType
CELL -- SrcAddr
CELL -- SrcMask
CELL -- DstAddr
CELL -- DstMask
CELL -- dwProtocol
CELL -- fLateBound
   2 -- wSrcPort
   2 -- wDstPort
   2 -- wSrcPortHighRange
   2 -- wDstPortHighRange
CONSTANT /PF_FILTER_DESCRIPTOR

\ External udp.f stores values with ! into the cell-based record above.
\ DWORDs stay 32-bit, the four pointers start at +16. Ports are already
\ in network byte order. The packed buffers live until the call returns.
64 CONSTANT /PF64-NATIVE
: PF64-PACK { src dst -- }
  src dwFilterFlags @ dst L!
  src dwRule @ dst 4 + L!
  src pfatType @ dst 8 + L! 0 dst 12 + L!
  src SrcAddr dst 16 + 4 CELLS MOVE
  src dwProtocol @ dst 48 + L!
  src fLateBound @ dst 52 + L!
  src wSrcPort dst 56 + 8 MOVE
;
: PF64-PACK-LIST { src n dst -- }
  n 0 ?DO src I /PF_FILTER_DESCRIPTOR * + dst I /PF64-NATIVE * + PF64-PACK LOOP
;
: PF64-APPLY { handles out no in ni ih add \ buf pin pout rc -- ior }
  ni 65536 U< no 65536 U< AND 0= IF 87 EXIT THEN
  ni in 0= AND no out 0= AND OR IF 87 EXIT THEN
  ni no + /PF64-NATIVE * 1 MAX ALLOCATE THROW -> buf
  ni IF buf -> pin in ni pin PF64-PACK-LIST THEN
  no IF buf ni /PF64-NATIVE * + -> pout out no pout PF64-PACK-LIST THEN
  add IF handles pout no pin ni ih PF64-ADD-FILTERS
  ELSE pout no pin ni ih PF64-REMOVE-FILTERS THEN -> rc
  buf FREE THROW rc
;
: _PfAddFiltersToInterface@24 ( handles out no in ni ih -- ior ) TRUE PF64-APPLY ;
: _PfRemoveFiltersFromInterface@20 { out no in ni ih -- ior }
  0 out no in ni ih FALSE PF64-APPLY
;

VARIABLE FILTER-IH
VARIABLE FILTER-IP
: PF64-Address ( str -- ip )
  STR@ 2DUP S" 255.255.255.255" COMPARE 0= IF 2DROP 0xFFFFFFFF EXIT THEN
  GetHostIP THROW
;
: FilterAllocIp ( ip -- addr ) CELL ALLOCATE THROW TUCK ! ;
: FilterAllocAddr ( str -- addr ) PF64-Address FilterAllocIp ;
: FilterCreateInterface { \ ih -- ih }
  ^ ih 0 0 PF_ACTION_FORWARD PF_ACTION_FORWARD 0 _PfCreateInterface@24 THROW ih
;
: FilterCreate { str \ ip ih rc -- }
  FILTER-IH @ IF 183 THROW THEN
  str PF64-Address -> ip FilterCreateInterface -> ih
  ^ ip PF_IPV4 ih _PfBindInterfaceToIPAddress@12 -> rc
  rc IF ih PF64-DELETE-IF DROP rc THROW THEN
  ip FILTER-IP ! ih FILTER-IH !
;
: FilterAddInterface { str \ ip -- }
  str PF64-Address -> ip ^ ip PF_IPV4 FILTER-IH @ _PfBindInterfaceToIPAddress@12 THROW
;
: FilterClose
  FILTER-IH @ ?DUP IF
    DUP PF64-UNBIND-IF DROP PF64-DELETE-IF THROW
    0 FILTER-IH ! 0 FILTER-IP !
  THEN
;

USER-CREATE pf64-rule /PF_FILTER_DESCRIPTOR USER-ALLOT
: PF64-Port ( port -- net ) 256 /MOD SWAP 256 * + ;
: PF64-Rule { src sm sp dst dm dp proto ih add -- ior }
  pf64-rule /PF_FILTER_DESCRIPTOR ERASE
  FD_FLAGS_NOSYN pf64-rule dwFilterFlags !
  PF_IPV4 pf64-rule pfatType ! proto pf64-rule dwProtocol !
  ^ src pf64-rule SrcAddr ! ^ sm pf64-rule SrcMask !
  ^ dst pf64-rule DstAddr ! ^ dm pf64-rule DstMask !
  sp PF64-Port pf64-rule wSrcPort W! dp PF64-Port pf64-rule wDstPort W!
  0 pf64-rule 1 pf64-rule 1 ih add PF64-APPLY
;
: FilterAddRule { src sm sp dst dm dp ih -- ior }
  src PF64-Address sm PF64-Address sp dst PF64-Address dm PF64-Address dp
  FILTER_PROTO_TCP ih TRUE PF64-Rule
;
: FilterAddIpRule { src dst ih -- ior }
  src -1 0 dst -1 0 FILTER_PROTO_ANY ih TRUE PF64-Rule
;
: FilterDelIpRule { src dst ih -- ior }
  src -1 0 dst -1 0 FILTER_PROTO_ANY ih FALSE PF64-Rule
;
: FilterAdd ( srchost srcmask srcport targethost targetmask targetport -- )
  FILTER-IH @ FilterAddRule 0 <> THROW
;
: FilterAddIp ( srcip targetip -- )
  FILTER-IH @ FilterAddIpRule 0 <> THROW
;
: FilterDelIp ( srcip targetip -- )
  FILTER-IH @ FilterDelIpRule 0 <> THROW
;

: FilterDenyPacketsTo { host port -- }
  " 0.0.0.0" " 0.0.0.0" 0
  host " 255.255.255.255" port
  FilterAdd
;
: FilterDenyPacketsFrom { host port -- }
  host " 255.255.255.255" port
  " 0.0.0.0" " 0.0.0.0" 0
  FilterAdd
;
: FilterDenyPacketsFromIp ( ip if_ip -- )
  FilterAddIp
;
: FilterAllowPacketsFromIp ( ip if_ip -- )
  FilterDelIp
;
[THEN]
