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

Close/discard the instance on scope change, disconnect or cancel and allocate
a fresh proposal nonce; do not resume acceptance after a restart. If a
player is already on a stock contract, fallback is personal, never rolled
back by this provider. The caller must enforce proposal uniqueness, orderly
abort, availability/frontier and scope, and coordinate actual shared raid
admission once both bindings are complete. No extra dual-local-BOUND wire
phase is implemented here; delivery ACK is not proof of the peer's binding.
Exercise any asymmetry or post-READY cancellation in the future live
admission coordinator. No release or live runtime integration.
