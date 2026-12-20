// Production coordinator for confirmed location trophies. It negotiates
// real stock, then hands the authenticated lane to the actual result screen.
this.coop_trophy_live_runtime <- {
    m={Root=null,Tactical=null,State=null,Codec=null,Commands=null,Stock=null,Mux=null,
        Life=null,Agreement=null,Started=false,Frozen=false,InitializingAt=null,Journal=null},
    function start(_root,_tactical,_state,_mux,_journal)
    {
        local m=this.m;
        if(m.Root!=null || _root==null || _tactical==null || _state==null || _mux==null ||
            _journal==null || !_mux.ready()) return false;
        foreach(k in ["verifiedStock","readPrior","readCommitted"])
            if(!(k in _journal) || typeof _journal[k]!="function") return false;
        local stock=_tactical.new("scripts/coop_item_claim_stock_factory"),
            codec=_tactical.new("scripts/coop_item_trophy_split"),
            commands=_tactical.new("scripts/coop_item_claim_wire"),
            life=_tactical.new("scripts/coop_item_trophy_lifecycle"),
            judge=_tactical.new("scripts/coop_trophy_live_agreement"),self=this;
        if(!stock.configureLive(function(path){return _tactical.new(path);},_tactical.IO,_tactical.Const,
            _journal.verifiedStock.bindenv(_journal)) || !stock.configureCodec(codec)) return false;
        m.Root=_root;m.Tactical=_tactical;m.State=_state;m.Codec=codec;m.Commands=commands;m.Stock=stock;
        m.Mux=_mux;m.Life=life;m.Agreement=judge;m.Journal=_journal;
        if(!life.configure(_root,{
            Wire=commands,Codec=codec,
            Victory=function(r,s){return self.confirmed(r,s);},
            Agreement=function(r,s,scope,text){
                return judge.m.Stage=="READY" && judge.m.Body==text && judge.m.Scope.Board==scope.Board &&
                    judge.m.Scope.Victory==scope.Victory;
            },
            Driver=function(scope,doc,rows,captured,leave){
                local d=_tactical.new("scripts/coop_item_trophy_screen_driver");
                return d.configure(_root,_tactical,_state,{Scope=scope,Document=doc,Codec=codec,
                    Commands=commands,Captured=captured,StageExit=leave}) ? d:null;
            },
            Preflight=function(r,s,scope,rows){
                if(!self.confirmed(r,s) || !_mux.ready() || _tactical.Stash==null ||
                   (!_tactical.Stash.isResizable() && _tactical.Stash.getNumberOfEmptySlots()<rows.len())) return null;
                local selected=[], active=life.m.Active;
                if(active==null || active.Scope.Board!=scope.Board) return null;
                foreach(r in rows) selected.push({Token=r.Token,Object=r.Object,Row=clone active.Rows[r.Serial-1]});
                return {Scope=clone scope,Rows=selected};
            },
            ReadPrior=_journal.readPrior.bindenv(_journal),
            ReadCommitted=_journal.readCommitted.bindenv(_journal)
        })) return false;
        local scope=life.scope(_root,_state);
        if(scope==null) return false;
        local d=scope.Role=="party_A" ? life.stockDecision(_root,_state):null;
        if(scope.Role=="party_A" && d==null) return false;
        local valid=function(s,doc){
            if(typeof doc!="string" || doc.len()>900) return false;
            local prefix="LTN1;seed="+s.Seed+";battle="+s.Battle+";site="+s.Site+";reason=";
            if(doc==prefix+"empty" || doc==prefix+"unsupported") return true;
            local rows=codec.decode(s.Seed,s.Battle,s.Site,doc);
            return rows!=null && rows.len()>0 && rows.len()<=32;
        };
        m.InitializingAt=_tactical.Time.getRealTimeF();
        return judge.configure(_root,_mux,scope,d==null ? null:d.Body,valid);
    },
    function confirmed(_root,_state)
    {
        local m=this.m;
        if(_root!=m.Root || _state!=m.State || _state.Flow==null ||
           !_state.Flow.m.Closed || _state.Flow.m.Ctx==null ||
           _state.Flow.m.Ctx.Role!=_state.Role || _state.Flow.m.Ctx.Encounter!=_state.Encounter ||
           _state.Flow.m.Ctx.Opponent!=_state.Opponent ||
           !_state.Flow.m.Result || _root.coopNativePeerLink()!="LIVE") return false;
        local s=m.Tactical.new("scripts/coop_encounter_snapshot").decode(_root.coopNativeEncounterSnapshot());
        return s!=null && s.A.Id=="0" && s.B.Id=="0";
    },
    function tick()
    {
        local m=this.m;
        if(m.Root==null || m.Frozen) return "FROZEN";
        if(!m.Started)
        {
            if(m.Tactical.Time.getRealTimeF()-m.InitializingAt>20.0)
            {m.Frozen=true;return "FROZEN";}
            local state=m.Agreement.tick(m.Life.scope(m.Root,m.State));
            if(state=="FROZEN"){m.Frozen=true;return "FROZEN";}
            if(state!="READY") return "WAIT";
            if(!m.Life.begin(m.Root,m.State,m.Agreement.m.Body)){m.Frozen=true;return "FROZEN";}
            m.Started=true;
        }
        local action=m.Life.policy(m.Root,m.State);
        if(action=="STOCK") return "STOCK";
        return m.Life.tick(m.Root,m.State);
    },
    function stockExit()
    {
        local m=this.m;
        return m.Started && !m.Frozen && m.Life.takeStockExit(m.Root,m.State);
    }
};
