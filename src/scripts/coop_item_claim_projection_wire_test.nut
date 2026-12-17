dofile("src/scripts/coop_item_claim_wire.nut");
dofile("src/scripts/coop_item_claim_projection_wire.nut");
local w=clone coop_item_claim_projection_wire; w.m=clone w.m;
function check(v,m){if(!v) throw m;}
check(w.configure(coop_item_claim_wire),"configure");
local board="1:9:3", packet={View={Board=board,Revision=4,Slots=[{Serial=1,Status="RESERVED",Owner="party_B"}]},
    Grant={Board=board,Role="party_B",Serial=1,Nonce=17,Token="1:9:3:party_B:1:17",Code="GRANTED",Revision=4},
    Final=null,Both=false};
local wire=w.encode("1","9","3",packet), data=w.decode(wire,"1","9","3","party_A");
check(data!=null && data.Grant.Token==packet.Grant.Token,"roundtrip grant");
check(w.decode(wire,"1","9","3","party_B")==null && w.decode(wire,"1","8","3","party_A")==null,
      "role and encounter pin");
check(w.decode(wire+";extra=1","1","9","3","party_A")==null,"strict document");
packet.Both=true;
check(w.encode("1","9","3",packet)==null,"no closing reserved item");
packet.Both=false; packet.Final=packet.Grant; packet.Grant=null;
packet.Final.Code="COMMITTED";
check(w.encode("1","9","3",packet)==null,"commit requires taken slot");
packet.View.Slots[0].Status="TAKEN";
wire=w.encode("1","9","3",packet); data=w.decode(wire,"1","9","3","party_A");
check(data!=null && data.Final.Code=="COMMITTED","committed with taken slot");
packet.Final=null;packet.Both=true;
data=w.decode(w.encode("1","9","3",packet),"1","9","3","party_A");
check(data!=null && data.Both && data.View.Slots[0].Owner=="party_B","both done snapshot");
print("BB_COOP_ITEM_CLAIM_PROJECTION_WIRE=PASS\n");
