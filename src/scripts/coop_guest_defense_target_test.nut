dofile("src/scripts/coop_encounter_snapshot.nut");
dofile("src/scripts/coop_guest_defense_target.nut");
function need(v,m){if(!v)throw m;}
local x=clone coop_guest_defense_target;
x.new<-function(p){if(p!="scripts/coop_encounter_snapshot")throw p;return clone coop_encounter_snapshot;};
x.Const<-{Faction={None=0},World={CombatSettings={CombatDistance=75}}};
function party(id,faction)
{
    return {Id=id, Faction=faction, Alive=true, Allied=false, Active=false, Strength=20, At=50,
        Tile={Coords={X=14,Y=27}}, m={}, Attackable=true, AI=true,
        function getID(){return this.Id;},function getFaction(){return this.Faction;},
        function isAlive(){return this.Alive;},function isAlliedWithPlayer(){return this.Allied;},
        function isParty(){return true;},function isLocation(){return false;},function isInCombat(){return this.Active;},
        function isPlayerControlled(){return false;},function isAttackable(){return this.Attackable;},
        function isAttackableByAI(){return this.AI;},function getVisibilityMult(){return 1;},
        function getStrength(){return this.Strength;},function getTile(){return this.Tile;},
        function getDistanceTo(other){return this.At;}};
}
local npc=party(71,7), guest=party(72,0), host=party(73,1);
guest.Attackable=false;guest.AI=false;guest.m={CoopCompanyId="party_B",LastRemoteSequence="4"};
local world={State={function getPlayer(){return host;}},
    function getEntityByID(id){if(id==71)return npc;if(id==72)return guest;return null;},
    function isValidTile(x,y){return true;}};
local rt={Role="party_A", Link="LIVE", View="E1;seq=3;A=0,0,0,0,A;B=0,0,0,0,A",
    function coopNativeLocalPartyId(){return this.Role;},function coopNativeSessionSeed(){return "13";},
    function coopNativePeerLink(){return this.Link;},function coopNativeWorldPhase(){return "WORLD";},
    function coopNativeEncounterSnapshot(){return this.View;}};
local map={Role="party_B",Marker=guest,Seed="13",Seq="4",Strength=25,Paused=false,X=14,Y=27};
need(x.inspect(rt,world,npc,guest,{})==null,"incomplete projection fails closed");
local malformed=clone map;malformed.Seq=4;
need(x.inspect(rt,world,npc,guest,malformed)==null,"invalid sequence type fails closed");
need(x.inspect(rt,world,npc,guest,map).Strength==25,"host may submit authentic guest for scoring");
npc.At=90;need(x.onSelectedContact(rt,world,npc,guest,map)==null,"no battle when still chasing");
npc.At=75;need(x.onSelectedContact(rt,world,npc,guest,map).EnemyId=="71","stock distance on exact selected target");
need(x.onSelectedContact(rt,world,npc,clone guest,map)==null,"different entity cannot enter");
npc.Allied=true;need(x.inspect(rt,world,npc,guest,map)==null,"ally excluded");npc.Allied=false;
npc.Active=true;need(x.inspect(rt,world,npc,guest,map)==null,"busy NPC excluded");npc.Active=false;
map.Seq="3";need(x.inspect(rt,world,npc,guest,map)==null,"stale marker snapshot excluded");map.Seq="4";
map.X=15;need(x.inspect(rt,world,npc,guest,map)==null,"off-tile marker excluded");map.X=14;
map.Paused=true;need(x.inspect(rt,world,npc,guest,map)==null,"paused guest excluded");map.Paused=false;
rt.View="E1;seq=4;A=0,0,0,0,A;B=1,19,0,0,B";
need(x.inspect(rt,world,npc,guest,map)==null,"guest independent encounter preserved");
rt.View="E1;seq=5;A=0,0,0,0,A;B=0,0,0,0,A";rt.Role="party_B";
need(x.inspect(rt,world,npc,guest,map)==null,"guest cannot admit itself");
need(!guest.isAttackable() && !guest.isAttackableByAI(),"marker remains inert to all unrelated behaviors");
rt.Role="party_A";
local sync={m={LocalId="party_A",RemoteId="party_B",ExpectedSeed="13",RemoteEntity=guest,LastSequence="4",
    LastSnapshotText="W1;seq=4;seed=13;A=1,2;B=14,27;tick=5"},
    function parsePair(s){return s=="14,27"?{X=14,Y=27}:null;}};
local roster={id="party_B",seed="13",brothers=[{level=1},{level=5},{level=2}]};
local projected=x.fromWorldSync(rt,sync,roster,1,2,false);
need(projected!=null && projected.Strength==30 && x.inspect(rt,world,npc,guest,projected)!=null,
    "stock scale cap selects highest levels of own guest roster");
need(x.fromWorldSync(rt,sync,roster,4,8,false).Strength==50,"stock small-roster padding");
roster.id="party_A";
need(x.fromWorldSync(rt,sync,roster,1,2,false)==null,"cannot use host roster to score guest");
roster.id="party_B";sync.m.LastSequence="5";
need(x.fromWorldSync(rt,sync,roster,1,2,false)==null,"cannot attach a stale world sample to a new sequence");
print("BB_COOP_GUEST_DEFENSE_TARGET_POLICY=PASS\n");
print("BB_COOP_GUEST_DEFENSE_WORLD_PROJECTION=PASS\n");
