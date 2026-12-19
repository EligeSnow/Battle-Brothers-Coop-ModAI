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

  function skill(id){return id=="actives.stab"||id=="actives.puncture";},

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
    if(list.len()>256)return null;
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
  function run(math, invoke, input=null)
  {
    if(math==null||!("rand" in math)||typeof invoke!="function")throw "dagger-rng-no-native";
    local raw=math.rand, tape=[], i=0;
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
      if(input==null)
      {
        if(tape.len()>=256)throw "dagger-rng-too-many";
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
    return {Result=result,Tape=tape};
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
      !this.witness(before)||!this.witness(after))return null;
    local v=skill+","+owner+","+slot+","+before+","+after+","+(result?1:0)+","+this.enc(tape);
    return v.len()<=8100?v:null;
  },

  function witness(s)
  {
    if(typeof s!="string"||s.len()<1||s.len()>170)return false;
    foreach(c in s)if(!((c>=48&&c<=57)||(c>=65&&c<=90)||(c>=97&&c<=122)||c==45||c==58||c==95))return false;
    return true;
  },

  function decode(s,counter=false)
  {
    if(typeof s!="string"||s.len()>8100)return null;
    local v=this.split(s,",");
    if(v.len()!=7||!(counter?this.counterSkill(v[0]):this.skill(v[0]))||(v[1]!="party_A"&&v[1]!="party_B")||
      !this.witness(v[3])||!this.witness(v[4])||(v[5]!="0"&&v[5]!="1"))return null;
    local slot=this.number(v[2]), tape=this.dec(v[6]);
    if(slot==null||slot<1||slot>64||tape==null)return null;
    return {Skill=v[0],Owner=v[1],Slot=slot,Before=v[3],After=v[4],Result=v[5]=="1",Tape=tape};
  }
};