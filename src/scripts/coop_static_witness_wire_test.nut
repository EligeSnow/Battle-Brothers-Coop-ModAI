dofile("coop_npc_payload.nut");
dofile("coop_static_identity_probe.nut");
dofile("coop_static_witness_wire.nut");
local wire = clone ::coop_static_witness_wire;
assert(wire.configure("20261206", ::coop_npc_payload));
local host = [], guest = [];
for (local i = 0; i < 188; i = ++i)
{
    local sig = (i < 20 ? "S" : "L") + ",0," + i + ",-1,58,4E";
    host.push({ ID = 18001+i, Signature = sig });
    guest.push({ ID = 19001+i, Signature = sig });
}
local frames = wire.encode(host);
assert(frames != null && frames.len() == 13);
assert(wire.accept(frames[1]) == null && wire.LastError == "missing-first-frame");
assert(wire.accept(frames[0]) == null && wire.LastError == null);
assert(wire.accept(frames[1].slice(0, wire.Prefix.len()) + "20261207;" +
    frames[1].slice(wire.Prefix.len() + "20261206;".len())) == null && wire.LastError != null);
assert(wire.accept(frames[0]) == null && wire.LastError == null);
assert(wire.accept(frames[0]) == null && wire.LastError == "out-of-order-frame");
assert(wire.accept(frames[0]) == null && wire.LastError == null);
assert(wire.accept(frames.top()) == null && wire.LastError == "incomplete-witness");
for (local i = 0; i < frames.len()-1; i = ++i)
{
    assert(frames[i].len() <= wire.MaxBytes);
    assert(wire.accept(frames[i]) == null && wire.LastError == null && wire.Complete == null);
}
local received = wire.accept(frames.top());
assert(received != null && received.len() == 188 && wire.LastError == null);
local resolved = ::coop_static_identity_probe.match(received, guest);
assert(resolved.Count == 188 && resolved.HostToGuest[18001] == 19001);
guest[0].Signature = "S,0,0,-1,58,4F";
assert(::coop_static_identity_probe.match(received, guest) == null);
local diff = ::coop_static_identity_probe.diagnoseNames(received, guest);
assert(diff.Count == 188 && diff.Names.len() == 1 &&
    diff.Names[0].HostID == 18001 && diff.Names[0].GuestID == 19001);
guest[0].Signature = "S,0,211,-1,58,4F";
assert(::coop_static_identity_probe.diagnoseNames(received, guest) == null);
guest[0].Signature = guest[1].Signature;
assert(::coop_static_identity_probe.diagnoseNames(received, guest) == null);
assert(wire.accept(frames.top()) == null && wire.Complete == received);
assert(wire.encode([host[0],host[0]]) == null);
assert(wire.encode([{ ID=1, Signature="L,0,1,1,5X,42" }]) == null);
print("Static witness: 188 objects / 13 frames; reassembly, seed and ID mapping checks passed\n");
