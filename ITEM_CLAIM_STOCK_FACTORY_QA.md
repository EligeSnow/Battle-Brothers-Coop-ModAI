# GOG 1.5.0.15 stock trophy QA factory

Nine fixed local types in the native ITL1 profile: sticks, knives, militia spears, woodcutter axes, quivers of bolts, rugged/padded surcoats, aketon/open leather caps. The randomized wooden-shield variant and the crossbow's additional loaded state are outside this first QA profile. These types replace the generic prototype's table for BOTH QA roles, so do not mix the prototype and native ITL1 manifests. Keep mode and source inventory under the exact same candidate fingerprint. No unsupported items are allowed in this specific board, and no stock assets are served.

Checks: exact native path round trip from ClassNameHash, base ID/name/value, fixed variant and condition maximum, native named/legendary flags, upgrades, pricing, sold/bought, pinned family combat/armor witness, exact centipoints and integer ammo. This deliberately does not claim to detect arbitrary modifications to a stock constructor; maintain the normal pinned game-data preflight. The bridge never receives a user-controlled construction path. Original IDs from getInstanceID() are signed-decimal strings; local numeric surrogates are bounded and never sent. Only factory-allocated, still-detached objects can be written, once; native setters and exact readback. The ordinary stash is never written here. Native item constructors generate a cosmetic/serialized magic number: stock base create draws 1..100, stock quiver stays zero. It is not sent or overwritten and is not gameplay condition/ammo/variant. Constructors are not assumed RNG-neutral; this pilot must construct only after confirmed battle, before the next independently seeded scoped encounter. Shield random visual constructors are excluded.

## Exact isolated role wiring

Prepare the phase + screen stager in an isolated generated role. Copy authored `coop_item_claim_native_provider.nut`, `coop_item_claim_projection_wire.nut`, `coop_item_claim_live_bind.nut` and `coop_item_claim_stock_factory.nut` into that role's scripts folder, together with the existing authored modules staged by the QA phase script. Use matching bridge built with BBCOOP_APPLICATION_LANE_QA. Install the root.CoopTrophyReturnQA hook only for explicitly prepared isolated location QA.

At the exact gate (after existing victory flow Closed), a one-shot provider setup can use the following. Return FROZEN if any validated preflight step fails; never fall back silently to the owner-only loot path for an armed board. `world` below is the still-required world transaction adapter, not an available or tested production object:

```squirrel
local role=_state.Role, seed=_root.coopNativeSessionSeed();
local battle=_state.Encounter, site=_state.Opponent;
local owned=[];
if (role=="party_A")
{
    local native=_state.NativeLocationLoot;
    if (native.m.Captured==null || native.m.ItemsWritten) return "FROZEN";
    owned=native.m.Captured.Items;
}

local stock=_tactical.new("scripts/coop_item_claim_stock_factory");
local codec=_tactical.new("scripts/coop_item_trophy_split");
local command=_tactical.new("scripts/coop_item_claim_wire");
local projection=_tactical.new("scripts/coop_item_claim_projection_wire");
local binder=_tactical.new("scripts/coop_item_claim_live_bind");
local provider=_tactical.new("scripts/coop_item_claim_native_provider");
if (!stock.configure("BB-COOP-ITEM-CLAIM-STOCK-GOG-15015-QA-1",
    function(path){ return _tactical.new(path); },_tactical.IO,_tactical.Const) ||
    !stock.configureCodec(codec) || !projection.configure(command)) return "FROZEN";
local manifest=null, captured=null;
if (role=="party_A")
{
    captured=codec.capture(owned);
    if(captured==null) return "FROZEN";
    manifest=codec.encode(seed,battle,site,captured.Rows);
    if(manifest==null || captured.Rows.len()==0 || manifest.len()>900) return "FROZEN";
}
local boardDoc=manifest;
local capacity=function(owner,serial) {
    return world.verifyCapacityForClaim(_root,_state,owner,serial);
};
local stage=function(grant) {
    // guest needs authenticated manifest retained by the Bind wrapper below
    local free=world.remainingReservedCapacity(_root,_state,role,grant);
    if(free==0) return {Code="VERIFIED_NO_WRITE"};
    if(typeof free!="integer" || free<1) return null;
    local row=codec.prepareGranted(seed,battle,site,boardDoc,role,grant,free,captured);
    if(row==null) return null;
    return world.stageExactPlan(_root,_state,grant,row);
};
if (!binder.configure("BB-COOP-ITEM-CLAIM-LIVE-BIND-QA-1",{
    Role=role,Seed=seed,Battle=battle,Site=site,Codec=codec,Commands=command,
    Capacity=capacity,Stage=stage,OwnedObjects=owned
})) return "FROZEN";
if (!provider.configure("BB-COOP-ITEM-CLAIM-NATIVE-QA-1",_root,{
    Role=role,Seed=seed,Battle=battle,Site=site,Codec=codec,Commands=command,
    Projection=projection,Manifest=manifest,
    Bind=function(t,s,doc,rows,emit,publish){
        boardDoc=doc;
        return binder.bind(t,s,doc,rows,emit,publish);
    },
    Now=function(){return _tactical.Time.getRealTimeF();},
    HandOff=function(root,state,plans){
        return world.installVerifiedReturnTransaction(root,state,plans);
    }
})) return "FROZEN";
// Cache provider per tactical state after the first validated call. On this
// and later tactical updates, forward provider.tick(root,tactical,state).
```

Required world adapter before testing this exact path: authoritative and receiver-local item capacity proof; Stage reserves on conflict-safe token and stages the verified native object only (must be idempotent, no tactical stash write); HandOff validates encounter/role/receipt and installs atomic save-time item plan, excludes duplicates and host-only writeOwnerItems, keeps unclaimed/unsupported stock in an explicit safe policy. On uncertain outcome freeze and recover to confirmed checkpoint, never rerun automatic stock transfer. Verify native short-CUA display + real drag/swaps, host/guest actual deposited item identity, saves and reload across dropped handoff. This activation snippet was not executed in-game: the factory/mock codec suite is source-only, and the world adapter is intentionally a required dependency rather than a stub or assumed success.

Pinned test: sq.exe src/scripts/coop_item_claim_stock_factory_test.nut, demand BB_LOOT_STOCK_FACTORY_QA=PASS. 
