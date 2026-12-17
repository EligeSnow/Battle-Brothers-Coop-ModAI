// Standalone Squirrel tests for source-only shared stock contract policy.
dofile("src/scripts/coop_encounter_snapshot.nut");
dofile("src/scripts/coop_shared_bandit_contract.nut");
function new(path)
{
    if (path == "scripts/coop_encounter_snapshot") return clone coop_encounter_snapshot;
    if (path == "scripts/coop_location_encounter_plan")
        return {kind=function(site){return site == null || !site.isAlive() ? null : site.Kind;}};
    throw "unexpected test script "+path;
}
function need(value,message)
{
    if (!value) throw message;
}
function freshPolicy()
{
    local p=clone coop_shared_bandit_contract;
    p.m=clone p.m;
    return p;
}
function refTo(x)
{
    return { Object=x, function isNull(){return this.Object == null;}, function get(){return this.Object;},
        function getTile(){return this.Object.getTile();} };
}
function tile(x,y)
{
    return {Coords={X=x,Y=y}};
}
function flagStore()
{
    return {values={}, function getAsInt(k){return k in this.values ? this.values[k] : 0;},
        function get(k){return this.getAsInt(k);},
        function set(k,v){if (!(k in this.values)) this.values[k] <- v; else this.values[k]=v;}};
}
function rootFor(role,seed="8811")
{
    return {Role=role,Seed=seed,Phase="WORLD",Link="LIVE",
        View="E1;seq=1;A=91,1931,1,0,B;B=91,1931,0,0,B",
        function coopNativeSessionSeed(){return this.Seed;},
        function coopNativeLocalPartyId(){return this.Role;},
        function coopNativeEncounterSnapshot(){return this.View;},
        function coopNativeWorldPhase(){return this.Phase;},
        function coopNativePeerLink(){return this.Link;}};
}
local worldScreen={
    Open=false, Animating=false,
    function isVisible(){return true;},function isInLoadingScreen(){return false;},
    function getMenuStack(){return {hasBacksteps=function(){return false;}};},
    function getEventScreen(){local s=this; return {isVisible=function(){return s.Open;},
        isAnimating=function(){return s.Animating;}};}
};
function fixture(role,id,start,amount, flags=null)
{
    local dest={Alive=true,Kind="R", ID=id+100, Tile=tile(112,-5),
        function getTile(){return this.Tile;},function isAlive(){return this.Alive;},
        function getID(){return this.ID;}};
    local hometown={Tile=tile(120,-4),function getTile(){return this.Tile;}};
    local treasury={Money=start,function getMoney(){return this.Money;}};
    local manager={Active=null,Done=0,function getActiveContract(){return this.Active;},
        function getContractsDone(){return this.Done;}};
    local payment={Amount=amount,function getOnCompletion(){return this.Amount;}};
    local contract={m={Flags=flagStore(),Destination=refTo(dest),Payment=payment}, Home=refTo(hometown),
        LocalId=id, State="Running", Label="Same text is not an identity", Screen=null, Calls=0, Updates=0, Fail=false, AtEmployer=true,
        function update(){
            need(this.m.Destination == null && this.State == "Running","only own stock completion tick");
            ++this.Updates;
            this.State="Return";
        },
        function getType(){return "contract.drive_away_bandits";},
        function getActiveState(){return {ID=this.State};},
        function getHome(){return this.Home;}, function isPlayerAt(h){return this.AtEmployer && h==this.Home;}, function getID(){return this.LocalId;},
        function getScreen(name){return {ID=name,Options=[{getResult=function(){return 0;}}]};},
        function setScreen(name){this.Screen=name;},
        function processInput(i) {
            need(i == 0 && this.Screen == "Success1","only real stock success option selected");
            ++this.Calls;
            treasury.Money+=this.m.Payment.getOnCompletion();
            if (this.Fail) throw "stock callback threw after writing money";
            manager.Active=null; ++manager.Done;
        }};
    manager.Active=contract;
    local savedFlags=flags == null ? flagStore() : flags;
    local world={Contracts=manager,Assets=treasury,
        Statistics={getFlags=function(){return savedFlags;}}};
    local location={m={Used=false,Ticket={Role=role,Contract=id,Encounter="91",
        Plan={X=112,Y=-5,Kind="R",Opponent="1931",Site=refTo(dest)}}}};
    local flow={m={Closed=false,Applied=false,Ctx={Role=role,Encounter="91",Opponent="1931"},
        Result="WV1;seed=8811;id=91;opponent=1931;epoch=4;digest=32;nonce=91"}};
    return {C=contract,D=dest,World=world,M=manager,A=treasury,L=location,F=flow,R=rootFor(role),
        H=hometown, Flags=savedFlags};
}
function collectResult(f)
{
    f.D.Alive=false;
    f.C.m.Destination=null;
    f.L.m.Used=true;
    f.F.m.Closed=true;
    f.F.m.Applied=true;
    f.R.View="E1;seq=2;A=0,0,0,0,A;B=0,0,0,0,A";
}
local objective={Type="contract.drive_away_bandits",Kind="R",HX=120,HY=-4,TX=112,TY=-5};
local badHome=clone objective; badHome.HX=119;
local badTarget=clone objective; badTarget.TY=-6;
local flags=flagStore();
local a=fixture("party_A",17,900,175,flags), b=fixture("party_B",93,400,61,flags);
local left=freshPolicy(), right=freshPolicy();
need(!left.configure("8811","01","party_A",objective),"canonical offer ID");
need(left.configure("8811","3","party_A",objective) && right.configure("8811","3","party_B",objective),"configure");
need(left.acceptLocal(a.R,false,objective)==null && !left.ready(),"mere presentation is not consent");
need(left.acceptLocal(a.R,true,badHome)==null && right.acceptLocal(b.R,true,badTarget)==null,
    "same type or label, different town or camp is not the identical contract");
