function must(v,m){if(!v)throw m;}
foreach(n in ["coop_encounter_snapshot","coop_scoped_melee_order","coop_scoped_action_channel","coop_scoped_player_controls"])
    dofile("src/scripts/"+n+".nut");
local time=100.0, scheduled=false, nav={IsTravelling=false}, stock={ ItemSlot={Ammo=5,Mainhand=0,Offhand=1},
    BodyPart={Head=0,Body=1},Items={ItemType={Shield=64}} };
local fresh=null;
fresh=function(path)
{
    local key=path.slice(8), root=getroottable();
    if(!(key in root)) return {};
    local o=clone root[key];
    if("m" in o) o.m=clone o.m;
    o.new <- function(_p){return fresh(_p);};
    if(key=="coop_scoped_melee_order") o.isKindOf <- function(t,n){return n=="actor";};
    if(key=="coop_scoped_player_controls") o.TimeUnit <- {Virtual=1};
    return o;
};
local function tile(x,y,z,id) {
    return {ID=id,SquareCoords={X=x,Y=y},Level=z, Occupant=null,
          IsEmpty=false,IsDiscovered=true,getEntity=function(){return this.Occupant;}};
}
local function actor(id, _tile)
{
    local s={Effects={},Skills={},hasSkill=function(n){return n in this.Effects;},
              getSkillByID=function(n){return n in this.Skills ? this.Skills[n] : null;}};
    local a={Tile=_tile,AP=9,Fat=0,Alive=true,Placed=true,HP=57,Morale=3,Armors=[45,65],Skills=s,
        getID=function(){return id;},getTile=function(){return this.Tile;},
        isPlacedOnMap=function(){return this.Placed;},isAlive=function(){return this.Alive;},
        isAlliedWith=function(_a){return false;},getSkills=function(){return this.Skills;},
        getFatigue=function(){return this.Fat;},getMoraleState=function(){return this.Morale;},
        getActionPoints=function(){return this.AP;},getHitpoints=function(){return this.HP;},
        getArmor=function(n){return this.Armors[n];},
        getItems=function(){return {getItemAtSlot=function(n){
          return n==1 ? {isItemType=function(k){return k==64;}} : null;
        }};}};
    _tile.Occupant=a;return a;
}
local function role(_side)
{
    local start=tile(9,14,0,10),target=tile(10,14,0,11),push=tile(11,14,0,12);
    local a=actor(77,start), foe=actor(98,target);
    foe.Skills.Effects["effects.shieldwall"] <- true;
    local function install(_id, _isTarget, _action)
    {
        a.Skills.Skills[_id] <- {isTargeted=function(){return _isTarget;},isUsable=function(){return true;},
            isAffordable=function(){return a.AP>=4;},isUsableOn=function(_t){return true;},
            isInRange=function(_t){return _t==target;},onVerifyTarget=function(src,dst){return src==start && dst==target;},
            findTileToKnockBackTo=function(_s,_t){return push;},
            use=function(t){a.AP-=4; a.Fat+=20; _action(t);}};
    }
    install("actives.spearwall",false,function(t){must(t==start,"actual self");a.Skills.Effects["effects.spearwall"] <- true;});
    install("actives.shieldwall",false,function(t){must(t==start,"actual self");a.Skills.Effects["effects.shieldwall"] <- true;});
    install("actives.knock_back",true,function(t){
        must(t==target,"actual target");
        foe.Fat+=10;delete foe.Skills.Effects["effects.shieldwall"];
        foe.Tile=push;foe.HP-=3;foe.Armors[1]-=5;
    });
    install("actives.bash",true,function(t){must(t==target,"actual target");foe.Fat+=10;});
    local gate={m={LocalCompany=_side,LastEpoch="1",BattleId="31"}, validU64=function(_s){return _s=="1"||_s=="31";},
        ownerOf=function(id){return id==77?"party_B":null;},
        canLocalOrder=function(active,actor,_e){return _side=="party_B" && active==a && actor==a;},
        canRemoteOrder=function(active,actor,_e){return _side=="party_A" && active==a && actor==a;}};
    local r={Role=_side,Battle="31",Gate=gate,Rows=[{Company="party_B",Slot=3,Actor=a}],
        Enemies=[{Slot=1,Actor=foe}]};
    local controls=fresh("scripts/coop_scoped_player_controls"),channel=fresh("scripts/coop_scoped_action_channel");
    must(controls.configure(r) && channel.configure(_side,"31","5",controls),"scoped production handlers");
    local tactical={TurnSequenceBar={getActiveEntity=function(){return a;}},
        Entities={isCombatFinished=function(){return false;}},
        getMapSize=function(){return {X=20,Y=20};},getTileSquare=function(x,y){return x==9?start:target;},
        getNavigator=function(){return nav;}};
    return { Controls=controls, Channel=channel, Tactical=tactical, A=a, E=foe, APos=start, EPos=target };
}
local t={getRealTimeF=function(){return time;},hasEventScheduled=function(n){return scheduled;}};
local h=role("party_A"),g=role("party_B");
must(!g.Controls.choose("stance",g.A,g.EPos,"actives.spearwall",g.Tactical,stock),"stance not an enemy target");
must(!h.Controls.choose("stance",h.A,h.APos,"actives.spearwall",h.Tactical,stock),"only owning party");
function two(_kind,_skill,_self)
{
    must(g.Controls.choose(_kind,g.A,_self?g.APos:g.EPos,_skill,g.Tactical,stock),"local intent "+_skill);
    local order=g.Controls.pending(), text=g.Channel.guestRequest(order);
    must(text!=null && h.Channel.guestOrder(text+";extra=1",h.Tactical,stock)==null,"no alternate suffix");
    local checked=h.Channel.guestOrder(text,h.Tactical,stock);
    must(checked!=null && checked.Wire==order.Wire,"exact peer wire "+_skill);
    must(h.Controls.begin(checked.Wire,h.Tactical,stock,t) && g.Controls.begin(order.Wire,g.Tactical,stock,t),"native selected callbacks");
    return [text,order.Wire];
}
local s=two("stance","actives.spearwall",true);
must(s[0].find(";kind=stance;skill=actives.spearwall;")!=null &&
     s[1].find(";at=9,14;")!=null,"narrow canonical stance");
