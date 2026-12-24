REQUIRE ForEachIP ~ac/lib/win/winsock/foreach_ip.f
: ip-ok 0= IF -773 THROW THEN ;
DEPTH CONSTANT initial
: count-ip DROP 1+ ;
: fail-ip DROP -774 THROW ;
: failed ['] fail-ip ForEachIP THROW ;
' failed CATCH -774 = ip-ok
0 ' count-ip ForEachLocalIP THROW CONSTANT locals-count
locals-count 0> ip-ok
ExternIP: 192.0.2.1
S" 198.51.100.2, 203.0.113.3" ExternIPlist
0 ' count-ip ForEachIP THROW locals-count 3 + = ip-ok
0 ' count-ip ForEachLocalIP THROW locals-count = ip-ok
0x010200C0 IsMyIP ip-ok 0x026433C6 IsMyIP ip-ok 0x037100CB IsMyIP ip-ok
0x0100007F IsMyIP ip-ok 0x0100000A IsLanIP ip-ok
0x0100007F IP4-LOCAL? ip-ok
: nested-ip DROP 0 ['] count-ip ForEachLocalIP THROW locals-count = ip-ok ;
' nested-ip ForEachLocalIP THROW
ExternIPs: 0.0.0.0 203.0.113.3
0 ' count-ip ForEachIP THROW locals-count 2 + = ip-ok
: bad-list S" 256.0.0.0" ExternIPlist ;
' bad-list CATCH -12202 = ip-ok
0x037100CB IsMyIP ip-ok
DEPTH initial = ip-ok
.( foreach-ip-ok ) CR
