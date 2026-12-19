foreach(p in ["coop_encounter_snapshot","coop_world_sync","coop_neutral_guest_withdrawal"])
    dofile("src/scripts/"+p+".nut");
local captures=0, applies=0;
coop_retreat_world_settlement <- {
    function capture(rows,retreated,role,battle)
    {
        ++captures;
        return retreated.Complete && role=="party_B"?{Proof="RETREAT_SETTLEMENT1;battle="+battle+";company=party_B;stub",Rows=[{},{},{}]}:null;
    },
    function applyOwn(p,proof,role,battle,roster)
    {
        if(p.Proof!=proof || role!="party_B" || battle!="2" || roster==null)return null;
        ++applies;return {Count=3};
    }
};
function new(p){local o=clone getroottable()[p.slice(8)];if("m" in o)o.m=clone o.m;return o;}
function need(v,m){if(!v)throw m;}
local active="E1;seq=10;A=2,19707,1,0,B;B=2,19707,0,0,B";
local split="E1;seq=11;A=2,19707,1,0,A;B=0,0,0,0,A";
local ended="E1;seq=12;A=0,0,0,0,A;B=0,0,0,0,A";
local rt={Role="party_A",View=active,Calls=0,function coopNativeLocalPartyId(){return this.Role;},
    function coopNativeSessionSeed(){return "23";},function coopNativePeerLink(){return "LIVE";},
    function coopNativeEncounterSnapshot(){return this.View;},
    function coopNativeWithdrawVerifiedGuestCompany(id){if(id!="2" || this.Role!="party_A")return "REJECT";++this.Calls;return "ACK";}};
local tactical={Entities={function isCombatFinished(){return false;}},
    Retreated={Complete=false},function getRetreatRoster(){return this.Retreated;}};
local rows=[{Company="party_A",Actor={function isAlive(){return true;},function isPlacedOnMap(){return true;}}}];
local a=new("scripts/coop_neutral_guest_withdrawal");
need(!a.prepare(rt,"2","19707",rows,tactical),"incomplete guest roster not a company exit");
tactical.Retreated.Complete=true;
need(a.prepare(rt,"2","19707",rows,tactical) && !a.commitHost(rt),"no host state change before peer witness");
local proof=a.m.Ticket.Report.Proof;
need(!a.matchPeer(rt,"party_A",proof) && !a.matchPeer(rt,"party_B",proof+";extra=1"),"wrong role or result rejected");
need(a.matchPeer(rt,"party_B",proof) && a.commitHost(rt) && !a.commitHost(rt) && rt.Calls==1,"one matched withdrawal");
local b=new("scripts/coop_neutral_guest_withdrawal");rt.Role="party_B";
need(b.prepare(rt,"2","19707",rows,tactical) && b.matchPeer(rt,"party_A",proof),"guest compares host evidence");
need(b.applyGuest(rt,{})==null,"cannot apply before authoritative split");
rt.View=ended;
need(b.applyGuest(rt,{})==null,"common victory or total exit is not this split");
rt.View=split;
need(b.splitVerified(rt) && b.applyGuest(rt,{}).Count==3 && b.applyGuest(rt,{})==null && applies==1,"only guest restores own company once");
rt.Role="party_A";
need(a.splitVerified(rt) && a.applyGuest(rt,{})==null,"same host encounter stays with host authority");
local bus={Doc=null,Ack="0",Receipt=null};
local host=clone rt, guest=clone rt;
host.Role="party_A";host.View=active;host.Calls=0;guest.Role="party_B";guest.View=active;
host.coopNativePublishNpcEntityStream<-function(w){bus.Doc=w;return "QUEUED:14";};
host.coopNativeNpcEntityStreamAckedRevision<-function(){return bus.Ack;};
host.coopNativeTakeGuestTactical<-function(){if(bus.Receipt==null)return "UNAVAILABLE";return bus.Receipt;};
guest.coopNativeNextNpcEntityStream<-function(){if(bus.Doc==null)return "UNAVAILABLE";bus.Ack="14";return bus.Doc;};
guest.coopNativePublishGuestTactical<-function(w){bus.Receipt=w;return "QUEUED";};
a=new("scripts/coop_neutral_guest_withdrawal");b=new("scripts/coop_neutral_guest_withdrawal");
need(a.prepare(host,"2","19707",rows,tactical,"4") && b.prepare(guest,"2","19707",rows,tactical,"4"),"both engines prepare same boundary epoch");
need(!a.exchange(host) && !a.exchange(host) && host.Calls==0,"delivery not a peer result");
need(!b.exchange(guest) && bus.Receipt=="TA1;seed=23;battle=2;epoch=4;company=party_B;slot=1;nonce=16383;kind=result-receipt;result=3;survivors=3",
    "guest acknowledges exactly the matching native witness");
need(!a.exchange(host) && host.Calls==1,"native request once while waiting for fresh E1");
host.View=split;guest.View=split;
need(a.exchange(host) && b.exchange(guest) && b.m.ReturnRevision=="11","guest pins the exact split before unloading tactical");
need(b.nextRevision("99")=="100" && b.nextRevision("18446744073709551615")==null,"successor without 32-bit conversion or wrap");
guest.View="E1;seq=12;A=0,0,0,0,A;B=4,19708,1,0,B";
need(b.applyGuest(guest,{})==null,"new guest fight cannot restore old company");
guest.View="E1;seq=13;A=0,0,0,0,A;B=0,0,0,0,A";
need(b.applyGuest(guest,{})==null,"skip over even one revision cannot restore old company");
guest.View=ended;
need(b.applyGuest(guest,{}).Count==3 && b.applyGuest(guest,{})==null && applies==2,
    "host closes next revision before world callback; restore covered guest exactly once");
print("BB_COOP_NEUTRAL_GUEST_WITHDRAWAL_EXCHANGE=PASS\n");
print("BB_COOP_NEUTRAL_GUEST_WITHDRAWAL_SCOPE=PASS\n");