local voteA=left.acceptLocal(a.R,true,objective);
need(!left.bindLocalContract(a.R,a.World),"one sided vote cannot bind");
local voteB=right.acceptLocal(b.R,true,objective);
need(!left.observePeerAccept(a.R,"party_A",voteB),"wrong authenticated origin");
need(!left.observePeerAccept(a.R,"party_B",voteB+";junk=1"),"arbitrary suffix rejected");
need(!left.observePeerAccept(rootFor("party_A","9900"),"party_B",voteB),"wrong session");
need(left.observePeerAccept(a.R,"party_B",voteB) && right.observePeerAccept(b.R,"party_A",voteA),
    "two explicit votes");
a.H.Tile=tile(119,-4);
need(!left.bindLocalContract(a.R,a.World),"stock employer tile really matches");
a.H.Tile=tile(120,-4);
b.D.Tile=tile(112,-6);
need(!right.bindLocalContract(b.R,b.World),"stock destination tile really matches");
b.D.Tile=tile(112,-5);
b.C.m.Flags.set("IsRobberBaronPresent",1);
need(!right.bindLocalContract(b.R,b.World),"scripted variants rejected");
b.C.m.Flags.set("IsRobberBaronPresent",0);
need(left.bindLocalContract(a.R,a.World) && right.bindLocalContract(b.R,b.World),"different engine-local IDs");
local original=a.R.View;
a.R.View="E1;seq=1;A=91,1931,0,0,A;B=0,0,0,0,A";
need(!left.bindBattle(a.R,a.L),"solo battle does not qualify");
a.R.View=original;
need(left.bindBattle(a.R,a.L) && right.bindBattle(b.R,b.L),"guest-led joined scope");
need(left.settle(a.R,worldScreen,a.F)=="no-confirmed-victory","no payout in fight");
collectResult(a);collectResult(b);
need(left.settle(a.R,worldScreen,a.F)=="wait-stock-return","stock must observe target death before payout");
need(left.advanceStockReturn(a.R,worldScreen,a.F)=="returned" &&
    right.advanceStockReturn(b.R,worldScreen,b.F)=="returned" &&
    a.C.Updates==1 && b.C.Updates==1 &&
    a.A.Money==900 && b.A.Money==400,"stock ticks transition locally without premature money");
