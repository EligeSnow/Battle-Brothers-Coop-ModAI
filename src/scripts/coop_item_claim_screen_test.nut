// Mock only native screen plumbing; callback names and arrays are the
// stock TacticalCombatResultScreen contract. Run from the project root.
function must(_x,_label) { if (!_x) throw _label; }
local vanillaLeaved=0;
local stockParent={ onSwapItem=function(_d){return "vanilla";},
    onLootAllItemsButtonPressed=function(){return "bulk";}, onDestroyItem=function(_d){return "discard";},
    onLeaveButtonPressed=function(){++vanillaLeaved;},
    isVisible=function(){return false;}, loadItemLists=function(){++this.Reload;}, m={} };
::inherit <- function(_path,_rows) {
    must(_path=="scripts/ui/screens/tactical/tactical_combat_result_screen","screen parent");
    _rows.setdelegate(stockParent);
    _rows.tactical_combat_result_screen <- stockParent;
    _rows.VanillaLeave <- 0; _rows.Reload <- 0;
    return _rows;
};
dofile("src/scripts/coop_item_claim_screen.nut");
dofile("src/scripts/coop_item_claim_result_screen.nut");
local a=coop_item_claim_screen, s=coop_item_claim_result_screen, sends=[], leaves=0;
local list={ Items=null, assign=function(_v){this.Items=_v;},
    getItemAtIndex=function(_i){return {item=this.Items[_i]};} };
local stash={ Full=false, Writes=0, hasEmptySlot=function(){return !this.Full;},
    getItemAtIndex=function(_i){return _i==0 ? {item=null} : (_i==1 ? {item=true} : null);},
    add=function(_what){++this.Writes;throw "unexpected mutation";} };
local displays=[{getInstanceID=function(){return 41;}},{getInstanceID=function(){return 52;}}];
local ui={convertStashToUIData=function(_d){return [];},convertCombatResultLootToUIData=function(){return list.Items;}};
s.Stash <- stash; s.UIDataHelper <- ui;
s.Const <- {UI={Error={NotEnoughStashSpace=2},convertErrorToUIData=function(_x){return _x;}}};
local loot="tactical-combat-result-screen.found-loot", inv="tactical-combat-result-screen.stash";
must(s.onSwapItem([])=="vanilla" && s.onLootAllItemsButtonPressed()=="bulk" && s.onDestroyItem([])=="discard","vanilla path");
s.onLeaveButtonPressed(); must(vanillaLeaved==1,"native leave");
must(!a.arm("off","5:6:7","party_B",displays,list,function(_x){},function(){}),"marker");
must(a.arm("BB-COOP-ITEM-CLAIM-SCREEN-QA-1","5:6:7","party_B",displays,list,
    function(_req){sends.push(_req);throw "ambiguous send";},function(){++leaves;}),"arm");
local function view(_rev,_one)
{
    return {Board="5:6:7",Revision=_rev,Slots=[{Serial=1,Status=_one,Owner=_one=="AVAILABLE"?null:"party_B"},
        {Serial=2,Status="AVAILABLE",Owner=null}]};
}
must(a.showSnapshot(view(0,"AVAILABLE")),"initial snapshot");
must(!s.bindSharedTrophies(a,{}) && s.bindSharedTrophies(a,list),"bind native container");
stash.Full=true;
must(s.onSwapItem([0,loot,null,inv])==2 && sends.len()==0,"no intent when full");
stash.Full=false;
s.onSwapItem([0,inv,null,loot]); s.onSwapItem([0,loot,1,inv]);
must(sends.len()==0,"refuse donor or occupied slot");
s.onSwapItem([0,loot,0,inv]); s.onSwapItem([1,loot,0,inv]);
must(sends.len()==1 && sends[0].Serial==1 && stash.Writes==0 && list.Items[0]==displays[0],"click only queues");
s.onLeaveButtonPressed();
must(leaves==0 && s.onLootAllItemsButtonPressed()==null && s.onDestroyItem([0,loot])==null,"pending and no bypass");
local final={Board="5:6:7",Role="party_B",Serial=1,Nonce=1,Revision=2,Code="COMMITTED",Token="5:6:7:party_B:1:1"};
must(!s.syncSharedTrophies(view(0,"AVAILABLE"),final),"unseen future receipt");
must(s.syncSharedTrophies(view(1,"RESERVED")) && list.Items[0]==null && list.Items[1]==displays[1],"stable source coordinates");
local forged=clone final; forged.Token="wrong";
must(s.syncSharedTrophies(view(2,"TAKEN"),forged) && a.m.Pending!=null,"wrong token cannot finish");
must(s.syncSharedTrophies(view(2,"TAKEN"),final) && a.m.Pending==null && s.Reload==3,"confirmed after projection");
s.onSwapItem([0,loot,0,inv]); must(sends.len()==1,"stale drag cannot pick next item");
s.onLeaveButtonPressed(); s.onLeaveButtonPressed();
must(leaves==1 && vanillaLeaved==1 && stash.Writes==0,"once, no native write");
print("BB_LOOT_NATIVE_SCREEN_ADAPTER_QA=PASS callback_contract stale_drag pending_guard no_stock_mutations paired_receipt\n");
