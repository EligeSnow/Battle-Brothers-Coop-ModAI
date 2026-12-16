// Execute with exact game's Squirrel 3.0.7 sq.exe; do not mount in game.
dofile("coop_tactical_ownership.nut");
local gate = this.coop_tactical_ownership;
local actor = function( _id, _playerControlled = true ) {
    return {
        id = _id,
        playerControlled = _playerControlled,
        alive = true,
        getID = function() { return this.id; },
        isPlayerControlled = function() { return this.playerControlled; },
        isAlive = function() { return this.alive; }
    };
};
local own = actor(101);
local remote = actor(201);
local enemy = actor(301, false);

assert(!gate.configure("party_X", "1"));
assert(!gate.configure("party_A", "0"));
assert(gate.configure("party_A", "12345"));
assert(gate.configure("party_A", "12345"));
assert(!gate.configure("party_B", "12345"));
assert(gate.bindActor(own, "party_A"));
assert(gate.bindActor(remote, "party_B"));
assert(!gate.bindActor(remote, "party_A"));
assert(!gate.bindActor(enemy, "party_A"));
assert(gate.ownerOf(101) == "party_A" && gate.ownerOf(201) == "party_B");
assert(gate.ownerOf(301) == null);

assert(gate.recordHostTurn(own, "1"));
assert(gate.canLocalOrder(own, own, "1"));
assert(gate.canLocalInput(own, own));
assert(gate.isLocalOwner(own) && !gate.isLocalOwner(remote));
assert(!gate.canLocalOrder(own, remote, "1"));
assert(!gate.canLocalOrder(own, own, "0"));
assert(!gate.canRemoteOrder(own, own, "1"));
assert(!gate.needsRemoteInput(own));
assert(!gate.consumeAdvancePermit(own));
assert(gate.permitAdvance(own, "1"));
assert(!gate.permitAdvance(own, "1"));
assert(gate.consumeAdvancePermit(own));
assert(!gate.consumeAdvancePermit(own));

assert(gate.recordHostTurn(remote, "2"));
assert(gate.needsRemoteInput(remote));
assert(!gate.permitAdvance(own, "1"));
assert(gate.permitAdvance(remote, "2"));
assert(!gate.consumeAdvancePermit(own));
assert(gate.consumeAdvancePermit(remote));
remote.playerControlled = false;
assert(gate.isRemoteOwner(remote) && gate.needsRemoteInput(remote));
remote.playerControlled = true;
assert(!gate.canLocalInput(remote, remote));
assert(gate.canRemoteOrder(remote, remote, "2"));
assert(!gate.canLocalOrder(remote, remote, "2"));
assert(!gate.canLocalOrder(remote, own, "2"));
assert(!gate.recordHostTurn(own, "1"));
assert(!gate.recordHostTurn(own, "2"));
assert(gate.recordHostTurn(remote, "2"));
remote.alive = false;
assert(!gate.canRemoteOrder(remote, remote, "2"));
remote.alive = true;
assert(gate.recordHostTurn(enemy, "3"));
assert(!gate.canLocalOrder(enemy, enemy, "3"));
assert(!gate.needsRemoteInput(enemy));
print("tactical company ownership and turn epoch checks passed\n");
