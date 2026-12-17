dofile("src/scripts/coop_shared_bandit_bootstrap_qa.nut");
function must(x){if (!x) throw "bootstrap assertion";}
local q=clone coop_shared_bandit_bootstrap_qa; q.m=clone q.m;
local c={m={ActiveScreen={ID="Overview",Options=[0]},Payment={
    function getInAdvance(){return 31;}
}}, Shape="same"};
local rival={Shape="other"};
local mgr={Offers=[rival,c],m={LastShown=c}, Active=null,
    function getOpenContracts(){return this.Offers;},
    function getActiveContract(){return this.Active;},
    function getContractsDone(){return 0;},
    function processInput(i){must(i==0); this.Active=c;}
};
q.describe=function(s){return s.Shape;};
q.available=function(){return true;};
local event={function isAnimating(){return false;},function isVisible(){return true;},
    function onButtonPressed(i){throw "must not use ordinary accept";},
    function convertEventToUIData(_c){return {};}
};
local root={Ingress=[], Ack="0", Publications=0,
    function coopNativeLocalPartyId(){return "party_A";},
    function coopNativeTakeApplicationQA(ch){return this.Ingress.len()==0?"UNAVAILABLE":this.Ingress.remove(0);},
    function coopNativePublishApplicationQA(str){++this.Publications; return "QUEUED:7";},
    function coopNativeApplicationAckedQA(ch){return this.Ack;}
};
q.m.World={Contracts=mgr,Assets={Money=100,function getMoney(){return this.Money;}}};
q.m.Policy={function objectiveKey(x){return x;}};
must(q.findOffer("same")==c && q.findOffer("missing")==null);
mgr.Offers.push({Shape="same"});
must(q.findOffer("same")==null);
mgr.Offers.pop();
q.m.State={m={WorldTownScreen={}},function getEventScreen(){return event;}};
q.m.Root=root; q.m.P={Key="same"}; q.m.Contract=c;
q.m.Adapter={m={LocalChoice=null}};
q.m.Overlay={m={Binding=null},function decorate(s,d,ev,o,l){this.m.Binding={Id=234};return {};},
    function dispatch(s,i,stock,manager){
        must(i==234);
        manager.call(mgr,0);
        q.m.Adapter.m.LocalChoice="local-choice";
        q.m.World.Assets.Money+=31;
    }
};
q.m.Provider={Status="WAIT_PEER_BOUND", function document(role,stage){return role+stage;},
    function decimalAtLeast(v,w){return v=="7";},function tick(){return this.Status;},
    function abort(){}
};
q.m.Wire={function positive(x,n){return x=="7";},function signature(p){return ";objective="+p.Key;}};
q.logInfo <- function(x){};
q.m.Stage="OVERVIEW";
must(q.tick()=="OVERVIEW" && mgr.Active==null && root.Publications==1);
root.Ack="7";
root.Ingress.push("CAB1;preflight=1;role=party_B;objective=other");
must(q.tick()=="OVERVIEW" && mgr.Active==null);
root.Ingress.push(q.prepText("party_B"));
must(q.tick()=="BARRIER" && mgr.Active==c && q.m.World.Assets.Money==131);
must(q.tick()=="BARRIER");
q.m.Provider.Status="ADMIT_READY";
must(q.tick()=="READY");
print("BB_COOP_SHARED_BANDIT_BOOTSTRAP_DRY_PASS\n");
