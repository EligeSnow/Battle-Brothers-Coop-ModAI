// Serializes one mutually acknowledged tactical order at a time. All native
// network entry points belong to the current co-op session, not to the input UI.
this.coop_scoped_action_channel <- {
    m={ Role=null, Battle=null, Seed=null, Controls=null, Flight=null },

    function configure( _role, _battle, _seed, _controls )
    {
        local codec=this.new("scripts/coop_encounter_snapshot");
        if (this.m.Controls != null || _controls == null || _controls.m.Ctx == null ||
            _controls.m.Ctx.Role != _role || _controls.m.Ctx.Battle != _battle ||
            !codec.boundedDecimal(_seed,"18446744073709551615") || _seed == "0") return false;
        this.m.Role=_role;
        this.m.Battle=_battle;
        this.m.Seed=_seed;
        this.m.Controls=_controls;
        return true;
    },

    function choose( _kind, _actor, _tile, _skill, _tactical, _const )
    {
        return this.m.Controls != null && this.m.Flight == null &&
            this.m.Controls.choose(_kind,_actor,_tile,_skill,_tactical,_const);
    },

    function guestHeader( _q )
    {
        return "TA1;seed="+this.m.Seed+";battle="+this.m.Battle+";epoch="+_q.Epoch+
            ";company=party_B;slot="+_q.Slot+";nonce="+_q.Nonce;
    },

    function guestRequest( _order )
    {
        local q=_order.Query, a=q.Actor;
        if (q.Owner != "party_B") return null;
        local msg=this.guestHeader(q);
        if (_order.Kind == "turn") return msg+";kind=end-turn";
        if (_order.Kind == "wait") return msg+";kind=wait-turn";
        if (_order.Kind == "reload") return msg+";kind=reload-bolt";
        if (_order.Kind == "swap") return msg+";kind=swap-main;bag="+q.Skill;
        if (_order.Kind == "retreat")
        {
            local pieces=this.new("scripts/coop_encounter_snapshot").pieces(_order.Wire,59);
            if (pieces.len() != 7 || pieces[5].find("at=") != 0 || pieces[6].find("edge=") != 0) return null;
            local pos=this.new("scripts/coop_encounter_snapshot").pieces(pieces[5].slice(3),44);
            if (pos.len() != 2) return null;
            return msg+";kind=retreat-edge;x="+pos[0]+";y="+pos[1]+";"+pieces[6];
        }
        if (_order.Kind == "stance")
            return msg+";kind=stance;skill="+q.Skill+";ap="+a.getActionPoints()+";fat="+a.getFatigue();
        local x=q.Target.SquareCoords, from=a.getTile().SquareCoords;
        local cost=";ap="+a.getActionPoints()+";fat="+a.getFatigue();
        if (_order.Kind == "move")
            return msg+";kind=move;fromX="+from.X+";fromY="+from.Y+";x="+x.X+";y="+x.Y+cost;
        if (_order.Kind == "melee")
        {
            local packet=msg+";kind=attack;skill="+q.Skill+";x="+x.X+";y="+x.Y+";hp="+q.Target.getEntity().getHitpoints()+cost;
            if (q.Skill == "actives.shoot_bolt")
            {
                local parsed=this.new("scripts/coop_encounter_snapshot").pieces(_order.Wire,59);
                if (parsed.len() != 13 || parsed[11].find("ammo=") != 0 || parsed[12] != "loaded=1") return null;
                packet+=";"+parsed[11];
            }
            return packet;
        }
        return null;
    },

    function guestOrder( _text, _tactical, _const )
    {
        local c=this.m.Controls, codec=this.new("scripts/coop_encounter_snapshot");
        if (typeof _text != "string" || _text.len() > 200) return null;
        local f=codec.pieces(_text,59);
        if (f.len() < 8 || f[0] != "TA1" || f[6].find("nonce=") != 0 ||
            !codec.boundedDecimal(f[6].slice(6),"2147483647")) return null;
        local actor=_tactical.TurnSequenceBar.getActiveEntity();
        local kind=null, skill=null, xy=null, tile=null;
        if (f[7] == "kind=end-turn" && f.len() == 8) kind="turn";
        if (f[7] == "kind=wait-turn" && f.len() == 8) kind="wait";
        if (f[7] == "kind=reload-bolt" && f.len() == 8) kind="reload";
        if (f[7] == "kind=swap-main" && f.len() == 9 && f[8].find("bag=") == 0 &&
            codec.boundedDecimal(f[8].slice(4),"15"))
        {
            kind="swap";
            skill=f[8].slice(4).tointeger();
        }
        if (f[7] == "kind=retreat-edge" && f.len() == 11) kind="retreat";
        if (f[7] == "kind=move" && f.len() == 14){kind="move";xy=10;}
        if (f[7] == "kind=attack" && (f.len() == 14 || f.len() == 15) && f[8].find("skill=") == 0)
        {
            kind="melee";
            skill=f[8].slice(6);
            xy=9;
        }
        if (f[7] == "kind=stance" && f.len() == 11 && f[8].find("skill=") == 0)
        {
            kind="stance";
            skill=f[8].slice(6);
            if (actor == null) return null;
            tile=actor.getTile();
        }
        if (kind == null) return null;
        if (xy != null)
        {
            if (f[xy].find("x=") != 0 || f[xy+1].find("y=") != 0 ||
                !codec.boundedDecimal(f[xy].slice(2),"255") || !codec.boundedDecimal(f[xy+1].slice(2),"255"))
                return null;
            local x=f[xy].slice(2).tointeger(), y=f[xy+1].slice(2).tointeger(), size=_tactical.getMapSize();
            if (size == null || x >= size.X || y >= size.Y) return null;
            tile=_tactical.getTileSquare(x,y);
        }
        local q=c.query(actor,actor,f[6].slice(6).tointeger(),tile,skill);
        if (q == null || q.Owner != "party_B") return null;
        local wire=c.proposal(kind,q,_tactical,_const);
        if (wire == null) return null;
        local order=c.verify(wire,_tactical,_const);
        return order == null || this.guestRequest(order) != _text ? null : order;
    },

    function envelope( _tag )
    {
        return "NPSB1;rev=0;"+_tag+";seed="+this.m.Seed+";battle="+this.m.Battle+";";
    },

    function aftermath( _report )
    {
        local p=_report.After, kind=_report.Kind;
        if (kind == "swap") return p.AP+","+p.Fat+","+p.Main+","+p.Spare;
        if (kind == "reload") return p.AP+","+p.Fat+","+p.Ammo;
        if (kind == "move") return p.X+","+p.Y+","+p.AP+","+p.Fat+("Reaction" in p ? ","+p.Reaction : "");
        if (kind == "stance") return p.AP+","+p.Fat+","+p.Effect;
        if (kind == "melee")
            return p.AP+","+p.Fat+","+p.HP+","+p.Head.tointeger()+","+p.Body.tointeger()+
                ("Ammo" in p ? ","+p.Ammo+","+(p.Loaded ? 1 : 0) : "")+
                ("TargetState" in p ? ","+p.TargetState : "");
        if (kind == "turn") return p.Owner+":"+p.Slot+","+p.Epoch;
        if (kind == "wait") return p.Owner+":"+p.Slot+","+p.Epoch+","+p.WaitState;
        if (kind == "retreat") return p.Out+","+p.X+","+p.Y+","+p.Edge+","+p.Next+","+p.Epoch;
        return null;
    },

    function receipt( _report, _recap )
    {
        // Exact result comparison is also made by the guest on the returned
        // host document. This bounded checksum is only a ready/verified signal.
        local n=0, combined=_report.Order.Wire+";"+_recap;
        for (local i=0;i<combined.len();++i) n=(n*31+combined[i])%65521;
        local q=_report.Order.Query, peer=clone q;
        if (q.Owner != "party_B") peer.Slot=1;
        return this.guestHeader(peer)+";kind=ai-receipt;ap=0;fat=0;stamp="+n;
    },

    function startFlight( _wire, _time )
    {
        this.m.Flight={ Wire=_wire, At=_time.getRealTimeF(), RequestSent=false,
            Revision=null, Begun=false, Report=null, ResultRevision=null, Compared=false, FinalSent=false, ReleaseRevision=null };
        return this.m.Flight;
    },

    function tick( _root, _tactical, _const, _time, _seedStrike=null )
    {
        local c=this.m.Controls;
        if (c == null) return null;
        local host=this.m.Role == "party_A", flight=this.m.Flight, choice=c.pending();
        local commit=this.envelope("SCOPED_PLAYER1"), outcome=this.envelope("SCOPED_RESULT1");
        if (flight == null)
        {
            if (choice != null) flight=this.startFlight(choice.Wire,_time);
            else if (host)
            {
                local received=c.m.Retreat == null ? "UNAVAILABLE" : _root.coopNativeTakeGuestRetreat();
                if (received == "UNAVAILABLE") received=_root.coopNativeTakeGuestTactical();
                if (received == "UNAVAILABLE") return null;
                local checked=this.guestOrder(received,_tactical,_const);
                if (checked == null) throw "scoped-action-invalid-guest-order";
                flight=this.startFlight(checked.Wire,_time);
            }
            else
            {
                local received=_root.coopNativeNextNpcEntityStream();
                if (received == "UNAVAILABLE") return null;
                if (received.find(commit) != 0) throw "scoped-action-foreign-order";
                flight=this.startFlight(received.slice(commit.len()),_time);
                if (!c.begin(flight.Wire,_tactical,_const,_time,_seedStrike)) throw "scoped-action-replica-rejected";
                flight.Begun=true;
            }
        }
        if (_time.getRealTimeF()-flight.At > 18.0) throw "scoped-action-timeout";
        if (!flight.Begun)
        {
            if (host)
            {
                if (flight.Revision == null)
                {
                    local publish=_root.coopNativePublishNpcEntityStream(commit+flight.Wire);
                    if (publish.slice(0,7) == "QUEUED:") flight.Revision=publish.slice(7);
                    return null;
                }
                if (_root.coopNativeNpcEntityStreamAckedRevision() != flight.Revision) return null;
            }
            else
            {
                if (!flight.RequestSent)
                {
                    local request=this.guestRequest(choice);
                    if (request == null) throw "scoped-action-invalid-local-request";
                    flight.RequestSent=_root.coopNativePublishGuestTactical(request) == "QUEUED";
                    return null;
                }
                local incoming=_root.coopNativeNextNpcEntityStream();
                if (incoming == "UNAVAILABLE") return null;
                if (incoming != commit+flight.Wire) throw "scoped-action-host-order-differs";
            }
            if (!c.begin(flight.Wire,_tactical,_const,_time,_seedStrike)) throw "scoped-action-start-rejected";
            flight.Begun=true;
        }
        if (flight.Report == null) flight.Report=c.tick(_tactical,_const,_time);
        if (flight.Report == null) return null;
        local recap=this.aftermath(flight.Report);
        if (recap == null) throw "scoped-action-unknown-aftermath";
        local doc=outcome+flight.Wire+";result="+recap, ack=this.receipt(flight.Report,recap);
        local release=this.envelope("SCOPED_RELEASE1")+flight.Wire;
        if (host)
        {
            if (flight.ResultRevision == null)
            {
                local submitted=_root.coopNativePublishNpcEntityStream(doc);
                if (submitted.slice(0,7) == "QUEUED:") flight.ResultRevision=submitted.slice(7);
                return null;
            }
            if (!flight.Compared)
            {
                if (_root.coopNativeNpcEntityStreamAckedRevision() != flight.ResultRevision) return null;
                local got=_root.coopNativeTakeGuestTactical();
                if (got == "UNAVAILABLE") return null;
                if (got != ack) throw "scoped-action-result-not-confirmed";
                flight.Compared=true;
            }
            if (flight.ReleaseRevision == null)
            {
                local sent=_root.coopNativePublishNpcEntityStream(release);
                if (sent.slice(0,7) == "QUEUED:") flight.ReleaseRevision=sent.slice(7);
                return null;
            }
            if (_root.coopNativeNpcEntityStreamAckedRevision() != flight.ReleaseRevision) return null;
        }
        else
        {
            if (!flight.Compared)
            {
                local got=_root.coopNativeNextNpcEntityStream();
                if (got == "UNAVAILABLE") return null;
                if (got != doc) throw "scoped-action-native-outcome-differs";
                flight.Compared=true;
            }
            if (!flight.FinalSent)
            {
                if (_root.coopNativePublishGuestTactical(ack) == "QUEUED") flight.FinalSent=true;
                return null;
            }
            local finished=_root.coopNativeNextNpcEntityStream();
            if (finished == "UNAVAILABLE") return null;
            if (finished != release) throw "scoped-action-release-differs";
        }
        this.m.Flight=null;
        return flight.Report;
    }
};
