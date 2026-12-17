// V9 QA bridge provider. The authenticated application lane is transport,
// not authorization to commit loot. Config's HandOff must use checked
// world-return settlement, never a tactical inventory write.
this.coop_item_claim_native_provider <- {
    m={ C=null, Root=null, Phase=null, Armed=false, IsHost=false, Queue=null, Flight=null,
        Offered=false, Received=false, ManifestAck=false, BothAck=false, LastPush="0",
        Deadline=null, Status="OFF", Handed=false, PendingSince=null, PendingNonce=null,
        PeerHanded=false, HandoffAck=false, HandoffSince=null, Native=null },

    function configure(_marker,_root,_cfg)
    {
        if(_marker!="BB-COOP-ITEM-CLAIM-NATIVE-QA-1") return false;
        return this.configureLane(_root,_cfg,{
            Arm="coopNativeArmApplicationLaneQA", Publish="coopNativePublishApplicationQA",
            Take="coopNativeTakeApplicationQA", Ack="coopNativeApplicationAckedQA",
            Grant="BB-COOP-APPLICATION-LANE-QA-1"});
    },

    function configureProduction(_root,_cfg)
    {
        return this.configureLane(_root,_cfg,{
            Arm="coopNativeArmApplicationLane", Publish="coopNativePublishApplication",
            Take="coopNativeTakeApplication", Ack="coopNativeApplicationAcked",
            Grant="BB-COOP-APPLICATION-LANE-1"});
    },

    function configureLane(_root,_cfg,_api)
    {
        if(this.m.Status!="OFF" || _root==null || typeof _cfg!="table") return false;
        foreach(k in ["Role","Seed","Battle","Site","Codec","Commands","Projection","Manifest","Bind","Now","HandOff"])
            if(!(k in _cfg)) return false;
        foreach(k in [_api.Arm,_api.Publish,_api.Take,_api.Ack,"coopNativeSessionSeed",
            "coopNativeLocalPartyId","coopNativePeerLink"])
            if(!(k in _root) || typeof _root[k]!="function") return false;
        if((_cfg.Role!="party_A" && _cfg.Role!="party_B") || _cfg.Role!=_root.coopNativeLocalPartyId() ||
           !_cfg.Commands.key(_cfg.Seed,_cfg.Battle,_cfg.Site) || _root.coopNativeSessionSeed()!=_cfg.Seed ||
           _cfg.Projection==null || typeof _cfg.Bind!="function" || typeof _cfg.HandOff!="function" ||
           typeof _cfg.Now!="function" || _cfg.Codec==null) return false;
        local host=_cfg.Role=="party_A";
        if(host && this.rows(_cfg,_cfg.Manifest)==null || !host && _cfg.Manifest!=null) return false;
        this.m.C=_cfg; this.m.Root=_root; this.m.IsHost=host; this.m.Queue=[]; this.m.Native=_api;
        this.m.Status="WAIT";
        return true;
    },

    function rows(_c,_doc)
    {
        if(typeof _doc!="string" || _doc.len()<1 || _doc.len()>900 || _doc.find("ITL1;")!=0)
            return null;
        local rows=_c.Codec.decode(_c.Seed,_c.Battle,_c.Site,_doc);
        return rows!=null && rows.len()>=1 && rows.len()<=32 ? rows : null;
    },

    function freeze()
    {
        this.m.Status="FROZEN";
        if(this.m.Phase!=null) this.m.Phase.freeze();
        return "FROZEN";
    },

    function queue(_doc,_kind)
    {
        if(this.m.Status!="WAIT" || this.m.Queue==null || this.m.Queue.len()>=8 ||
           typeof _doc!="string" || _doc.len()>900 || _doc.len()==0)
        {
            this.freeze(); return false;
        }
        this.m.Queue.push({ Text=_doc, Kind=_kind }); return true;
    },

    function emit(_doc)
    {
        local c=this.m.C;
        if(this.m.IsHost || !this.m.Received || c.Commands.decode(_doc,c.Seed,c.Battle,c.Site,"party_B")==null)
        {
            this.freeze(); return false;
        }
        return this.queue(_doc,"command");
    },

    function publish(_packet)
    {
        local c=this.m.C;
        if(!this.m.IsHost || !this.m.Offered || this.m.BothAck || typeof _packet!="table")
        {
            this.freeze(); return false;
        }
        local doc=c.Projection.encode(c.Seed,c.Battle,c.Site,_packet);
        return this.queue(doc,_packet.Both ? "both" : "projection");
    },

    // Exact decimal strings, no unsigned conversion to VM integers.
    function greater(_a,_b)
    {
        return _a.len()>_b.len() || (_a.len()==_b.len() && _a>_b);
    },

    function tickOutbound(_root)
    {
        local f=this.m.Flight,c=this.m.C;
        if(f!=null)
        {
            local ack=_root[this.m.Native.Ack]("t");
            if(ack!="0" && !c.Commands.decimal(ack,"18446744073709551615")) return false;
            if(ack!=f.Revision)
                return !this.greater(ack,f.Revision) && c.Now()-f.Since<=20.0;
            if(f.Kind=="both") this.m.BothAck=true;
            if(f.Kind=="handoff") this.m.HandoffAck=true;
            if(f.Kind=="manifest") this.m.ManifestAck=true;
            this.m.Flight=null;
        }
        if(this.m.Queue.len()==0) return true;
        local x=this.m.Queue[0], reply=_root[this.m.Native.Publish]("t|"+x.Text);
        if(typeof reply!="string" || reply.find("QUEUED:")!=0) return false;
        local rev=reply.slice(7);
        if(!c.Commands.decimal(rev,"18446744073709551615") || !this.greater(rev,this.m.LastPush)) return false;
        this.m.LastPush=rev;
        this.m.Queue.remove(0);
        this.m.Flight={Kind=x.Kind,Revision=rev,Since=c.Now()};
        return true;
    },

    function bind(_tactical,_state,_doc,_rows)
    {
        local c=this.m.C;
        if(this.m.Phase!=null || _rows==null) return false;
        // The caller instantiates/binds the projection and phase. All gameplay
        // controls remain behind this short transport wrapper.
        local p=c.Bind(_tactical,_state,_doc,_rows,this.emit.bindenv(this),this.publish.bindenv(this));
        if(p==null || p.m.Status!="OPEN" || p.m.C.Role!=c.Role || p.m.C.Seed!=c.Seed ||
           p.m.C.Battle!=c.Battle || p.m.C.Site!=c.Site) return false;
        this.m.Phase=p;
        return true;
    },

    function tickInbound(_root,_tactical,_state)
    {
        local c=this.m.C, doc=_root[this.m.Native.Take]("t");
        if(doc=="UNAVAILABLE") return true;
        if(typeof doc!="string" || doc.len()>900 || doc.len()==0) return false;
        // Nonce 66 is an authenticated provider receipt, not a phase Leave.
        local remote=this.m.IsHost ? "party_B" : "party_A";
        local control=doc.find("ITC1;")==0 ? c.Commands.decode(doc,c.Seed,c.Battle,c.Site,remote) : null;
        if(control!=null && control.Action=="leave" && control.Nonce==66)
        {
            if(this.m.PeerHanded || this.m.Phase==null || !this.m.Phase.canExit(true,true)) return false;
            this.m.PeerHanded=true;
            return true;
        }
        if(this.m.IsHost)
            return this.m.ManifestAck && this.m.Phase.hostCommand("party_B",doc);
        if(!this.m.Received)
        {
            local rows=this.rows(c,doc);
            if(rows==null) return false;
            this.m.Received=true;
            return this.bind(_tactical,_state,doc,rows);
        }
        local update=c.Projection.decode(doc,c.Seed,c.Battle,c.Site,"party_A");
        return update!=null && this.m.Phase.guestUpdate("party_A",update);
    },

    function tick(_root,_tactical,_state)
    {
        if(this.m.Status=="FROZEN" || this.m.Status=="OFF") return "FROZEN";
        local c=this.m.C;
        if(_root!=this.m.Root || _state==null || !("Flow" in _state) || !_state.Flow.m.Closed ||
           _state.Flow.m.Result==null || _state.Role!=c.Role || _state.Encounter!=c.Battle || _state.Opponent!=c.Site ||
           _root.coopNativeSessionSeed()!=c.Seed || _root.coopNativeLocalPartyId()!=c.Role ||
           _root.coopNativePeerLink()!="LIVE") return this.freeze();
        if(this.m.Status=="READY") return "READY";
        try
        {
            if(!this.m.Armed)
            {
                if(_root[this.m.Native.Arm](this.m.Native.Grant)!="READY")
                    return this.freeze();
                this.m.Armed=true;
                this.m.Deadline=c.Now()+25.0;
                if(this.m.IsHost)
                {
                    if(!this.queue(c.Manifest,"manifest")) return this.freeze();
                    this.m.Offered=true;
                    if(!this.bind(_tactical,_state,c.Manifest,this.rows(c,c.Manifest))) return this.freeze();
                }
            }
            if(!this.tickOutbound(_root) || ((!this.m.IsHost || this.m.ManifestAck) && !this.tickInbound(_root,_tactical,_state))) return this.freeze();
            if((this.m.IsHost ? !this.m.ManifestAck : !this.m.Received) && c.Now()>this.m.Deadline)
                return this.freeze();
            local p=this.m.Phase;
            if(p==null) return "WAIT";
            if(p.m.Status!="OPEN") return this.freeze();
            local pending=p.m.C.Ui.m.Pending;
            if(pending==null) this.m.PendingNonce=null;
            else if(this.m.PendingNonce!=pending.Nonce)
            {
                this.m.PendingNonce=pending.Nonce;
                this.m.PendingSince=c.Now();
            }
            else if(c.Now()-this.m.PendingSince>20.0) return this.freeze();
            if(this.m.Handed && c.Now()-this.m.HandoffSince>20.0) return this.freeze();
            if(this.m.Queue.len()!=0 || this.m.Flight!=null || !p.canExit(true,this.m.BothAck)) return "WAIT";
            if(!this.m.Handed)
            {
                local plans=p.takePlans(true,this.m.BothAck);
                if(plans==null || c.HandOff(_root,_state,plans)!=true) return this.freeze();
                this.m.Handed=true;
                this.m.HandoffSince=c.Now();
                if(!this.queue(c.Commands.encode(c.Seed,c.Battle,c.Site,c.Role,66,0,"leave"),"handoff"))
                    return this.freeze();
                return "WAIT";
            }
            if(!this.m.HandoffAck || !this.m.PeerHanded) return "WAIT";
            this.m.Status="READY";
            return "READY";
        }
        catch(_) { return this.freeze(); }
    }
};
