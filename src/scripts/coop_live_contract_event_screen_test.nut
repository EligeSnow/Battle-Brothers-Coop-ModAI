local events=[],root=this;
this.inherit <- function(originalPath, sub)
{
    if(originalPath!="scripts/ui/screens/world/world_event_screen") throw "wrong stock class";
    sub.World <- {Contracts={processInput=function(a){events.push("manager:"+a);}}};
    sub.getroottable <- @()root;
    sub.world_event_screen <- {
        convertEventToUIData=@(e) {Event=e},
        onButtonPressed=function(i){events.push("stock:"+i);},
        onScreenHidden=function(){events.push("hidden");}
    };
    return sub;
};
dofile("src/scripts/coop_live_contract_event_screen.nut");
local s=coop_live_contract_event_screen;
s.onButtonPressed(0);
if(events[0]!="stock:0" || s.convertEventToUIData("stock").Event!="stock") throw "default stock behavior";
this.CoopLiveContractView <- {
    render=function(screen,d,e){if(screen!=s || d.Event!=e) throw "wrong event";return {Extra=e};},
    press=function(screen,i,vanilla,mgr){
        if(i==99) return vanilla.call(screen,1);
        events.push("co-op:"+i);
    },
    hidden=function(screen){if(screen!=s)throw "wrong screen";events.push("clear");}
};
if(s.convertEventToUIData("offer").Extra!="offer") throw "authored panel passed";
s.onButtonPressed(123);s.onButtonPressed(99);s.onScreenHidden();
if(events[1]!="co-op:123" || events[2]!="stock:1" || events[3]!="clear" || events[4]!="hidden")
    throw "slot dispatch";
print("BB_COOP_AUTHORED_CONTRACT_EVENT_SCREEN=PASS\n");
