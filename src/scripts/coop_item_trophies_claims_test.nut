// Standalone Squirrel fixture using original fake objects, no game assets.
dofile("src/scripts/coop_item_trophy_split.nut");
dofile("src/scripts/coop_item_claim_ledger.nut");

function check(_value,_what)
{
    if (!_value) throw _what;
}

local split=clone ::coop_item_trophy_split, ledger=clone ::coop_item_claim_ledger;
split.m=clone split.m; ledger.m=clone ledger.m;
local count=0, allowed={};
foreach(i,path in split.Paths) allowed["scripts/items/"+path] <- i+1;
local factory=function(path)
{
    if (!(path in allowed)) throw "ARBITRARY_PATH_REACHED_FACTORY";
    local id=allowed[path];
    ++count;
    return { ID="test.item."+id, Name="Trophy "+id, Hash=id*19, Instance=count,
             HP=4500, Cap=4500, Ammo=id==7 ? 10 : -1,
             AmmoCap=id==7 ? 10 : -1, Variant=id%3, Customized=false };
};
local sense=function(o){ return clone o; };
local write=function(o,hp,ammo){o.HP=hp;o.Ammo=ammo;return true;};
local armed="BB-COOP-ITEM-TROPHIES-PROTOTYPE-1", claims="BB-COOP-ITEM-CLAIMS-PROTOTYPE-1";
local seed="18446744073709551615", battle="9", site="2147483647";
local board=seed+":"+battle+":"+site;
check(!split.configure("not approved",factory,sense,write),"TROPHIES-GATE");
check(split.capture([])==null && split.decode(seed,battle,site,"ITL1")==null,"TROPHIES-OPT-IN");
check(split.configure(armed,factory,sense,write) && !split.configure(armed,factory,sense,write),"TROPHIES-CONFIG");

local knife=factory("scripts/items/weapons/knife");
local bolts=factory("scripts/items/ammo/quiver_of_bolts");
local shield=factory("scripts/items/shields/wooden_shield");
local knife2=factory("scripts/items/weapons/knife");
knife.HP=1234; bolts.Ammo=7; bolts.HP=3750; shield.HP=2251; knife2.HP=4321;
local goods=[knife,bolts,shield,knife2], cap=split.capture(goods);
check(cap!=null && cap.Rows.len()==4 && cap.Rows[0].Type==cap.Rows[3].Type &&
      cap.Rows[0].Serial!=cap.Rows[3].Serial,"TROPHIES-EXACT-IDENTITIES");
check(split.capture([knife,knife])==null,"TROPHIES-PHYSICAL-DUPLICATE");
local unknown=clone knife;
unknown.ID="test.unreviewed_item"; check(split.capture([unknown])==null,"TROPHIES-UNKNOWN-CLASS");
unknown=clone knife;unknown.Customized=true;check(split.capture([unknown])==null,"TROPHIES-CUSTOM-OBJECT");
unknown=clone knife;unknown.Variant=254;check(split.capture([unknown])==null,"TROPHIES-UNKNOWN-VARIANT");
unknown=clone knife;unknown.Cap+=1;check(split.capture([unknown])==null,"TROPHIES-ALTERED-TEMPLATE");

local wire=split.encode(seed,battle,site,cap.Rows);
check(wire!=null && split.decode(seed,battle,site,wire).len()==goods.len(),"TROPHIES-ROUNDTRIP");
check(split.decode(seed,"10",site,wire)==null && split.decode(seed,battle,"21",wire)==null &&
    split.decode("0",battle,site,wire)==null,"TROPHIES-SCOPE");
check(split.encode("18446744073709551616",battle,site,cap.Rows)==null &&
      split.encode(seed,"01",site,cap.Rows)==null,"TROPHIES-NONCANONICAL-ID");
local head="ITL1;seed="+seed+";battle="+battle+";site="+site+";items=";
check(split.decode(seed,battle,site,head+"1,2,1234,4500,-1,-1,2:1,2,4321,4500,-1,-1,2")==null,
      "TROPHIES-REPEATED-ORDINAL");
check(split.decode(seed,battle,site,head+"1,2,04501,4500,-1,-1,2")==null &&
      split.decode(seed,battle,site,head+"1,2,4501,4500,-1,-1,2")==null &&
      split.decode(seed,battle,site,head+"1,../unapproved,0,0,-1,-1,0")==null,
      "TROPHIES-UNBOUNDED-OR-INJECTED");
check(split.decode(seed,battle,site,head+"-").len()==0,"TROPHIES-EMPTY");
local large=[];
for(local i=0;i<32;++i) large.push(factory("scripts/items/weapons/knife"));
local maxcap=split.capture(large), maxwire=split.encode(seed,battle,site,maxcap.Rows);
check(maxwire.len()<=1200 && split.decode(seed,battle,site,maxwire).len()==32,"TROPHIES-MAX-ROUNDTRIP");
large.push(factory("scripts/items/weapons/knife"));
check(split.capture(large)==null,"TROPHIES-COUNT-BOUND");
local huge=head;
while(huge.len()<1201) huge+="0";
check(split.decode(seed,battle,site,huge)==null,"TROPHIES-WIRE-BOUND");

