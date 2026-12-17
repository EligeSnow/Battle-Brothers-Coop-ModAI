function must(v,m){if(!v)throw m;}
dofile("src/scripts/coop_item_claim_wire.nut");
dofile("src/scripts/coop_item_trophy_split.nut");
dofile("src/scripts/coop_item_trophy_receipt.nut");
local w=coop_item_claim_wire, c=coop_item_trophy_split, proto=coop_item_trophy_receipt, n=0, keys={};
foreach(i,p in c.Paths) keys["scripts/items/"+p] <- i+1;
local factory=function(path){
    local i=keys[path];return {ID="item"+i,Name="Trophy "+i,Hash=i,Instance=++n,HP=4500,Cap=4500,
        Ammo=i==7?10:-1,AmmoCap=i==7?10:-1,Variant=i%3,Customized=false};
};
must(c.configure("BB-COOP-ITEM-TROPHIES-PROTOTYPE-1",factory,function(x){return clone x;},
  function(x,h,a){x.HP=h;x.Ammo=a;return true;}),"stock codec independently tested");
local function scope(role) {return {Seed="5",Battle="6",Site="7",Role=role,
    Victory="WV1;seed=5;id=6;opponent=7;epoch=67;digest=910;nonce=91"};}
local sa=scope("party_A"),sb=scope("party_B");
local a=factory("scripts/items/"+c.Paths[0]),b=factory("scripts/items/"+c.Paths[6]);
a.HP=3217;b.HP=4111;b.Ammo=7;
local stock=c.capture([a,b]);
local p1={Token="5:6:7:party_A:1:13",Object=a,Row=stock.Rows[0]};
local p2={Token="5:6:7:party_B:2:7",Object=b,Row=stock.Rows[1]};
local function flags()
{
    return {Data={},Writes=0,Fault=false,
        has=function(k){return k in this.Data;},
        get=function(k){return this.Data[k];},
        set=function(k,v){++this.Writes;this.Data[k]<-v;if(this.Fault)throw "write done, response unknown";}};
}
local function stash(_row) {return {Slots=_row,getItems=function(){return this.Slots;}};}
local fa=flags(),fb=flags(),inventoryA=stash([null,null,null]),inventoryB=stash([null,null,null]);
local pairA=null,pairB=null,proof=true;
function adapter(i)
{
    local m=clone proto;m.m=clone m.m;
    must(m.configure(w,c,function(sc,seq,f,s){return proof && seq=="179" &&
            ((sc.Role=="party_A" && f==fa && s==inventoryA) ||
             (sc.Role=="party_B" && f==fb && s==inventoryB));},
        function(sc,seq){return i==0?pairA:pairB;}),"production adapter dependencies");
    return m;
}
local x=adapter(0),y=adapter(1),coldA=null,coldB=null;
must(x.prepare(sa,"179",fa,inventoryA,[p1]) && y.prepare(sb,"179",fb,inventoryB,[p2]),"prior absent before actual adds");
must(x.readCommitted(sa)==null && y.readCommitted(sb)==null,"no save evidence");
inventoryA.Slots[0]=a;inventoryB.Slots[2]=b; // stock stash.add stand-in only
must(x.recordDeposited() && y.recordDeposited(),"flags same checkpoint");
must(!x.recordDeposited() && !y.recordDeposited() && fa.Writes==1 && fb.Writes==1,"one flag write per role");
local docA=fa.get(x.key("5","6","party_A")),docB=fb.get(y.key("5","6","party_B"));
local da=x.decode(docA),db=y.decode(docB);
must(da.Rows[0].Slot==0 && db.Rows[0].Slot==2 && db.Rows[0].Ammo==7 &&
    db.Rows[0].HP==4111 && da.Tokens[0]==p1.Token && db.Tokens[0]==p2.Token,"canonical saved exact stock rows");
must(x.decode(docA+";extra=1")==null && x.decode(docA.slice(0,docA.find("seq=179"))+"seq=0179"+docA.slice(docA.find("seq=179")+7))==null,"strict wire");
must(x.readCommitted(sa)==null && y.readCommitted(sb)==null,"memory flags are not durable");
coldA=clone a;coldA.Instance=1100;coldB=clone b;coldB.Instance=1101;
local fileA={Body=docA,Stash=stash([coldA]),SaveDigest="aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"};
local fileB={Body=docB,Stash=stash([null,null,coldB]),SaveDigest="bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"};
pairA={Local=fileA,Peer=fileB};pairB={Local=fileB,Peer=fileA};
local ra=x.readCommitted(sa),rb=y.readCommitted(sb);
must(ra!=null && ra.Paired && ra.Tokens[0]==p1.Token && rb.Paired && rb.Tokens[0]==p2.Token,"exact cold pair");
ra.Tokens.clear();must(x.readCommitted(sa).Tokens.len()==1,"immutable acknowledgement repeat");
local again=adapter(0);
must(again.readFlagPrior(fa,"5","6","party_A")==true &&
    !again.prepare(sa,"179",fa,inventoryA,[p1]) && fa.Writes==1,"durable prior key prevents write even fresh object");
fa=flags();inventoryA=stash([null,null]);local bad=adapter(0);
must(bad.prepare(sa,"179",fa,inventoryA,[p1]) && !bad.recordDeposited() && fa.Writes==0 &&
    bad.m.State=="FROZEN","no actual inventory addition leaves flags untouched");
fa=flags();inventoryA=stash([null,null]);local extra=adapter(0);
must(extra.prepare(sa,"179",fa,inventoryA,[p1]),"prepare unauthorized extra add case");
inventoryA.Slots[0]=a; inventoryA.Slots[1]=b;
must(!extra.recordDeposited() && fa.Writes==0 && extra.m.State=="FROZEN","unexpected extra native addition refuses receipt");
fa=flags();inventoryA=stash([null]);local lost=adapter(0);
must(lost.prepare(sa,"179",fa,inventoryA,[p1]),"prepare write error");
inventoryA.Slots[0]=a;fa.Fault=true;
must(!lost.recordDeposited() && lost.m.State=="FROZEN" && fa.Writes==1 &&
    !lost.recordDeposited() && fa.Writes==1,"ambiguous flag write never retried");
fa=flags();inventoryA=stash([null]);local invalid=adapter(0);
must(invalid.prepare(sa,"179",fa,inventoryA,[p1]),"prepare invalid cold");
inventoryA.Slots[0]=a;must(invalid.recordDeposited(),"new isolated candidate");
coldB.Ammo=6;
must(invalid.readCommitted(sa)==false && invalid.m.State=="FROZEN","peer save ammo mismatch");
coldB.Ammo=7;
fa=flags();inventoryA=stash([null]);local duplicate=adapter(0);
must(duplicate.prepare(sa,"179",fa,inventoryA,[p1]),"prepare cross-account duplication");
inventoryA.Slots[0]=a;must(duplicate.recordDeposited(),"candidate recorded");
local duplicateRow=clone da.Rows[0],fileDup=clone fileB;
fileDup.Body=x.encode(sb,"179",[duplicateRow]);fileDup.Stash=stash([coldA]);
pairA={Local=fileA,Peer=fileDup};
must(duplicate.matchCold(x.decode(fileDup.Body),fileDup.Stash) &&
   duplicate.readCommitted(sa)==false && duplicate.m.State=="FROZEN","same serial accepted to both sides refused");
print("BB_LOOT_DURABLE_RECEIPT=PASS write_once_exact_stock_slots cold_pair_proof mixed_role_duplicate_fail no_memory_confirmation\n");
