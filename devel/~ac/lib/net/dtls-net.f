\ ~ac/lib/net/dtls-net.f -- DTLS multiplexed onto the one DHT UDP socket, with a per-peer table and
\ timers.  One socket carries: DHT/KRPC (datagrams starting 'd'=0x64) and DTLS (records starting
\ 0x14..0x17).  Incoming DTLS is fed into the matching peer's SSL (mem-BIO); the SSL's output is sent
\ back via UDP-SEND.  Timers per peer: DTLS retransmit (DTLSv1_handle_timeout) and a NAT-keepalive DHT
\ ping every PING-INTERVAL so the 4-tuple mapping stays open for DTLS.
\ On top of that: a verify-callback that LOGS every certificate a peer presents (impostors included);
\ reverse DIAL-BACK -- we initiate DTLS toward any peer whose DHT query carries one of our announced
\ infohashes (server-initiated NAT punch); non-blocking fleet DISCOVERY+announce driven off the serve
\ loop (a persistent converging shortlist; each round dials+verifies the newly harvested peers); and a
\ negative cache so rejected/dead peers aren't re-verified every round.
\ Load order: swarm.f (DHT + CERT-SPKI/SHA1) then dtls.f then this.  CRLF.
REQUIRE SWARM-ANNOUNCE ~ac/lib/net/swarm.f     \ DHT (UDP-SEND/RECV, DHT-SOCK, PING-MSG, NOW-MS, SERVE-1, .IPPORT), CERT-SPKI, SHA1, .HASH
REQUIRE DTLS-CTX       ~ac/lib/net/dtls.f      \ DTLS context + wrappers
DECIMAL

\ ===== verify-callback: LOG every certificate a peer presents during a handshake ================
\ Armed by dtls.f's DTLS-CTX via the DTLS-VERIFY-CB hook.  OpenSSL calls it SYNCHRONOUSLY from inside
\ SSL_do_handshake, once per chain cert, for BOTH accepted and rejected certs -- so a self-signed
\ WebRTC ClientHello, or an impostor whose cert chains to a foreign CA, shows up here with
\ preverify=0 and its REAL subject + SPKI hash, just before the handshake aborts.
\ GOTCHA (seed callback.f): at entry the C caller leaves the base register (USER base) pointing into
\ OpenSSL's frame, so USER vars (BASE, ...) are garbage until restored.  Like acWEB64 tls.f's SNI
\ callback we stashed our base in the SSL ex_data (DTLS-WRAP) and recover it here via the
\ X509_STORE_CTX -> SSL link, then run the body under CATCH so no Forth THROW unwinds through C.
\ Use SWARM-SHA1 explicitly: an embedding application may retain libcrypto in its search order.
CREATE CB-IDBUF 20 ALLOT

\ ---- foreign-cert tripwire: a DTLS peer that ANSWERS but presents a cert NOT signed by our CA is not a
\ plain DHT node (those never speak DTLS) -- it is an impostor / stray DTLS service / prober.  Rare and
\ interesting, so we log it in full AND keep the DER for offline analysis (openssl x509 -inform DER -text).
0 VALUE FCERT-EP-XT                        \ ( ssl -- ip port f ) resolve a handshaking SSL to its endpoint; set below
TRUE VALUE FCERT-ON?    50 VALUE FCERT-MAX    8192 CONSTANT FCERT-MAXLEN
VARIABLE FCERT-N   0 FCERT-N !
\ Interpreted S" borrows the input buffer. Own the bytes in the saved dictionary.
\ Reserve 20 decimal digits, the suffix and a terminator in the 256-byte path.
231 CONSTANT /FCERT-PREFIX
CREATE FCERT-PREFIX /FCERT-PREFIX ALLOT
CREATE FCERT-PFX 2 CELLS ALLOT
: SET-FCERT-FILE ( a u -- )
   DUP /FCERT-PREFIX U> IF -18 THROW THEN
   DUP >R FCERT-PREFIX SWAP MOVE FCERT-PREFIX R> FCERT-PFX 2! ;
