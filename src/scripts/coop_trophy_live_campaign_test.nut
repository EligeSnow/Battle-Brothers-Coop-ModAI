dofile("src/scripts/coop_trophy_live_campaign.nut");
local b=coop_trophy_live_campaign,root={coopNativeLocalPartyId=@() "party_B",
    coopNativeSessionSeed=@() "100",CoopLiveApplicationMux={ready=@() true}};
local flags={},world={Statistics={getFlags=@()flags}}, reads=0,mode="WAIT",journal=null;
local mockRt={m={Commands={},Codec={},Life={m={Active=null}}},
    start=function(r,t,s,x,j){journal=j;return j.verifiedStock();},
    tick=@()mode, stockExit=@()true};
local mockReceipt={configure=@(w,c,f,g)true,
    readFlagPrior=function(a,s,m,r){++reads;return false;}};
local stock={},deposit={m={State="READY",Runtime=mockRt},
    prime=@(r,s,rt,k,f) rt==mockRt && k==stock && f==flags};
local tactical={World=world,Stash=stock,new=function(path){
    if(path=="scripts/coop_item_trophy_receipt") return mockReceipt;
    if(path=="scripts/coop_trophy_live_runtime") return mockRt;
    if(path=="scripts/coop_trophy_live_deposit") return deposit;
    throw "unexpected class";
}};
local state={Role="party_B",Encounter="88",LocationResult={},
    NativeLocationLoot={m={ItemsWritten=false}},Flow={m={Closed=true,Result="example"}}};
local verified=false, count=0;
local gate=@(seed,role,f) f==flags && verified && seed=="100" && role=="party_B";
local reader=function(x,q){++count;return null;};
if(b.start(root,tactical,state,gate,reader)) throw "unverified save";
verified=true;
if(!b.start(root,tactical,state,gate,reader) || journal.readPrior("100:88","party_B")!=false || reads!=1 ||
    journal.readPrior("100:89","party_B")!=null || b.tick(root,tactical,state)!="WAIT" ||
    journal.readCommitted({})!=null || count!=0) throw "verified board entry";
mode="SHARED";
if(b.tick(root,tactical,state)!="READY" || state.CoopTrophyDeposit!=deposit ||
    b.tick(root,tactical,state)!="READY" || b.tick(root,tactical,clone state)!="FROZEN")
    throw "one world handoff to the verified state";
print("BB_COOP_TROPHY_CAMPAIGN_DRIVER_SCOPE=PASS\n");