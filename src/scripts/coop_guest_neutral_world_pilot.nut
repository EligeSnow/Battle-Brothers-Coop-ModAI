// Isolated paired QA only. The overlay supplies the stock confirmation
// dialogs. No scenario launch, faction change, reward or save from here.
this.coop_guest_neutral_world_pilot <- {
    m={Root=null,Role=null,Seed=null,Nom=null,Lane=null,Plans=null,Requests=null,
        Roster=null,Exchange=null,Reserve=null,Field=null,Catalog=null,Known=null,
        Stock=null,Proof=null,PlanWire=null,PlanSent=false,Serial=0,At=0.0,Asked=false,
        Arm=false,Pair=null,Receipt=null,Done=false,LastBattle=null},

    function configure(rt,nom,known,paired)
    {
        if(this.m.Root!=null || rt==null || nom==null || paired!=true) return false;
        local x=this.new("scripts/coop_guest_neutral_exchange"), lane=this.new("scripts/coop_guest_neutral_inbox");
        local stock=this.new("scripts/coop_neutral_field_scene_plan"), catalogue=stock.neutralCatalog(known);
        if(catalogue==null || !x.configure(rt,true) || !lane.configure(rt,true)) return false;
        local role=rt.coopNativeLocalPartyId(), seed=rt.coopNativeSessionSeed();
        local roster=this.new("scripts/coop_tactical_roster_manifest");
        if(!roster.configure(role,seed,true)) return false;
        this.m.Root=rt;this.m.Role=role;this.m.Seed=seed;this.m.Nom=nom;this.m.Lane=lane;
        this.m.Exchange=x;this.m.Stock=stock;this.m.Known=known;this.m.Catalog=catalogue;this.m.Roster=roster;
        this.m.Reserve=this.new("scripts/coop_guest_neutral_reservation");
        this.m.Requests=this.new("scripts/coop_guest_neutral_roster_pair");
        if(role=="party_B")
        {
            this.m.Plans=this.new("scripts/coop_world_plan_inbox");
            if(!this.m.Plans.configure(rt,true)) return false;
        }
        return true;
    },

    function stage(w,gn,tile,proof,roster,now)
    {
        local s=this.m, f=this.new("scripts/coop_guest_neutral_field_offer").resolve(w,gn,tile,s.Seed,s.Catalog);
        if(f==null || f.Serial<=s.Exchange.m.LastSerial || f.RosterRevision!=format("9%09d",f.Serial)) return false;
        local own=s.Roster.encodeLocal(f.RosterRevision,roster);
        if(!s.Requests.stage(s.Root,s.Role,s.Seed,f.RosterRevision,own,true,now)) return false;
        s.Field=f;s.Proof=proof;s.PlanWire=w;s.At=now;
        return true;
    },

    function nominate(ws,world,mirror,roster,now,log)
    {
        local s=this.m;
        if(!s.Nom.poll(s.Root,ws,world,mirror,now,true,s.Lane)) return false;
        local proof=s.Nom.take(s.Root,ws,world,mirror,now,true);
        if(proof==null) return false;
        local gn=s.Nom.m.LastReceived, serial=++s.Serial;
        local ht=s.Stock.roster(proof.NPC,s.Known), tile=proof.Tile;
        log("BB_GUEST_CTRL_QA_NOMINATION_CHECK id="+proof.NPC.getID()+
            " stockRoster="+(ht!=null)+" tile="+(tile!=null));
        if(ht==null || tile==null)
        {
            foreach(row in proof.NPC.getTroops())
                if(typeof row=="table" && "Script" in row)
                    log("BB_GUEST_CTRL_QA_STOCK_ROW script="+row.Script);
            return false;
        }
        local doc=this.new("scripts/coop_guest_neutral_field_offer").build(gn,serial,format("9%09d",serial),
            tile.TacticalType,!world.getTime().IsDaytime,ht,s.Catalog);
        return doc!=null && this.stage(doc,gn,tile,proof,roster,now);
    },

    function stageGuest(world,roster,now)
    {
        local s=this.m, nomination=s.Nom.m.LastSent;
        if(nomination==null || nomination.Seed!=s.Seed) return false;
        local p=s.Nom.decode(nomination.Wire);
        if(p==null || !world.isValidTile(p.X,p.Y)) return false;
        local wire=s.Plans.take(s.Root,"NEUTRAL_PLAN1",now);
        return wire!="UNAVAILABLE" && this.stage(wire,nomination.Wire,world.getTile(p.X,p.Y),null,roster,now);
    },


    function answer(serial,yes,now)
    {
        local s=this.m;
        if(s.Done || s.Field==null || s.Field.Serial!=serial || s.Pair==null || !s.Asked) return false;
        local ok=s.Role=="party_A" ? s.Exchange.chooseHost(yes,s.Pair,now) : s.Exchange.chooseGuest(yes,s.Pair,now);
        if(ok && s.Role=="party_A" && !yes) s.Done=true;
        return ok;
    },

    function status(kind)
    {
        return {Status=kind,Serial=this.m.Field.Serial,Opponent=this.m.Field.Opponent,
            Troops=this.m.Field.Troops.len()};
    },

    function admitted(p,view,now)
    {
        local s=this.m;
        local proof=p.Gate.launch(s.Role,view,s.Pair.A,s.Pair.B,s.Field.Opponents,now);
        if(proof==null) return null;
        s.Done=true;
        s.LastBattle={Encounter=proof.Encounter,Opponent=s.Field.Opponent,Serial=s.Field.Serial};
        local event=this.status("admitted");
        event.Encounter<-proof.Encounter;
        event.Field<-s.Field;
        event.Pair<-s.Pair;
        event.Admission<-proof;
        return event;
    },

    // Release only per-offer state after the same persistent patrol was
    // resolved on this role. Keep serial and lane history across encounters.
    function rearmAfterRout(returnGate,flow)
    {
        local s=this.m, last=s.LastBattle;
        if(!s.Done || last==null || s.Field==null || last.Serial!=s.Exchange.m.LastSerial ||
            !s.Exchange.available() || returnGate==null || !returnGate.m.Used ||
            flow==null || !flow.m.Closed || !flow.m.Applied || !flow.m.Routed || !flow.m.NoCredit ||
            flow.m.Ctx==null || flow.m.Ctx.Role!=s.Role || flow.m.Ctx.Encounter!=last.Encounter ||
            flow.m.Ctx.Opponent!=last.Opponent) return false;
        local t=returnGate.m.Ticket, rt=s.Root;
        if(t==null || t.Seed!=s.Seed || t.Role!=s.Role || t.Encounter!=last.Encounter || t.Opponent!=last.Opponent)
            return false;
        local e=this.new("scripts/coop_encounter_snapshot").decode(rt.coopNativeEncounterSnapshot());
        if(e==null || e.A.Id!="0" || e.B.Id!="0" || !s.Nom.rearm(rt,s.Role,s.Seed)) return false;
        s.Exchange.m.Ticket=null;
        s.Requests=this.new("scripts/coop_guest_neutral_roster_pair");
        s.Reserve=this.new("scripts/coop_guest_neutral_reservation");
        s.Field=null;s.Proof=null;s.PlanWire=null;s.PlanSent=false;s.At=0.0;
        s.Asked=false;s.Arm=false;s.Pair=null;s.Receipt=null;s.LastBattle=null;s.Done=false;
        return true;
    }

    function hostTick(ws,world,mirror,p,now)
    {
        local s=this.m, r=s.Root, g=p.Gate.m.Ticket;
        if(p.Offer!=null && g.Phase=="OFFERED" && s.Exchange.sent(p) && !g.Guest)
        {
            local vote=s.Lane.take(r,"GV1",now);
            if(vote!="UNAVAILABLE" && s.Exchange.receiveVote(vote,s.Pair,now))
            {
                if(g.Phase=="CANCELLED"){s.Done=true;return this.status("declined");}
                return this.status("vote");
            }
        }
        if(g.Phase=="RESERVED")
        {
            if(p.Receipt==null){s.Exchange.prepareReceipt(s.Pair,now);return this.status("reserved");}
            if(s.Exchange.sent(p)) return this.admitted(p,r.coopNativeEncounterSnapshot(),now);
        }
        else if(g.Host && g.Guest)
        {
            if(!s.Arm){s.Arm=r.coopNativeArmWorldEncounterInbox()=="READY";return null;}
            local w=r.coopNativeTakeGuestWorldEncounter();
            if(w=="UNAVAILABLE") return null;
            // QA isolates this receiver from siege and reinforcement producers.
            if(!s.Reserve.owns(w)){s.Done=true;return this.status("unrelated-request");}
            local target=s.Nom.refreshCandidate(r,ws,world,mirror,s.Field.Wire,s.Proof);
            if(target!=null && s.Stock.roster(target.NPC,s.Known)!=s.Field.Opponents) target=null;
            local decision=s.Reserve.dispatch(r,p.Gate,p.Serial,w,target,s.Pair.A,s.Pair.B,s.Field.Opponents,now,true);
            if(decision.Status!="reserved"){s.Done=true;return this.status(decision.Status);}
            s.Proof=target; // exact refreshed world object that was admitted
        }
        return null;
    },

    function guestTick(p,now)
    {
        local s=this.m, r=s.Root, g=p.Gate.m.Ticket, view=r.coopNativeEncounterSnapshot();
        if(g.Phase=="AWAITING_HOST_RESERVATION")
        {
            if(s.Receipt==null)
            {
                local w=s.Lane.take(r,"GA1",now);
                if(w!="UNAVAILABLE") s.Receipt=w;
            }
            if(s.Receipt!=null && p.Codec.applyReceipt(p.Gate,p.Serial,s.Receipt,view,now))
                return this.admitted(p,view,now);
        }
        else if(p.Offer==null)
        {
            local w=s.Lane.take(r,"GO1",now);
            if(w!="UNAVAILABLE" && s.Exchange.receiveOffer(w,s.Pair,now)) return this.status("offer");
        }
        else if(s.Exchange.sent(p))
        {
            if(s.Exchange.guestIntent(s.Reserve,s.Pair,view,now)) return this.status("intent");
            if(!p.SaidYes){s.Done=true;return this.status("declined");}
        }
        return null;
    },

    function tick(ws,world,mirror,now,promptReady,log)
    {
        local s=this.m,r=s.Root;
        if(s.Done || r==null || !s.Exchange.available()) return null;
        local roster=world.getPlayerRoster();
        if(s.Field==null)
        {
            local staged=s.Role=="party_A" ? this.nominate(ws,world,mirror,roster,now,log) : this.stageGuest(world,roster,now);
            return staged ? this.status("field") : null;
        }
        if(now<s.At || now-s.At>=12.0){s.Done=true;return this.status("expired");}
        if(s.Role=="party_A" && !s.PlanSent)
        {
            local w=r.coopNativePublishNpcEntityStream(s.PlanWire);
            s.PlanSent=typeof w=="string" && w.find("QUEUED:")==0;
            return null;
        }
        local own=s.Roster.encodeLocal(s.Field.RosterRevision,roster);
        if(s.Pair==null)
        {
            s.Pair=s.Requests.tick(r,own,now);
            if(s.Pair==null) return null;
            if(!s.Exchange.stage(s.Field,s.Pair,s.Catalog,now)){s.Done=true;return this.status("invalid-roster");}
            return this.status("paired");
        }
        local original=s.Role=="party_A"?s.Pair.A:s.Pair.B;
        local other=s.Role=="party_A"?r.coopNativeRemoteGuestRosterManifest():r.coopNativeRemoteRosterManifest();
        if(own!=original || other!=(s.Role=="party_A"?s.Pair.B:s.Pair.A)){s.Done=true;return this.status("roster-changed");}
        local p=s.Exchange.current(s.Pair,now);
        if(p==null){s.Done=true;return this.status("closed");}
        if(s.Asked==false && (s.Role=="party_A" || p.Offer!=null) && promptReady==true)
        {
            s.Asked=true;
            return this.status("dialog");
        }
        s.Exchange.flush(s.Pair,now);
        return s.Role=="party_A" ? this.hostTick(ws,world,mirror,p,now) : this.guestTick(p,now);
    }
};