S" swarm-foreigncert-" SET-FCERT-FILE
256 CONSTANT /FCN   CREATE FCN /FCN ALLOT   VARIABLE FCNP
: FC{ ( -- )       FCN FCNP ! ;
: FC+ { a u -- }   u 0 ?DO a I + C@ FCNP @ C!  1 FCNP +! LOOP ;
: FC# ( n -- )     DECIMAL 0 <# #S #> FC+ ;
: FC$ ( -- a u )   FCN  FCNP @ FCN - ;
FALSE VALUE FCERT-WARNED?
: SAVE-FCERT { a u \ fid ior -- }          \ DER bytes -> one file <prefix><N>.der (one cert/file, session-capped)
   FCERT-ON? 0= IF EXIT THEN
   u 0= u FCERT-MAXLEN > OR IF EXIT THEN
   FCERT-N @ FCERT-MAX >= IF EXIT THEN
   FC{ FCERT-PFX 2@ FC+ FCERT-N @ FC# S" .der" FC+
   FC$ R/W BIN CREATE-FILE -> ior -> fid
   ior IF FCERT-WARNED? 0= IF TRUE TO FCERT-WARNED?                 \ never swallow the error silently
          ." swarm: foreign-cert capture DISABLED -- cannot create " FCERT-PFX 2@ TYPE ." <N>.der (ior=" ior . ." )" CR THEN
       EXIT THEN
   a u fid WRITE-FILE DROP  fid CLOSE-FILE DROP  1 FCERT-N +! ;

: (VERIFY-LOG) { sctx preverify \ x509 -- }               \ base already restored; print the presented cert
   sctx SCTX-CERT -> x509
   ." ~~~ peer cert  depth=" sctx SCTX-DEPTH .  ." preverify=" preverify .
   x509 0= IF ." (no cert)" CR EXIT THEN
   x509 X509-SUBJECT ." subj=" TYPE
   x509 X509>DER DUP IF CERT-SPKI CB-IDBUF SWARM-SHA1  ."  SPKI=" CB-IDBUF .HASH
                  ELSE 2DROP THEN
   preverify 0= IF ."  REJECT(" sctx SCTX-ERR VERR-STR TYPE ." )" THEN
   CR
   preverify 0= IF                                        \ NON-our-CA cert -> detail it loudly + keep the DER
      ." !!! FOREIGN DTLS cert -- from "
      FCERT-EP-XT ?DUP IF  sctx SCTX>SSL SWAP EXECUTE IF .IPPORT ELSE 2DROP ." <handshaking>" THEN
                    ELSE ." <handshaking>" THEN
      ."  depth=" sctx SCTX-DEPTH .  ." issuer=" x509 X509-ISSUER TYPE
      ."  err=" sctx SCTX-ERR VERR-STR TYPE CR                          \ subj/SPKI already on the ~~~ line above
      x509 X509>DER DUP IF SAVE-FCERT ELSE 2DROP THEN                   \ full cert for offline forensics
   THEN ;

:NONAME { sctx preverify \ tls ssl base -- ret }          \ C callback: (preverify_ok, X509_STORE_CTX*)
   TlsIndex@ -> tls                                       \ save the base the C caller left (garbage)
   sctx SCTX>SSL -> ssl
   ssl IF ssl SSL>BASE -> base  base IF base TlsIndex! THEN THEN   \ restore OUR USER base
   sctx preverify ['] (VERIFY-LOG) CATCH DROP             \ log; a THROW must never cross into C
   tls TlsIndex!                                          \ hand the caller's base back
   preverify ;                                            \ verdict unchanged (log-only)
2 CELLS CALLBACK: SWARM-VERIFY-CB
' SWARM-VERIFY-CB TO DTLS-VERIFY-CB                        \ DTLS-CTX now arms verify WITH logging

0 VALUE MEMBER-UP-XT   \ ( hash-a ip port -- ) called when a fleet member is verified; persist.f sets it

\ ---- our node identity: one server ctx (accept inbound) + one client ctx (dial outbound) ----
VARIABLE NODE-SCTX   VARIABLE NODE-CCTX
: SWARM-DTLS-CONFIG { cert-c key-c ca-c -- }
   cert-c key-c ca-c DTLS-SERVER-CTX NODE-SCTX !
   cert-c key-c ca-c DTLS-CLIENT-CTX NODE-CCTX ! ;

\ ---- per-peer table:  ip port ssl rbio wbio state ping-ms expect deadline  (9 cells) ----
\ expect = addr of the 20-byte SPKI hash this candidate must present (0 = any CA-signed member is fine)
64 CONSTANT MAXPEERS
0 CONSTANT ST-FREE   1 CONSTANT ST-HS   2 CONSTANT ST-UP   3 CONSTANT ST-FAIL
16384 CONSTANT DNET-CAP
0                          \ peer record fields
CELL -- pr.ip
CELL -- pr.port
CELL -- pr.ssl
CELL -- pr.rbio
CELL -- pr.wbio
CELL -- pr.state
CELL -- pr.ping
CELL -- pr.expect          \ expected SPKI-hash addr, or 0
CELL -- pr.dl              \ connect deadline
CELL -- pr.rx              \ last time ANY datagram arrived from this peer (liveness)
CELL -- pr.generation      \ changes whenever this slot is reused
CELL -- pr.verified        \ application hooks only see authenticated lifetimes
CELL -- pr.app-u           \ pending SSL_write; same bytes/address until it completes
CELL -- pr.out-u           \ encrypted records retained across UDP backpressure
CELL -- pr.out-data        \ owned lazy buffer, freed with the peer
CELL -- pr.socket          \ 0 = shared DHT socket; otherwise an outbound-only socket
1024 -- pr.app-data
20 -- pr.identity          \ verified SPKI hash; valid only in ST-UP
ALIGNED CONSTANT /PR
VARIABLE PR-GENERATION
0 VALUE APP-UP-XT          \ ( identity-a idx generation -- ); no SQLite/network calls
0 VALUE APP-DATA-XT        \ ( a u idx generation -- ); borrowed bytes, copy before return
0 VALUE APP-DOWN-XT        \ ( idx generation -- ); hooks run on the one network owner
VARIABLE APP-HOOK-ERRORS
CREATE PEERTAB  MAXPEERS /PR *  ALLOT   PEERTAB MAXPEERS /PR * ERASE
25000 VALUE PING-INTERVAL          \ NAT-keepalive interval, ms (<30s: UDP mappings often expire ~30-60s)
8000  VALUE CONNECT-TIMEOUT        \ ms for a candidate to reach ST-UP before we give up
90000 VALUE PEER-IDLE              \ ms of total silence before an established peer is reclaimed (> 3 pings)
600000 VALUE NCACHE-BAD-TTL        \ ms to shun a peer whose cert was REJECTED (won't become ours; cache long)
90000  VALUE NCACHE-SLOW-TTL       \ ms before re-dialing a peer that TIMED OUT (> round period, but keep retrying: maybe NAT)
600000 VALUE NCACHE-DEAD-TTL       \ ms to shun an address that has timed out NCACHE-ESCALATE-AFTER times RUNNING:
                                   \ not a NAT'd member (those answer within a few punches) but dead junk the DHT
                                   \ keeps returning as `values` for IH-GROUP -- stop re-dialing it every round
3      VALUE NCACHE-ESCALATE-AFTER \ consecutive handshake timeouts before an address is treated as dead, not NAT'd
CREATE DNET-BUF DNET-CAP ALLOT
DNET-CAP VALUE /DNET-BUF   \ read window into the write-BIO.  A VALUE, not a constant, so a test can
                           \ shrink it and force the carry-over path a real certificate chain would hit;
                           \ the buffer itself always stays DNET-CAP, so shrinking it is safe.
16384 CONSTANT /RXBIG      CREATE RXBIG /RXBIG ALLOT          \ receive buffer (DTLS flights exceed the 2048 DHT RX-BUF)
CREATE PEER-IDBUF 20 ALLOT

\ ---- negative cache: (ip port expire-ms) so we don't re-DTLS impostors/dead peers every lookup ----
256 CONSTANT /NCACHE       \ >= the junk `values` count/round, so escalating fail-counts survive across rounds
0                          \ negative-cache record fields
CELL -- nc.ip
CELL -- nc.port
CELL -- nc.expire
CELL -- nc.fails          \ consecutive handshake timeouts for this address (escalating backoff)
CONSTANT /NC
CREATE NCACHE  /NCACHE /NC *  ALLOT   NCACHE /NCACHE /NC *  ERASE
: NC ( i -- a )  /NC *  NCACHE + ;
: NCACHE-HAS? { ip port \ now -- f }
   NOW-MS -> now
   /NCACHE 0 ?DO
      I NC nc.expire @ now U> IF                             \ entry not expired
         I NC nc.ip @ ip = I NC nc.port @ port = AND IF TRUE UNLOOP EXIT THEN
      THEN
   LOOP FALSE ;
: NCACHE-ADD { ip port ttl \ now slot -- }
   NOW-MS -> now  -1 -> slot
   /NCACHE 0 ?DO I NC nc.expire @ now U< IF I -> slot LEAVE THEN LOOP  \ reuse an expired slot
   slot 0< IF 0 -> slot THEN                                 \ none free: overwrite slot 0
   ip slot NC nc.ip !  port slot NC nc.port !  0 slot NC nc.fails !  now ttl + slot NC nc.expire ! ;
: NCACHE-FIND { ip port \ i -- slot | -1 }                   \ any record for ip:port (expired or not), or -1
   /NCACHE 0 ?DO I NC nc.ip @ ip = I NC nc.port @ port = AND IF I UNLOOP EXIT THEN LOOP -1 ;
: NCACHE-CLEAR { ip port \ slot -- }                         \ forget ip:port (a member verified OK on this address)
   ip port NCACHE-FIND -> slot
   slot 0< 0= IF 0 slot NC nc.expire !  0 slot NC nc.fails ! THEN ;
: NCACHE-TIMEOUT { ip port \ now slot fails ttl -- fails ttl }  \ escalating backoff for an address that never
   NOW-MS -> now                                             \ completes a handshake: the first NCACHE-ESCALATE-AFTER
   ip port NCACHE-FIND -> slot                               \ timeouts keep the short SLOW-TTL (maybe a NAT'd member
   slot 0< IF                                                \ we still want to punch); after that it is dead junk.
      0 -> fails                                             \ no live/stale record: take an expired/free slot, else 0
      /NCACHE 0 ?DO I NC nc.expire @ now U< IF I -> slot LEAVE THEN LOOP
      slot 0< IF 0 -> slot THEN
   ELSE slot NC nc.fails @ -> fails THEN
   fails 1+ -> fails
   fails NCACHE-ESCALATE-AFTER U> IF NCACHE-DEAD-TTL ELSE NCACHE-SLOW-TTL THEN -> ttl
   ip slot NC nc.ip !  port slot NC nc.port !  fails slot NC nc.fails !  now ttl + slot NC nc.expire !
   fails ttl ;

: (PEER-NCACHED?) { pa -- f }  pa C-IP  pa 4 + C-PORT  NCACHE-HAS? ;   \ compact peer already dead/backed-off?
' (PEER-NCACHED?) TO PEER-BAD?-XT              \ so HARVEST skips known-dead junk instead of storing it in PEERS

: PR       ( idx -- a )     /PR * PEERTAB + ;
: PR-IP    ( idx -- ip )    PR pr.ip @ ;
: PR-PORT  ( idx -- port )  PR pr.port @ ;
: PR-SSL   ( idx -- ssl )   PR pr.ssl @ ;
: PR-SOCKET ( idx -- sock ) PR pr.socket @ ?DUP 0= IF DHT-SOCK @ THEN ;
: PR-RBIO  ( idx -- bio )   PR pr.rbio @ ;
: PR-WBIO  ( idx -- bio )   PR pr.wbio @ ;
: PR-STATE ( idx -- st )    PR pr.state @ ;
: PR-STATE! ( st idx -- )   PR pr.state ! ;
: PR-PING@ ( idx -- ms )    PR pr.ping @ ;
: PR-PING! ( ms idx -- )    PR pr.ping ! ;
: PR-EXPECT@ ( idx -- a )   PR pr.expect @ ;
: PR-EXPECT! ( a idx -- )   PR pr.expect ! ;
: PR-DL@ ( idx -- ms )      PR pr.dl @ ;
: PR-DL! ( ms idx -- )      PR pr.dl ! ;
: PR-RX@ ( idx -- ms )      PR pr.rx @ ;
: PR-RX! ( ms idx -- )      PR pr.rx ! ;
: PR-FIND-BY-SSL { ssl -- idx }                          \ which active peer slot owns this SSL* (for the verify cb)
   MAXPEERS 0 ?DO  I PR-STATE ST-FREE <>  ssl I PR-SSL = AND IF I UNLOOP EXIT THEN  LOOP  -1 ;
: (FCERT-EP) { ssl \ idx -- ip port f }                  \ endpoint of a handshaking SSL, for the foreign-cert log
   ssl PR-FIND-BY-SSL -> idx
   idx 0< IF 0 0 FALSE ELSE idx PR-IP idx PR-PORT TRUE THEN ;
' (FCERT-EP) TO FCERT-EP-XT

: PR-ALLOC ( -- idx | -1 )
   MAXPEERS 0 ?DO I PR-STATE ST-FREE = IF I UNLOOP EXIT THEN LOOP -1 ;
: PR-FIND { ip port -- idx }
   MAXPEERS 0 ?DO
      I PR-STATE ST-FREE <> I PR pr.socket @ 0= AND IF
         I PR-IP ip = I PR-PORT port = AND IF I UNLOOP EXIT THEN
      THEN
   LOOP -1 ;
: PR-INIT { ip port ssl rb wb idx \ p -- }
   idx PR -> p
   ip p pr.ip !  port p pr.port !  ssl p pr.ssl !  rb p pr.rbio !  wb p pr.wbio !
   ST-HS idx PR-STATE!   NOW-MS PING-INTERVAL + idx PR-PING!
   0 idx PR-EXPECT!  NOW-MS CONNECT-TIMEOUT + idx PR-DL!
   NOW-MS idx PR-RX!
   1 PR-GENERATION +! PR-GENERATION @ p pr.generation !
   0 p pr.app-u ! 0 p pr.out-u ! 0 p pr.out-data ! 0 p pr.socket !
   0 p pr.verified ! p pr.identity 20 ERASE
;
: PR-NEW { ip port server? \ idx ssl rb wb -- idx }
   PR-ALLOC DUP 0< IF EXIT THEN -> idx
   server? IF NODE-SCTX @ ELSE NODE-CCTX @ THEN  server? DTLS-WRAP1  -> wb -> rb -> ssl
   ip port ssl rb wb idx PR-INIT
   idx ;

\ ---- pump: send everything the SSL has produced; deliver an inbound datagram; advance ----
\ A DTLS record = 13-byte header (type/version/epoch/seq/length) + `length` bytes; length @ offset 11-12.
: DTLS-RECLEN ( rec-a -- total )  11 + DUP C@ 8 LSHIFT SWAP 1+ C@ +  13 + ;
' UDP-SEND-IOR VALUE DTLS-SEND-XT \ ( ip port a u socket -- ior ); injectable for transport tests
: PR-PUMP-OUT { idx \ wbio rl n got buf -- }       \ send each DTLS RECORD as its own datagram (MTU-safe)
   \ P1.9: the flight is drained INCREMENTALLY and a record that straddles a read boundary is carried
   \ over, not dropped.  The old code took one 16 KB bite and stopped at the first record that ran past
   \ the end -- with small EC fixtures the flight always fitted, but a real certificate chain would have
   \ silently truncated the handshake.
   \ This framing loop exists because we use a stream memory BIO; a datagram BIO would hand the job to
   \ OpenSSL.  That is not an oversight -- see the P1.10 note above DTLS-WRAP in dtls.f for why
   \ BIO_s_dgram_mem is off the table (OpenSSL 3.2+, fleet runs 3.0.13) and when to revisit it.
   idx PR-WBIO -> wbio
   idx PR pr.out-u @ -> n
   n wbio BIO-PENDING OR 0= IF EXIT THEN
   idx PR pr.out-data @ -> buf
   buf 0= IF DNET-CAP ALLOCATE THROW -> buf buf idx PR pr.out-data ! THEN
   BEGIN
      wbio BIO-PENDING 0>  /DNET-BUF n >  AND IF     \ top up whenever there is room and data pending
         wbio  buf n +  /DNET-BUF n -  WBIO-READ -> got
         got 0> IF n got + -> n THEN
      THEN
      n 13 >=                                        \ enough for a record header?
   WHILE
      buf DTLS-RECLEN -> rl
      rl 13 <  rl /DNET-BUF >  OR IF EXIT THEN       \ malformed, or can never fit: give up on the rest
                                                     \ NB /DNET-BUF must exceed the largest record we can
                                                     \ emit (i.e. > DTLS-MTU) or whole flights are dropped
                                                     \ here in silence -- measured: 100 kills the handshake
      rl n > IF                                      \ record still incomplete ...
         wbio BIO-PENDING 0= IF n idx PR pr.out-u ! EXIT THEN
      ELSE
         idx PR-IP idx PR-PORT buf rl idx PR-SOCKET DTLS-SEND-XT EXECUTE
         UDP-SEND-RETRY? IF n idx PR pr.out-u ! EXIT THEN
         rl n < IF buf rl + buf n rl - CMOVE THEN
         n rl - -> n
      THEN
   REPEAT n idx PR pr.out-u ! ;
: PR-APP-UP { idx -- ior }
   APP-UP-XT 0= IF 0 EXIT THEN
   idx PR pr.identity idx idx PR pr.generation @ APP-UP-XT CATCH
   DUP IF >R DROP 2DROP R> 1 APP-HOOK-ERRORS +! THEN ;
: PR-APP-DATA { a u idx -- ior }
   APP-DATA-XT 0= IF 0 EXIT THEN
   a u idx idx PR pr.generation @ APP-DATA-XT CATCH
   DUP IF >R 2DROP 2DROP R> 1 APP-HOOK-ERRORS +! THEN ;
: PR-RELEASE { idx \ was-up -- }
   idx PR pr.verified @ -> was-up 0 idx PR pr.verified !
   ST-FREE idx PR-STATE! 0 idx PR pr.app-u ! 0 idx PR pr.out-u !
   idx PR pr.out-data @ ?DUP IF FREE DROP 0 idx PR pr.out-data ! THEN
   was-up APP-DOWN-XT 0<> AND IF
      idx idx PR pr.generation @ APP-DOWN-XT CATCH
      ?DUP IF >R 2DROP R> ." swarm: app down hook ior=" . CR 1 APP-HOOK-ERRORS +! THEN
   THEN
   idx PR-SSL SSL-FREE 0 idx PR pr.ssl ! ;
: PR-FAIL { idx reason-a reason-u ttl -- }        \ reject a peer: log, negative-cache for ttl ms, free its SSL
   ." >>> REJECTED " idx PR-IP idx PR-PORT .IPPORT ."  (" reason-a reason-u TYPE ." )" CR
   idx PR pr.socket @ 0= IF idx PR-IP idx PR-PORT ttl NCACHE-ADD THEN
   idx PR-RELEASE ;
: PR-TIMEOUT { idx \ fails ttl -- }               \ handshake never completed: escalating negative-cache, then free
   idx PR pr.socket @ IF idx PR-RELEASE EXIT THEN
   idx PR-IP idx PR-PORT NCACHE-TIMEOUT -> ttl -> fails
   ." >>> REJECTED " idx PR-IP idx PR-PORT .IPPORT ."  (handshake timeout, attempt " fails .
   ttl NCACHE-SLOW-TTL U> IF ." -- dead, backoff " ttl 60000 / . ." min" THEN ." )" CR
   idx PR-RELEASE ;
\ Queueing copies bytes, so WANT_READ/WRITE never refers to an expired caller buffer.
\ 0 = queued (not delivered); -3218 = stale/invalid peer; -3219 = queue occupied.
: PR-APP-SEND { a u idx generation -- ior }
   idx 0 MAXPEERS WITHIN 0= IF -3218 EXIT THEN
   idx PR-STATE ST-UP <> idx PR pr.generation @ generation <> OR
   idx PR pr.verified @ 0= OR IF -3218 EXIT THEN
   u 0> 0= u 1024 > OR IF -3218 EXIT THEN
   idx PR pr.app-u @ IF -3219 EXIT THEN
   a idx PR pr.app-data u MOVE u idx PR pr.app-u ! 0 ;
: PR-APP-FLUSH { idx \ n u e -- }
   idx PR-STATE ST-UP <> IF EXIT THEN
   \ Do not grow the write BIO while the socket cannot accept the previous flight.
   idx PR pr.out-u @ idx PR-WBIO BIO-PENDING OR IF EXIT THEN
   idx PR pr.app-u @ -> u u 0= IF EXIT THEN
   idx PR-SSL idx PR pr.app-data u DTLS-WRITE -> n
   n u = IF 0 idx PR pr.app-u ! EXIT THEN
   idx PR-SSL n DTLS-ERR -> e
   e SSL_ERROR_WANT_READ = e SSL_ERROR_WANT_WRITE = OR IF EXIT THEN
   idx S" DTLS application write failed" NCACHE-SLOW-TTL PR-FAIL ;
: PR-UP { idx \ ssl -- }                          \ handshake done: verify identity, keep or reject
   idx PR-SSL -> ssl
   ssl DTLS-VERIFIED? 0= IF idx S" cert not signed by our CA" NCACHE-BAD-TTL PR-FAIL EXIT THEN
   ssl DTLS-PEER-DER  DUP 0= IF                                     \ 0 0 = no cert, or cert > /PEER-DER (4096)
      2DROP idx S" peer cert missing/too large" NCACHE-BAD-TTL PR-FAIL EXIT THEN
   CERT-SPKI PEER-IDBUF SWARM-SHA1                                  \ the peer's real SPKI hash
   idx PR-EXPECT@ ?DUP IF                                           \ a specific server was expected
      PEER-IDBUF SWAP 20 MEM= 0= IF idx S" identity hash mismatch" NCACHE-BAD-TTL PR-FAIL EXIT THEN
   THEN
   ." <<< MEMBER verified " idx PR-IP idx PR-PORT .IPPORT ."  SPKI=" PEER-IDBUF .HASH CR
   idx PR pr.socket @ 0= IF idx PR-IP idx PR-PORT NCACHE-CLEAR THEN \ reset shared-socket backoff
   PEER-IDBUF idx PR pr.identity 20 MOVE
   TRUE idx PR pr.verified !
   MEMBER-UP-XT idx PR pr.socket @ 0= AND IF PEER-IDBUF idx PR-IP idx PR-PORT MEMBER-UP-XT EXECUTE THEN
   idx PR-APP-UP ?DUP IF
      ." swarm: app up hook ior=" . CR
      idx S" application up hook failed" NCACHE-SLOW-TTL PR-FAIL
   THEN ;
32 VALUE DRAIN-MAX                                 \ cap SSL_read calls per pass (one datagram's worth of records)
: PR-DRAIN-IN { idx \ ssl n e i -- }              \ P0.1: consume inbound records once ST-UP, so nothing an
   idx PR-SSL -> ssl   0 -> i                      \ authenticated (or endpoint-spoofing) peer sends can pile
   BEGIN i DRAIN-MAX < WHILE                       \ up unread in the receive mem-BIO and grow it without bound
      ssl RXBIG /RXBIG DTLS-READ -> n
      n 0> IF
         NOW-MS idx PR-RX!                          \ only DECRYPTED bytes refresh liveness (P1.6 direction)
         RXBIG n idx PR-APP-DATA ?DUP IF
            ." swarm: app data hook ior=" . CR
            idx S" application data hook failed" NCACHE-SLOW-TTL PR-FAIL EXIT
         THEN
         idx PR-STATE ST-UP <> IF EXIT THEN
      ELSE
         ssl n DTLS-ERR -> e
         e SSL_ERROR_WANT_READ = e SSL_ERROR_WANT_WRITE = OR IF EXIT THEN   \ drained: nothing left to read
         idx S" DTLS closed/alert after handshake" NCACHE-SLOW-TTL PR-FAIL  EXIT   \ close-notify/fatal alert
      THEN
      i 1+ -> i
   REPEAT ;
: PR-ADVANCE { idx \ ret -- }
   idx PR-STATE ST-HS = IF
      idx PR-SSL DTLS-HS1 -> ret
      ret 1 = IF  ST-UP idx PR-STATE!  idx PR-UP                       \ PR-UP may reject -> ST-FREE
      ELSE  idx PR-SSL ret DTLS-ERR                                    \ not done: fatal, or just WANT_READ?
            DUP SSL_ERROR_WANT_READ = SWAP SSL_ERROR_WANT_WRITE = OR 0= IF
               idx S" DTLS handshake failed (bad/foreign cert)" NCACHE-BAD-TTL PR-FAIL   \ fatal alert -> reject fast
            THEN
      THEN
   THEN
   idx PR-STATE ST-UP = IF idx PR-DRAIN-IN THEN                        \ P0.1: empty the receive BIO
   idx PR-APP-FLUSH
   idx PR-STATE ST-FREE <> IF idx PR-PUMP-OUT THEN ;
65536 VALUE RBIO-CAP                              \ absolute receive-BIO backlog cap: past this the peer is
: PR-DELIVER { idx a u -- }                       \ sending records faster than we can read them -> drop it
   idx PR-RBIO BIO-PENDING  u +  RBIO-CAP U> IF   \ P0 (3rd review): bound the mem-BIO absolutely, not just
      idx S" DTLS receive backlog over cap" NCACHE-SLOW-TTL PR-FAIL  EXIT   \ DRAIN-MAX reads per pass
   THEN
   idx PR-RBIO a u RBIO-WRITE DROP
   idx PR-ADVANCE ;

\ ---- outbound connect ----
: SWARM-DTLS-CONNECT { ip port expect-a -- idx }  \ dial a peer; expect-a = addr of required SPKI hash or 0
   ip port FALSE PR-NEW  DUP 0< IF EXIT THEN
   expect-a OVER PR-EXPECT!
   DUP PR-ADVANCE ;

: SWARM-DTLS-CONNECT-ON { ip port expect-a socket ctx \ idx ssl rb wb -- idx }
   PR-ALLOC DUP 0< IF EXIT THEN -> idx
   ctx FALSE DTLS-WRAP1 -> wb -> rb -> ssl
   ip port ssl rb wb idx PR-INIT
   socket idx PR pr.socket ! expect-a idx PR-EXPECT!
   idx PR-ADVANCE idx ;

\ ===== non-blocking re-announce ============================================================
\ A DHT lookup+announce as a state machine driven by the shared serve loop, so re-announcing never
\ blocks DTLS.  ANN-START fires get_peers (send-only) at the bootstrap routers; each DHT REPLY that
\ arrives in the loop harvests nodes toward the target, announces us to the responder if it is close,
\ and fires the next get_peers.  After LOOKUP-WINDOW ms the round ends; REANNOUNCE-EVERY ms later the
\ next round starts.  All sends are fire-and-forget -- no blocking recv anywhere.
CREATE ANN-IH 20 ALLOT
VARIABLE ANN-ACTIVE   VARIABLE ANN-DEADLINE   VARIABLE ANN-NEXT   VARIABLE ANN-QUERIES
4 CONSTANT /DHT-ROUTERS
CREATE ROUTER-IPS /DHT-ROUTERS CELLS ALLOT   VARIABLE ROUTERS-RESOLVED
: ROUTER-PORT ( index -- port ) 3 = IF 25401 ELSE 6881 THEN ;
30000 VALUE REANNOUNCE-EVERY       \ ms between re-announce rounds
8000  VALUE LOOKUP-WINDOW          \ ms each round runs before it stops
: RESOLVE-ROUTERS ( -- )           \ resolve the bootstrap routers ONCE (the only blocking bit, at startup)
   ROUTERS-RESOLVED @ IF EXIT THEN
   S" router.bittorrent.com"  NAME>IP IF DROP 0 THEN ROUTER-IPS !
   S" dht.transmissionbt.com" NAME>IP IF DROP 0 THEN ROUTER-IPS CELL+ !
   S" router.utorrent.com"    NAME>IP IF DROP 0 THEN ROUTER-IPS 2 CELLS + !
   S" dht.libtorrent.org"     NAME>IP IF DROP 0 THEN ROUTER-IPS 3 CELLS + !
   TRUE ROUTERS-RESOLVED ! ;
\ ---- outstanding get_peers queries (KRPC transaction correlation) -------------------------------
\ Only a reply carrying OUR transaction id AND coming FROM the peer we asked may feed the lookup.
\ Without this anyone can poison the shortlist/PEERS, burn our query budget, or hand us a token and
\ make us announce ourselves to an arbitrary address.
128 CONSTANT /OUTQ
0
CELL -- oq.tid                     \ the 2-byte transaction id as an int
CELL -- oq.ip
CELL -- oq.port
CELL -- oq.expire                  \ ms deadline; past it the slot is free
CELL -- oq.sent                    \ ms we sent it (per-query timeout / in-flight accounting)
CELL -- oq.lookup                  \ unanswered lookup, not an announce acknowledgement
CONSTANT /OQ
CREATE OUTQ  /OUTQ /OQ *  ALLOT   OUTQ /OUTQ /OQ *  ERASE
8000 VALUE OUTQ-TTL                \ ms an outstanding query stays matchable
: OQ ( i -- a )   /OQ *  OUTQ + ;
: TID@ ( a -- n )  DUP C@ 8 LSHIFT  SWAP 1+ C@ + ;    \ 2 bytes big-endian -> int
: (OQ-ADD) { tid ip port lookup \ now slot -- }       \ remember a query we just sent
   NOW-MS -> now  -1 -> slot
   /OUTQ 0 ?DO I OQ oq.expire @ now U< IF I -> slot LEAVE THEN LOOP   \ reuse an expired slot
   slot 0< IF 0 -> slot THEN
   tid slot OQ oq.tid !  ip slot OQ oq.ip !  port slot OQ oq.port !
   now OUTQ-TTL + slot OQ oq.expire !   now slot OQ oq.sent !
   lookup slot OQ oq.lookup ! ;
: OQ-ADD ( tid ip port -- ) FALSE (OQ-ADD) ;
: OQ-LOOKUP-ADD ( tid ip port -- ) TRUE (OQ-ADD) ;

\ Keep unanswered endpoints out of subsequent short rounds, including referrals
\ that reinsert the same node into SL/RTAB. A correlated late reply clears the pause.
128 CONSTANT /LRETRY
120000 VALUE LOOKUP-RETRY-MS
0
CELL -- lr.ip
CELL -- lr.port
CELL -- lr.until
CONSTANT /LR
CREATE LRETRY /LRETRY /LR * ALLOT LRETRY /LRETRY /LR * ERASE
: LR ( i -- a ) /LR * LRETRY + ;
: LR-FIND { ip port -- idx }
   /LRETRY 0 DO I LR lr.ip @ ip = I LR lr.port @ port = AND IF I UNLOOP EXIT THEN LOOP -1 ;
: LR-CLEAR ( ip port -- ) LR-FIND DUP 0< IF DROP ELSE 0 SWAP LR lr.until ! THEN ;
: LR-WAIT? ( ip port -- flag )
   LR-FIND DUP 0< IF DROP FALSE ELSE LR lr.until @ NOW-MS U> THEN ;
: LR-FAIL { ip port \ idx -- }
   ip port LR-FIND -> idx
   idx 0< IF
      0 -> idx /LRETRY 1 DO I LR lr.until @ idx LR lr.until @ U< IF I -> idx THEN LOOP
   THEN
   ip idx LR lr.ip ! port idx LR lr.port ! NOW-MS LOOKUP-RETRY-MS + idx LR lr.until ! ;
: OQ-MATCH? { tid ip port \ now -- f }                \ our tid AND the peer we asked? (consumes the slot)
   NOW-MS -> now
   /OUTQ 0 ?DO
      I OQ oq.expire @ now U> IF
         I OQ oq.tid @ tid =  I OQ oq.ip @ ip = AND  I OQ oq.port @ port = AND IF
            ip port LR-CLEAR FALSE I OQ oq.lookup !
            0 I OQ oq.sent !    \ answered: drops out of in-flight, but stays matchable until oq.expire
            TRUE UNLOOP EXIT THEN   \ (so a retransmitted/duplicate reply still correlates)
      THEN
   LOOP FALSE ;
: OQ-IP? { ip \ now f -- f }       \ diagnosis: do we have a live query to this IP (any port)?
   NOW-MS -> now  FALSE -> f
   /OUTQ 0 ?DO  I OQ oq.expire @ now U>  I OQ oq.ip @ ip = AND IF TRUE -> f LEAVE THEN  LOOP  f ;
: OQ-TID-FOR { ip port \ now t -- tid|-1 }   \ diagnosis: the tid we recorded for this exact ip:port
   NOW-MS -> now  -1 -> t
   /OUTQ 0 ?DO
      I OQ oq.expire @ now U>  I OQ oq.ip @ ip = AND  I OQ oq.port @ port = AND
      IF I OQ oq.tid @ -> t LEAVE THEN
   LOOP t ;

\ ---- P1.3: keep ALPHA queries in flight, each with its own timeout ------------------------------
\ The chain used to advance ONLY when a reply arrived, so one silent node stalled it for the whole
\ round.  Now the tick tops the in-flight set back up to ALPHA: a query that goes unanswered for
\ QUERY-TIMEOUT simply frees its slot and the next closest candidate is queried.
3    VALUE LOOKUP-ALPHA             \ concurrent in-flight get_peers (Kademlia alpha)
2000 VALUE QUERY-TIMEOUT            \ ms before an unanswered query stops counting as in-flight
: OQ-TIMEOUTS { \ now -- }
   NOW-MS -> now /OUTQ 0 DO
      I OQ oq.lookup @ I OQ oq.sent @ 0<> AND IF
         I OQ oq.sent @ QUERY-TIMEOUT + now U> 0= IF
            I OQ oq.ip @ I OQ oq.port @ LR-FAIL FALSE I OQ oq.lookup !
         THEN
      THEN
   LOOP ;
: OQ-INFLIGHT { \ now n -- n }      \ queries still awaiting a reply and not yet timed out
   NOW-MS -> now  0 -> n
   /OUTQ 0 ?DO
      I OQ oq.lookup @ I OQ oq.sent @ 0<> AND
      I OQ oq.expire @ now U> AND I OQ oq.sent @ QUERY-TIMEOUT + now U> AND IF n 1+ -> n THEN
   LOOP n ;

\ ---- P1.4: announce to the K CLOSEST responders, not to everyone who answers --------------------
\ A wide announce wastes traffic and stores us on nodes FAR from the target, where later lookups never
\ look.  Collect (responder id, endpoint, token) from correlated replies during the round; when the
\ round closes, announce only to the K closest to TARGET.
8  CONSTANT ANNOUNCE-K
32 CONSTANT /AQ-TOK
0
IDLEN   -- aq.id                   \ responder node id (for the XOR-distance choice)
CELL    -- aq.ip
CELL    -- aq.port
CELL    -- aq.tlen
/AQ-TOK -- aq.tok
CONSTANT /AQ
CREATE ANNQ  ANNOUNCE-K /AQ *  ALLOT
VARIABLE ANNQ-N   0 ANNQ-N !
: AQ ( i -- a )  /AQ *  ANNQ + ;
: ANNQ-RESET ( -- )  0 ANNQ-N ! ;
: AQ-FARTHEST ( -- idx )           \ collected slot farthest from TARGET
   0  ANNQ-N @ 1 ?DO  DUP AQ aq.id  I AQ aq.id  TARGET XOR-CLOSER? IF DROP I THEN  LOOP ;
: ANNQ-ADD { ida ip port toka toku \ idx -- }     \ keep the K closest responders that gave us a token
   toku /AQ-TOK > IF EXIT THEN
   DHT-PUBLIC-ONLY? IF ida ip BEP42-ID? 0= IF EXIT THEN THEN
   ANNQ-N @ 0 ?DO I AQ aq.ip @ ip = I AQ aq.port @ port = AND IF
      toka I AQ aq.tok toku MOVE toku I AQ aq.tlen ! UNLOOP EXIT
   THEN LOOP
   ANNQ-N @ ANNOUNCE-K < IF  ANNQ-N @ -> idx  1 ANNQ-N +!
   ELSE  AQ-FARTHEST -> idx
      ida  idx AQ aq.id  TARGET XOR-CLOSER? 0= IF EXIT THEN     \ not closer than the farthest -> drop it
   THEN
   ida idx AQ aq.id IDLEN MOVE
   ip idx AQ aq.ip !  port idx AQ aq.port !
   toka idx AQ aq.tok toku MOVE  toku idx AQ aq.tlen ! ;
: ANNQ-FLUSH ( -- )                \ announce ourselves to the K closest collected responders
   ANNQ-N @ 0 ?DO
      ." > announce " CUR-IH @ .IHPFX ."  -> " I AQ aq.ip @ I AQ aq.port @ .IPPORT ."  (K-closest)" CR
      I AQ aq.ip @ SIGN-FOR
      I AQ aq.ip @  I AQ aq.port @   I AQ aq.tok  I AQ aq.tlen @  ANNOUNCE-MSG  DHT-SOCK @ UDP-SEND
      TXBUF TID@  I AQ aq.ip @  I AQ aq.port @  OQ-ADD
   LOOP  ANNQ-RESET ;

: SEED-SEND { \ rip port -- }
   RESOLVE-ROUTERS
   /DHT-ROUTERS 0 DO ROUTER-IPS I CELLS + @ ?DUP IF -> rip
      I ROUTER-PORT -> port rip port LR-WAIT? 0= IF
      ." > get_peers " CUR-IH @ .IHPFX ."  -> " rip port .IPPORT CR
      rip SIGN-FOR  rip port GETPEERS-MSG DHT-SOCK @ UDP-SEND
      TXBUF TID@ rip port OQ-LOOKUP-ADD
   THEN THEN LOOP ;
: LOOKUP-SEND-NEXT { \ idx ip port -- sent? }   \ get_peers to the next closest un-queried node
   ANN-QUERIES @ MAX-QUERIES >= IF FALSE EXIT THEN
   BEGIN
      DHT-PUBLIC-ONLY? IF
         ANN-QUERIES @ 4 MOD 3 <> SL-PICK-CLASS DUP 0< IF DROP SL-PICK THEN
      ELSE SL-PICK THEN -> idx idx 0< IF FALSE EXIT THEN
      1 idx SL-Q + C!
      idx SL-NODE DUP NODE-IP -> ip NODE-PORT -> port
      ip port LR-WAIT? 0=
   UNTIL
   ." > get_peers " CUR-IH @ .IHPFX ."  -> " ip port .IPPORT CR
   ip SIGN-FOR  ip port GETPEERS-MSG DHT-SOCK @ UDP-SEND
   TXBUF TID@ ip port OQ-LOOKUP-ADD
   1 ANN-QUERIES +!  TRUE ;
: LOOKUP-PUMP ( -- )                \ keep ALPHA queries in flight (drives the lookup on TIME, not only on replies)
   OQ-TIMEOUTS
   BEGIN ANN-ACTIVE @  OQ-INFLIGHT LOOKUP-ALPHA <  AND WHILE
      LOOKUP-SEND-NEXT 0= IF EXIT THEN
   REPEAT ;
: ANN-START ( ih-a -- )                              \ start a lookup round; keep the CONVERGING shortlist
   OQ-TIMEOUTS
   DUP TARGET IDLEN MOVE  CUR-IH !                    \ + accumulated PEERS across rounds (real-DHT style)
   SL-REQUERY  0 ANN-QUERIES !  ANNQ-RESET
   SEED-FROM-RTAB  SEED-SEND        \ seed the shortlist from persisted/known nodes, THEN top up from routers
   TRUE ANN-ACTIVE !  NOW-MS LOOKUP-WINDOW + ANN-DEADLINE !
   ." swarm: fleet lookup round started (SL=" SL-N @ .  ." nodes PEERS=" PEERS-N @ .  ." )" CR ;
: RESP-CLOSE? ( ra -- f )          \ responder id's first byte == TARGET's (i.e. near the infohash)
   S" id" B-DFIND 0= IF FALSE EXIT THEN
   B-STR@ DROP NIP C@  TARGET C@ = ;
VARIABLE OQ-HIT   VARIABLE OQ-MISS                \ correlated vs uncorrelated replies seen (diagnostics)
VARIABLE OQ-INSECURE
: RESP-SECURE? { ra ip -- f }
   ra S" id" DFIND-STR 0= IF FALSE EXIT THEN
   20 <> IF DROP FALSE EXIT THEN ip BEP42-ID? ;
TRUE VALUE IP-ECHO-LOG?                           \ log EVERY reported endpoint, not just the first sighting
VARIABLE IP-ECHO-N                                \ how many replies carried an 'ip' key at all
: IP-ECHO { pip pport eip eport -- }              \ peer pip:pport reports it saw us as eip:eport
   DHT-PUBLIC-ONLY? IF eip DHT-PUBLIC-IP? 0= IF EXIT THEN THEN
   1 IP-ECHO-N +!
   eip eport EXTIP-SEEN
   pip eip PEERMAP-SET                            \ remember which of our addresses THIS peer reaches
   IP-ECHO-LOG? IF                                \ silence here is ambiguous otherwise: "nobody reports a
      ." ip-echo: " pip pport .IPPORT             \ second address" and "we drop it" look identical when we
      ."  sees us as " eip .IP4 [CHAR] : EMIT eport .# CR   \ only log first sightings.  This also IS the
   THEN ;                                         \ per-destination map the identity choice will need.
: LOOKUP-FEED { ip port \ ra ta tu ok rtid -- }   \ a DHT reply is in RX-BUF: advance the announce round
   ANN-ACTIVE @ 0= IF EXIT THEN
   RX-BUF C@ [CHAR] d <> IF EXIT THEN
   \ P1.1: does this reply carry OUR transaction id AND come FROM the peer we asked?  Only a correlated
   \ reply may make us ANNOUNCE (an attacker could otherwise hand us a token and aim our announce).
   \ Uncorrelated replies cannot introduce candidates or announce tokens.
   FALSE -> ok   -1 -> rtid
   RX-BUF S" t" DFIND-STR IF
      2 = IF TID@ -> rtid  rtid ip port OQ-MATCH? -> ok  ELSE DROP THEN
   THEN
   RX-BUF S" r" B-DFIND 0= IF EXIT THEN -> ra      \ 'r' reply (incoming QUERIES have no 'r' -> not counted)
   ok IF 1 OQ-HIT +!
      RX-BUF S" ip" DFIND-STR IF                    \ BEP 42: the peer echoes the SOCKADDR it saw us at
         DUP 6 >= IF DROP DUP C-IP  SWAP 4 + C-PORT   ( eip eport )  \ 4 addr + 2 port: the whole endpoint
            ip port 2SWAP IP-ECHO
         ELSE DUP 4 >= IF DROP C-IP 0                               \ address only (some nodes send 4)
                 ip port 2SWAP IP-ECHO
              ELSE 2DROP THEN
         THEN                                       \ correlated only -- see the note in dht-serve.f
      THEN
   ELSE 1 OQ-MISS +!                                \ P1.1 FULL: an uncorrelated reply is DROPPED here --
      ." ? uncorrelated reply from " ip port .IPPORT \ it may not poison the shortlist/PEERS, burn our query
      ."  reply-tid=" rtid .  ." our-tid-for-that-endpoint=" ip port OQ-TID-FOR .
      ip OQ-IP? IF ."  [live query to that IP on ANOTHER port -> NAT remap?]" THEN
      ip EXTIP-OURS? IF ."  [source is one of OUR OWN external addresses]" THEN  CR
      EXIT                                          \ budget, or hand us a token.
   THEN
   ra S" nodes" B-DFIND IF DROP TRUE ELSE ra S" values" B-DFIND IF DROP TRUE ELSE FALSE THEN THEN
   0= IF EXIT THEN                                 \ must be a get_peers reply (nodes/values), not a bare ping (P1.1)
   DHT-PUBLIC-ONLY? IF ra ip RESP-SECURE? 0= IF
      \ BEP 42 limits storage targets, not discovery hints. Legacy replies
      \ still supply candidates; ANNQ-ADD rejects their announce tokens.
      1 OQ-INSECURE +!
   THEN THEN
   ra S" token" B-DFIND IF                         \ (correlated) token -> remember as an announce candidate;
      B-STR@ ROT DROP -> tu -> ta                  \ the K closest are announced to when the round closes
      ra S" id" DFIND-STR IF                       ( id-a id-u )
         20 = IF ip port ta tu ANNQ-ADD ELSE DROP THEN
      THEN
   THEN
   ra HARVEST  LOOKUP-PUMP ;
0 VALUE ROUND-END-XT               \ hook run once a lookup round closes: dial+verify harvested peers
0 VALUE MEMBER-REDIAL-XT           \ hook run at each round's end: re-dial saved members not currently connected
   \ (set by persist.f).  Warm-start dials saved members ONCE; a member whose one boot dial missed (transient
   \ timeout) or who came up after us would never be retried.  This keeps trying them -- guarded by the same
   \ NCACHE backoff, so a stale/dead saved address is not hammered.
: ANN-TICK ( -- )
   ANN-ACTIVE @ IF
      NOW-MS ANN-DEADLINE @ U< 0= IF
         FALSE ANN-ACTIVE !  NOW-MS REANNOUNCE-EVERY + ANN-NEXT !
         ANNQ-FLUSH                                              \ P1.4: announce to the K closest found
         ROUND-END-XT ?DUP IF EXECUTE THEN                       \ verify the fleet peers this round found
      ELSE LOOKUP-PUMP                                           \ round still open: keep ALPHA in flight
      THEN
   ELSE ANN-NEXT @ ?DUP IF NOW-MS SWAP U< 0= IF ANN-IH ANN-START THEN THEN THEN ;
: SWARM-REANNOUNCE ( ih-a -- )     \ arm periodic non-blocking re-announce of ih (first round starts now)
   ANN-IH IDLEN MOVE  NOW-MS ANN-NEXT ! ;

\ ===== dial-back: server-initiated DTLS toward a peer that contacted us at the DHT level ==========
\ The protocol is symmetric: every node keeps announcing itself AND looking up its own kind by the CA
\ hash, so an unknown peer whose DHT query carries one of OUR announced infohashes is, by definition,
\ looking for our swarm.  We dial it with an outbound DTLS handshake -- which both verifies it (real
\ member vs fake) AND, if it is a NAT'd node that just opened a mapping toward us by querying, punches
\ that mapping from our side.  This is the "reverse" direction; no separate probe phase is needed --
\ the handshake IS the probe.  The negative cache stops us from re-dialing fakes/dead peers each time.
4 CONSTANT /DBKEYS
CREATE DBKEYS  /DBKEYS IDLEN *  ALLOT   VARIABLE DBKEYS-N
: SWARM-DIALBACK-KEY ( ih-a -- )       \ register an infohash whose queriers we dial back
   DBKEYS-N @ /DBKEYS < IF
      DBKEYS-N @ IDLEN *  DBKEYS +  IDLEN MOVE   1 DBKEYS-N +!
   ELSE DROP THEN ;
: DBKEY-MATCH? { ih-a -- f }           \ ih-a equals one of our registered keys?
   DBKEYS-N @ 0 ?DO
      ih-a  I IDLEN *  DBKEYS +  IDLEN MEM= IF TRUE UNLOOP EXIT THEN
   LOOP FALSE ;
: RX-QUERY-IH ( -- ih-a true | false ) \ info_hash of a get_peers/announce_peer query in RX-BUF
   RX-BUF S" y" DFIND-STR 0= IF FALSE EXIT THEN  S" q" STR= 0= IF FALSE EXIT THEN   \ must be a QUERY (y=q)
   RX-BUF S" q" DFIND-STR 0= IF FALSE EXIT THEN          ( qa qu )                  \ q in {get_peers, announce_peer}
   2DUP S" get_peers" STR=  >R  S" announce_peer" STR=  R> OR 0= IF FALSE EXIT THEN
   RX-BUF S" a" B-DFIND 0= IF FALSE EXIT THEN            \ the 'a' arguments dict
   S" info_hash" B-DFIND 0= IF FALSE EXIT THEN
   B-STR@ ROT DROP 20 = IF TRUE ELSE DROP FALSE THEN ;   \ 20-byte info_hash -> ( ih-a true )
: SWARM-DIAL-BACK { ip port -- }       \ dial an unknown swarm querier (skip self / known / cached-bad)
   ip port SELF-EP? IF EXIT THEN
   ip port PR-FIND 0< 0= IF EXIT THEN
   ip port NCACHE-HAS? IF EXIT THEN
   ." <-> dial-back to swarm querier " ip port .IPPORT CR
   ip port 0 SWARM-DTLS-CONNECT DROP ;                   \ outbound DTLS, any CA-signed member is fine

\ ---- DTLS admission control: only a genuine initial ClientHello from an unknown source may create
\ state, and no more than HS-MAX unfinished handshakes at once -- so stray alert/app records and a
\ flood of 0x14..0x17 bytes can't allocate SSL/peer slots.  (Full anti-amplification against SPOOFED-
\ source ClientHellos still needs a stateless cookie / HelloVerifyRequest -- a later step.)
: CLIENTHELLO? ( a len -- f )                     \ a fresh initial DTLS ClientHello record?
   14 < IF DROP FALSE EXIT THEN                    \ need 13-byte record header + >=1 handshake byte
   DUP C@ 22 <> IF DROP FALSE EXIT THEN            \ content_type = handshake (0x16)
   DUP 3 + C@ OVER 4 + C@ OR IF DROP FALSE EXIT THEN   \ epoch == 0 (initial flight)
   13 + C@ 1 = ;                                   \ handshake msg_type = client_hello (1)
16 VALUE HS-MAX                                    \ cap on concurrent unfinished inbound handshakes
: HS-COUNT ( -- n )  0  MAXPEERS 0 ?DO I PR-STATE ST-HS = IF 1+ THEN LOOP ;

\ ---- P0.5: cookie-gated admission ------------------------------------------------------------
\ A ClientHello from an unknown source is no longer trusted to allocate a slot.  It is fed to a single
\ persistent listener SSL and DTLSv1_listen runs the RFC 6347 cookie round: return 0 means "answered
\ with a HelloVerifyRequest, allocated nothing"; return 1 means the sender echoed a cookie bound to its
\ own endpoint, proving it is not spoofed, and only THEN is a peer slot created.  The listener uses a
\ memory BIO like every other SSL here -- our cookie callbacks bind to CK-IP/CK-PORT that we set from
\ the real UDP source, not to the BIO's (absent) peer address, which is what lets it work off-socket.
VARIABLE LISTEN-SSL   VARIABLE LISTEN-RB   VARIABLE LISTEN-WB
: NEW-LISTENER ( -- )   NODE-SCTX @ TRUE DTLS-WRAP1  LISTEN-WB !  LISTEN-RB !  LISTEN-SSL ! ;
: ENSURE-LISTENER ( -- )   LISTEN-SSL @ 0= IF NEW-LISTENER THEN ;
: PR-ADOPT { ip port ssl rb wb \ idx -- idx }   \ install an already-cookie-verified SSL into a slot
   ip port PR-FIND -> idx                          \ reconnect reuses the slot; a new peer allocates one
   \ Notify the old application's generation before replacing a live connection.
   idx 0< 0= IF idx PR-RELEASE THEN
   idx 0< IF PR-ALLOC -> idx THEN
   idx 0< IF ssl SSL-FREE  -1 EXIT THEN            \ no room even after the cookie: discard, don't leak
   ip port ssl rb wb idx PR-INIT
   idx ;
: SWARM-ACCEPT { ip port a u \ r idx -- }         \ run one ClientHello through the cookie round
   ENSURE-LISTENER
   LISTEN-RB @ a u RBIO-WRITE DROP
   LISTEN-SSL @ ip port DTLS-LISTEN -> r
   r 0< IF LISTEN-SSL @ SSL-FREE  0 LISTEN-SSL !  EXIT THEN      \ listen error: drop it, remade lazily
   r 0= IF                                                      \ cookie demanded: send the HVR, allocate 0
      LISTEN-WB @ DNET-BUF /DNET-BUF WBIO-READ -> idx           \ (idx reused as byte count)
      idx 0> IF ip port DNET-BUF idx DHT-SOCK @ UDP-SEND THEN
      EXIT THEN
   ip port  LISTEN-SSL @ LISTEN-RB @ LISTEN-WB @  PR-ADOPT -> idx   \ r=1: verified -> adopt this SSL
   NEW-LISTENER                                                 \ the old listener IS the peer now; make one
   idx 0< 0= IF idx PR-ADVANCE THEN ;                           \ flush the ServerHello flight

\ ---- receive dispatch on the shared socket (datagram already in RX-BUF, length = len) ----
0 VALUE SWARM-LOCAL-RX-XT \ optional local discovery: ( len ip port -- consumed? )
: SWARM-RX { len ip port \ b0 idx n -- }
   len 0= IF EXIT THEN
   SWARM-LOCAL-RX-XT IF len ip port SWARM-LOCAL-RX-XT EXECUTE IF EXIT THEN THEN
   ip port PR-FIND DUP 0< 0= IF NOW-MS SWAP PR-RX! ELSE DROP THEN   \ any datagram from a known peer = it's alive
   RXBIG C@ -> b0
   b0 [CHAR] d = IF                                          \ DHT KRPC: copy to RX-BUF for SERVE-1 + lookup
      len 2048 MIN -> n
      RXBIG RX-BUF n MOVE
      BADPKT-ON? IF RX-BUF n BE-SETEND B-SKIP DROP  BE-OK? 0=     \ a datagram that isn't valid bencode goes to
                    IF RX-BUF n ip port SAVE-BADPKT THEN THEN     \ SAVE-BADPKT (a file under the cap, else a log)
      n ip port SERVE-1                                     \ y=q queries: answer + log (value to the DHT)
      ip port LOOKUP-FEED                                   \ y=r replies: advance our re-announce round
      RX-QUERY-IH IF DBKEY-MATCH? IF ip port SWARM-DIAL-BACK THEN THEN  \ swarm querier -> reverse DTLS
      EXIT THEN
   b0 20 24 WITHIN IF                                        \ 0x14..0x17 = DTLS record
      ip port PR-FIND -> idx
      idx 0< 0= IF                                           \ existing peer for this address?
         RXBIG len CLIENTHELLO?  idx PR-STATE ST-UP = AND IF \ fresh ClientHello to a LIVE peer = reconnect:
            ip port RXBIG len SWARM-ACCEPT                   \ cookie-gate it, so a spoof cannot reset the
         ELSE idx RXBIG len PR-DELIVER THEN                  \ live peer; else a handshake/app record (or a
                                                             \ ClientHello retransmit): just deliver it.
      ELSE                                                   \ no peer for this source address:
         RXBIG len CLIENTHELLO?  HS-COUNT HS-MAX < AND IF    \ only a genuine ClientHello, only if room:
            ip port RXBIG len SWARM-ACCEPT                   \ a slot is created only after the cookie round
         THEN                                                \ (stray alert/app records allocate nothing)
      THEN
      EXIT
   THEN ;                                                    \ else (uTP/junk): ignore

\ ---- per-tick timers: DTLS retransmit + NAT-keepalive ping ----
: PR-PING-CHECK { idx -- }
   NOW-MS  idx PR-PING@  U< 0= IF                            \ NOW-MS >= next-ping deadline
      idx PR-IP SIGN-FOR
      idx PR-IP idx PR-PORT PING-MSG idx PR-SOCKET UDP-SEND  \ keep the NAT 4-tuple open
      idx PR pr.socket @ 0= IF TXBUF TID@ idx PR-IP idx PR-PORT OQ-ADD THEN
      NOW-MS PING-INTERVAL + idx PR-PING!                    \ nobody consumes the pong, but leaving it
                                                             \ unregistered made our own keepalives count
                                                             \ as uncorrelated replies -- and miss=0 is
                                                             \ exactly the signal we judge the gate by
      ." (NAT keepalive ping -> " idx PR-IP idx PR-PORT .IPPORT ." )" CR
   THEN ;
: PR-TICK ( -- )
   MAXPEERS 0 ?DO
      I PR-STATE ST-FREE <> IF
         I PR-STATE ST-HS =  NOW-MS I PR-DL@ U>  AND IF        \ still handshaking past its deadline
            I PR-TIMEOUT                                        \ escalating backoff: dead junk stops re-dialing
         ELSE I PR-STATE ST-UP =  NOW-MS I PR-RX@ -  PEER-IDLE U>  AND IF   \ established but silent -> reclaim
            ." --- peer idle, dropping " I PR-IP I PR-PORT .IPPORT CR       \ (frees the slot; NAT rebind/dead)
            I PR-RELEASE
         ELSE
            I PR-SSL DTLS-TIMEOUT DROP     \ retransmit a lost flight if its timer is due
            I PR-STATE ST-UP = IF I PR-DRAIN-IN THEN    \ keep draining any RBIO backlog left after DRAIN-MAX
            I PR-APP-FLUSH
            I PR-STATE ST-FREE <> IF I PR-PUMP-OUT THEN \ (drain may PR-FAIL -> re-check before touching idx)
            I PR-STATE ST-UP = IF I PR-PING-CHECK THEN
         THEN THEN
      THEN
   LOOP ;

\ ---- the multiplexed serve loop (DHT + DTLS + timers) on the one socket ----
: SWARM-DTLS-SERVE { secs \ deadline len ip port -- }
   NOW-MS secs 1000 * + -> deadline
   BEGIN NOW-MS deadline U< WHILE
      RXBIG /RXBIG DHT-SOCK @ UDP-RECV  -> port -> ip -> len
      len IF len ip port SWARM-RX THEN
      PR-TICK
      ANN-TICK                       \ non-blocking re-announce round management
   REPEAT ;

\ ---- stitch discovery -> DTLS auth: take the peers SWARM-FIND collected and verify each one ----
: SWARM-CONNECT-CANDIDATES { expect-a \ e ip port -- }
   ." swarm: " PEERS-N @ .  ." candidates from discovery; connecting + verifying..." CR
   PEERS-N @ 0 ?DO
      PEERS I 6 * + -> e
      e C-IP -> ip   e 4 + C-PORT -> port
      ip port SELF-EP? IF
         ." swarm:   skip self       " ip port .IPPORT CR
      ELSE ip port PR-FIND 0< 0= IF
         ." swarm:   skip known peer  " ip port .IPPORT CR
      ELSE ip port NCACHE-HAS? IF
         ." swarm:   skip cached-bad  " ip port .IPPORT CR
      ELSE
         ." swarm:   dial candidate   " ip port .IPPORT CR
         ip port expect-a SWARM-DTLS-CONNECT DROP
      THEN THEN THEN
   LOOP ;
: SWARM-JOIN { ih-a expect-a -- }                 \ discover peers for ih, then DTLS-verify each candidate
   ih-a SWARM-FIND                                \ fills PEERS/PEERS-N (retried + deduped)
   expect-a SWARM-CONNECT-CANDIDATES ;            \ handshakes complete/reject in the following SWARM-DTLS-SERVE

\ Dial+verify the accumulated fleet peers at each round's end.  With a PERSISTENT PEERS set most entries
\ are already known/connected, so we only LOG genuinely new dials and summarise the rest (no per-peer
\ "skip known" spam).  Un-connected, non-cached peers are re-dialed every round = NAT-punch retry.
: SWARM-DISCOVER-DIAL { \ e ip port dialed known bad self -- }
   0 -> dialed  0 -> known  0 -> bad  0 -> self
   PEERS-N @ 0 ?DO
      PEERS I 6 * + -> e   e C-IP -> ip   e 4 + C-PORT -> port
      ip port SELF-EP? IF self 1+ -> self
      ELSE ip port PR-FIND 0< 0= IF known 1+ -> known
      ELSE ip port NCACHE-HAS? IF bad 1+ -> bad
      ELSE ." swarm:   dial new peer " ip port .IPPORT CR
           ip port 0 SWARM-DTLS-CONNECT DROP  dialed 1+ -> dialed
      THEN THEN THEN
   LOOP
   ." swarm: discovery: PEERS=" PEERS-N @ .  ." (" dialed .  ." new, " known .  ." known, "
   bad .  ." bad, " self .  ." self)  corr-hit=" OQ-HIT @ .  ." miss=" OQ-MISS @ . CR
   EXTIP-EXPIRE  .EXTIPS                           \ our routes out, so a second one is visible when it appears
   MEMBER-REDIAL-XT ?DUP IF EXECUTE THEN ;         \ retry saved members that drifted / missed the boot dial
' SWARM-DISCOVER-DIAL TO ROUND-END-XT
