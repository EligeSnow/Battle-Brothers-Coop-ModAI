// Bound synchronous native dagger call. Only the host chooses it and draws RNG.
// Do not use this adapter for projectiles, movement or deferred skill effects.
this.coop_scoped_ai_dagger_replay <- {
  function split(s, delim)
  {
    local out=[], first=0, i=s.find(delim);
    while(i!=null){out.push(s.slice(first,i));first=i+delim.len();i=s.find(delim,first);}
    out.push(s.slice(first));
    return out;
  },

  function number(s)
  {
    if(typeof s!="string"||s.len()<1||s.len()>11)return null;
    local start=s[0]==45?1:0;
    if(start==s.len())return null;
    for(local i=start;i<s.len();++i)if(s[i]<48||s[i]>57)return null;
    local n=s.tointeger();
    return n.tostring()==s?n:null;
  },

  // Only the explicit 173-actor QA bench opts in. The outer wire bound
  // and exact replay shape stay unchanged; ordinary combat keeps 256.
  LargeFixtureTape=false, JournalSynchronousTape=false,
  function tapeLimit(){return this.LargeFixtureTape||this.JournalSynchronousTape?512:256;},

  ExtraSync=false, CleaveSync=false, BashSync=false,
  RangedSync=false, AimedSync=false, NomadSlingSync=false, EnemyUtilitySync=false, PlayerUtilitySync=false, EnemyHeavySync=false, EnemyRingSync=false, EnemySplitAxeSync=false, EnemyShatterSync=false, EnemyCascadeSync=false,EnemyPassiveSkill=null,
  function rangedSkills(){
    local ids=["actives.quick_shot","actives.throw_axe","actives.throw_javelin","actives.throw_balls"];
    if(this.AimedSync)ids.push("actives.aimed_shot");
    if(this.NomadSlingSync)ids.push("actives.sling_stone");
    return ids;
  },
  function extraSkills()
  {
    // Stock single-target actions whose onUse calls attackEntity synchronously.
    return ["actives.slash","actives.chop","actives.thrust",
      "actives.hammer","actives.crush_armor","actives.impale","actives.strike","actives.prong",
      "actives.flail","actives.lash","actives.batter","actives.demolish_armor","actives.crumble","actives.deathblow"];
  },
  function skill(id)
  {
    return id=="actives.stab"||id=="actives.puncture"||
            (this.ExtraSync&&this.extraSkills().find(id)!=null)||(this.CleaveSync&&id=="actives.cleave")||
            (this.BashSync&&id=="actives.bash")||
            (this.RangedSync&&this.rangedSkills().find(id)!=null)||
      (this.EnemyUtilitySync&&id=="actives.disarm")||(this.PlayerUtilitySync&&(id=="actives.repel"||id=="actives.disarm"))||
      (this.EnemyHeavySync&&(id=="actives.overhead_strike"||id=="actives.pound"))||(this.EnemyRingSync&&id=="actives.round_swing")||(this.EnemySplitAxeSync&&id=="actives.split_axe")||(this.EnemyShatterSync&&id=="actives.shatter")||(this.EnemyCascadeSync&&id=="actives.cascade")||(this.EnemyPassiveSkill!=null&&id==this.EnemyPassiveSkill);
  },

  function enc(rows)
  {
    local s="";
    foreach(row in rows)
    {
      if(s.len()>0)s+="|";
      if(row.len()==1)s+=row[0].tostring();
      else s+=row[0]+":"+row[1]+":"+row[2];
    }
    return s.len()==0?"none":s;
  },

  function dec(s)
  {
    if(s=="none")return [];
    local list=this.split(s,"|"), out=[];
    if(list.len()>this.tapeLimit())return null;
    foreach(rec in list)
    {
      local f=this.split(rec,":");
      if(f.len()!=1&&f.len()!=3)return null;
      local row=[];
      foreach(v in f){local n=this.number(v);if(n==null)return null;row.push(n);}
      if(row.len()==3 && (row[0]>row[1]||row[2]<row[0]||row[2]>row[1]))return null;
      out.push(row);
    }
    return out;
  },

  // Restore Math.rand even on mismatch or native error. Host keeps stock values;
  // guest never draws its own RNG while replaying the scoped skill call.
  function isLocalVoice(frame,n,lo,hi=null)
  {
    // Stock Berserker Rage picks its sound clip, volume and pitch locally.
    // These are the only rand calls in this exact addRage callback; the
    // stack increment and every damage/effect call stay in the shared witness.
    if(n==2&&frame!=null&&frame.func=="addRage"&&
       (frame.src=="scripts/skills/effects/berserker_rage_effect.nut"||
        frame.src=="scripts\\skills\\effects\\berserker_rage_effect.nut")&&
       ((lo==75&&hi==100)||(lo==0&&hi!=null&&hi>=0&&hi<=20)))return true;
    return n==2&&lo==0&&frame!=null&&frame.func=="playSound"&&
      (frame.src=="scripts/entity/tactical/human.nut"||frame.src=="scripts\\entity\\tactical\\human.nut");
  },

  function run(math, invoke, input=null, trace=null, localVoice=false)
  {
    if(math==null||!("rand" in math)||typeof invoke!="function")throw "dagger-rng-no-native";
    local raw=math.rand, tape=[], i=0, codec=this, overflowSite=null, limit=this.tapeLimit();
    if(input!=null&&(typeof input!="array"||input.len()>limit))throw "dagger-rng-tape-bound";
    local wrapped=function(...){
      local n=vargv.len();
      if(n!=0 && n!=2)throw "dagger-rng-arity";
      // Native actor.setDirty uses this no-argument call only to refresh a UI
      // content ID. It is not a combat roll; it remains local on each peer.
      if(n==0 && "getstackinfos" in getroottable())
      {
        local frame=getstackinfos(2);
        if(frame!=null && frame.func=="setDirty" &&
          (frame.src=="scripts/entity/tactical/actor.nut" ||
           frame.src=="scripts\\entity\\tactical\\actor.nut"))
          return raw.call(math);
      }
      if(n==2 && (typeof vargv[0]!="integer"||typeof vargv[1]!="integer"||vargv[0]>vargv[1]))
        throw "dagger-rng-range";
      if(localVoice && n==2 && "getstackinfos" in getroottable())
      {
        local f=getstackinfos(2);
        // Pinned GOG human.playSound only picks a local voice clip.
        // Voice packs can have a different count without changing combat.
        if(codec.isLocalVoice(f,n,vargv[0],vargv[1]))
        {
          if(trace!=null)trace("local-voice request="+vargv[0]+":"+vargv[1]+" site="+f.src+":"+f.func+":"+f.line);
          return raw.call(math,vargv[0],vargv[1]);
        }
      }
      if(trace!=null && "getstackinfos" in getroottable())
      {
        local f=getstackinfos(2), g=getstackinfos(3);
        local request=n==2?vargv[0]+":"+vargv[1]:"free";
        local expected=input==null?"host":(i>=input.len()?"end":(input[i].len()==3?input[i][0]+":"+input[i][1]:"free"));
        trace("draw="+(input==null?tape.len()+1:i+1)+" request="+request+" expected="+expected+
           " site="+(f==null?"none":f.src+":"+f.func+":"+f.line)+" parent="+(g==null?"none":g.func));
      }
      if(input==null)
      {
        if(tape.len()>=limit)throw "dagger-rng-too-many count="+tape.len()+(overflowSite==null?"":" first-overflow="+overflowSite);
        if(tape.len()==256&&limit>256&&"getstackinfos" in getroottable())
        {
          local f=getstackinfos(2), g=getstackinfos(3);
          if(f!=null)overflowSite=f.src+":"+f.func+":"+f.line+(g==null?"":":"+g.func);
        }
        local v=n==0?raw.call(math):raw.call(math,vargv[0],vargv[1]);
        if(typeof v!="integer")throw "dagger-rng-noninteger";
        tape.push(n==0?[v]:[vargv[0],vargv[1],v]);
        return v;
      }
      if(i>=input.len())throw "dagger-rng-extra-draw";
      local row=input[i++];
      if(row.len()!=n+1 || (n==2 && (row[0]!=vargv[0]||row[1]!=vargv[1])))
        throw "dagger-rng-different-range";
      return row[n];
    };
    math.rand=wrapped;
    local result=null;
    try{result=invoke();}
    catch(e){math.rand=raw;throw e;}
    math.rand=raw;
    if(input!=null && i!=input.len())throw "dagger-rng-unconsumed";
    return {Result=result,Tape=tape,OverflowSite=overflowSite};
  },

  function counterSkill(id)
  {
    if(typeof id!="string"||id.len()<9||id.len()>40||id.find("actives.")!=0)return false;
    for(local i=8;i<id.len();++i)
    {
      local c=id[i];
      if(!(c==95||(c>=97&&c<=122)||(c>=48&&c<=57)))return false;
    }
    return true;
  },

  function envelope(skill,owner,slot,before,after,tape,result,counter=false)
  {
    if(!(counter?this.counterSkill(skill):this.skill(skill))||(owner!="party_A"&&owner!="party_B")||
      typeof slot!="integer"||slot<1||slot>64||typeof result!="bool"||
      !this.witness(before)||!this.witness(after,((skill=="actives.round_swing"&&this.EnemyRingSync)||(skill=="actives.split_axe"&&this.EnemySplitAxeSync)||(skill=="actives.shatter"&&this.EnemyShatterSync)||(skill=="actives.cascade"&&this.EnemyCascadeSync)||skill==this.EnemyPassiveSkill)?320:170))return null;
    local sequence=null;
    if(skill=="actives.cascade"&&this.EnemyCascadeSync)
    {
      if(typeof tape!="string"||tape.len()<1||tape.len()>8000)return null;
      local streams=this.split(tape,"/");
      if(streams.len()!=3)return null;
      foreach(s in streams)if(this.dec(s)==null)return null;
      sequence=tape;
    }
    else if(!counter&&this.EnemyPassiveSkill!=null&&skill==this.EnemyPassiveSkill)
    {
      if(this.new("scripts/coop_arsenal_enemy_perk_rng_qa").decode(tape,this)==null)return null;
      sequence=tape;
    }
    else sequence=this.enc(tape);
    local v=skill+","+owner+","+slot+","+before+","+after+","+(result?1:0)+","+sequence;
    return v.len()<=8100?v:null;
  },

  function witness(s,maximum=170)
  {
    if(typeof s!="string"||s.len()<1||s.len()>maximum)return false;
    foreach(c in s)if(!((c>=48&&c<=57)||(c>=65&&c<=90)||(c>=97&&c<=122)||c==45||c==58||c==95))return false;
    return true;
  },

  function decode(s,counter=false)
  {
    if(typeof s!="string"||s.len()>8100)return null;
    local v=this.split(s,",");
    if(v.len()!=7||!(counter?this.counterSkill(v[0]):this.skill(v[0]))||(v[1]!="party_A"&&v[1]!="party_B")||
      !this.witness(v[3])||!this.witness(v[4],((v[0]=="actives.round_swing"&&this.EnemyRingSync)||(v[0]=="actives.split_axe"&&this.EnemySplitAxeSync)||(v[0]=="actives.shatter"&&this.EnemyShatterSync)||(v[0]=="actives.cascade"&&this.EnemyCascadeSync)||v[0]==this.EnemyPassiveSkill)?320:170)||(v[5]!="0"&&v[5]!="1"))return null;
    local slot=this.number(v[2]);
    if(v[0]=="actives.cascade"&&this.EnemyCascadeSync)
    {
      if(slot==null||slot<1||slot>64)return null;
      local streams=this.split(v[6],"/");
      if(streams.len()!=3)return null;
      foreach(s in streams)if(this.dec(s)==null)return null;
      return {Skill=v[0],Owner=v[1],Slot=slot,Before=v[3],After=v[4],Result=v[5]=="1",CascadeTape=v[6]};
    }
    if(!counter&&this.EnemyPassiveSkill!=null&&v[0]==this.EnemyPassiveSkill)
    {
      if(slot==null||slot<1||slot>64||this.new("scripts/coop_arsenal_enemy_perk_rng_qa").decode(v[6],this)==null)return null;
      return {Skill=v[0],Owner=v[1],Slot=slot,Before=v[3],After=v[4],Result=v[5]=="1",PassiveTape=v[6]};
    }
    local tape=this.dec(v[6]);
    if(slot==null||slot<1||slot>64||tape==null)return null;
    return {Skill=v[0],Owner=v[1],Slot=slot,Before=v[3],After=v[4],Result=v[5]=="1",Tape=tape};
  }
};