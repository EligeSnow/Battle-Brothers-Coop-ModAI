dofile("src/scripts/coop_world_npc_battle_field_test.nut");
dofile("src/scripts/coop_world_sync.nut");
dofile("src/scripts/coop_world_npc_battle_guest_offer.nut");
local o=make("scripts/coop_world_npc_battle_guest_offer"),
    m=make("scripts/coop_world_npc_battle_field");
local thug={ID=34,Variant=0,Row=0,Script="scripts/entity/tactical/enemies/bandit_thug"},
      foot={ID=43,Variant=0,Row=0,Script="scripts/entity/tactical/humans/noble_footman"};
function nn(id,faction,rows,ally){return {
    function getID(){return id;},function getFaction(){return faction;},function getCombatID(){return 9;},
    function getTroops(){return rows;},function isAlliedWithPlayer(){return ally;}};}
local b=nn(17,5,[thug],false),g=nn(18,9,[foot],true);
local c=m.catalogs({BanditThug=thug,Footman=foot}),
    tile={Coords={X=4,Y=5},TacticalType=2,IsDiscovered=true},
    near={function getDistanceTo(t){return 1;}}, far={function getDistanceTo(t){return 6;}},
    w={function getTile(x,y){return tile;},function isValidTile(x,y){return x==4 && y==5;}};
local r=o.request("WQ1;seed=13;rev=10;opponent=17;x=4;y=5;join=0;nonce=2","13");
need(r!=null && o.request(r.Wire,"14")==null,"bind original guest selection to active session");
local q={StockId=9,Target=b,Tile=tile,Role="party_B",
    Parties=[{Id=17,Faction=5,Count=1,Party=b},{Id=18,Faction=9,Count=1,Party=g}]};
local wire=o.build(r,q,c,false), f=o.resolve(wire,r,w,near,c);
need(f!=null && f.Stock=="9" && f.Opponent=="17","offer keeps exact ongoing fight");
need(o.resolve(wire,r,w,far,c)==null,"no offer away from the selected fight");
tile.IsDiscovered=false;
need(o.resolve(wire,r,w,near,c)==null,"no scouting into fog");
tile.IsDiscovered=true;
local different=clone r;different.Nonce="3";
need(o.resolve(wire,different,w,near,c)==null,"old click cannot enter new battle");
local v=make("scripts/coop_encounter_snapshot");
need(o.assignment(v.decode("E1;seq=11;A=0,0,0,0,A;B=23,17,0,0,B"),f).Encounter=="23","wait for native assignment");
need(o.assignment(v.decode("E1;seq=11;A=0,0,0,0,A;B=23,18,0,0,B"),f)==null,"wrong enemy rejected");
local ack=o.prepared("13","9","2","17"),
    ticket={Req=r,Stock="9",SentAt=500.0,Wire=wire}, touched=0;
local host={function coopNativeDecideGuestWorldEncounter(raw){
    need(raw=="solo|"+r.Wire,"exact request forwarded"); ++touched;return "ADMITTED:81";
}};
o.hostCohort<-function(rt,world,req,gate){return q;};
w.getTime<-function(){return {IsDaytime=true};};
need(o.finalize(host,w,ticket,"UNAVAILABLE",null,c,501)==null &&
    o.finalize(host,w,ticket,o.prepared("13","9","3","17"),null,c,501)==null &&
    o.finalize(host,w,ticket,ack,null,c,510)==null && touched==0,"no authority from transport ack, replay, or timeout");
q.Parties[1].Faction=10;
need(o.finalize(host,w,ticket,ack,null,c,501)==null && touched==0,"changed cohort must not allocate");
q.Parties[1].Faction=9;
need(o.finalize(host,w,ticket,ack,null,c,501)=="81" && touched==1,"verified exact scope reaches native approval once");
print("BB_COOP_NPC_BATTLE_GUEST_OFFER=PASS\n");