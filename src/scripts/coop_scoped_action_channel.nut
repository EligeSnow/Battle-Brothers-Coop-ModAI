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

    function choose( _kind, _actor, _tile, _skill, _tactical, _const, _hand=null )
    {
        return this.m.Controls != null && this.m.Flight == null &&
            (_hand==null ? this.m.Controls.choose(_kind,_actor,_tile,_skill,_tactical,_const) :
             this.m.Controls.choose(_kind,_actor,_tile,_skill,_tactical,_const,_hand));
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
        if (_order.Kind == "reload-powder") return msg+";kind=reload-powder";
        if (_order.Kind == "swap") return msg+";kind=swap-main;bag="+q.Skill;
        if (_order.Kind=="off-equip" || _order.Kind=="off-store") return msg+";kind="+_order.Kind+";bag="+q.Skill;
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
        if (_order.Kind == "bandage")
            return msg+";kind=bandage;x="+x.X+";y="+x.Y;
        if(_order.Kind=="footwork")
        {
            if(!("AllowFootwork" in q)||!q.AllowFootwork)return null;
            return msg+";kind=footwork;x="+x.X+";y="+x.Y+cost;
        }
        if (_order.Kind == "net")
            return msg+";kind=throw-net;x="+x.X+";y="+x.Y+cost;
        if (_order.Kind == "move")
            return msg+";kind=move;fromX="+from.X+";fromY="+from.Y+";x="+x.X+";y="+x.Y+cost;
        if(_order.Kind=="melee"&&(q.Skill=="actives.throw_axe"||q.Skill=="actives.throw_javelin"||q.Skill=="actives.throw_balls"))
        {
            if(!("ArsenalThrowQA" in q)||!q.ArsenalThrowQA)return null;
            return this.new("scripts/coop_arsenal_owner_throw_evidence_qa").request(_order,msg,x.X,x.Y,cost);
        }
        if(_order.Kind=="melee"&&(q.Skill=="actives.quick_shot"||q.Skill=="actives.aimed_shot"))
        {
            if(!("AllowGuestBow" in q)||!q.AllowGuestBow)return null;
            return this.new("scripts/coop_arsenal_guest_bow_evidence_qa").request(_order,msg,x.X,x.Y,cost);
        }
        if (_order.Kind == "melee")
        {
            local packet=msg+";kind=attack;skill="+q.Skill+";x="+x.X+";y="+x.Y+";hp="+q.Target.getEntity().getHitpoints()+cost;
            if("FirstHand" in q)
            {
                if(q.Skill!="actives.stab" || (q.FirstHand!="main" && q.FirstHand!="off")) return null;
                packet+=";hand="+q.FirstHand;
            }
            if (q.Skill == "actives.shoot_stake" || q.Skill == "actives.fire_handgonne")
            {
                local capability=q.Skill=="actives.shoot_stake"?"ArsenalGoblinStakeQA":"ArsenalHandgonneQA";
                if(!(capability in q)||!q[capability])return null;
                local codec=this.new("scripts/coop_encounter_snapshot"), fields=codec.pieces(_order.Wire,59), token=null;
                for(local i=11;i+1<fields.len();++i)
                {
                    if(fields[i].find("ammo=")!=0)continue;
                    if(token!=null||fields[i+1]!="loaded=1"||!codec.boundedDecimal(fields[i].slice(5),"100")||
                        fields[i].slice(5)=="0")return null;
                    token=fields[i];
                }
                if(token==null)return null;
                packet+=";"+token;
            }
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
        local kind=null, skill=null, xy=null, tile=null, hand=null;
        if (f[7] == "kind=end-turn" && f.len() == 8) kind="turn";
        if (f[7] == "kind=wait-turn" && f.len() == 8) kind="wait";
        if (f[7] == "kind=reload-bolt" && f.len() == 8) kind="reload";
        if (f[7] == "kind=reload-powder" && f.len() == 8) kind="reload-powder";
        if (f[7] == "kind=swap-main" && f.len() == 9 && f[8].find("bag=") == 0 &&
            codec.boundedDecimal(f[8].slice(4),"15"))
        {
            kind="swap";
            skill=f[8].slice(4).tointeger();
        }
        if ((f[7]=="kind=off-equip" || f[7]=="kind=off-store") && f.len()==9 && f[8].find("bag=")==0 &&
            codec.boundedDecimal(f[8].slice(4),"15"))
        {
            kind=f[7].slice(5);
            skill=f[8].slice(4).tointeger();
        }
        if (f[7] == "kind=retreat-edge" && f.len() == 11) kind="retreat";
        if (f[7] == "kind=bandage" && f.len() == 10){kind="bandage";xy=8;skill="actives.bandage_ally";}
        if (f[7] == "kind=throw-net" && f.len() == 12){kind="net";xy=8;skill="actives.throw_net";}
        if(f[7]=="kind=footwork"&&f.len()==12){kind="footwork";xy=8;skill="actives.footwork";}
        if (f[7] == "kind=move" && f.len() == 14){kind="move";xy=10;}
        if (f[7] == "kind=attack" && (f.len() == 14 || f.len() == 15) && f[8].find("skill=") == 0)
        {
            kind="melee";
            skill=f[8].slice(6);
            if(f.len()==15 && skill=="actives.stab")
            {
                if(f[14]!="hand=main" && f[14]!="hand=off") return null;
                hand=f[14].slice(5);
            }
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
        if(hand!=null) q.FirstHand <- hand;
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
        if (kind=="off-equip" || kind=="off-store") return p.AP+","+p.Fat+","+p.Moved;
        if (kind == "reload" || kind == "reload-powder") return p.AP+","+p.Fat+","+p.Ammo;
        if (kind == "move") return p.X+","+p.Y+","+p.AP+","+p.Fat+("Reaction" in p ? ","+p.Reaction : "");
        if(kind=="melee"&&"StaffSlingProof" in p)
            return p.AP+","+p.Fat+","+p.HP+","+p.Head.tointeger()+","+p.Body.tointeger()+","+p.StaffSlingProof;
        if(kind=="melee"&&"LightningProof" in p)
            return p.AP+","+p.Fat+","+p.HP+","+p.Head.tointeger()+","+p.Body.tointeger()+","+p.LightningProof;
        if(kind=="melee"&&"HandgonneProof" in p)
            return p.AP+","+p.Fat+","+p.HP+","+p.Head.tointeger()+","+p.Body.tointeger()+","+p.HandgonneProof;
        if(kind=="melee"&&"CascadeProof" in p)
            return p.AP+","+p.Fat+","+p.HP+","+p.Head.tointeger()+","+p.Body.tointeger()+","+p.CascadeProof;
        if(kind=="melee"&&"GoblinStakeProof" in p)
            return p.AP+","+p.Fat+","+p.HP+","+p.Head.tointeger()+","+p.Body.tointeger()+","+p.GoblinStakeProof;
        if(kind=="melee"&&"SpearShieldProof" in p)
            return p.AP+","+p.Fat+","+p.HP+","+p.Head.tointeger()+","+p.Body.tointeger()+","+p.SpearShieldProof;
        if(kind=="melee"&&"UtilityProof" in p)
            return p.AP+","+p.Fat+","+p.HP+","+p.Head.tointeger()+","+p.Body.tointeger()+","+p.UtilityProof;
        if(kind=="footwork")return p.X+","+p.Y+","+p.AP+","+p.Fat+","+p.HP;
        if (kind == "bandage") return p.AP+","+p.Fat+","+p.SourceIndex+","+p.Patient;
        if (kind == "net") return p.AP+","+p.Fat+","+p.Proof;
        if (kind == "stance") return p.AP+","+p.Fat+","+p.Effect+("Chance" in p?",chance="+p.Chance:"")+
            ("DrumsProof" in p ? ",drums="+p.DrumsProof : "");
        if (kind == "melee")
            return p.AP+","+p.Fat+","+p.HP+","+p.Head.tointeger()+","+p.Body.tointeger()+
                ("Ammo" in p ? ","+p.Ammo+","+(p.Loaded ? 1 : 0) : "")+
                ("Arrows" in p ? ",arrows="+p.Arrows : "")+
                ("ThrowAmmo" in p ? ",throwAmmo="+p.ThrowAmmo : "")+
                ("TargetState" in p ? ","+p.TargetState : "")+
                ("ShieldState" in p ? ","+p.ShieldState : "")+
                ("WeaponEffect" in p ? ",gearEffect="+p.WeaponEffect : "");
        if (kind == "turn") return p.Owner+":"+p.Slot+","+p.Epoch+("Round" in p?",round="+p.Round:"");
        if (kind == "wait") return p.Owner+":"+p.Slot+","+p.Epoch+","+p.WaitState+("Round" in p?",round="+p.Round:"");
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
            Revision=null, Begun=false, Report=null, ResultRevision=null, Compared=false, FinalSent=false, ReleaseRevision=null, CommitSeen=false,
            Authority=null, Tape=null, TapeRevision=null };
        return this.m.Flight;
    },

    function authority( root, flight, tactical, constants )
    {
        if(flight.Authority!=null)return flight.Authority;
        flight.Authority=false;
        if(!("CoopHostPlayerMeleeAuthorityPilot" in root)||root.CoopHostPlayerMeleeAuthorityPilot!=true)return false;
        local c=this.m.Controls, order=c.verify(flight.Wire,tactical,constants);
        if(order==null)throw "scoped-player-authority-unverified-order";
        if(order.Kind!="melee")return false;
        local codec=this.new("scripts/coop_scoped_ai_dagger_replay");
        codec.ExtraSync=true;
        codec.LargeFixtureTape="ArsenalUtilityQA" in c.m.Ctx&&c.m.Ctx.ArsenalUtilityQA==true&&
            "CoopArsenalSplitTenthUtilityQA" in root&&typeof root.CoopArsenalSplitTenthUtilityQA=="array"&&
            root.CoopArsenalSplitTenthUtilityQA.len()==5;
        codec.PlayerUtilitySync=codec.LargeFixtureTape;
        if(!codec.skill(order.Query.Skill))return false;
        local plan=c.m.Melee.plan(order.Query,constants);
        if(plan==null||("Twin" in plan && plan.Twin!=null))return false;
        flight.Authority=codec;
        return codec;
    },

    function nativeRepelMotion(root,tactical,k,time,flight,host)
    {
        if(flight.Authority==null||flight.Authority==false||!flight.Authority.PlayerUtilitySync)return true;
        local u=this.m.Controls.pendingNativeRepel();
        if(u==null)return true;
        local motion=this.new("scripts/coop_arsenal_utility_order_evidence_qa"),codec=flight.Authority;
        if(time.getRealTimeF()-flight.At>8.0)throw "scoped-repel-motion-pair-timeout";
        local prefix=this.envelope("SCOPED_REPEL_MOTION1")+flight.Wire+";continued=";
        if(!("RepelMotion" in flight))flight.RepelMotion<-{Doc=null,Revision=null,Done=false};
        local s=flight.RepelMotion;
        if(s.Done)return true;
        if(host)
        {
            if(s.Doc==null)
            {
                if(motion.readyFlatRepel(u))s.Doc=prefix+"2;tape=none";
                else if(motion.canAdvanceFlatRepel(u,tactical,k))
                {
                    local roll=codec.run(root.Math,@() motion.advanceFlatRepel(u,tactical,k),null,null,true);
                    if(roll.Result!=0&&roll.Result!=1)throw "scoped-repel-native-continuation-refused";
                    s.Doc=prefix+roll.Result+";tape="+codec.enc(roll.Tape);
                    this.logInfo("BB_COOP_ARSENAL_REPEL_NATIVE_ADVANCE result="+roll.Result+" draws="+roll.Tape.len());
                }
                else return false;
            }
            if(s.Doc.len()>8192)throw "scoped-repel-motion-size";
            if(s.Revision==null)
            {
                local sent=root.coopNativePublishNpcEntityStream(s.Doc);
                if(sent.find("QUEUED:")==0)s.Revision=sent.slice(7);
                return false;
            }
            s.Done=root.coopNativeNpcEntityStreamAckedRevision()==s.Revision;
            return s.Done;
        }
        if(s.Doc==null)
        {
            local msg=root.coopNativeNextNpcEntityStream();
            if(msg=="UNAVAILABLE")return false;
            if(msg.len()>8192||msg.find(prefix)!=0)throw "scoped-repel-motion-scope";
            s.Doc=msg.slice(prefix.len());
        }
        if(s.Doc.len()<8||s.Doc.find(";tape=")!=1)throw "scoped-repel-motion-shape";
        local code=s.Doc.slice(0,1),tape=codec.dec(s.Doc.slice(7));
        if(tape==null||(code!="0"&&code!="1"&&code!="2"))throw "scoped-repel-motion-tape";
        if(code=="2")
        {
            if(tape.len()!=0)throw "scoped-repel-spurious-motion-tape";
            if(!motion.readyFlatRepel(u))return false;
        }
        else
        {
            if(!motion.canAdvanceFlatRepel(u,tactical,k))return false;
            local replay=codec.run(root.Math,@() motion.advanceFlatRepel(u,tactical,k),tape,null,true);
            if(replay.Result==null||replay.Result.tostring()!=code)throw "scoped-repel-motion-replay-differs";
            this.logInfo("BB_COOP_ARSENAL_REPEL_NATIVE_ADVANCE_REPLAY result="+code+" guestCombatRolls=0");
        }
        s.Done=true;
        return true;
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
                flight.CommitSeen=true;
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
            else if(!flight.CommitSeen)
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
                flight.CommitSeen=true;
            }
            local codec=this.authority(_root,flight,_tactical,_const);
            if(codec==false)
            {
                if (!c.begin(flight.Wire,_tactical,_const,_time,_seedStrike)) throw "scoped-action-start-rejected";
            }
            else if(host)
            {
                local result=codec.run(_root.Math,@() c.begin(flight.Wire,_tactical,_const,_time,_seedStrike),null,null,true);
                if(!result.Result)throw "scoped-player-host-action-rejected";
                flight.Tape=codec.enc(result.Tape);
                this.logInfo("BB_COOP_HOST_PLAYER_MELEE_CAPTURE "+flight.Wire+" draws="+result.Tape.len());
                if(codec.LargeFixtureTape&&result.Tape.len()>256)
                    this.logInfo("BB_COOP_ARSENAL_LARGE_RNG_TAPE_QA draws="+result.Tape.len()+
                        " chars="+flight.Tape.len()+" site="+(result.OverflowSite==null?"native":result.OverflowSite));
            }
            else
            {
                local incoming=_root.coopNativeNextNpcEntityStream();
                if(incoming=="UNAVAILABLE")return null;
                local prefix=this.envelope("SCOPED_RNG1")+flight.Wire+";tape=";
                if(incoming.len()>8192||incoming.find(prefix)!=0)throw "scoped-player-host-tape-scope";
                local tape=codec.dec(incoming.slice(prefix.len()));
                if(tape==null)throw "scoped-player-host-tape-malformed";
                local result=codec.run(_root.Math,@() c.begin(flight.Wire,_tactical,_const,_time,null),tape,null,true);
                if(!result.Result)throw "scoped-player-host-replay-rejected";
                this.logInfo("BB_COOP_HOST_PLAYER_MELEE_REPLAY "+flight.Wire+" draws="+tape.len()+" guestCombatRolls=0");
            }
            flight.Begun=true;
        }
        if(host && flight.Tape!=null)
        {
            if(flight.TapeRevision==null)
            {
                local wire=this.envelope("SCOPED_RNG1")+flight.Wire+";tape="+flight.Tape;
                if(wire.len()>8192)throw "scoped-player-host-tape-too-large";
                local result=_root.coopNativePublishNpcEntityStream(wire);
                if(result.find("QUEUED:")==0)flight.TapeRevision=result.slice(7);
                return null;
            }
            if(_root.coopNativeNpcEntityStreamAckedRevision()!=flight.TapeRevision)return null;
            flight.Tape=null; // Later outcome receipts advance the shared revision.
        }
        if (flight.Report==null&&!this.nativeRepelMotion(_root,_tactical,_const,_time,flight,host))return null;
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
        if(flight.Authority!=null && flight.Authority!=false)
            this.logInfo("BB_COOP_HOST_PLAYER_MELEE_AGREED role="+this.m.Role+" "+flight.Wire+" replay="+recap);
        this.m.Flight=null;
        return flight.Report;
    }
};
