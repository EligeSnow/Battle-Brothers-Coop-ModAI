dofile("src/scripts/coop_contract_live_transport.nut");
local module=coop_contract_live_transport;
function need(c,m){if(!c)throw m;}
function fixture(role)
{
    local m=clone module;m.m=clone m.m;
    local r={coopNativeLocalPartyId=@()role,coopNativeSessionSeed=@() "1000",
        coopNativeWorldPhase=@() "WORLD",coopNativePeerLink=@() "LIVE",coopNativeEncounterSnapshot=@() "stub"};
    local mux={Last=null,Up=true,Ack="0",Out="1",Input="UNAVAILABLE",Channel=null,
        ready=function(){return this.Up;},
        publish=function(ch,d){this.Channel=ch;this.Last=d;return this.Out;},
        take=function(c){local v=this.Input;this.Input="UNAVAILABLE";return v;},
        acked=function(c){return this.Ack;}};
    need(m.setup(r,mux),"setup");return {T=m,R=r,M=mux};
}
local h=fixture("party_A"),g=fixture("party_B");
local a=h.T.activationEndpoint(h.R);
need(a!=null && a.coopNativeArmApplicationLaneQA("BB-COOP-APPLICATION-LANE-QA-1")=="READY","provider-compatible endpoint");
local stamp=h.T.freshOffer();need(stamp.Offer=="1" && stamp.Nonce=="1","offer stamp");
need(h.T.publishOffer("NPSB1;rev=0;SHARED_BANDITS_OFFER1;seed=1000") && h.M.Channel=="invitation","control route");
need(h.T.freshOffer()==null,"in-flight offer prevents fresh stamp");
h.M.Ack="1";h.M.Out="2";
need(a.coopNativePublishApplicationQA("c|CAB1;ready=1")=="QUEUED:2" && h.M.Channel=="activation","provider route");
need(!h.T.retireAttempt({Revision="1"}),"do not retire before transport ack");
h.M.Ack="2";h.M.Input="CAB1;old";
need(!h.T.retireAttempt({Revision="1"}) && h.T.retireAttempt({Revision="1"}),"drain and record existing attempt");
need(!h.T.retireAttempt({Revision="1"}) && h.T.freshOffer().Revision=="2","stable generation");
local received={Seed="1000",Revision="2",Offer="2",Nonce="2"};
need(g.T.rememberInvitation(received) && !g.T.rememberInvitation(received),"replay rejected");
received.Revision="1";received.Offer="1";received.Nonce="1";
need(!g.T.rememberInvitation(received) && g.T.freshOffer()==null,"stale/reversed invitation rejected");
print("BB_COOP_CONTRACT_LIVE_TRANSPORT=PASS\n");
