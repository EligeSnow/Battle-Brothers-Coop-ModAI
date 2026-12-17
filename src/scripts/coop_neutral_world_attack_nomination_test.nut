dofile("src/scripts/coop_encounter_snapshot.nut");
dofile("src/scripts/coop_neutral_world_attack_nomination.nut");
function must(v,s){if(!v)throw s;}
function fixture()
{
    local m=clone coop_neutral_world_attack_nomination;m.m=clone m.m;
    m.Const <- {Faction={None=0},FactionType={NobleHouse=2,Settlement=3,OrientalCityState=13},
        World={FootprintsType={Nobles=1,CityState=2,Militia=5},CombatSettings={CombatPlayerDistance=70}}};
    m.new <- function(path){return clone coop_encounter_snapshot;};
    local flags={M={IsRandomlySpawned=true},function get(x){return x in this.M && this.M[x];}};
    local town={Coords={X=14,Y=-7},TacticalType=22}, there={Coords={X=13,Y=-7},TacticalType=22};
    local player={Distance=45,function isAlive(){return true;},function isPlayerControlled(){return true;},
        function getTile(){return town;},function getDistanceTo(n){return this.Distance;}};
    local npc={m={OnCombatWithPlayerCallback=null},Faction=121,Patrol=2,ID=313,Attackable=true,Player=false,
        Allied=true,Hidden=false,Units=[{}],
        function getID(){return this.ID;},function isAlive(){return true;},function isParty(){return true;},
        function isLocation(){return false;},function isPlayerControlled(){return this.Player;},
        function getFaction(){return this.Faction;},function isAttackable(){return this.Attackable;},
        function isAlliedWith(p){return this.Allied;},function isAlliedWithPlayer(){return this.Allied;},
        function isDiscovered(){return true;},function isHiddenToPlayer(){return this.Hidden;},
        function getVisibilityMult(){return 1.0;},function getTile(){return there;},
        function getFlags(){return flags;},function getFootprintType(){return this.Patrol;},
        function getTroops(){return this.Units;}
    };
    local faction={Type=13,Relation=30,function getType(){return this.Type;},function getPlayerRelation(){return this.Relation;}};
    local world={Registered=npc,Contracts={Active=null,function getActiveContract(){return this.Active;}},
        Assets={Camping=false,function isCamping(){return this.Camping;}},
        FactionManager={function getFaction(id){return id==121?faction:null;}},
        function getEntityByID(id){return id==313?this.Registered:null;},function isValidTile(x,y){return true;}};
    local ws={m={IsForcingAttack=true,WasInCameraMovementMode=false,EscortedEntity=null,
        MenuStack={Busy=false,function hasBacksteps(){return this.Busy;}}},
        World=world,Time={T=1.0,function getRealTimeF(){return this.T;}},
        function isInLoadingScreen(){return false;},function isInCameraMovementMode(){return false;},
        function getPlayer(){return player;}
    };
    local rt={Role="party_A", Link="LIVE", View="E1;seq=1;A=0,0,0,0,A;B=0,0,0,0,A",
        function coopNativeLocalPartyId(){return this.Role;},function coopNativePeerLink(){return this.Link;},
        function coopNativeWorldPhase(){return "WORLD";},function coopNativeSessionSeed(){return "23";},
        function coopNativeEncounterSnapshot(){return this.View;}
    };
    return {M=m,NPC=npc,W=world,P=player,WS=ws,RT=rt,F=faction,Flags=flags,Tile=there,
        Mouse={S=1,function getState(){return this.S;}}};
}
function click(f){return f.M.nominate(f.RT,f.WS,f.Mouse,f.NPC);}
function take(f){return f.M.take(f.RT,f.WS);}
local f=fixture();
f.WS.m.IsForcingAttack=false;must(!click(f),"normal click is not a nomination");f.WS.m.IsForcingAttack=true;
f.Mouse.S=0;must(!click(f),"mouse release");f.Mouse.S=1;
f.W.Contracts.Active={};must(!click(f),"stock active contract guard");f.W.Contracts.Active=null;
f.W.Assets.Camping=true;must(!click(f),"camping");f.W.Assets.Camping=false;
f.WS.m.MenuStack.Busy=true;must(!click(f),"menu");f.WS.m.MenuStack.Busy=false;
f.WS.m.EscortedEntity={function isNull(){return false;}};must(!click(f),"escort");f.WS.m.EscortedEntity=null;
f.P.Distance=90;must(!click(f),"approach is not stock immediate call");f.P.Distance=45;
f.NPC.Faction=0;f.NPC.Attackable=false;must(!click(f),"inert remote company");f.NPC.Faction=121;f.NPC.Attackable=true;
f.NPC.Player=true;must(!click(f),"player is not a patrol");f.NPC.Player=false;
f.W.Registered=clone f.NPC;must(!click(f),"identity mismatch");f.W.Registered=f.NPC;
f.RT.Role="party_B";must(!click(f),"guest is not host NPC authority");f.RT.Role="party_A";
f.NPC.Allied=false;must(!click(f),"existing hostile uses separate path");f.NPC.Allied=true;
f.Flags.M.IsCaravan <- true;must(!click(f),"caravan not this subtype");delete f.Flags.M.IsCaravan;
f.NPC.m.OnCombatWithPlayerCallback=function(){};must(!click(f),"scripted");f.NPC.m.OnCombatWithPlayerCallback=null;
must(click(f) && !click(f),"one nomination");
f.WS.m.IsForcingAttack=false; // releasing Ctrl after a real hit is normal
local p=take(f);
must(p!=null && p.Kind=="neutral_stock_patrol" && p.HostOpponent=="313" &&
    p.X==13 && f.F.Relation==30 && take(f)==null,"no reputation mutation, one shot");
f.WS.m.IsForcingAttack=true;
must(click(f),"second candidate");
f.F.Relation=31;must(take(f)==null,"relation changed since nomination");
must(click(f),"third candidate");
f.RT.View="E1;seq=2;A=0,0,0,0,A;B=35,313,1,0,B";
must(take(f)==null,"busy scope");
f.RT.View="E1;seq=3;A=0,0,0,0,A;B=0,0,0,0,A";
must(click(f),"fourth candidate");
f.Tile.Coords.X=12;must(take(f)==null,"moved");
print("BB_COOP_NEUTRAL_WORLD_ATTACK_NOMINATION_PASS\n");
