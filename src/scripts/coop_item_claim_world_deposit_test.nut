dofile("src/scripts/coop_item_claim_world_deposit.nut");
local module=coop_item_claim_world_deposit;
function check(v,m){if(!v) throw m;}
function setup(fails=false){
    local co=clone module; co.m=clone co.m;
    local s={Items=[],getItems=function(){return this.Items;},isResizable=@()false,
        getNumberOfEmptySlots=function(){return 2-this.Items.len();},
        add=function(i){if(fails) return null; this.Items.push(i);return this.Items.len()-1;}};
    local o={getInstanceID=@()"-198"}, p={Object=o,Serial=1}, token="1:2:3:party_B:1:4";
    local ph={m={PlansExposed=true,C={Seed="1",Battle="2",Site="3",Role="party_B"},Stage={}}};
    ph.m.Stage[token] <- {Code="COMMITTED",Plan=p};
    local valid=@(seed,battle,site,r,stash) seed=="1" && battle=="2" && site=="3" && r=="party_B" && stash==s;
    return {Tool=co,Stash=s,Phase=ph,Plan=[{Token=token,Plan=p}],Valid=valid,Token=token};
}
local a=setup(), saved=0;
check(!a.Tool.prime(a.Phase,[],a.Valid,a.Stash),"reject incomplete acknowledged plan");
check(a.Tool.prime(a.Phase,a.Plan,a.Valid,a.Stash) && a.Stash.Items.len()==0,"stage without old-world writes");
check(a.Tool.commit(a.Stash,function(receipt) {
    check(receipt.Role=="party_B" && receipt.Tokens.len()==1 && receipt.Tokens[0]==a.Token &&
          a.Stash.Items[0]==a.Plan[0].Plan.Object,"ordered exact stash and receipt");
    ++saved; return true;
}),"write and save");
check(!a.Tool.commit(a.Stash,@(r)true) && a.Stash.Items.len()==1 && saved==1,"no duplicate");
local b=setup();
check(b.Tool.prime(b.Phase,b.Plan,b.Valid,b.Stash),"prime checkpoint failure case");
check(!b.Tool.commit(b.Stash,@(r)false) && b.Tool.m.State=="FROZEN" && b.Stash.Items.len()==1 &&
      !b.Tool.commit(b.Stash,@(r)true),"unknown save never retries or reports success");
local c=setup(true);
check(c.Tool.prime(c.Phase,c.Plan,c.Valid,c.Stash) && !c.Tool.commit(c.Stash,@(r)true) &&
      c.Tool.m.State=="FROZEN" && c.Stash.Items.len()==0,"failed native add freezes");
local d=setup();
d.Stash.Items.push({getInstanceID=@()"-198"});
check(!d.Tool.prime(d.Phase,d.Plan,d.Valid,d.Stash),"reject existing copy");
local e=setup();
check(e.Tool.prime(e.Phase,e.Plan,e.Valid,e.Stash),"async plan");
local receipt=e.Tool.writeOnce(e.Stash);
check(receipt!=null && e.Tool.m.State=="AWAITING_SAVE" && e.Stash.Items.len()==1 &&
      e.Tool.writeOnce(e.Stash)==null,"no duplicate during delayed checkpoint");
check(!e.Tool.confirmSaved({Board=receipt.Board,Role=receipt.Role,Tokens=["stale"]}) &&
      e.Tool.m.State=="AWAITING_SAVE","unrelated checkpoint receipt not accepted");
check(e.Tool.confirmSaved(receipt) && !e.Tool.confirmSaved(receipt) && e.Tool.m.State=="DONE",
      "one certified checkpoint");
print("BB_COOP_ITEM_CLAIM_WORLD_DEPOSIT=PASS\n");
