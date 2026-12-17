# Protected c-lane shared contract activation (source only)

The caller holds an identical validated proposal nonce/revision/objective on
both roles and gives this module exclusive ownership of lane c. The old
wire codec supplies canonical proposal validation and available-world gating;
this prototype does not send its QV1 votes, and must not run both acceptance
routes for one attempt. Open arms the existing test-only application lane.
The detached EventScreen overlay supplies exactly one local successful stock
activation witness. Only after that, tick sends CAB1 READY. Incoming READY
is accepted only through native authenticated peer ingress and pinned to the
entire proposal including role. Neither ACK alone nor remote READY alone
activates a contract. Bind requires local proof, peer READY and transport ACK
for the local READY; binding does not distribute money or admit a raid.

Immediately before authoritative location admission, require mayAdmit on
the selected offer. It drains pending peer documents, verifies the same
local instance is active, and requires exact peer READY and BOUND, plus
delivery ACK for local BOUND. READY, bare ACK, wrong nonce, and pre-READY
BOUND are not sufficient. Cancel immediately revokes the local gate and
queues ABORT while still available; received exact ABORT closes the peer.
Discard on disconnect/cancel, allocate a fresh nonce and never resume this
barrier after a restart. Any already active stock contract stays personal.

Future live integration must arrange exclusive c consumption and an atomic
authoritative admission transition; a cancel sent but not yet received
cannot retroactively stop already-started admission. No game test, release
or payout integration was made.
