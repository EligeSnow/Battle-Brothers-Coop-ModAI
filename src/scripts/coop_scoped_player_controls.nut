// Shared scoped-battle input adapter. It does not publish, receive or trust
// packets itself: only the active host-signed coordinator may call begin().
this.coop_scoped_player_controls <- {
    m={Ctx=null, Step=null, Melee=null, Bandage=null, Net=null, BreakFree=null, Footwork=null, Kit=null, Offhand=null, Turn=null, Retreat=null, Choice=null, Busy=null,
       NextNonce=0, LastByOwner=null},

    function configure( _ctx )
    {
        if (this.m.Ctx != null || _ctx == null || _ctx.Gate == null || !_ctx.Gate.validU64(_ctx.Battle) ||
            _ctx.Battle == "0" || _ctx.Gate.m.BattleId != _ctx.Battle ||
            _ctx.Gate.m.LocalCompany != _ctx.Role || _ctx.Rows == null || _ctx.Enemies == null)
            return false;
        this.m.Ctx=_ctx;
        this.m.Step=this.new("scripts/coop_scoped_native_step");
        this.m.Melee=this.new("scripts/coop_scoped_melee_order");
        this.m.Turn=this.new("scripts/coop_scoped_turn_handoff");
        if ("AllowBandage" in _ctx && _ctx.AllowBandage) this.m.Bandage=this.new("scripts/coop_scoped_bandage_order");
        if (("AllowHostNet" in _ctx && _ctx.AllowHostNet) || ("AllowGuestNet" in _ctx && _ctx.AllowGuestNet)) this.m.Net=this.new("scripts/coop_scoped_throw_net_order");
        if ("AllowPlayerBreakFree" in _ctx && _ctx.AllowPlayerBreakFree)
            this.m.BreakFree=this.new("scripts/coop_scoped_break_free_order");
        if ("AllowKitActions" in _ctx && _ctx.AllowKitActions) this.m.Kit=this.new("scripts/coop_scoped_kit_order");
        if ("AllowOffhandDagger" in _ctx && _ctx.AllowOffhandDagger==true)
            this.m.Offhand=this.new("scripts/coop_scoped_offhand_order");
        if ("AllowRetreat" in _ctx && _ctx.AllowRetreat) this.m.Retreat=this.new("scripts/coop_scoped_retreat_order");
        if("ArsenalFootworkQA" in _ctx && _ctx.ArsenalFootworkQA)
            this.m.Footwork=this.new("scripts/coop_scoped_footwork_order");
        this.m.LastByOwner={};
        return true;
    },

    function ownRow( _actor )
    {
        if (_actor == null) return null;
        local found=null;
        foreach (row in this.m.Ctx.Rows)
            if (row.Actor != null && row.Actor.getID() == _actor.getID())
            {
                if (found != null) return null;
                found=row;
            }
        return found;
    },

    function targetRow( _tile )
    {
        if (_tile == null || _tile.IsEmpty) return null;
        local a=_tile.getEntity(), found=null;
        if (a == null) return null;
        foreach (row in this.m.Ctx.Enemies)
            if (row.Actor != null && row.Actor.getID() == a.getID())
            {
                if (found != null) return null;
                found=row;
            }
        return found;
    },

    function query( _actor, _active, _nonce, _targetTile, _skill )
    {
        local ctx=this.m.Ctx, row=this.ownRow(_actor), enemy=this.targetRow(_targetTile);
        if (row == null) return null;
        return { Gate=ctx.Gate, Battle=ctx.Battle, Epoch=ctx.Gate.m.LastEpoch, Owner=row.Company,
            Slot=row.Slot, Rows=ctx.Rows, Actor=_actor, Active=_active, Nonce=_nonce, Target=_targetTile,
            TargetTile=_targetTile, Skill=_skill, Enemies=ctx.Enemies,
            TargetSlot=enemy == null ? 0 : enemy.Slot,
            AllowHostExtendedStances="AllowHostExtendedStances" in ctx && ctx.AllowHostExtendedStances,
            AllowGuestExtendedStances="AllowGuestExtendedStances" in ctx && ctx.AllowGuestExtendedStances,
            AllowHostBow="AllowHostBow" in ctx && ctx.AllowHostBow && row.Company=="party_A",
            AllowGuestBow="ArsenalGuestBowQA" in ctx && ctx.ArsenalGuestBowQA && row.Company=="party_B",
            ArsenalBowVariantsQA="ArsenalBowVariantsQA" in ctx && ctx.ArsenalBowVariantsQA,
            ArsenalUtilityQA="ArsenalUtilityQA" in ctx && ctx.ArsenalUtilityQA,
            ArsenalThrowQA="ArsenalThrowQA" in ctx && ctx.ArsenalThrowQA,
            ArsenalSpearShieldQA="ArsenalSpearShieldQA" in ctx && ctx.ArsenalSpearShieldQA,
            ArsenalStaffSlingQA="ArsenalStaffSlingQA" in ctx && ctx.ArsenalStaffSlingQA,
            ArsenalGoblinStakeQA="ArsenalGoblinStakeQA" in ctx && ctx.ArsenalGoblinStakeQA,
            ArsenalHostCascadeQA="ArsenalHostCascadeQA" in ctx && ctx.ArsenalHostCascadeQA,
            ArsenalHandgonneQA="ArsenalHandgonneQA" in ctx && ctx.ArsenalHandgonneQA,
            ArsenalLightningQA="ArsenalLightningQA" in ctx && ctx.ArsenalLightningQA,
            ArsenalPassiveQA="ArsenalPassiveQA" in ctx && ctx.ArsenalPassiveQA,
            ArsenalDrumsQA="ArsenalDrumsQA" in ctx && ctx.ArsenalDrumsQA,
            AllowHostNet="AllowHostNet" in ctx && ctx.AllowHostNet && row.Company=="party_A",
            AllowGuestNet="AllowGuestNet" in ctx && ctx.AllowGuestNet && row.Company=="party_B",
            AllowReinforcedNet="AllowReinforcedNet" in ctx && ctx.AllowReinforcedNet,
            AllowPlayerBreakFree="AllowPlayerBreakFree" in ctx && ctx.AllowPlayerBreakFree,
            AllowFootwork="ArsenalFootworkQA" in ctx && ctx.ArsenalFootworkQA &&
                (row.Company=="party_A" || (row.Company=="party_B" && row.Slot==1 &&
                    "ArsenalHandgonneQA" in ctx && ctx.ArsenalHandgonneQA)),
            AllowDirectGear="AllowDirectGear" in ctx && ctx.AllowDirectGear && row.Company=="party_A",
            AllowOffhandDagger=this.m.Offhand!=null,
            AllowBoundedHandgonneReload="AllowBoundedHandgonneReload" in ctx && ctx.AllowBoundedHandgonneReload,
            AllowSplitMan="AllowSplitMan" in ctx && ctx.AllowSplitMan && row.Company == "party_A" };
    },

    function proposal( _kind, _q, _tactical, _const )
    {
        if (_q == null) return null;
        if (_kind == "move")
        {
            local p=this.m.Step.plan(_q,_tactical,_const);
            return p == null ? null : p.Wire;
        }
        if (_kind == "melee" && (_q.Skill != "actives.shoot_bolt" ||
             ("AllowBoundedCrossbow" in this.m.Ctx && this.m.Ctx.AllowBoundedCrossbow)))
        {
            local p=this.m.Melee.plan(_q,_const);
            return p == null ? null : p.Wire;
        }
        if (_kind == "net" && this.m.Net != null)
        {
            local p=this.m.Net.plan(_q,_const);
            return p==null ? null : p.Wire;
        }
        if (_kind == "bandage" && this.m.Bandage != null)
        {
            local p=this.m.Bandage.plan(_q,_const.ItemSlot);
            return p == null ? null : p.Wire;
        }
        if(_kind=="footwork"&&this.m.Footwork!=null)
        {
            local p=this.m.Footwork.plan(_q,_tactical,_const);
            return p==null?null:p.Wire;
        }
        if(_kind=="stance"&&_q.Skill=="actives.drums_of_war")
        {
            if(!("ArsenalDrumsQA" in _q)||!_q.ArsenalDrumsQA)return null;
            return this.new("scripts/coop_arsenal_drums_evidence_qa").proposal(_q,_tactical,_const);
        }
        if (_kind == "stance")
        {
            if(_q.Skill=="actives.break_free" && this.m.BreakFree==null) return null;
            local p=_q.Skill=="actives.break_free" ? this.m.BreakFree.plan(_q,_const) : this.m.Melee.planStance(_q);
            return p == null ? null : p.Wire;
        }
        if ((_kind=="off-equip" || _kind=="off-store") && this.m.Offhand!=null)
        {
            local p=this.m.Offhand.plan(_kind,_q,_const);
            return p==null ? null : p.Wire;
        }
        if ((_kind == "swap" || _kind == "reload" || _kind == "reload-powder") && this.m.Kit != null)
        {
            local p=this.m.Kit.plan(_kind,_q,_const);
            return p == null ? null : p.Wire;
        }
        if (_kind == "turn" || _kind == "wait") return this.m.Turn.prepare(_q,_tactical.TurnSequenceBar,_kind == "wait");
        if (_kind == "retreat" && this.m.Retreat != null)
        {
            local p=this.m.Retreat.plan(_q,_tactical,this.m.Ctx);
            return p == null ? null : p.Wire;
        }
        return null;
    },

    function choose( _kind, _actor, _tile, _skill, _tactical, _const, _hand=null )
    {
        if (this.m.Ctx == null || this.m.Busy != null || this.m.Choice != null ||
            this.m.NextNonce >= 2147483647) return false;
        local active=_tactical.TurnSequenceBar.getActiveEntity();
        local q=this.query(_actor,active,this.m.NextNonce+1,_tile,_skill);
        if (q == null || q.Owner != this.m.Ctx.Role) return false;
        if(_hand!=null)
        {
            if(_kind!="melee" || _skill!="actives.stab" || (_hand!="main" && _hand!="off")) return false;
            q.FirstHand <- _hand;
        }
        local wire=this.proposal(_kind,q,_tactical,_const);
        if (wire == null) return false;
        this.m.NextNonce=q.Nonce;
        this.m.Choice={ Kind=_kind, Query=q, Wire=wire };
        return true;
    },

    function pending() { return this.m.Choice; },

    function pendingNativeRepel()
    {
        local b=this.m.Busy;
        if(b==null||b.Order.Kind!="melee"||!("Before" in b.Order)||b.Order.Before==null||
           !("Utility" in b.Order.Before)||b.Order.Before.Utility==null)return null;
        local u=b.Order.Before.Utility;
        return u.Kind=="actives.repel"&&"NativeResult" in u&&u.NativeResult==true?u:null;
    },

    // Track local UI acceptance separately from committing authenticated action.
    function verify( _wire, _tactical, _const )
    {
        local fixtureDrums=this.m.Ctx!=null&&"ArsenalDrumsQA" in this.m.Ctx&&this.m.Ctx.ArsenalDrumsQA&&
            typeof _wire=="string"&&_wire.find("SU1;")==0&&_wire.find(";skill=actives.drums_of_war;")!=null;
        if (this.m.Ctx == null || typeof _wire != "string" || _wire.len() > (fixtureDrums?2048:360) ||
            this.m.Busy != null || _tactical.Entities.isCombatFinished()) return null;
        local codec=this.new("scripts/coop_encounter_snapshot"), f=codec.pieces(_wire,59);
        local kind=null, nonceAt=null, targetAt=null, skill=null, hand=null;
        if ((f.len() == 10 || f.len() == 11) && f[0] == "SM1"){kind="move"; nonceAt=4; targetAt=6;}
        else if ((f.len() >= 11 && (f.len() <= 13 || (f.len() == 14 && f[11].find("berserk=") == 0))) && f[0] == "SA1" && f[6].find("skill=") == 0)
        {
            kind="melee"; nonceAt=5; targetAt=8; skill=f[6].slice(6);
            if(f.len()>11 && f[11].find("pair=")==0)
            {
                local request=this.new("scripts/coop_dual_melee_wire").requested(f);
                if(request==null || request.Slot==null) return null;
                hand=request.Slot;
            }
        }
        else if(f.len()==10 && f[0]=="SF1" && this.m.Footwork!=null)
        {
            kind="footwork";nonceAt=4;targetAt=6;skill="actives.footwork";
        }
        else if (f.len() == 11 && f[0] == "SN1")
        {
            kind="net"; nonceAt=5; targetAt=6; skill="actives.throw_net";
        }
        else if (f.len() == 11 && f[0] == "SB1")
        {
            kind="bandage"; nonceAt=5; targetAt=7; skill="actives.bandage_ally";
        }
        else if ((f.len() == 8 || f.len() == 9) && f[0] == "SU1" && f[5].find("skill=") == 0)
        {
            kind="stance"; nonceAt=4; skill=f[5].slice(6);
        }
        else if ((f.len() == 11 || f.len() == 13) && f[0] == "SK1")
        {
            nonceAt=4;
            if ((f[5]=="kind=reload" || f[5]=="kind=reload-powder") && f[6]=="bag=-" && f.len()==11)
                kind=f[5].slice(5);
            if (f[5] == "kind=swap" && f.len() == 13 && f[6].find("bag=") == 0 &&
                codec.boundedDecimal(f[6].slice(4),"15"))
            {
                kind="swap";
                skill=f[6].slice(4).tointeger();
            }
        }
        else if (f.len()==12 && f[0]=="SD1" && this.m.Offhand!=null &&
                 (f[5]=="kind=off-equip" || f[5]=="kind=off-store") && f[6].find("bag=")==0 &&
                 codec.boundedDecimal(f[6].slice(4),"15"))
        {
            kind=f[5].slice(5); nonceAt=4; skill=f[6].slice(4).tointeger();
        }
        else if (f.len() == 6 && f[0] == "ST1")
        {
            if (f[5] == "kind=end-turn") kind="turn";
            else if (f[5] == "kind=wait-turn") kind="wait";
            nonceAt=4;
        }
        else if (f.len() == 7 && f[0] == "SR1"){kind="retreat"; nonceAt=4;}
        if (kind == null || f[nonceAt].find("nonce=") != 0 ||
            !codec.boundedDecimal(f[nonceAt].slice(6),"2147483647")) return null;
        local nonce=f[nonceAt].slice(6).tointeger(), tile=null;
        if (targetAt != null)
        {
            if (f[targetAt].find("to=") != 0) return null;
            local xy=codec.pieces(f[targetAt].slice(3),44);
            if (xy.len() != 2 || !codec.boundedDecimal(xy[0],"255") || !codec.boundedDecimal(xy[1],"255")) return null;
            local x=xy[0].tointeger(), y=xy[1].tointeger(), size=_tactical.getMapSize();
            if (size == null || x >= size.X || y >= size.Y) return null;
            tile=_tactical.getTileSquare(x,y);
        }
        local active=_tactical.TurnSequenceBar.getActiveEntity();
        if (kind == "stance" && active != null) tile=active.getTile();
        local q=this.query(active,active,nonce,tile,skill);
        if(q!=null && hand!=null) q.FirstHand <- hand;
        if (q == null || (q.Owner in this.m.LastByOwner && this.m.LastByOwner[q.Owner] >= nonce) ||
            this.proposal(kind,q,_tactical,_const) != _wire) return null;
        if (q.Owner == this.m.Ctx.Role && (this.m.Choice == null || this.m.Choice.Wire != _wire)) return null;
        return { Kind=kind, Query=q, Wire=_wire };
    },

    function begin( _wire, _tactical, _const, _time, _fixtureSeed=null )
    {
        local order=this.verify(_wire,_tactical,_const);
        if (order == null) return false;
        local q=order.Query, ok=false;
        if (order.Kind == "move") ok=this.m.Step.begin(q,_wire,_tactical,_const,_time,_fixtureSeed);
        if (order.Kind == "turn" || order.Kind == "wait")
        {
            if (order.Kind == "wait" && _fixtureSeed != null) _fixtureSeed(_wire);
            ok=this.m.Turn.commit(q,_wire,_tactical.TurnSequenceBar,order.Kind == "wait",_time.getRound());
        }
        if(order.Kind=="footwork")
        {
            order.Footwork<-this.m.Footwork.begin(q,_tactical,_const,_wire,_time.getRealTimeF());
            ok=order.Footwork!=null;
        }
        if (order.Kind == "retreat") ok=this.m.Retreat.begin(q,_wire,_tactical,this.m.Ctx);
        if (order.Kind == "swap" || order.Kind == "reload" || order.Kind == "reload-powder")
        {
            order.KitResult <- this.m.Kit.apply(order.Kind,q,_const,_wire);
            ok=order.KitResult != null;
        }
        if (order.Kind=="off-equip" || order.Kind=="off-store")
        {
            order.KitResult <- this.m.Offhand.apply(order.Kind,q,_const,_wire);
            ok=order.KitResult!=null;
        }
        if (order.Kind == "net")
        {
            order.NetBefore <- this.m.Net.begin(q,_const,_wire,_fixtureSeed);
            ok=order.NetBefore != null;
        }
        if (order.Kind == "bandage")
        {
            order.BandageResult <- this.m.Bandage.apply(q,_const.ItemSlot,_wire);
            ok=order.BandageResult != null;
        }
        if (order.Kind == "stance")
        {
            order.Before <- q.Skill=="actives.drums_of_war"
                ? this.new("scripts/coop_arsenal_drums_evidence_qa").apply(q,_tactical,_const)
                : q.Skill=="actives.break_free" ? this.m.BreakFree.begin(q,_const,_wire,_fixtureSeed) :
                this.m.Melee.applyStance(q,_wire,_fixtureSeed);
            ok=order.Before != null;
        }
        if (order.Kind == "melee")
        {
            order.Before <- this.m.Melee.apply(q,_wire,_const,_fixtureSeed);
            ok=order.Before != null;
        }
        if (!ok) return false;
        if (!(q.Owner in this.m.LastByOwner)) this.m.LastByOwner[q.Owner] <- q.Nonce;
        else this.m.LastByOwner[q.Owner]=q.Nonce;
        if (q.Owner == this.m.Ctx.Role) this.m.Choice=null;
        this.m.Busy={Order=order,At=_time.getRealTimeF()};
        return true;
    },

    function tick( _tactical, _const, _time )
    {
        local busy=this.m.Busy;
        if (busy == null) return null;
        if (_time.getRealTimeF()-busy.At > 10.0)
        {
            if("Before" in busy.Order&&busy.Order.Before!=null&&"Utility" in busy.Order.Before&&busy.Order.Before.Utility!=null)
            {
                local p=busy.Order.Before,u=p.Utility,t=p.Target;
                this.logWarning("BB_ARSENAL_UTILITY_TIMEOUT kind="+u.Kind+
                    " native="+("NativeResult" in u?u.NativeResult:"none")+
                    " ap="+p.AP+":"+p.Actor.getActionPoints()+
                    " moving="+_tactical.getNavigator().isTravelling(t)+
                    " virtual="+_time.hasEventScheduled(this.TimeUnit.Virtual)+
                    " tile="+(t.isPlacedOnMap()?t.getTile().SquareCoords.X+":"+t.getTile().SquareCoords.Y:"none")+
                    " before="+("X" in u.Before?u.Before.X+":"+u.Before.Y:"none")+
                    " ready="+(u.Kind=="actives.repel"&&this.new("scripts/coop_arsenal_utility_order_evidence_qa").readyFlatRepel(u))+
                    " nativeTravel="+("NativeTravelContinues" in u?u.NativeTravelContinues:"not-started"));
            }
            throw "scoped-control-timeout kind="+busy.Order.Kind;
        }
        local order=busy.Order, after=null;
        if (order.Kind == "swap" || order.Kind == "reload" || order.Kind == "reload-powder") after=order.KitResult;
        if (order.Kind=="off-equip" || order.Kind=="off-store") after=order.KitResult;
        if (order.Kind == "bandage") after=order.BandageResult;
        if (order.Kind == "net" && _time.getRealTimeF()-busy.At>=0.35)
        {
            after=this.m.Net.verify(order.NetBefore,_const);
            if(after==null) throw "scoped-ordinary-net-postcondition";
        }
        if(order.Kind=="footwork")
        {
            if(_time.getRealTimeF()-busy.At<0.35)return null;
            after=this.m.Footwork.finish(order.Footwork,_tactical,_const,_time.getRealTimeF());
            if(after==null&&this.m.Footwork.m.Frozen)throw "scoped-arsenal-footwork-native-proof-differs";
            if(after!=null)_tactical.TurnSequenceBar.updateEntity(order.Query.Actor.getID());
        }
        if (order.Kind == "move") after=this.m.Step.tick(_tactical,_time,_const);
        if (order.Kind == "turn" || order.Kind == "wait") after=this.m.Turn.next(_tactical.TurnSequenceBar,this.m.Ctx.Enemies,_const,_time.getRound());
        if (order.Kind == "retreat") after=this.m.Retreat.next(_tactical,this.m.Ctx);
        if (order.Kind == "stance")
        {
            local p=order.Before;
            if(order.Query.Skill=="actives.drums_of_war")
            {
                if(_time.getRealTimeF()-busy.At<0.25)return null;
                local hits=this.new("scripts/coop_arsenal_drums_evidence_qa").finish(p,_const);
                if(hits==null)throw "scoped-drums-native-proof-differs";
                after={AP=p.AP,Fat=p.Fat,Effect="effects.drums_of_war",DrumsProof=hits};
            }
            else if(order.Query.Skill=="actives.break_free")
            {
                if(_time.getRealTimeF()-busy.At<0.25) return null;
                after=this.m.BreakFree.finish(p);
                if(after==null) throw "scoped-player-break-free-postcondition";
            }
            else
            {
                local fat=p.Actor.getFatigue();
                if (p.Actor.getActionPoints() < p.AP && p.Actor.getSkills().hasSkill(p.Effect) &&
                    (!p.Recover || (fat<=p.Fat && (p.Fat<2 || fat<p.Fat))))
                    after={AP=p.Actor.getActionPoints(),Fat=fat,Effect=p.Effect};
            }
        }
        if (order.Kind == "melee")
        {
            local previous=order.Before;
            local hp=previous.Target.getHitpoints();
            local head=previous.Target.getArmor(_const.BodyPart.Head), body=previous.Target.getArmor(_const.BodyPart.Body);
            local sling="StaffSling" in previous?previous.StaffSling:null,slingProof=null;
            if(sling!=null)
            {
                if(!sling.Arrived||previous.Actor.getSkills().isBusy()||
                    _time.hasEventScheduled(this.TimeUnit.Virtual)||_time.getRealTimeF()-busy.At<1.5)return null;
                slingProof=this.new("scripts/coop_arsenal_sling_origin_qa").finishHost(sling);
                if(slingProof==null)throw "scoped-staff-sling-native-proof-differs";
            }
            local spear="SpearShield" in previous?previous.SpearShield:null,spearProof=null;
            if(spear!=null)
            {
                if(!spear.Arrived||_time.getRealTimeF()-busy.At<0.6)return null;
                spearProof=this.new("scripts/coop_arsenal_throw_spear_shield_qa").finish(spear);
                if(spearProof==null||head.tointeger()!=previous.Head||body.tointeger()!=previous.Body)
                    throw "scoped-spear-shield-native-proof-differs";
            }
            local cascade="Cascade" in previous?previous.Cascade:null,cascadeProof=null;
            if(cascade!=null)
            {
                if(previous.Actor.getSkills().isBusy()||cascade.Hits.len()<3)return null;
                if(!("CascadeHits" in previous))
                {
                    local hits=this.new("scripts/coop_arsenal_cascade_witness_qa").finish(cascade);
                    if(hits==null)throw "scoped-cascade-native-result-differs";
                    previous.CascadeHits<-hits;
                }
                cascadeProof="";
                foreach(h in previous.CascadeHits)
                    cascadeProof+=(cascadeProof==""?"":"|")+(h.Hit?1:0)+":"+h.Before.HP+":"+h.After.HP+":"+
                        h.Before.Head.tointeger()+":"+h.After.Head.tointeger()+":"+h.Before.Body.tointeger()+":"+h.After.Body.tointeger();
            }
            local stake="Stake" in previous?previous.Stake:null,stakeProof=null;
            if(stake!=null)
            {
                // A verified strike may be followed by the stock navigator.
                // Don't read its end position while move callbacks are pending.
                if(_time.hasEventScheduled(this.TimeUnit.Virtual)||_time.getRealTimeF()-busy.At<1.6)return null;
                local e="StakeOutcome" in previous?previous.StakeOutcome:
                    this.new("scripts/coop_arsenal_goblin_stake_receipt_qa").finish(stake,_tactical.getNavigator());
                if(e==null)throw "scoped-goblin-stake-native-proof-differs";
                if(e.Pending)return null;
                if(!("StakeOutcome" in previous))previous.StakeOutcome<-e;
                stakeProof=(e.Hit?1:0)+":"+e.BeforeHP+":"+e.AfterHP+":"+
                    e.BeforeHead.tointeger()+":"+e.AfterHead.tointeger()+":"+e.BeforeBody.tointeger()+":"+e.AfterBody.tointeger()+":"+
                    e.Reserve+":"+e.Proof;
            }
            local gun="Handgonne" in previous?previous.Handgonne:null,gunProof=null;
            if(gun!=null)
            {
                if(!gun.Opening.Done||previous.Actor.getSkills().isBusy()||
                    _time.hasEventScheduled(this.TimeUnit.Virtual))return null;
                local w=this.new("scripts/coop_arsenal_handgonne_witness_qa");
                if(!w.stockPaid(gun.Opening))throw "scoped-handgonne-stock-ammunition-differs";
                gunProof=w.rosterProof(gun.Opening.Impact,gun.Roster);
                if(gunProof==null)throw "scoped-handgonne-ordered-target-receipt-differs";
                gunProof="powder:"+gun.Opening.Reserve+",loaded:0,targets:"+gunProof;
            }
            local light="Lightning" in previous?previous.Lightning:null,lightProof=null;
            if(light!=null)
            {
                if(_time.hasEventScheduled(this.TimeUnit.Virtual)||previous.Actor.getSkills().isBusy())return null;
                local e="LightningOutcome" in previous?previous.LightningOutcome:
                    this.new("scripts/coop_arsenal_lightbringer_lightning_qa").finish(light);
                if(e==null)throw "scoped-lightbringer-native-chain-differs";
                if(e.Pending)return null;
                if(!("LightningOutcome" in previous))previous.LightningOutcome<-e;
                lightProof=e.Slash?"1":"0";
                foreach(x in e.Effects)
                    lightProof+="|"+x.Slot+":"+x.Roll+":"+x.Before.HP+":"+x.After.HP+":"+x.Before.Head+":"+x.After.Head+
                        ":"+x.Before.Body+":"+x.After.Body;
            }
            local thrown="Thrown" in previous && previous.Thrown!=null;
            local throwCount=null, ranged=previous.Weapon != null || thrown;
            if(thrown)
            {
                if(previous.Actor.getSkills().isBusy()||_time.hasEventScheduled(this.TimeUnit.Virtual)||
                    _time.getRealTimeF()-busy.At<1.5)return null;
                throwCount=this.new("scripts/coop_arsenal_owner_throw_evidence_qa").after(previous.Actor,previous.Thrown,_const);
                if(throwCount==null)throw "scoped-throw-stock-debit-differs";
            }
            local bow="Bow" in previous && previous.Bow;
            // A legal shot may miss. Wait for stock virtual events and the
            // unloaded weapon, not for target damage that might never occur.
            if (ranged && !thrown && ((!bow && previous.Weapon.isLoaded()) ||
                (bow && (previous.Ammo.getAmmo()!=previous.Count-1 || previous.Actor.getSkills().isBusy())) ||
                _time.hasEventScheduled(this.TimeUnit.Virtual) ||
                _time.getRealTimeF()-busy.At < 1.5)) return null;
            local secondary="Secondary" in previous && previous.Secondary;
            local flatRepel=secondary&&"Utility" in previous&&previous.Utility!=null&&
                previous.Utility.Kind=="actives.repel";
            if(flatRepel)
            {
                // prepare allowed only a neighboring destination within one
                // height level: vanilla uses flat teleport, not a fall callback.
                // Do not wait on unrelated global cosmetic events.
                if(_time.getRealTimeF()-busy.At<0.65||
                    !this.new("scripts/coop_arsenal_utility_order_evidence_qa").readyFlatRepel(previous.Utility))return null;
            }
            else if (secondary && (_tactical.getNavigator().IsTravelling ||
                _time.hasEventScheduled(this.TimeUnit.Virtual) ||
                _time.getRealTimeF()-busy.At < 0.65)) return null;
            local refunded=this.m.Melee.sawStockBerserkRefund(previous);
            if ((previous.Actor.getActionPoints() < previous.AP || refunded) && _time.getRealTimeF()-busy.At >= 0.35)
            {
                after={ AP=previous.Actor.getActionPoints(), Fat=previous.Actor.getFatigue(),
                    HP=hp, Head=head, Body=body };
                if(refunded) after.BerserkRefund <- true;
                if(spearProof!=null)after.SpearShieldProof<-spearProof;
                if(slingProof!=null)after.StaffSlingProof<-slingProof;
                if(stakeProof!=null)after.GoblinStakeProof<-stakeProof;
                if(cascadeProof!=null)after.CascadeProof<-cascadeProof;
                if(gunProof!=null)after.HandgonneProof<-gunProof;
                if(lightProof!=null)after.LightningProof<-lightProof;
                if (secondary)
                {
                    local state=this.m.Melee.secondaryState(previous.Target);
                    if (state == null) return null;
                    after.TargetState <- state;
                    if("DirectGear" in previous && previous.DirectGear!=null)
                    {
                        local gear=previous.DirectGear;
                        if(previous.Actor.getItems().getItemAtSlot(_const.ItemSlot.Mainhand)!=gear.Item)
                            throw "scoped-direct-gear-changed-during-stock-action";
                        local effect=this.new("scripts/coop_scoped_direct_weapon_proof").changes(previous,after,gear.IgnoresArmor);
                        if(effect==null) throw "scoped-direct-weapon-effect-differs";
                        after.WeaponEffect <- effect;
                    }
                    if("Utility" in previous && previous.Utility!=null)
                    {
                        local proof=this.new("scripts/coop_arsenal_utility_order_evidence_qa").finish(previous.Utility);
                        if(proof==null)throw "scoped-utility-native-proof-differs";
                        after.UtilityProof<-proof;
                    }
                    if ("SplitShield" in previous && previous.SplitShield)
                    {
                        local proof=this.new("scripts/coop_split_shield_evidence").defender(previous.Target,_const);
                        if (proof==null) return null;
                        after.ShieldState <- proof.Token;
                    }
                }
                if (ranged)
                {
                    if(thrown) after.ThrowAmmo<-throwCount;
                    else if(bow) after.Arrows <- previous.Ammo.getAmmo().tointeger();
                    else
                    {
                        after.Ammo <- previous.Ammo.getAmmo().tointeger();
                        after.Loaded <- previous.Weapon.isLoaded();
                    }
                }
            }
        }
        if (after == null) return null;
        this.m.Busy=null;
        return { Kind=order.Kind, Order=order, After=after };
    }
};
