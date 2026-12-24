\ In-memory API substitutes only. No interface or packet filters are changed.
REQUIRE PF64-BUILT? ~ac/lib/win/winsock/pfilter.f
: check 0= IF SOURCE TYPE CR 9 HALT THEN ;
PF64-BUILT? check
DEPTH CONSTANT initial
0x100000008 CONSTANT mock-ih
VARIABLE binds
VARIABLE deletes
VARIABLE updates
VARIABLE fail-bind
: mock-create { out unique log tx rx id -- ior }
  unique log OR tx OR rx OR id OR 0= check mock-ih out ! 0
;
: mock-bind { addr family ih -- ior }
  ih mock-ih = check family PF_IPV4 = check addr L@ 0x0100007F = check
  1 binds +! fail-bind @
;
: mock-delete mock-ih = check 1 deletes +! 0 ;
: mock-unbind mock-ih = check 0 ;
: mock-rules { out no in ni ih -- ior }
  ih mock-ih = check no 1 = ni 1 = AND check
  in 64 out 64 COMPARE 0= check
  in L@ FD_FLAGS_NOSYN = check in 8 + L@ PF_IPV4 = check
  in 24 + @ L@ 0xFFFFFFFF = check in 40 + @ L@ 0xFFFFFFFF = check
  in 16 + @ L@ 0x0100007F = check in 32 + @ L@ 0x0200007F = check
  in 48 + L@ FILTER_PROTO_TCP = IF
    in 56 + W@ 0x3500 = check in 58 + W@ 0xBB01 = check
  ELSE
    in 48 + L@ FILTER_PROTO_ANY = check in 56 + L@ 0= check
  THEN
  1 updates +! 0
;
: mock-add { handles out no in ni ih -- ior }
  handles 0= check out no in ni ih mock-rules
;
' mock-create TO _PfCreateInterface@24
' mock-bind TO _PfBindInterfaceToIPAddress@12
' mock-unbind TO PF64-UNBIND-IF
' mock-delete TO PF64-DELETE-IF
' mock-add TO PF64-ADD-FILTERS
' mock-rules TO PF64-REMOVE-FILTERS
: exercise { \ src mask dst -- }
  S" 127.0.0.1" >STR -> src
  5 fail-bind ! src ['] FilterCreate CATCH 5 = check DROP
  deletes @ 1 = FILTER-IH @ 0= AND check
  0 fail-bind ! src FilterCreate
  binds @ 2 = FILTER-IP @ 0x0100007F = AND check
  S" 255.255.255.255" >STR -> mask S" 127.0.0.2" >STR -> dst
  src mask 53 dst mask 443 FilterAdd
  0x0100007F 0x0200007F FilterDenyPacketsFromIp
  0x0100007F 0x0200007F FilterAllowPacketsFromIp
  updates @ 3 = check
  0 0 1 0 1 mock-ih _PfAddFiltersToInterface@24 87 = check
  FilterClose FilterClose deletes @ 2 = check FILTER-IH @ FILTER-IP @ OR 0= check
  src STRFREE dst STRFREE mask STRFREE
;
exercise
DEPTH initial = check
.( pfilter tests passed ) CR BYE
