foreach(name in ["coop_encounter_snapshot","coop_world_sync","coop_hostile_troop_manifest","coop_guest_defense_offer"])
    dofile("src/scripts/"+name+".nut");
function make(path){local o=clone getroottable()[path.slice(8)];o.new<-make;return o;}
function need(v,m){if(!v)throw m;}
local manifest=make("scripts/coop_hostile_troop_manifest");
local catalog=manifest.localCatalog({bandit={ID=3,Variant=0,Row=2,Script="scripts/entity/tactical/enemies/bandit_thug"}});
local o=make("scripts/coop_guest_defense_offer"),
      d={Seed="13",Serial=7,RosterRevision="3",World="31",Opponent="71",X=14,Y=27,Terrain=8,Night=false,
         Opponents="HT1;opponent=71;troops=3,0,2,bandit"};
local tile={IsDiscovered=true,Coords={X=14,Y=27},TacticalType=8},
      own={id="party_B",seed="13",revision="3",brothers=[{}]};
local body=o.build(d,catalog);
need(body!=null,"canonical host plan");
local p=o.resolve(body,"13",tile,own,catalog);
need(p!=null && p.Defending=="party_B" && o.receipt(p)=="GR1"+body.slice(3),"guest exact echo after validation");
tile.Coords.X=13;need(o.resolve(body,"13",tile,own,catalog)==null,"moved guest");
tile.Coords.X=14;own.revision="4";
need(o.resolve(body,"13",tile,own,catalog)==null,"new guest roster");
own.revision="3";d.Opponents="HT1;opponent=71;troops=3,0,2,arbitrary";
need(o.build(d,catalog)==null,"reject unreviewed NPC"); 
local c=make("scripts/coop_encounter_snapshot");
need(o.assignment(c.decode("E1;seq=32;A=0,0,0,0,A;B=4,71,0,0,B"),p).Encounter=="4","guest-only admission");
need(o.assignment(c.decode("E1;seq=33;A=4,71,1,0,B;B=4,71,0,0,B"),p)==null,"never launch for host");
need(o.assignment(c.decode("E1;seq=32;A=0,0,0,0,A;B=4,72,0,0,B"),p)==null,"never reuse another enemy");
print("BB_COOP_GUEST_DEFENSE_FIELD_OFFER=PASS\n");
