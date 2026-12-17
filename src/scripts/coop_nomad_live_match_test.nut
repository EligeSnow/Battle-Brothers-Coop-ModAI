dofile("src/scripts/coop_nomad_contract_profile.nut");
dofile("src/scripts/coop_nomad_live_match.nut");
function must(v,s){if(!v)throw s;}
function weak(t){return {function isNull(){return false;},function get(){return t;}};}
function make(role,faction,tx=25)
{
    local p=clone coop_nomad_contract_profile, m=clone coop_nomad_live_match;
    m.m=clone m.m;
    local terrains=array(25,""); terrains[22]="tactical.desert";
    p.Const <- {World={TerrainTacticalType={Desert=22},TerrainTacticalTemplate=terrains},
        FactionType={OrientalBandits=14},Tactical={FortificationType={None=0}}};
    local flags={M={},function get(k){return k in this.M && this.M[k];}};
    local scene={Template=["tactical.desert_camp",null],Fortification=0,CutDownTrees=false,
        ForceLineBattle=false,ShiftX=6,ShiftY=0,AdditionalRadius=0};
    local tile={Coords={X=tx,Y=-45},TacticalType=22};
    local dest={m={},ID=faction+2,function isAlive(){return true;},function isLocation(){return true;},
        function isEnterable(){return false;},function isAttackable(){return true;},
        function isDestructible(){return true;},function isAlliedWithPlayer(){return false;},
        function getTypeID(){return "location.nomad_tents";},function getFaction(){return faction;},
        function getFlags(){return flags;},function getTile(){return tile;},
        function getCombatLocation(){return scene;}
    };
    local home={ID=faction+3,function isEnterable(){return true;},
        function getTile(){return {Coords={X=9,Y=-14}};}
    };
    local c={ID=faction+4,m={Flags=flags,Destination=weak(dest)},
        function getType(){return "contract.drive_away_nomads";},
        function getActiveState(){return {ID="Running"};},function getHome(){return weak(home);}
    };
    local mgr={Active=c,function getActiveContract(){return this.Active;}};
    local world={Day=true,function getTime(){return {IsDaytime=this.Day};},Contracts=mgr,FactionManager={
        function getFactionOfType(t){return {function getID(){return faction;}};}
    }};
    local rt={Link="LIVE",function coopNativeSessionSeed(){return "23";},
        function coopNativeLocalPartyId(){return role;},function coopNativePeerLink(){return this.Link;}
    };
    return {P=p,M=m,W=world,C=c,RT=rt,Flags=flags,Scene=scene,Site=dest,Tile=tile};
}
function open(f,n="5",explicit=true){return f.M.open(f.RT,f.W,f.C,f.P,"4",n,explicit);}
local a=make("party_A",931), b=make("party_B",875);
must(!open(a,"5",false) && open(a),"explicit local opt-in");
must(open(b) && a.C.ID!=b.C.ID && a.Site.ID!=b.Site.ID,"distinct native IDs");
local ar=a.M.localReady(), br=b.M.localReady();
must(ar.find("931")==null && ar.find(a.C.ID.tostring())==null && ar.find(a.Site.ID.tostring())==null,"no local IDs on wire");
must(!a.M.observe("party_A",br) && !a.M.matched(),"check authenticated sender");
local wrong=make("party_B",201,26), stale=make("party_B",201);
must(open(wrong) && !a.M.observe("party_B",wrong.M.localReady()),"different target");
must(open(stale,"6") && !a.M.observe("party_B",stale.M.localReady()),"different offer nonce");
must(!a.M.observe("party_B",br+";scene=elsewhere"),"different scene document");
must(a.M.observe("party_B",br) && b.M.observe("party_A",ar) && a.M.matched() && b.M.matched(),"both exact objectives");
a.W.Contracts.Active=clone a.C;
must(!a.M.matched() && a.M.localReady()==null,"stock replacement invalidates");
a.W.Contracts.Active=a.C;
must(!a.M.matched() && !a.M.observe("party_B",br),"readiness cannot recover after replacement");
must(b.M.observe("party_A",a.M.decline()) && !b.M.matched() && !b.M.observe("party_A",ar),"explicit peer decline terminal");
foreach(flag in a.P.VariantFlags)
{
    local f=make("party_A",201);
    f.Flags.M[flag] <- true;
    must(!open(f),"unsupported branch "+flag);
}
local s=make("party_A",201);
s.Scene.Template[0]="tactical.human_camp";
must(!open(s),"wrong local template");
local late=make("party_A",201), f=make("party_A",201);
must(open(late),"initial scope");
late.C.m.Destination=weak(f.Site);
must(!late.M.matched() && late.M.localReady()==null,"recreated identical target is not the pinned site");
local disconnect=make("party_A",201);
must(open(disconnect),"before disconnect");
disconnect.RT.Link="DOWN";
must(disconnect.M.localReady()==null,"disconnect expires scope");
print("BB_COOP_NOMAD_LIVE_MATCH_PASS\n");
