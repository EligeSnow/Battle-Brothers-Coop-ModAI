// Replay one witnessed flat AI movement leg through the stock navigator.
// Reaction-bearing or unprovable paths belong to a separate action receipt.
this.coop_scoped_ai_move <- {
    function flatStep(actor,from,to,k){
        return actor!=null&&actor.isAlive()&&actor.isPlacedOnMap()&&from!=null&&to!=null&&
            actor.getTile().ID==from.ID&&to.IsEmpty&&from.getDistanceTo(to)==1&&from.Level==to.Level&&
            to.Type!=k.Tactical.TerrainType.Impassable&&!actor.getCurrentProperties().IsRooted&&
            !actor.getCurrentProperties().IsStunned&&!from.hasZoneOfControlOtherThan(actor.getAlliedFactions());
    },
    function safe(actor,from,to,ctx,k){
        if(!this.flatStep(actor,from,to,k)||ctx==null||!("Rows" in ctx)||ctx.Rows==null)return false;
        local known=0;
        foreach(row in ctx.Rows){
            local unit=row.Actor;
            if(unit==null||!unit.isAlive()||!unit.isPlacedOnMap()||unit.isAlliedWith(actor)||
               unit.getTile().getDistanceTo(to)!=1)continue;
            if(unit.onMovementInZoneOfControl(actor,true))return false;
            if(unit.isExertingZoneOfControl())++known;
        }
        // Never omit an unknown opposing control or its potential reaction.
        return to.getZoneOfControlCountOtherThan(actor.getAlliedFactions())<=known;
    },
    function routeLeg(actor,from,to,ctx,k,level){
        if(actor==null||!actor.isAlive()||!actor.isPlacedOnMap()||from==null||to==null||
           !to.IsEmpty||from.getDistanceTo(to)!=1||to.Level-from.Level!=level||
           (level>actor.getMaxTraversibleLevels()||level< -actor.getMaxTraversibleLevels())||
           to.Type==k.Tactical.TerrainType.Impassable||actor.getCurrentProperties().IsRooted||
           actor.getCurrentProperties().IsStunned||ctx==null||ctx.Rows==null||
           from.hasZoneOfControlOtherThan(actor.getAlliedFactions()))return false;
        local known=0;
        foreach(row in ctx.Rows){
            local a=row.Actor;
            if(a==null||!a.isAlive()||!a.isPlacedOnMap()||a.isAlliedWith(actor)||a.getTile().getDistanceTo(to)!=1)continue;
            if(a.onMovementInZoneOfControl(actor,true))return false;
            if(a.isExertingZoneOfControl())++known;
        }
        // A route has no interactive reaction. A possible hostile control
        // earlier in the path is also rejected by the next leg's source.
        return to.getZoneOfControlCountOtherThan(actor.getAlliedFactions())<=known;
    },

    function stockRouteSettings(a,nav){
        local s=nav.createSettings();
        s.ActionPointCosts=a.getActionPointCosts();s.FatigueCosts=a.getFatigueCosts();
        s.ActionPointCostPerLevel=a.getLevelActionPointCost();s.FatigueCostPerLevel=a.getLevelFatigueCost();
        s.MaxLevelDifference=a.getMaxTraversibleLevels();s.FatigueCostFactor=0.0;
        s.AlliedFactions=a.getAlliedFactions();s.Faction=a.getFaction();
        s.AllowZoneOfControlPassing=false;s.ZoneOfControlCost=0;
        return s;
    },

    function startRoute(root,tactical,time,k,ctx,codec,expected,afterKey,read,done){
        local a=ctx.Enemy,nav=tactical.getNavigator(),kit=this;
        if(expected==null||!expected.Closed||expected.Path.len()<1||typeof read!="function"||
           typeof done!="function"||nav.isTravelling(a)||"CoopScopedGuestAiRoute" in root)return null;
        local from=a.getTile(),end=tactical.getTileSquare(expected.Last.X,expected.Last.Y),s=this.stockRouteSettings(a,nav);
        if(!codec.same(codec.pointOf(from),expected.Origin)||!codec.same(codec.pointOf(end),expected.Last)||
           !nav.findPath(from,end,s,0))return null;
        local cost=nav.getCostForPath(a,s,a.getActionPoints(),a.getFatigueMax()-a.getFatigue());
        if(!cost.IsComplete||cost.Tiles!=expected.Path.len()||cost.End==null||cost.End.ID!=end.ID||
           cost.IsMissingActionPoints||cost.IsMissingFatigue||cost.ActionPointsRequired!=expected.StartingAP-expected.AP){
            nav.clearPath();return null;
        }
        local v={Seen=codec.start(expected.Origin,a.getActionPoints(),a.getFatigue()),
            At=time.getRealTimeF(),Fault=false,Released=false,Closed=false,
            Owns=@(x) x!=null && x.getID()==a.getID() && ctx.Gate.m.LastEpoch==ctx.Epoch &&
                ctx.Gate.m.ActiveActorId==a.getID() && ctx.Gate.m.BattleId==ctx.Battle};
        v.Step<-function(x,to,level,original){
            local i=v.Seen.Path.len(),p=codec.pointOf(to),w=i<expected.Path.len()?expected.Path[i]:null,
                q=v.Seen.Last,prev=tactical.getTileSquare(q.X,q.Y);
            if(v.Closed||v.Fault||!v.Owns(x)||w==null||!codec.same(p,w.To)||w.Level!=level||
                !kit.routeLeg(x,prev,to,ctx,k,level)){v.Fault=true;return false;}
            local ok=original.call(x,to,level);
            if(!ok||x.getActionPoints()!=w.AP||x.getFatigue()!=w.Fat||
                !codec.append(v.Seen,p,level,x.getActionPoints(),x.getFatigue(),true))v.Fault=true;
            return ok&&!v.Fault;
        };
        v.Battle<-ctx.Battle;
        root.CoopScopedGuestAiRoute<-v;
        local close=function(){
            v.Closed=true;
            if("CoopScopedGuestAiRoute" in root&&root.CoopScopedGuestAiRoute==v)delete root.CoopScopedGuestAiRoute;
        };
        v.Close<-close;
        return {Poll=function(){
            try{
                if(v.Closed||v.Fault||!a.isAlive()||time.getRealTimeF()-v.At>12.0)
                    throw "scoped-ai-guest-native-route-timeout-or-step";
                a.onUpdate();
                if(!v.Released)v.Released=!nav.travel(a,a.getActionPoints(),a.getFatigueMax()-a.getFatigue());
                if(v.Fault)throw "scoped-ai-guest-native-route-step";
                if(!v.Released||nav.isTravelling(a)||a.isPlayingRenderAnimation())return null;
                if(codec.finish(v.Seen,codec.pointOf(a.getTile()),a.getActionPoints(),a.getFatigue())==null||
                   !codec.equivalent(expected,v.Seen)||read()!=afterKey)throw "scoped-ai-guest-native-route-state";
                close();
                tactical.TurnSequenceBar.updateEntity(a.getID());
                return done();
            }catch(e){close();throw e;}
        },Close=close};
    },

    function point(tile){local v=tile.SquareCoords;return v.X+","+v.Y;},
    function start(expected,actor,from,to,tactical,k,time,read,done,reaction=null){
        if(typeof expected!="string"||typeof read!="function"||typeof done!="function"||
            !this.flatStep(actor,from,to,k))return null;
        if(reaction!=null&&(typeof reaction!="table"||!("Plan" in reaction)||!("Arm" in reaction)||
           !("Hit" in reaction)||typeof reaction.Arm!="function"||typeof reaction.Hit!="bool"||
           reaction.Plan.Mover!=actor||reaction.Plan.From.ID!=from.ID||reaction.Plan.To.ID!=to.ID))return null;
        local nav=tactical.getNavigator();
        if(nav.isTravelling(actor))return null;
        local s=nav.createSettings();
        s.ActionPointCosts=actor.getActionPointCosts();s.FatigueCosts=actor.getFatigueCosts();
        s.ActionPointCostPerLevel=actor.getLevelActionPointCost();s.FatigueCostPerLevel=actor.getLevelFatigueCost();
        s.MaxLevelDifference=actor.getMaxTraversibleLevels();s.FatigueCostFactor=k.Movement.FatigueCostFactor;
        s.AlliedFactions=actor.getAlliedFactions();s.Faction=actor.getFaction();
        s.AllowZoneOfControlPassing=reaction!=null;s.ZoneOfControlCost=reaction==null?0:4;
        if(!nav.findPath(from,to,s,0))return null;
        s.ZoneOfControlCost=0;
        local ap=actor.getActionPoints(),fat=actor.getFatigue(),cost=nav.getCostForPath(actor,s,ap,actor.getFatigueMax()-fat);
        if(!cost.IsComplete||cost.Tiles!=1||cost.End==null||cost.End.ID!=to.ID||
           cost.IsMissingActionPoints||cost.IsMissingFatigue||cost.ActionPointsRequired<1||cost.ActionPointsRequired>ap){
            nav.clearPath();return null;
        }
        local close=reaction==null?null:reaction.Arm();
        if(reaction!=null&&close==null){nav.clearPath();return null;}
        local at=time.getRealTimeF(),complete=false,released=false;
        return {Poll=function(){
            try{
                if(complete||time.getRealTimeF()-at>12.0||!actor.isAlive()||!actor.isPlacedOnMap())
                    throw "scoped-ai-guest-native-travel-timeout";
                if(reaction!=null&&reaction.Plan.Result==true)
                {
                    if(reaction.Plan.Finished==false)throw "scoped-ai-guest-native-recoil-wrong-finish";
                    if(reaction.Plan.Finished==null)return null;
                    if(reaction.Plan.Finished.ID!=from.ID||reaction.Plan.Finished.AP!=actor.getActionPoints()||
                       reaction.Plan.Finished.Fat!=actor.getFatigue())throw "scoped-ai-guest-native-recoil-finish-state";
                    released=true;
                }
                else{
                    actor.onUpdate();
                    if(!released)released=!nav.travel(actor,actor.getActionPoints(),actor.getFatigueMax()-actor.getFatigue());
                }
                if(!released||nav.isTravelling(actor)||actor.isPlayingRenderAnimation())return null;
                if(close!=null)close();
                local end=reaction!=null&&reaction.Hit?from:to;
                if((reaction!=null&&reaction.Plan.Result!=reaction.Hit)||actor.getTile().ID!=end.ID||
                   read()!=expected||actor.getActionPoints()!=ap-cost.ActionPointsRequired||actor.getFatigue()<=fat)
                    throw "scoped-ai-guest-native-travel-result";
                complete=true;
                tactical.TurnSequenceBar.updateEntity(actor.getID());
                return done();
            }catch(e){if(close!=null)close();throw e;}
        },Close=close};
    }
};
