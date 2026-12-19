foreach(name in ["coop_encounter_snapshot","coop_world_sync","coop_guest_defense_target","coop_guest_defense_projection"])
    dofile("src/scripts/"+name+".nut");
local manifest={ function configure(role,seed,on){return role=="party_A" && seed=="13" && on;},
    function parseReport(w,role,seed){
        if(role!="party_B" || seed!="13")return null;
        return {id=role,seed=seed,revision=w.slice(4),brothers=[{level=3},{level=2}]};
    }};
function make(p){
    local key=p.slice(8), t=key=="coop_tactical_roster_manifest"?clone manifest:clone getroottable()[key];
    if("m" in t)t.m=clone t.m;
    t.new<-make;
    return t;
}
function need(v,m){if(!v)throw m;}
local L=make("scripts/coop_guest_defense_projection"), remote={};
local rt={Role="party_B",Link="LIVE",Reported="RM2|6",
    function coopNativeLocalPartyId(){return this.Role;},function coopNativePeerLink(){return this.Link;},
    function coopNativeSessionSeed(){return "13";},function coopNativeRemoteGuestRosterManifest(){return this.Reported;}};
local s=make("scripts/coop_world_sync");
s.m.LocalId="party_B";s.m.RemoteId="party_A";s.m.ExpectedSeed="13";s.m.LastSequence="25";s.m.RemoteEntity=remote;
s.m.LastSnapshotText="W1;seq=25;seed=13;A=1,2;B=14,27;tick=5";
local roster={id="party_B",seed="13",revision="6"};
local assets={function getBrothersScaleMin(){return 3;},function getBrothersScaleMax(){return 8;}};
local player={function isAlive(){return true;},function isPlayerControlled(){return true;},
    function getTile(){return {Coords={X=14,Y=27}};}};
local doc=L.guestDocument(rt,s,roster,assets,player,1);
need(doc=="GD1;seed=13;roster=6;world=25;at=14,27;min=3;max=8;pulse=1","guest supplies own scale and accepted world");
need(L.parse(doc+";extra=1")==null && L.parse("GD1;seed=13;roster=6;world=25;at=14,27;min=8;max=3;pulse=2")==null,"reject malformed bounds");
need(!L.accept(rt,s,doc,1),"guest may not accept its own document as host");
rt.Role="party_A";s.m.LocalId="party_A";s.m.RemoteId="party_B";
rt.Reported="RM2|7";need(!L.accept(rt,s,doc,1),"reject changed native roster");
rt.Reported="RM2|6";need(L.accept(rt,s,doc,2) && L.current(rt,s,false,2).Strength==36,"accepted metadata plus own roster");
need(!L.accept(rt,s,doc,3) && L.current(rt,s,false,5.1)==null,"no replay can extend freshness");
need(L.current(rt,s,true,3)==null,"paused world ignores target");
local refresh="GD1;seed=13;roster=6;world=25;at=14,27;min=3;max=8;pulse=2";
need(L.accept(rt,s,refresh,5.2) && L.current(rt,s,false,5.3)!=null,
    "new pulse refreshes stationary guest without altering position revision");
need(!L.accept(rt,s,doc,5.4) &&
    !L.accept(rt,s,"GD1;seed=13;roster=6;world=24;at=14,27;min=3;max=8;pulse=3",5.5),
    "reject old pulse or rolled-back location");
s.m.LastSequence="26";s.m.LastSnapshotText="W1;seq=26;seed=13;A=1,2;B=15,27;tick=6";
need(L.current(rt,s,false,4)==null,"guest moved to a different tile");
rt.Link="LOST";need(L.current(rt,s,false,4)==null,"disconnected peer");
print("BB_COOP_GUEST_DEFENSE_METADATA=PASS\n");