// Keep deterministic division validated as library behavior, but the game
// design uses the optional shared selection below, not automatic division.
local start=count;
check(split.prepare(seed,battle,site,wire,"party_B",1)==null && count==start,"TROPHIES-CAPACITY-NO-ALLOCATION");
local a=split.prepare(seed,battle,site,wire,"party_A",2,cap), b=split.prepare(seed,battle,site,wire,"party_B",2);
check(a.Items.len()==2 && b.Items.len()==2 && a.Items[0].Object==knife &&
      a.Items[1].Object==shield && b.Items[0].Object!=bolts &&
      b.Items[0].Object.Ammo==7 && b.Items[0].Object.HP==3750 && b.Items[1].Object.HP==4321,
      "TROPHIES-CONSERVE-OBJECTS-AND-STATE");
local serials={};
foreach(list in [a.Items,b.Items]) foreach(row in list)
{
    check(!(row.Serial in serials),"TROPHIES-SHARES-OVERLAP");
    serials[row.Serial] <- true;
}
check(serials.len()==4,"TROPHIES-SHARES-LOST");
check(split.owner("9",1)=="party_A" && split.owner("10",1)=="party_B","TROPHIES-ODD-REMAINDER");

check(!ledger.arm("not approved",split,seed,battle,site,wire) &&
       ledger.arm(claims,split,seed,battle,site,wire),"CLAIMS-GATE");
check(ledger.pick("wrong","party_A",1,1,true)==null,"CLAIMS-WRONG-BOARD");
local full=ledger.pick(board,"party_A",1,1,false);
check(full.Code=="FULL" && ledger.snapshot().Slots[0].Status=="AVAILABLE" &&
      ledger.pick(board,"party_A",1,1,true)==null,"CLAIMS-FULL-LEAVES-AVAILABLE");
local guest=ledger.pick(board,"party_B",1,1,true);
check(guest.Code=="GRANTED" && ledger.canPrepare(board,"party_B",1,guest.Token) &&
      !ledger.canPrepare(board,"party_A",1,guest.Token) &&
      ledger.pick(board,"party_A",1,2,true).Code=="UNAVAILABLE","CLAIMS-FIRST-VALID-WINS");
local rev=ledger.snapshot().Revision;
check(ledger.pick(board,"party_B",1,1,true).Token==guest.Token &&
      ledger.pick(board,"party_B",2,1,true)==null && ledger.snapshot().Revision==rev,"CLAIMS-PICK-REPLAY");
check(ledger.confirm(board,"party_A",1,guest.Token,"COMMITTED")==null &&
      ledger.confirm(board,"party_B",1,"wrong","COMMITTED")==null &&
      ledger.confirm(board,"party_B",1,guest.Token,"TIMEOUT")==null &&
      ledger.snapshot().Slots[0].Status=="RESERVED","CLAIMS-NO-UNTRUSTED-OR-TIMEOUT-RELEASE");
local cloned=split.prepareGranted(seed,battle,site,wire,"party_B",guest,1);
check(cloned!=null && cloned.Serial==1 && cloned.Object!=knife &&
      cloned.Object.HP==knife.HP && cloned.Object.Variant==knife.Variant &&
      split.prepareGranted(seed,battle,site,wire,"party_A",guest,1,cap)==null,"CLAIMS-EXACT-GUEST-MATERIALIZATION");
local stagedCount=count, replay=split.prepareGranted(seed,battle,site,wire,"party_B",guest,1);
check(replay!=null && replay.Object==cloned.Object && count==stagedCount,"CLAIMS-PREPARE-REPLAY-NO-NEW-OBJECT");
local final=ledger.confirm(board,"party_B",1,guest.Token,"COMMITTED");
check(final!=null && ledger.confirm(board,"party_B",1,guest.Token,"COMMITTED").Revision==final.Revision &&
      ledger.confirm(board,"party_B",1,guest.Token,"VERIFIED_NO_WRITE")==null &&
      ledger.pick(board,"party_A",1,3,true).Code=="UNAVAILABLE" &&
      ledger.snapshot().Slots[0].Status=="TAKEN","CLAIMS-COMMIT-ONCE");
local ours=ledger.pick(board,"party_A",2,4,true);
check(ours.Code=="GRANTED" && split.prepareGranted(seed,battle,site,wire,"party_A",ours,1,cap).Object==bolts &&
      ledger.confirm(board,"party_A",4,ours.Token,"COMMITTED")!=null &&
      ledger.snapshot().Slots[1].Owner=="party_A" && ledger.snapshot().Slots[0].Owner=="party_B",
      "CLAIMS-BOTH-ROLES-OWN-SEPARATE-TROPHIES");
local stale=ledger.pick(board,"party_B",3,2,true);
check(stale.Code=="GRANTED" &&
      ledger.confirm(board,"party_B",2,stale.Token,"VERIFIED_NO_WRITE")!=null &&
      ledger.snapshot().Slots[2].Status=="AVAILABLE","CLAIMS-CAPACITY-RACE-RECOVERS");
local next=ledger.pick(board,"party_A",3,5,true);
check(next.Code=="GRANTED" && next.Token!=stale.Token &&
      ledger.confirm(board,"party_B",2,stale.Token,"COMMITTED")==null &&
      ledger.snapshot().Slots[2].Owner=="party_A","CLAIMS-OLD-TICKET-CANNOT-STEAL");

print("BB_LOOT_CATALOG_PROTOTYPE=PASS exact_condition_ammo_variant unique_serial bounded_wire validates_materialization\n");
print("BB_LOOT_SHARED_CLAIMS_PROTOTYPE=PASS both_roles first_valid_claim replay_safe full_inventory_no_duplicate verified_no_write_release\n");