local x=h.Controls.tick(h.Tactical,stock,t), y=g.Controls.tick(g.Tactical,stock,t);
must(x.After.Effect=="effects.spearwall" && h.Channel.aftermath(x)==g.Channel.aftermath(y) &&
     h.A.AP==5 && h.A.Fat==20,"stance effect and exact authorized AP");
must(!g.Controls.choose("stance",g.A,g.APos,"actives.spearwall",g.Tactical,stock),"no duplicate active effect");
must(h.Channel.guestOrder(s[0],h.Tactical,stock)==null,"old nonce rejected");
local kb=two("melee","actives.knock_back",false);
must(kb[1].find(";push=11,14,0;targetState=10,14,0,0,3,1")!=null,"exact push destination and prior state");
time+=1.0;nav.IsTravelling=true;
must(h.Controls.tick(h.Tactical,stock,t)==null,"wait actual movement");
nav.IsTravelling=false;scheduled=true;
must(h.Controls.tick(h.Tactical,stock,t)==null,"wait stock async post push");
scheduled=false;
x=h.Controls.tick(h.Tactical,stock,t);y=g.Controls.tick(g.Tactical,stock,t);
must(x.After.TargetState=="11,14,0,10,3,0" && x.After.HP==54 && x.After.Body==60 &&
     h.Channel.aftermath(x)==g.Channel.aftermath(y),"shield displacement, damage, fatigue and removed effect");
y.After.TargetState="10,14,0,10,3,0";
must(h.Channel.aftermath(x)!=g.Channel.aftermath(y),"divergent target positions are not equal ACK");
h=role("party_A");g=role("party_B");two("melee","actives.bash",false);
time+=1.0;x=h.Controls.tick(h.Tactical,stock,t);y=g.Controls.tick(g.Tactical,stock,t);
must(x.After.TargetState=="10,14,0,10,3,1" && h.Channel.aftermath(x)==g.Channel.aftermath(y),"stock club bash fatigue without fake push");
h=role("party_A");g=role("party_B");two("stance","actives.shieldwall",true);
x=h.Controls.tick(h.Tactical,stock,t);y=g.Controls.tick(g.Tactical,stock,t);
must(x.After.Effect=="effects.shieldwall" && h.Channel.aftermath(x)==g.Channel.aftermath(y),"stock defensive stance");
print("BB_COOP_SECONDARY_SKILLS_QA=PASS owned_self_stances stock_effect exact_wire knockback_wait_pos_fatigue_damage bash replay_refused\n");
