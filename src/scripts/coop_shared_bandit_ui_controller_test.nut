dofile("src/scripts/coop_shared_bandit_application_provider_test.nut");
dofile("src/scripts/coop_shared_bandit_event_overlay.nut");
dofile("src/scripts/coop_shared_bandit_ui_controller.nut");
local origFactory=getroottable()["new"];
getroottable()["new"]=function(path){
    if (path=="scripts/coop_shared_bandit_contract") return clone coop_shared_bandit_contract;
    if (path=="scripts/coop_shared_bandit_acceptance") return clone coop_shared_bandit_acceptance;
    if (path=="scripts/coop_shared_bandit_event_overlay") return clone coop_shared_bandit_event_overlay;
    if (path=="scripts/coop_shared_bandit_application_provider") return clone coop_shared_bandit_application_provider;
    return origFactory(path);
};
local objective={Type="contract.drive_away_bandits",Kind="R",HX=123,HY=-4,TX=91,TY=-16};
local different=clone objective; different.TX=92;
local network={Offer=null,Recall=false};
function fixture(role)
{
    local native=side(role,"59").Root;
    local offer={Objective=objective,m={ActiveScreen={ID="Overview"}}};
    local mismatch={Objective=different,m={ActiveScreen={ID="Overview"}}};
    local contracts={Active=null,m={LastShown=offer,IsEventVisible=true},Offers=[offer,mismatch],
        function getOpenContracts(){return this.Offers;},
        function getActiveContract(){return this.Active;}
    };
    local world={Contracts=contracts};
    local ctl=clone coop_shared_bandit_ui_controller; ctl.m=clone ctl.m;
    ctl.objective=function(p,c){return c==null?null:c.Objective;};
    local io={function activationEndpoint(rt){return rt;},
        function publishOffer(doc){network.Offer=doc; return true;},
        function takeOffer(){local d=network.Offer; network.Offer=null; return d;},
        function rememberInvitation(d){if(network.Recall)return false; network.Recall=true; return true;},
        function retireAttempt(d){return true;},
        function freshOffer(){return {Offer="7",Revision="113",Nonce="59"};}
    };
    need(ctl.attach(native,world,io,true),"controller setup");
    local screen={m={IsContract=true},function isVisible(){return true;},function isAnimating(){return false;}};
    return {Ctl=ctl,Root=native,Offer=offer,Mismatch=mismatch,C=contracts,Screen=screen};
}
local h=fixture("party_A"), g=fixture("party_B");
need(!g.Ctl.inviteFromUI(g.Screen,g.Offer),"no guest pseudo-host invite");
need(h.Ctl.inviteFromUI(h.Screen,h.Offer),"host proposes native offer");
need(!h.Ctl.mayAdmit(objective) && !h.Ctl.m.Policy.m.LocalAccepted &&
    h.Ctl.tick()=="CHOOSE","advertising must not accept native quest");
local old=network.Offer;
need(g.Ctl.tick()=="CHOOSE" && !g.Ctl.m.Policy.m.LocalAccepted,"incoming invite does not accept");
g.C.m.LastShown=g.Mismatch;
need(!g.Ctl.selectGuestOfferFromUI(g.Screen,g.Mismatch),"reject different stock objective");
g.C.m.LastShown=g.Offer;
need(g.Ctl.selectGuestOfferFromUI(g.Screen,g.Offer),"select exact local offer");
need(g.Ctl.buttonFromUI(g.Screen,0,function(i){g.C.Active=g.Offer; return 42;},null)==42 &&
    g.Ctl.m.Stage=="CLOSED" && g.C.Active==g.Offer && !g.Ctl.m.Policy.m.LocalAccepted,
    "personal stock accept never becomes shared");
g.Ctl.tick();
need(g.Ctl.reset(),"retire terminal attempt");
network.Offer=old;
need(g.Ctl.tick()=="IDLE","do not redisplay retired invite");
print("BB_COOP_SHARED_BANDIT_UI_CONTROLLER_PASS\n");
