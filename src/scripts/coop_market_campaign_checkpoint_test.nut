local root=this; dofile("src/scripts/coop_market_live_wire.nut");
dofile("src/scripts/coop_market_campaign_checkpoint.nut");
local h=coop_market_campaign_checkpoint,wire=coop_market_live_wire,
    stamp="F1;seed=20261206;seq=18;tick=2;roster=3;command=12;host=1,2,3,4";
this.coopNativeSessionSeed <- @() "20261206";
this.coopNativeLocalPartyId <- @() "party_B";
this.coopNativePeerLink <- @() "LIVE";
this.coopNativeWorldPhase <- @() "WORLD";
this.coopNativeWorldSnapshot <- @() "W1;n=18";
this.coopNativeCheckpointTransportStamp <- @() stamp;
this.CoopPreviewResumed <- true;
h.new <- @(_) wire;
local values={BBCoopScopedCheckpointFrontier=stamp,BBCoopMarketCheckpoint1="MCK1;20261206;party_B;18"};
local flags={has=@(k) k in values,get=@(k) values[k]},world={Statistics={getFlags=@()flags}};
local state={Allowed=true,Frontier=stamp,World="W1;n=18"}, n=0;
local runtime={m={Wire=wire},recordCheckpoint=function(i,g){
    if(i!=18 || !g("20261206","party_B",i,flags) || g("20261206","party_A",i,flags))
        throw "wrong write scope";
    ++n;return true;
}};
if(!h.record(root,world,runtime,state,"18") || n!=1) throw "paired record";
if(h.record(root,world,runtime,state,"17") || n!=1) throw "sequence too old";
state.Allowed=false;
if(h.record(root,world,runtime,state,"18") || n!=1) throw "not approved";
local spec=h.resumeSpec(root,world,stamp);
if(spec==null || spec.Flags!=flags || spec.Seq!=18 || !spec.Verified()) throw "cold spec";
values.BBCoopMarketCheckpoint1="MCK1;20261206;party_A;18";
if(h.resumeSpec(root,world,stamp)!=null) throw "wrong role resumed";
root.CoopPreviewResumed=false;
if(spec.Verified() || h.resumeSpec(root,world,stamp)!=null) throw "unverified save";
print("BB_COOP_MARKET_CAMPAIGN_CHECKPOINT_SCOPE=PASS\n");