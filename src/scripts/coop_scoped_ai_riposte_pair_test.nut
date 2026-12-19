dofile("src/scripts/coop_scoped_ai_authority.nut");
dofile("src/scripts/coop_scoped_ai_authority_channel.nut");
dofile("src/scripts/coop_scoped_ai_dagger_replay.nut");
dofile("src/scripts/coop_scoped_ai_dagger_pilot.nut");
function must(v,x){if(!v)throw x;}
function make(script){
    local p=null;
    if(script=="scripts/coop_scoped_ai_authority")p=coop_scoped_ai_authority;
    if(script=="scripts/coop_scoped_ai_authority_channel")p=coop_scoped_ai_authority_channel;
    if(script=="scripts/coop_scoped_ai_dagger_replay")p=coop_scoped_ai_dagger_replay;
    if(script=="scripts/coop_scoped_ai_dagger_pilot")p=coop_scoped_ai_dagger_pilot;
    if(p==null)throw script;
    local o=clone p;
    if("m" in o)o.m=clone o.m;
    o.new<-make;
    o.logInfo<-@(msg) null;
    return o;
}
local b={Packet="UNAVAILABLE",Msg="UNAVAILABLE",Rev=0,Seen=false};
function peer(role){
    local w={Role=role,Timer=null,Math={Draws=0,function rand(a,b){this.Draws++;return this.Draws==1?b:a;}},
      function coopNativePublishNpcEntityStream(x){if(b.Packet!="UNAVAILABLE")return "BUSY";b.Packet=x;++b.Rev;b.Seen=false;return "QUEUED:"+b.Rev;},
      function coopNativeNpcEntityStreamAckedRevision(){return b.Seen?b.Rev.tostring():"0";},
      function coopNativeTakeGuestTactical(){local x=b.Msg;b.Msg="UNAVAILABLE";return x;},
      function coopNativeNextNpcEntityStream(){local x=b.Packet;
        if(x!="UNAVAILABLE"){b.Packet="UNAVAILABLE";b.Seen=true;}
        return x;
      },
      function coopNativePublishGuestTactical(x){b.Msg=x;return "QUEUED";}
    };
    local c={Role=role,EnemySlot=1,Epoch="17",Battle="19",Rows=[],Enemy=null};
    local decisions={Count=0}, counters={Count=0};
    local makeActor=function(myId,x,y,riposting){
      local a={HP=200,AP=9,Fat=0,Tile=null,
        function isAlive(){return this.HP>0;},function isPlacedOnMap(){return true;},function getTile(){return this.Tile;},
        function getID(){return myId;},function getActionPoints(){return this.AP;},function getFatigue(){return this.Fat;},
        function getHitpoints(){return this.HP;},function getArmor(k){return 20;},function getMoraleState(){return 3;},
        function getSkills(){return this.Skills;},function getAIAgent(){return this.AI;},
        function getCurrentProperties(){return {IsRiposting=riposting};},
        function isAlliedWith(other){return false;},
        function onRiposte(info){++counters.Count;info.Skill.useForFree(info.TargetTile);}
      };
      a.Tile={SquareCoords={X=x,Y=y},IsOccupiedByActor=true,function getEntity(){return a;},function getDistanceTo(t){return 1;}};
      a.Skills<-{m={Skills=[],Counter=null},
        function getSkillByID(id){foreach(s in this.m.Skills)if(s.getID()==id)return s;return null;},
        function getAttackOfOpportunity(){return this.m.Counter;}
      };
      a.AI<-{Done=false,function isFinished(){return this.Done;}};
      return a;
    };
    local enemy=makeActor(role=="party_A"?7:107,4,5,false), target=makeActor(role=="party_A"?9:109,4,4,true);
    local retaliation={function getID(){return "actives.slash";},
      function useForFree(tile){
        if(w.Math.rand(1,100)>65)return false;
        tile.getEntity().HP-=w.Math.rand(8,12);return true;
      }};
    target.Skills.m.Counter=retaliation;
    local mkSkill=function(id){
      return {function getID(){return id;},function isUsable(){return true;},
          function isAffordable(){return enemy.AP>=4;},function isIgnoringRiposte(){return false;},
          function use(tile,free=false){
            enemy.AP-=4;enemy.Fat+=7;
            if(w.Math.rand(1,100)>65){
                local cb=target.onRiposte.bindenv(target);
                local info={User=target,Skill=retaliation,TargetTile=enemy.Tile};
                w.Timer=@() cb(info);
                return false;
            }
            tile.getEntity().HP-=w.Math.rand(8,12);return true;
          }};
    };
    enemy.Skills.m.Skills.push(mkSkill("actives.stab"));
    enemy.Skills.m.Skills.push(mkSkill("actives.puncture"));
    c.Enemy=enemy;c.Rows=[{Company="party_B",Slot=3,Actor=target}];
    local p=make("scripts/coop_scoped_ai_dagger_pilot");
    must(p.setup(c,"77",{BodyPart={Head=0,Body=1}}),"configure "+role);
    local run=function(){if(enemy.AI.Done)return;++decisions.Count;enemy.Skills.m.Skills[0].use(target.Tile);enemy.AI.Done=true;};
    return {Root=w,Pilot=p,Enemy=enemy,Target=target,Run=run,Count=decisions,Counters=counters};
}
local a=peer("party_A"),g=peer("party_B");
local aDone=false,gDone=false, waitSeen=false;
for(local i=0;i<60 && (!aDone||!gDone);++i){
  if(i>=2 && a.Root.Timer!=null){local f=a.Root.Timer;a.Root.Timer=null;f();}
  if(i>=13 && g.Root.Timer!=null){local f=g.Root.Timer;g.Root.Timer=null;f();}
  if(!aDone)aDone=a.Pilot.tick(a.Root,a.Run);
  if(!gDone)gDone=g.Pilot.tick(g.Root,g.Run);
  if(g.Pilot.m.Chan.m.Projection!=null && g.Pilot.m.Counter!=null && g.Pilot.m.Counter.Info==null)
    waitSeen=true;
}
must(aDone&&gDone&&waitSeen,"release waits for the scheduled guest callback");
must(a.Count.Count>=1&&g.Count.Count==0&&g.Root.Math.Draws==0,"only host decisions and draws");
must(a.Counters.Count==1&&g.Counters.Count==1&&a.Enemy.HP==192&&g.Enemy.HP==192,"mirrored delayed counter applied exactly once");
must(a.Target.HP==200&&g.Target.HP==200&&a.Pilot.m.CounterCount==1&&g.Pilot.m.CounterCount==1,"miss and counter are distinct events");
print("BB_COOP_HOST_AI_RIPOSTE_PAIRED_MODEL=PASS\n");
