// Guest Ctrl-click nomination for a host-observed neutral company.
// A marker is never a combat entity. Only a host-side live NPC may reach candidacy.
// This validator does not send anything, start a battle, apply relations, or approve PvP.
this.coop_guest_neutral_nomination <- {
    m={LastSent=null,Pending=null,LastReceived=null,PreviousSeq=null},

    function scope(rt,ws,world,role)
    {
        if(rt==null || ws==null || world==null || rt.coopNativeLocalPartyId()!=role ||
            rt.coopNativePeerLink()!="LIVE" || rt.coopNativeWorldPhase()!="WORLD" ||
            ws.isInLoadingScreen() || ws.m.MenuStack.hasBacksteps() || world.Assets.isCamping() ||
            world.Contracts.getActiveContract()!=null ||
            (ws.m.EscortedEntity!=null && !ws.m.EscortedEntity.isNull())) return false;
        local view=this.new("scripts/coop_encounter_snapshot").decode(rt.coopNativeEncounterSnapshot());
        return view!=null && view.A.Id=="0" && view.B.Id=="0";
    },

    function kind(family)
    {
        return typeof family=="integer" && family>=4 && family<=7;
    },

    function token(fields,i,key)
    {
        return fields[i].find(key)==0 ? fields[i].slice(key.len()):null;
    },

    function uint(codec,s,limit)
    {
        return s!=null && s!="0" && codec.boundedDecimal(s,limit);
    },

    function decode(text)
    {
        if(typeof text!="string" || text.len()>128) return null;
        local c=this.new("scripts/coop_encounter_snapshot"), w=this.new("scripts/coop_world_sync"), f=c.pieces(text,59);
        if(f.len()!=7 || f[0]!="GN1") return null;
        local seed=this.token(f,1,"seed="), seq=this.token(f,2,"seq="), id=this.token(f,3,"id="),
            x=this.token(f,4,"x="), y=this.token(f,5,"y="), kind=this.token(f,6,"family=");
        if(!this.uint(c,seed,"18446744073709551615") || !this.uint(c,seq,"2147483647") ||
            !this.uint(c,id,"2147483647") || kind==null || kind.len()!=1 || kind[0]<52 || kind[0]>55 ||
            x==null || y==null) return null;
        x=w.parseTileCoordinate(x);
        y=w.parseTileCoordinate(y);
        if(x==null || y==null) return null;
        return {Seed=seed,Seq=seq,Id=id.tointeger(),X=x,Y=y,Family=kind.tointeger()};
    },

    function clicked(rt,ws,world,mirror,mouse,hit)
    {
        if(!this.scope(rt,ws,world,"party_B") || mouse==null || mouse.getState()!=1 || hit==null ||
            !ws.m.IsForcingAttack || ws.isInCameraMovementMode() || ws.m.WasInCameraMovementMode ||
            mirror==null || mirror.m.Seed!=rt.coopNativeSessionSeed() || mirror.m.Markers==null ||
            !("getObservationFamily" in hit) ||
            !hit.isAlive() || hit.isAttackable() || hit.isPlayerControlled()) return null;
        local tile=hit.getTile(), kind=hit.getObservationFamily(), doc=mirror.decode(mirror.m.LastAccepted,world);
        if(tile==null || !tile.IsDiscovered || !this.kind(kind) || doc==null ||
            doc.Sequence!=mirror.m.AcceptedSequence) return null;
        foreach(row in doc.Rows)
            if(row.Id in mirror.m.Markers && mirror.m.Markers[row.Id]==hit &&
                row.Family==kind && row.Tile.ID==tile.ID)
            {
                local text="GN1;seed="+mirror.m.Seed+";seq="+doc.Sequence+";id="+row.Id+
                    ";x="+tile.Coords.X+";y="+tile.Coords.Y+";family="+kind;
                return this.decode(text)!=null ? text:null;
            }
        return null;
    },

    // Until peer-version negotiation is connected, only an explicitly verified
    // pair may use the new native lane. Transport delivery never approves combat.
    function send(rt,ws,world,mirror,mouse,hit,pairedBuild)
    {
        if(pairedBuild!=true || this.m.LastSent!=null) return false;
        local wire=this.clicked(rt,ws,world,mirror,mouse,hit);
        if(wire==null || !this.freshAfterRearm(wire)) return false;
        local result=rt.coopNativePublishApplication("n|"+wire);
        if(typeof result!="string" || result.find("QUEUED:")!=0 ||
            !this.uint(this.new("scripts/coop_encounter_snapshot"),result.slice(7),"18446744073709551615"))
            return false;
        this.m.LastSent={Wire=wire,Revision=result.slice(7),Seed=rt.coopNativeSessionSeed()};
        return true;
    },

    // Safe to call from the live world tick. The native lane itself only
    // binds the document to its sender; the shared inbox keeps guest votes intact.
    function freshAfterRearm(wire)
    {
        if(this.m.PreviousSeq==null) return true;
        local p=this.decode(wire);
        return p!=null && this.new("scripts/coop_world_sync").compareDecimal(p.Seq,this.m.PreviousSeq)>0;
    },

    // Caller has already verified the settled encounter. Do not clear the
    // last accepted wire on host or allow a replay of the same HM1 sample.
    function rearm(rt,role,seed)
    {
        if(rt==null || rt.coopNativeLocalPartyId()!=role || rt.coopNativeSessionSeed()!=seed ||
            (role!="party_A" && role!="party_B") || this.m.Pending!=null) return false;
        local wire=role=="party_A"?this.m.LastReceived:(this.m.LastSent==null?null:this.m.LastSent.Wire);
        local p=this.decode(wire);
        if(p==null || p.Seed!=seed || !this.freshAfterRearm(wire)) return false;
        this.m.PreviousSeq=p.Seq;
        if(role=="party_B") this.m.LastSent=null;
        return true;
    },

    function poll(rt,ws,world,mirror,now,pairedBuild,inbox=null)
    {
        if(pairedBuild!=true || !this.scope(rt,ws,world,"party_A"))
        {
            this.m.Pending=null;
            return false;
        }
        if(this.m.Pending!=null && (now<this.m.Pending.At || now-this.m.Pending.At>4.0))
            this.m.Pending=null;
        if(this.m.Pending!=null) return false;
        local wire=inbox==null ? rt.coopNativeTakeApplication("n") : inbox.take(rt,"GN1",now);
        if(wire=="UNAVAILABLE" || wire==this.m.LastReceived || !this.freshAfterRearm(wire)) return false;
        if(this.resolve(rt,ws,world,mirror,"party_B",wire)==null) return false;
        this.m.LastReceived=wire;
        this.m.Pending={Wire=wire,At=now};
        return true;
    },

    // Only the explicit decision path may call take; it revalidates the
    // exact current target immediately before handing it to that caller.
    function take(rt,ws,world,mirror,now,pairedBuild)
    {
        local p=this.m.Pending;
        this.m.Pending=null;
        if(pairedBuild!=true || p==null || now<p.At || now-p.At>4.0) return null;
        return this.resolve(rt,ws,world,mirror,"party_B",p.Wire);
    },

    // For a ticket whose initial GN1 already passed take() at the host.
    // Read a fresh observation of that precise NPC; do not make a new player
    // nomination or let a changed tile/family slip into the old consent.
    function refreshCandidate(rt,ws,world,mirror,original,proof)
    {
        local p=this.decode(original);
        if(p==null || proof==null || proof.Kind!="guest_neutral_candidate" ||
            proof.Seed!=p.Seed || proof.Sequence!=p.Seq || proof.NPC==null ||
            proof.NPC.getID()!=p.Id || mirror==null) return null;
        local seq=mirror.m.Sequence.tostring(), cmp=this.new("scripts/coop_world_sync");
        if(cmp.compareDecimal(seq,p.Seq)<0) return null;
        local current="GN1;seed="+p.Seed+";seq="+seq+";id="+p.Id+";x="+p.X+";y="+p.Y+";family="+p.Family;
        local latest=this.resolve(rt,ws,world,mirror,"party_B",current);
        if(latest==null || latest.NPC!=proof.NPC) return null;
        return {Seed=p.Seed,Opponent=p.Id.tostring(),X=p.X,Y=p.Y,Family=p.Family,
            NPC=latest.NPC,Tile=latest.Tile};
    },

    // Caller obtains sender from the session channel, never from the wire body.
    function resolve(rt,ws,world,mirror,sender,text)
    {
        if(sender!="party_B" || !this.scope(rt,ws,world,"party_A") || mirror==null ||
            mirror.m.LastBody==null || mirror.m.Seed!=rt.coopNativeSessionSeed()) return null;
        local claim=this.decode(text);
        if(claim==null || claim.Seed!=mirror.m.Seed || claim.Seq!=mirror.m.Sequence.tostring() ||
            !world.isValidTile(claim.X,claim.Y)) return null;
        local doc=mirror.decode("HM1;seq="+claim.Seq+";seed="+claim.Seed+";"+mirror.m.LastBody,world);
        if(doc==null || doc.Sequence!=claim.Seq) return null;
        local published=null;
        foreach(r in doc.Rows) if(r.Id==claim.Id && r.Family==claim.Family) published=r.Tile;
        if(published==null || published.Coords.X!=claim.X || published.Coords.Y!=claim.Y) return null;
        local npc=world.getEntityByID(claim.Id), player=ws.getPlayer();
        if(npc==null || player==null || !npc.isAlive() || npc.getID()!=claim.Id || mirror.classify(npc,world)!=claim.Family ||
            npc.isInCombat() || !npc.isAttackable() || !npc.isDiscovered() || npc.isHiddenToPlayer() ||
            !npc.isAlliedWith(player) || !npc.isAlliedWithPlayer() ||
            ("OnCombatWithPlayerCallback" in npc.m && npc.m.OnCombatWithPlayerCallback!=null)) return null;
        local tile=npc.getTile(), sync=ws.m.CoopWorldSync;
        if(tile==null || tile.ID!=published.ID || sync==null) return null;
        // The observed guest position on host is supplied by the existing world sync, not the nomination.
        local other=sync.getRemoteEntity();
        if(other==null || !other.isAlive()) return null;
        local actorTile=other.getTile();
        if(actorTile==null || actorTile.getDistanceTo(tile)>1) return null;
        return {Kind="guest_neutral_candidate",NPC=npc,Tile=tile,Seed=claim.Seed,Sequence=claim.Seq};
    }
};
