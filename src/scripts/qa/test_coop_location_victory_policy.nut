// Standalone policy regression; no game, save, campaign content or sockets.
dofile("src/scripts/coop_encounter_snapshot.nut");
dofile("src/scripts/coop_location_victory.nut");

function require(_v,_label)
{
    if (!_v) throw "LOCATION_VICTORY_TEST_"+_label;
}

function fixture(_role,_contractMode)
{
    local site={ Alive=true, Stock=0, Mirror=0, Clear=0, Id=_role == "party_A" ? 77 : 203,
        m={OnDestroyed=null,OnCombatWithPlayerCallback=null},
        isAlive=function(){return this.Alive;},isDestructible=function(){return true;},getID=function(){return this.Id;},
        getTile=function(){return {Coords={X=12,Y=-3}};},
        clearTroops=function(){++this.Clear;},
        onCombatLost=function(){++this.Stock;this.Alive=false;},
        fadeOutAndDie=function(){++this.Mirror;this.Alive=false;},
        hasLabel=function(_){return false;}};
    local ref={isNull=function(){return false;},get=function(){return site;}};
    local localContract=null;
    if (_contractMode != "none")
        localContract={m={Destination=ref,Flags={get=function(_){return _contractMode == "baron";}}},
            getID=function(){return 2;},getType=function(){return _contractMode == "unrelated" ?
                "contract.other_site_kind" : "contract.drive_away_bandits";},
            getActiveState=function(){return {ID="Running"};}};
    local api=clone ::coop_location_victory;
    api.m=clone ::coop_location_victory.m;
    api.World <- {Contracts={getActiveContract=function(){return localContract;}}};
    api.new <- function(_path)
    {
        if (_path == "scripts/coop_encounter_snapshot") return ::coop_encounter_snapshot;
        if (_path == "scripts/coop_location_encounter_plan")
            return {kind=function(s){return s.Alive ? "R" : null;},scene=function(s,k){return {Template="ruins"};}};
        throw "Unexpected model "+_path;
    };
    local plan={Site=ref,Kind="R",Opponent="77",X=12,Y=-3};
    local root={Encounter="E1;seq=7;A=0,0,0,0,A;B=0,0,0,0,A",
        coopNativeSessionSeed=function(){return "42";},
        coopNativeEncounterSnapshot=function(){return this.Encounter;}};
    local flow={m={Closed=false,Applied=false,Ctx={Role=_role,Encounter="6",Opponent="77"},
        Result="WV1;seed=42;id=6;opponent=77;epoch=4;digest=5;nonce=91"}};
    return {API=api,Plan=plan,Site=site,Root=root,Flow=flow};
}

local owner=fixture("party_A","normal");
require(owner.API.prepare(owner.Plan,"party_A","6"),"OWNER_PREPARE");
require(!owner.API.retire(owner.Root,owner.Flow),"NO_EARLY_RETIRE");
owner.Flow.m.Closed=true;
require(owner.API.verifiedSiteForReturn(owner.Root,owner.Flow) == owner.Site,"VERIFIED_PREFLIGHT");
require(!owner.API.retire(owner.Root,owner.Flow),"NO_WRITE_BEFORE_PAYOUT");
owner.Flow.m.Applied=true;
owner.Root.Encounter="E1;seq=7;A=6,77,1,0,B;B=6,77,0,0,B";
require(!owner.API.retire(owner.Root,owner.Flow),"NO_WRITE_BEFORE_SCOPE_CLOSE");
owner.Root.Encounter="E1;seq=8;A=0,0,0,0,A;B=0,0,0,0,A";
require(owner.API.retire(owner.Root,owner.Flow),"OWNER_STOCK_CLEANUP");
local c=owner.API.World.Contracts.getActiveContract();
require(c.m.Destination == null && c.getActiveState().ID == "Running","RETIRED_TARGET_CLEARED_WITHOUT_PAYING");
require(!owner.API.retire(owner.Root,owner.Flow) && owner.Site.Stock == 1 && owner.Site.Clear == 1 &&
    owner.Site.Mirror == 0,"NO_DUPLICATE_OWNER_RESULT");
local guest=fixture("party_B","none");
require(guest.API.prepare(guest.Plan,"party_B","6"),"GUEST_LOCATOR_NOT_REMOTE_ID");
guest.Flow.m.Closed=true;
guest.Flow.m.Applied=true;
guest.Flow.m.Result="WV1;seed=42;id=6;opponent=78;epoch=4;digest=5;nonce=91";
require(!guest.API.retire(guest.Root,guest.Flow),"GUEST_WRONG_OPPONENT");
guest.Flow.m.Result="WV1;seed=42;id=6;opponent=77;epoch=4;digest=5;nonce=91";
require(guest.API.retire(guest.Root,guest.Flow) && guest.Site.Stock == 0 &&
    guest.Site.Mirror == 1 && guest.Site.Clear == 1,"GUEST_MIRROR_ONLY");
local dual=fixture("party_B","normal"), boss=fixture("party_A","baron"),
    foreign=fixture("party_A","unrelated");
require(!dual.API.prepare(dual.Plan,"party_B","6"),"GUEST_CONTRACT_CONFLICT_IN_CURRENT_RUNTIME");
require(dual.API.prepare(dual.Plan,"party_B","6",true),"GUEST_OWN_CONTRACT_OPT_IN");
dual.Flow.m.Closed=true;
dual.Flow.m.Applied=true;
require(dual.API.retire(dual.Root,dual.Flow) && dual.Site.Stock == 0 &&
    dual.Site.Mirror == 1,"GUEST_OWNER_ONLY_RETIRE_MIRROR");
local own=dual.API.World.Contracts.getActiveContract();
require(own.m.Destination == null && own.getActiveState().ID == "Running","GUEST_OWNER_NO_NETWORK_PAYMENT");
require(!boss.API.prepare(boss.Plan,"party_A","6"),"SCRIPTED_LEADER_FENCED");
require(!foreign.API.prepare(foreign.Plan,"party_A","6"),"OTHER_CONTRACT_FENCED");
print("BB_LOCATION_VICTORY_POLICY_PASS\n");
