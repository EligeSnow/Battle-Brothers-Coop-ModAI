dofile("src/scripts/coop_standard_arena_offer.nut");
dofile("src/scripts/coop_arena_native_entry.nut");
local module=coop_standard_arena_offer, entry=coop_arena_native_entry;
local faction={Tactical={DeploymentType={Arena=9}},ItemSlot={Accessory=17}}, role="party_A", phase="WORLD", link="LIVE";
local root={coopNativeLocalPartyId=@()role,coopNativeWorldPhase=@()phase,coopNativePeerLink=@()link};
local collar={getID=@() "accessory.arena_collar"}, alive=true, wearing=true;
local fighter={getID=@()123,isAlive=@()alive,getItems=@(){getItemAtSlot=@(i) wearing && i==17 ? collar:null}};
local other={getID=@()124,isAlive=@()true,getItems=@(){getItemAtSlot=@(i) collar}};
local pos={Coords={X=15,Y=-8}}, town={getTile=@()pos,isEnterable=@()true}, where={isNull=@()false,get=@()town}, atHome=true;
local contract={m={ActiveScreen={ID="Start"}},getType=@() "contract.arena",getHome=@()where,
    isPlayerAt=@(t) t==where && atHome,getID=@()77};
local roster=[other,fighter], world={Contracts={getActiveContract=@()contract},getPlayerRoster=@(){getAll=@()roster}};
local p={CombatID="Arena",TerrainTemplate="tactical.arena",LocationTemplate={Template=["tactical.arena_floor",null]},
    PlayerDeploymentType=9,EnemyDeploymentType=9,IsUsingSetPlayers=true,IsFleeingProhibited=true,
    IsArenaMode=true,Players=[fighter]};
local offer=module.probe(root,world,p,entry,faction);
if(offer==null || offer.Town!=module.townKey(pos) || offer.Contract!="77" || offer.HostSlots[0]!=2)
    throw "ordinary host start pins one locally owned slot";
p.Players=[fighter,fighter];
if(module.probe(root,world,p,entry,faction)!=null) throw "duplicate rejected";
p.Players=[clone fighter];
if(module.probe(root,world,p,entry,faction)!=null) throw "non-roster lookalike rejected";
p.Players=[fighter]; wearing=false;
if(module.probe(root,world,p,entry,faction)!=null) throw "collar required";
wearing=true;role="party_B";
if(module.probe(root,world,p,entry,faction)!=null) throw "guest cannot launch";
role="party_A"; link="LOST";
if(module.probe(root,world,p,entry,faction)!=null) throw "no live peer";
link="LIVE"; phase="BATTLE";
if(module.probe(root,world,p,entry,faction)!=null) throw "no arena when tactical is active";
phase="WORLD";atHome=false;
if(module.probe(root,world,p,entry,faction)!=null) throw "arena belongs to the employer town";
atHome=true;p.IsArenaTournament <- true;
if(module.probe(root,world,p,entry,faction)!=null) throw "tournament is excluded";
print("BB_COOP_STANDARD_ARENA_NATIVE_INTENT=PASS\n");