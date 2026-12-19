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
    local w={Role=role,Math={Draws=0,function rand(a,b){this.Draws++;return this.Draws==1?b:a;}},
      function coopNativePublishNpcEntityStream(x){if(b.Packet!="UNAVAILABLE")return "BUSY";b.Packet=x;++b.Rev;b.Seen=false;return "QUEUED:"+b.Rev;},
      function coopNativeNpcEntityStreamAckedRevision(){return b.Seen?b.Rev.tostring():"0";},
      function coopNativeTakeGuestTactical(){local x=b.Msg;b.Msg="UNAVAILABLE";return x;},
      function coopNativeNextNpcEntityStream(){local x=b.Packet; if(x!="UNAVAILABLE"){b.Packet="UNAVAILABLE";b.Seen=true;}
        return x;},
      function coopNativePublishGuestTactical(x){b.Msg=x;return "QUEUED";}
    };
    local c={Role=role,EnemySlot=1,Epoch="17",Battle="19",Rows=[],Enemy=null};
    local ammoCounter={Decisions=0};
    local makeActor=function(myId,x,y){
      local a={HP=200,AP=9,Fat=0,Tile=null,
        function isAlive(){return this.HP>0;},function isPlacedOnMap(){return true;},function getTile(){return this.Tile;},
        function getID(){return myId;},function getActionPoints(){return this.AP;},function getFatigue(){return this.Fat;},
        function getHitpoints(){return this.HP;},function getArmor(k){return 20;},function getMoraleState(){return 3;},
        function getSkills(){return this.Skills;},function getAIAgent(){return this.AI;},
        function getCurrentProperties(){return {IsRiposting=false};}
      };
      a.Tile={SquareCoords={X=x,Y=y},IsOccupiedByActor=true,function getEntity(){return a;}};
      a.Skills<-{m={Skills=[]},function getSkillByID(id){foreach(s in this.m.Skills)if(s.getID()==id)return s;return null;}};
      a.AI<-{Done=false,function isFinished(){return this.Done;}};
      return a;
    };
    local enemy=makeActor(role=="party_A"?7:107,4,5), target=makeActor(role=="party_A"?9:109,4,4);
    local mkSkill=function(id){
      return {function getID(){return id;},function isUsable(){return true;},
          function isAffordable(){return enemy.AP>=4;},
          function use(tile,free=false){
            enemy.AP-=4;enemy.Fat+=7;if(w.Math.rand(1,100)>65)return false;
            tile.getEntity().HP-=w.Math.rand(8,12);return true;
          }};
    };
    // Two distinct native instances, proving the hook never aliases their identities.
    enemy.Skills.m.Skills.push(mkSkill("actives.stab"));
    enemy.Skills.m.Skills.push(mkSkill("actives.puncture"));
    c.Enemy=enemy;c.Rows=[{Company="party_B",Slot=3,Actor=target}];
    local p=make("scripts/coop_scoped_ai_dagger_pilot");
    must(p.setup(c,"77",{BodyPart={Head=0,Body=1}}),"configure "+role);
    local run=function(){
      ++ammoCounter.Decisions;
      enemy.Skills.m.Skills[0].use(target.Tile);
      enemy.Skills.m.Skills[1].use(target.Tile);
      enemy.AI.Done=true;
    };
    return {Root=w,Pilot=p,Enemy=enemy,Target=target,Run=run,Count=ammoCounter};
}
local a=peer("party_A"),g=peer("party_B");
local aDone=false,gDone=false;
for(local i=0;i<30 && (!aDone||!gDone);++i){
  if(!aDone)aDone=a.Pilot.tick(a.Root,a.Run);
  if(!gDone)gDone=g.Pilot.tick(g.Root,g.Run);
}
must(aDone&&gDone,"paired explicit release");
must(a.Count.Decisions==1&&g.Count.Decisions==0&&g.Root.Math.Draws==0,"only host decisions and draws");
must(a.Target.HP==192&&g.Target.HP==192&&a.Enemy.AP==1&&g.Enemy.AP==1,"native miss and hit produce identical final state");
must(a.Pilot.m.Count==2&&g.Pilot.m.Count==2,"two recorded actions");
print("BB_COOP_HOST_AI_DAGGER_PILOT_PAIRED_MODEL=PASS\n");
