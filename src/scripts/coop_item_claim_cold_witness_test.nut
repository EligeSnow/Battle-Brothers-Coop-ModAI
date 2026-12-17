dofile("src/scripts/coop_item_claim_cold_witness.nut");
dofile("src/scripts/coop_item_claim_wire.nut");
local w=coop_item_claim_cold_witness;
function check(v,m){if(!v) throw m;}
local claim={value="23:2:7;party_B;23:2:7:party_B:2:8",
             get=function(k){return k=="BBCoopTrophyReceiptQA" ? this.value : null;}};
local s={Items=[{m={Condition=48.0},getID=@()"weapon.militia_spear",getVariant=@()0,getAmmo=@()0}],
         getItems=function(){return this.Items;}};
local x=w.check(claim,s,"23","party_B",coop_item_claim_wire);
check(x!=null && x.Serial=="2" && x.Count==1,"one exact restored item");
check(w.check(claim,s,"23","party_A",coop_item_claim_wire)==null,"no other role receipt");
s.Items.push(s.Items[0]);
check(w.check(claim,s,"23","party_B",coop_item_claim_wire)==null,"duplicate fails");
s.Items.pop();s.Items[0].m.Condition=47.0;
check(w.check(claim,s,"23","party_B",coop_item_claim_wire)==null,"different state fails");
s.Items[0].m.Condition=48.0;claim.value="23:2:7;party_B;23:2:8:party_B:2:8";
check(w.check(claim,s,"23","party_B",coop_item_claim_wire)==null,"wrong site fails");
print("BB_COOP_ITEM_CLAIM_COLD_WITNESS=PASS\n");
