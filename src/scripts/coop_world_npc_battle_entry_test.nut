foreach(n in ["coop_encounter_snapshot","coop_world_sync","coop_world_combat_exclusion","coop_world_npc_battle_entry"])
    dofile("src/scripts/"+n+".nut");
function make(path){local o=clone getroottable()[path.slice(8)];if("m" in o)o.m=clone o.m;o.new<-make;return o;}
function need(v,m){if(!v)throw m;}
local h=make("scripts/coop_world_combat_exclusion"), p=make("scripts/coop_world_npc_battle_entry");
local rt={View="E1;seq=1;A=0,0,0,0,A;B=0,0,0,0,A",
    function coopNativeLocalPartyId(){return "party_A";},function coopNativeSessionSeed(){return "13";},
    function coopNativePeerLink(){return "LIVE";},function coopNativeEncounterSnapshot(){return this.View;}};
local field={Coords={X=4,Y=5}}, near={function getDistanceTo(t){return 1;}}, far={function getDistanceTo(t){return 6;}};
function npc(id,f,m,player=false){return {Player=player,Combat=m,Faction=f,Rows=[1,2],Tile=field,
    function getID(){return id;},function isAlive(){return true;},function isParty(){return true;},
    function isLocation(){return false;},function isPlayerControlled(){return this.Player;},
    function isHiddenToPlayer(){return false;},function isAttackable(){return true;},
    function isAlliedWithPlayer(){return this.Faction==2;},
    function isAlliedWith(o){return this.Faction==o.Faction;},
    function isInCombat(){return this.Combat!=0;},function getCombatID(){return this.Combat;},
    function getTile(){return this.Tile;},function getFaction(){return this.Faction;},
    function getTroops(){return this.Rows;}};}
local b=npc(71,1,6), g=npc(72,2,6), bystander=npc(73,1,8);
local entities={ [71]=b,[72]=g,[73]=bystander };
local w={function getEntityByID(i){return i in entities?entities[i]:null;}};
local combat={ID=6,IsResolved=false,Factions=[[],[b],[g]]};
local mgr={m={Combats=[combat,{ID=8,IsResolved=false,Factions=[[],[bystander],[]]}]}};
local a=p.inspect(w,mgr,b,"party_A",near,h,rt), z=p.inspect(w,mgr,b,"party_B",near,h,rt);
need(a!=null && z!=null && a.Signature==z.Signature && a.Parties.len()==2,"both roles can select exact NPC cohort");
need(a.Parties[0].Party==b && a.Parties[1].Party==g,"unrelated nearby actor never included");
need(p.inspect(w,mgr,b,"party_B",far,h,rt)==null,"no remote join from far away");
rt.View="E1;seq=2;A=9,71,0,0,A;B=0,0,0,0,A";
need(p.inspect(w,mgr,b,"party_B",near,h,rt)==null,"target already in player's battle");
rt.View="E1;seq=3;A=0,0,0,0,A;B=9,72,0,0,B";
need(p.inspect(w,mgr,b,"party_A",near,h,rt)==null,"any protected participant blocks this scene");
rt.View="E1;seq=4;A=0,0,0,0,A;B=0,0,0,0,A";
g.Player=true;
need(p.inspect(w,mgr,b,"party_B",near,h,rt)==null,"actual player in stock fight is not NPC-only");
g.Player=false;g.Combat=8;
need(p.inspect(w,mgr,b,"party_B",near,h,rt)==null,"stale member no longer belongs");
g.Combat=6;g.Rows.pop();
local changed=p.inspect(w,mgr,b,"party_B",near,h,rt);
need(changed!=null && changed.Signature!=a.Signature,"troop loss invalidates old snapshot");
combat.IsResolved=true;
need(p.inspect(w,mgr,b,"party_A",near,h,rt)==null && g.Rows.len()==1,"finished fight rejected without game mutations");
print("BB_COOP_NPC_BATTLE_ENTRY_POLICY=PASS\n");