need(left.advanceStockReturn(a.R,worldScreen,a.F)=="returned" && a.C.Updates==1,
    "stock return update not replayed");
local rightResult=b.F.m.Result;
b.F.m.Result="WV1;seed=8811;id=91;opponent=1932;epoch=4;digest=32;nonce=91";
need(right.settle(b.R,worldScreen,b.F)=="no-confirmed-victory","foreign victory");
b.F.m.Result=rightResult;
worldScreen.Open=true;
need(left.settle(a.R,worldScreen,a.F)=="wait-world","do not overwrite stock optional dialog");
worldScreen.Open=false;
local foreign={getType=function(){return "contract.deliver_item";}};
b.M.Active=foreign;
need(right.settle(b.R,worldScreen,b.F)=="owner-changed" && b.A.Money==400 && b.M.Active==foreign,
    "different personal contract is untouched");
b.M.Active=b.C;
b.C.AtEmployer=false;
need(right.settle(b.R,worldScreen,b.F)=="return-to-employer" &&
    b.A.Money==400 && b.C.Calls==0 && b.M.Active==b.C,
    "off-site settlement must not pay or consume the receipt");
b.C.AtEmployer=true;
need(right.settle(b.R,worldScreen,b.F)=="paid" && b.A.Money==461 && b.C.Calls==1 &&
    a.A.Money==900 && a.M.Active==a.C,"guest can settle own terms first without host assets");
need(left.settle(a.R,worldScreen,a.F)=="paid" && a.A.Money==1075 && a.C.Calls==1 &&
    b.A.Money==461 && left.receiptKey()!=right.receiptKey(),"host independent stock payout");
need(left.settle(a.R,worldScreen,a.F)=="already-paid" && right.settle(b.R,worldScreen,b.F)=="already-paid",
    "replayed receipt is blocked");

local recreated=freshPolicy(), newOwn=fixture("party_A",112,1075,175,flags);
need(recreated.configure("8811","3","party_A",objective),"recreate same saved campaign receipt");
recreated.acceptLocal(newOwn.R,true,objective);
need(recreated.observePeerAccept(newOwn.R,"party_B",voteB) &&
    recreated.bindLocalContract(newOwn.R,newOwn.World) && recreated.bindBattle(newOwn.R,newOwn.L),
    "fresh engine IDs with existing role claim");
need(recreated.receiptKey()==left.receiptKey() &&
    recreated.settle(newOwn.R,worldScreen,newOwn.F)=="already-paid" && newOwn.C.Calls==0,
    "receipt persists independent of new engine-local IDs");

local broken=freshPolicy(), fail=fixture("party_A",99,50,12);
need(broken.configure("8811","4","party_A",objective),"second offer");
broken.acceptLocal(fail.R,true,objective);
need(broken.observePeerAccept(fail.R,"party_B","SCA1;seed=8811;offer=4;role=party_B;objective="+broken.objectiveKey(objective)) &&
    broken.bindLocalContract(fail.R,fail.World) && broken.bindBattle(fail.R,fail.L),"partial callback case bind");
collectResult(fail);fail.C.State="Return"; fail.C.Fail=true;
need(broken.settle(fail.R,worldScreen,fail.F)=="needs-review" && fail.A.Money==62 && fail.C.Calls==1,
    "partially applied stock callback recorded before invocation");
fail.C.Fail=false;
need(broken.settle(fail.R,worldScreen,fail.F)=="needs-review" && fail.A.Money==62 && fail.C.Calls==1,
    "unknown partial effects never retry money");

local declined=freshPolicy(), d=fixture("party_B",33,110,22);
need(declined.configure("8811","3","party_B",objective) && declined.declineBeforeAdmission(d.R) &&
    !declined.observePeerAccept(d.R,"party_A",voteA) && declined.acceptLocal(d.R,true,objective)==null &&
    !declined.bindLocalContract(d.R,d.World) && d.A.Money==110 && d.M.Active==d.C,
    "decline does not touch personal contract");
print("BB_COOP_SHARED_BANDIT_POLICY_PASS\n");
