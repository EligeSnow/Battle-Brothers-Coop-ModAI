function must(v,why) { if(!v) throw why; }
dofile("src/scripts/coop_item_claim_wire.nut");
dofile("src/scripts/coop_item_claim_projection_wire.nut");
dofile("src/scripts/coop_item_claim_ledger.nut");
dofile("src/scripts/coop_item_claim_phase.nut");
dofile("src/scripts/coop_item_claim_screen.nut");
local w=coop_item_claim_wire, ledger=coop_item_claim_ledger, a=coop_item_claim_phase,
      b=clone coop_item_claim_phase, aq=[], bq=[], stage=[0,0], applied=0;
function fresh(_p)
{
    _p.m=clone _p.m;
    _p.m.Stage={}; _p.m.Pending={}; _p.m.Left={party_A=false,party_B=false};
}
fresh(a);fresh(b);
local projection=coop_item_claim_projection_wire;
must(projection.configure(w),"host publication wire");
local ua=coop_item_claim_screen, ub=clone ua;
ua.m=clone ua.m; ub.m=clone ub.m;
local template=[{getInstanceID=function(){return 1;}},{getInstanceID=function(){return 2;}}];
local manifest={decode=function(_s,_b,_t,_p){return [{Serial=1},{Serial=2}];}};
must(ledger.arm("BB-COOP-ITEM-CLAIMS-PROTOTYPE-1",manifest,"5","6","7","BOARD"),"board");
local function bind(p,ui,role,i)
{
    local list={assign=function(_v){this.Items=_v;},Items=null,
        getItemAtIndex=function(_j){return {item=this.Items[_j]};}};
    must(ui.arm("BB-COOP-ITEM-CLAIM-SCREEN-QA-1","5:6:7",role,template,list,
        function(x){return p.pick(x);},function(){return p.leave();}),"screen");
    must(ui.showSnapshot(ledger.snapshot()),"initial board");
    local cfg={Role=role,Seed="5",Battle="6",Site="7",Wire=w,Ui=ui,Ledger=i==0?ledger:null,
        Capacity=function(_role,_serial){return true;}, Stage=function(grant){
            ++stage[i]; return {Code="COMMITTED",Plan={Won=grant.Serial}};},
        Emit=function(txt){bq.push(txt);return true;}, Publish=function(packet){
            local text=projection.encode("5","6","7",packet);
            if(text==null) return false;
            aq.push(text);return true;},
        Refresh=function(snapshot,final){ui.showSnapshot(snapshot);if(final!=null)ui.hostFinal(final);}};
    must(p.arm("BB-COOP-ITEM-CLAIM-PHASE-QA-1",{m={Closed=true,Result="WV1",
        Ctx={Role=role,Encounter="6",Opponent="7"}}},cfg),"phase "+role);
}
bind(a,ua,"party_A",0);bind(b,ub,"party_B",1);
local function drain()
{
    local n=0;
    while(aq.len()>0 || bq.len()>0)
    {
        if(++n>20) throw "phase storm";
                if(aq.len()>0)
        {
            local decoded=projection.decode(aq.remove(0),"5","6","7","party_A");
            must(decoded!=null && b.guestUpdate("party_A",decoded),"guest publication wire");
        }
        if(bq.len()>0) must(a.hostCommand("party_B",bq.remove(0)),"host command");
    }
}
local loot="tactical-combat-result-screen.found-loot", inv="tactical-combat-result-screen.stash";
local stash={hasEmptySlot=function(){return true;}};
must(ua.swap([0,loot,null,inv],stash)=="PENDING","host physical callback");
must(ub.swap([0,loot,null,inv],stash)=="PENDING","contending guest callback");
must(!ub.requestLeave() && !a.canExit(true,true) && !b.canExit(true,true),"pending");
drain();
must(stage[0]==1 && stage[1]==0 && ua.m.Pending==null && ub.m.Pending==null,"one winner");
must(ub.swap([1,loot,null,inv],stash)=="PENDING","other loot");
drain();
must(stage[0]==1 && stage[1]==1 && applied==0,"both staged no early stash");
must(ua.requestLeave(),"host leave");
drain();
must(!a.canExit(true,true) && !b.canExit(true,true),"one sided leave");
must(ub.requestLeave(),"guest leave");
drain();
must(!a.canExit(true,false) && a.canExit(true,true) && b.canExit(true,false) &&
  !a.canExit(false,true) && !b.canExit(false,true),"bilateral host delivery/link");
must(a.takePlans(true,false)==null,"no plan before ACK");
local ap=a.takePlans(true,true), bp=b.takePlans(true);
must(ap.len()==1 && bp.len()==1 && ap[0].Plan.Won==1 && bp[0].Plan.Won==2 &&
   a.takePlans(true,true)==null && b.takePlans(true)==null,"own plan, exactly once");
local bad={View=ledger.snapshot(),Grant=null,Final=null,Both=true};
must(!b.guestUpdate("party_B",bad) && b.m.Status=="FROZEN" && !b.canExit(true,true),"role spoof cannot exit");
print("BB_LOOT_CLAIM_PHASE_QA=PASS native_callback host_first_wins both_stage pending_safe bilateral_leave auth_reject no_early_write\n");
