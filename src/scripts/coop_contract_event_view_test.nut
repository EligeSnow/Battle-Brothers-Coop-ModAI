dofile("src/scripts/coop_contract_event_view.nut");
local module=coop_contract_event_view;
function need(c,m){if(!c)throw m;}
local role="party_A", refresh=0, invites=0, chooses=0, stock=0,
    root={coopNativeLocalPartyId=@()role}, contract={m={ActiveScreen={ID="Overview"}}}, manager={
        m={LastShown=contract},getActiveContract=@()null};
local policy={objectiveKey=@(o) o.Key}, s={isVisible=@()true,isAnimating=@()false};
s.setdelegate({m={IsContract=true}});
need(s.m.IsContract && !("m" in s),"model the game's inherited screen state");
local c={m={World={Contracts=manager},Stage="IDLE",Policy=null,Contract=null,Proposal=null},
    objective=@(p,j) {Key="town,ruin"},policy=@()policy,
    render=function(screen,data,event,label){if(this.m.Stage!="CHOOSE" || this.m.Contract!=event)return data;
        local d=clone data;d.buttons=clone data.buttons;d.buttons.push({id=16384,text=label});return d;},
    inviteFromUI=function(screen,x){++invites;this.m.Contract=x;this.m.Stage="ADVERTISING";return true;},
    selectGuestOfferFromUI=function(screen,x){++chooses;this.m.Contract=x;return true;},
    buttonFromUI=function(screen,id,stockFn,managerFn){return stockFn.call(screen,id);},
    screenHidden=@(screen) null,
    tick=function(){if(this.m.Stage=="ADVERTISING")this.m.Stage="CHOOSE";return this.m.Stage;}};
local view=clone module;view.m=clone view.m;
local labels={Invite="Invite",Select="Consider invitation",Accept="Accept shared"};
need(view.attach(c,root,function(screen,event){++refresh;},labels),"attach");
local stockFn=function(_id){++stock;return _id;}, raw={buttons=[{id=0,text="Accept alone"}]};
local d=view.render(s,raw,contract), invite=d.buttons[1].id;
need(raw.buttons.len()==1 && invites==0 && view.press(s,0,stockFn,null)==0,"normal acceptance unchanged");
need(view.press(s,invite+1,stockFn,null)==null && invites==0,"no stale click");
need(view.press(s,invite,stockFn,null)==true && invites==1 && refresh==0,"invite explicit without acceptance");
need(view.tick(s)=="CHOOSE" && refresh==1 && view.render(s,raw,contract).buttons[1].id==16384,"ordinary refresh");
role="party_B"; c.m.Policy=policy;c.m.Proposal={Key="town,ruin"};c.m.Contract=null;
local pick=view.render(s,raw,contract).buttons[1].id;
view.hidden(s);
need(view.press(s,pick,stockFn,null)==null && chooses==0,"hidden screen invalidated");
pick=view.render(s,raw,contract).buttons[1].id;
need(view.press(s,pick,stockFn,null)==true && chooses==1 && refresh==2,"guest opts in through real action");
need(view.render(s,raw,contract).buttons[1].id==16384 && stock==1,"shared button separate from stock");
print("BB_COOP_CONTRACT_EVENT_VIEW=PASS\n");
