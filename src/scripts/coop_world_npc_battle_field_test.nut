foreach(n in ["coop_encounter_snapshot","coop_hostile_troop_manifest","coop_neutral_field_scene_plan","coop_world_npc_battle_field"])
    dofile("src/scripts/"+n+".nut");
function make(path){local o=clone getroottable()[path.slice(8)];o.new<-make;return o;}
function need(v,m){if(!v)throw m;}
local h={ID=34,Variant=0,Row=0,Script="scripts/entity/tactical/enemies/bandit_thug"},
      f={ID=43,Variant=0,Row=0,Script="scripts/entity/tactical/humans/noble_footman"};
function npc(id,faction,rows,ally){return {Rows=rows,Faction=faction,
    function getID(){return id;},function getFaction(){return this.Faction;},
    function getCombatID(){return 9;},function getTroops(){return this.Rows;},
    function isAlliedWithPlayer(){return ally;}};}
local b=npc(17,5,[h,h],false), g=npc(18,9,[f],true);
local p=make("scripts/coop_world_npc_battle_field"), c=p.catalogs({BanditThug=h,Footman=f}),
    q={StockId=9,Target=b,Parties=[{Id=17,Faction=5,Count=2,Party=b},{Id=18,Faction=9,Count=1,Party=g}]};
local w=p.encode(q,c), d=p.decode(w,"17",c);
need(d!=null && d.Stock=="9" && d.Parties.len()==2 && d.TroopCount==3,"both full rosters");
need(d.Parties[0].Faction==5 && !d.Parties[0].Allied && d.Parties[1].Faction==9 &&
    d.Parties[1].Allied && d.Parties[1].Troops[0].Script==f.Script,"no merged factions");
need(p.decode(w,"18",c)==null && p.decode(w+";18,9,1|N,43,0,0,Footman","17",c)==null,
    "target mismatch and duplicate party rejected");
need(p.decode("NB1;stock=9;target=17;17,5,0|H,34,0,0,BanditThug;18,9,1|N,43,0,0,Other","17",c)==null,
    "unknown or injected troop path rejected");
need(p.decode("NB1;stock=9;target=17;17,5,0|;18,9,1|N,43,0,0,Footman","17",c)==null,
    "empty troop token rejects without error");
g.Rows[0]=h;
local swapped=p.encode(q,c);
need(swapped!=null && w!=swapped,"same-sized troop substitution changes exact plan");
g.Rows.pop();
need(p.encode(q,c)==null,"world combat changed before capture");
print("BB_COOP_NPC_BATTLE_TWO_SIDE_FIELD=PASS\n");