// Scope-bound victory lifecycle. The tactical scene supplies a native result,
// the transport compares it, and the local world commits only its own rows.
this.coop_scoped_victory_flow <- {
    m={ Ctx=null, Armed=false, Reported=false, Confirmed=false, Closed=false, Applied=false,
        Survivors=null, Credit=null, Request=null, Result=null, Routed=false },

    function arm( _root, _ctx )
    {
        if (this.m.Ctx != null || _ctx == null || (_ctx.Role != "party_A" && _ctx.Role != "party_B")) return false;
        local codec=this.new("scripts/coop_encounter_snapshot");
        if (!codec.boundedDecimal(_ctx.Encounter,"18446744073709551615") || _ctx.Encounter == "0" ||
            !codec.boundedDecimal(_ctx.Opponent,"2147483647") || _ctx.Opponent == "0") return false;
        if (_root.coopNativeLocalPartyId() != _ctx.Role ||
            (_ctx.Role == "party_A" && _root.coopNativeArmScopedVictoryInbox() != "READY")) return false;
        this.m.Ctx=_ctx;
        this.m.Armed=true;
        return true;
    },

    function acceptNative( _root, _rows, _entities, _const, _gate, _assets, _flags, _retreatRoster=null, _swaps=null )
    {
        local ctx=this.m.Ctx, native=_entities.getCombatResult();
        local routed=native == _const.Tactical.CombatResult.EnemyRetreated;
        if (!this.m.Armed || this.m.Result != null || _gate == null || _gate.m.BattleId != ctx.Encounter ||
            _gate.m.LocalCompany != ctx.Role || _gate.m.LastEpoch == "0" ||
            (!routed && native != _const.Tactical.CombatResult.EnemyDestroyed) ||
            _assets.getMoney() != ctx.Money) return false;
        local codec=this.new("scripts/coop_encounter_snapshot"), view=codec.decode(_root.coopNativeEncounterSnapshot());
        if (view == null || view.A.Id != ctx.Encounter || view.B.Id != ctx.Encounter ||
            view.A.Opponent != ctx.Opponent || view.B.Opponent != ctx.Opponent ||
            view.A.Authority != "party_B" || view.B.Authority != "party_B") return false;
        local proof=this.new("scripts/coop_scoped_survivor_state").capture(_rows,_retreatRoster);
        if (proof == null) return false;
        local seed=_root.coopNativeSessionSeed();
        local finalDigest=(proof.Digest*3+(routed ? 2 : 1))%65521;
        local doc="WV1;seed="+seed+";id="+ctx.Encounter+
            ";opponent="+ctx.Opponent+";epoch="+_gate.m.LastEpoch+";digest="+finalDigest+";nonce=91";
        local request={Role=ctx.Role,Seed=seed,Encounter=ctx.Encounter,Opponent=ctx.Opponent,
            Receipt=doc,Total=routed && !("LocationLoot" in ctx && ctx.LocationLoot) ? [0,0,0,0] : ctx.Loot};
        local payout=this.new("scripts/coop_scoped_campaign_payout"), tx=payout.prepare(request,_assets,_flags);
        if (tx == null || payout.apply(request,tx,view,_assets,_flags) != null ||
            _assets.getMoney() != ctx.Money) return false;
        this.m.Routed=routed;
        proof.Swaps <- _swaps == null ? [] : clone _swaps;
        this.m.Survivors=proof;
        this.m.Request=request;
        this.m.Credit=tx;
        this.m.Result=doc;
        return true;
    },

    function readyToReturn( _root )
    {
        if (this.m.Result == null || this.m.Closed) return false;
        if (this.m.Ctx.Role == "party_B" && !this.m.Reported)
        {
            if (_root.coopNativePublishScopedVictory(this.m.Result) != "QUEUED") return false;
            this.m.Reported=true;
        }
        if (this.m.Ctx.Role == "party_A" && !this.m.Confirmed)
        {
            local received=_root.coopNativeTakeGuestScopedVictory();
            if (received == "UNAVAILABLE") return false;
            if (received != this.m.Result || _root.coopNativeConfirmScopedVictory(received) != "ACK")
                throw "scoped-victory-peer-result-differs";
            this.m.Confirmed=true;
        }
        local view=this.new("scripts/coop_encounter_snapshot").decode(_root.coopNativeEncounterSnapshot());
        if (view == null || view.A.Id != "0" || view.B.Id != "0") return false;
        this.m.Closed=true;
        return true;
    },

    function settleOwn( _root, _roster, _assets, _flags )
    {
        if (!this.m.Closed || this.m.Applied || _assets.getMoney() != this.m.Ctx.Money) return null;
        local view=this.new("scripts/coop_encounter_snapshot").decode(_root.coopNativeEncounterSnapshot());
        if (view == null || view.A.Id != "0" || view.B.Id != "0") return null;
        local survivor=this.new("scripts/coop_scoped_survivor_state");
        local role=this.m.Ctx.Role, before=_roster.getAll(), settled=this.m.Survivors.By[role];
        if (before.len() != settled.len()) return null;
        local kit=this.new("scripts/coop_scoped_kit_order"), swaps=[];
        local undo=function() {
            for (local i=swaps.len()-1;i>=0;--i)
                if (!kit.exchange(swaps[i].Actor,swaps[i].Bag,this.Const)) throw "scoped-swap-rollback";
        }.bindenv(this);
        foreach (s in this.m.Survivors.Swaps)
        {
            if (s.Owner != role) continue;
            local i=s.Slot-1;
            if (i < 0 || i >= before.len()) { undo(); return null; }
            if ("Fallen" in settled[i]) continue;
            local actor=before[i], items=actor.getItems(), main=items.getItemAtSlot(this.Const.ItemSlot.Mainhand);
            local spare=s.Bag < items.getUnlockedBagSlots() ? items.getItemAtBagSlot(s.Bag) : null;
            if (actor.getID() != settled[i].Id || main == null || spare == null ||
                main.ClassNameHash != s.Before || spare.ClassNameHash != s.After ||
                !kit.exchange(actor,s.Bag,this.Const)) { undo(); return null; }
            swaps.push({Actor=actor,Bag=s.Bag});
        }
        local localPlan=survivor.prepareOwn(this.m.Survivors,role,_roster);
        if (localPlan == null || !survivor.apply(localPlan)) { undo(); return null; }
        local payout=this.new("scripts/coop_scoped_campaign_payout");
        local paid=payout.apply(this.m.Request,this.m.Credit,view,_assets,_flags);
        if (paid == null)
        {
            survivor.rollback(localPlan);
            undo();
            return null;
        }
        // Death is committed only after both native clients agreed on the win
        // and this local payout has been accepted. Failure cannot write a save.
        if (!survivor.removeFallen(localPlan,_roster)) return null;
        this.m.Applied=true;
        return { Paid=paid, Local=localPlan };
    }
};
