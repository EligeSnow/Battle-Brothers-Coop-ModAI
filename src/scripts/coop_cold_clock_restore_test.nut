dofile("src/scripts/coop_cold_clock_restore.nut");
local module=coop_cold_clock_restore;
function build(){local f=clone module;f.m=clone f.m;return f;}
local role="party_A", seed="20261206", phase="WORLD", link="LIVE", pause="RUNNING", value=0, calls=[];
local root={coopNativeLocalPartyId=@()role,coopNativeSessionSeed=@()seed,
    coopNativeWorldPhase=@()phase,coopNativePeerLink=@()link,coopNativeWorldPauseState=@()pause,
    coopNativeWorldSnapshot=@() "W1;seq=2;seed="+seed+";A=12,-4;B=10,-4;tick="+value,
    coopNativeWorldController=function(s){calls.push(s);return "ACK";}};
local frontier="F1;seed=20261206;seq=31;tick=73;roster=3;command=84;host=1,2,3,4";
local a=build();
if(!a.start(root,frontier) || a.pump()!="WAIT" || calls[0]!="advance:24" ||
    a.pump()!="WAIT" || calls.len()!=1) throw "wait for acknowledged native observation";
value=24; pause="PAUSED";
if(a.pump()!="WAIT" || calls.len()!=1) throw "do not unpause the game";
pause="RUNNING";
if(a.pump()!="WAIT" || calls[1]!="advance:24") throw "second bounded chunk";
value=48;
if(a.pump()!="WAIT" || calls[2]!="advance:24") throw "third bounded chunk";
value=72;
if(a.pump()!="WAIT" || calls[3]!="advance:1") throw "exact remainder";
value=73;
if(a.pump()!="READY" || a.pump()!="READY" || calls.len()!=4) throw "both finish on exact hour";
role="party_B"; value=24;
local b=build();
if(!b.start(root,frontier) || b.pump()!="WAIT" || calls.len()!=4) throw "guest never owns clock";
value=73;
if(b.pump()!="READY" || calls.len()!=4) throw "guest observes only";
role="party_A";value=0;
local bad=build();
if(!bad.start(root,frontier) || bad.pump()!="WAIT") throw "eligible host";
value=25;
if(bad.pump()!="REFUSED" || calls.len()!=5) throw "unexpected external increment not consumed";
if(build().start(root,"F1;seed=20261206;seq=1;tick=073;roster=3;command=84;host=1,2,3,4"))
    throw "noncanonical frontier refused";
print("BB_COOP_COLD_CLOCK_RESTORE=PASS\n");