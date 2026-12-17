dofile("src/scripts/coop_shared_bandit_acceptance_test.nut");
dofile("src/scripts/coop_shared_bandit_event_overlay.nut");
function mk()
{
    local v=clone coop_shared_bandit_event_overlay;
    v.m=clone v.m;
    v.new <- function(path) {return {
        m={Policy=null},
        function preview(e){return {};}
    };};
    local f=fixture();
    return {V=v, F=f, Screen={
        Calls=0, m={IsContract=true},
        function isVisible(){return true;},function isAnimating(){return false;}
    }, Data={buttons=[{id=0,text="Accept"},{id=1,text="Later"}]},
    O={Contract=f.Offer,Policy=f.Policy,Adapter=f.Adapter,World=f.World,Runtime=42,Frontier=@()true}};
}
function nativeScreen(i) {++this.Calls;return i;}
function dry(x){return x.V.decorate(x.Screen,x.Data,x.F.Offer,x.O,"Accept as a shared contract");}
function click(x,i)
{
    local c=x.F.Offer;
    return x.V.dispatch(x.Screen,i,nativeScreen,function(n){
        expect(n==0);
        ++this.Calls; this.Active=c; c.State="Running"; return 25;
    });
}
local x=mk(), data=dry(x);
expect(x.Data.buttons.len()==2 && data.buttons.len()==3 && data.buttons[0].id==0);
local old=data.buttons[2].id, current=dry(x).buttons[2].id;
expect(current!=old && click(x,old)==null && x.F.Manager.Calls==0);
expect(click(x,1)==1 && x.Screen.Calls==1 && !x.F.Policy.m.LocalAccepted);
expect(click(x,current)==25 && x.F.Manager.Calls==1 && x.F.Adapter.m.LocalChoice=="yes");
expect(click(x,current)==null && x.F.Manager.Calls==1);
local y=mk(), personal=dry(y).buttons[2].id;
expect(click(y,0)==0 && click(y,personal)==null && y.F.Manager.Calls==0 && !y.F.Policy.m.LocalAccepted);
local stale=mk(), token=dry(stale).buttons[2].id;
stale.F.Offer.m.ActiveScreen.ID="Task";
expect(click(stale,token)==null && !stale.F.Policy.m.LocalAccepted);
local bg=mk(), hidden=dry(bg).buttons[2].id;
bg.V.invalidate(bg.Screen);
expect(click(bg,hidden)==null && bg.F.Manager.Calls==0);
local solo=mk();
expect(solo.V.decorate(solo.Screen,solo.Data,solo.F.Offer,null,"Share")==solo.Data);
print("BB_COOP_SHARED_BANDIT_EVENT_OVERLAY_DRY_PASS\n");
