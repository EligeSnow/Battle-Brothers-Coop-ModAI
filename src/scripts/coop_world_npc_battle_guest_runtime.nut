// Optional glue for the map layer. The caller owns the sole inboxes, a
// validated local roster, and the actual campaign launch/settlement.
this.coop_world_npc_battle_guest_runtime <- {
    m={RT=null,World=null,Role=null,Seed=null,Gate=null,Catalog=null,Codec=null,
        Ticket=null,Guest=null,Floor=0},

    function configure(rt,world,gate,catalog)
    {
        if(this.m.RT!=null || rt==null || world==null || gate==null || catalog==null) return false;
        local role=rt.coopNativeLocalPartyId(), seed=rt.coopNativeSessionSeed(),
            c=this.new("scripts/coop_world_npc_battle_guest_offer"), n=this.new("scripts/coop_encounter_snapshot");
        if((role!="party_A" && role!="party_B") || !c.bounded(n,seed,"18446744073709551615")) return false;
        this.m.RT=rt;this.m.World=world;this.m.Role=role;this.m.Seed=seed;
        this.m.Gate=gate;this.m.Catalog=catalog;this.m.Codec=c;
        return true;
    },

    function available()
    {
        local s=this.m;
        return s.RT!=null && s.RT.coopNativeLocalPartyId()==s.Role &&
            s.RT.coopNativeSessionSeed()==s.Seed && s.RT.coopNativePeerLink()=="LIVE" &&
            s.RT.coopNativeWorldPhase()=="WORLD";
    },

    function ownsHostRequest(packet)
    {
        local s=this.m;
        if(!this.available() || s.Role!="party_A") return false;
        local req=s.Codec.request(packet,s.Seed);
        if(req==null || !s.World.isValidTile(req.X,req.Y)) return false;
        local unit=s.World.getEntityByID(req.Opponent.tointeger());
        return unit!=null && unit.isAlive() && unit.isParty() && unit.isInCombat();
    },

    function stageHost(packet,now)
    {
        local s=this.m;
        if(!this.ownsHostRequest(packet)) return false;
        local req=s.Codec.request(packet,s.Seed);
        if(req.Nonce.tointeger()<=s.Floor)
        {
            s.RT.coopNativeDecideGuestWorldEncounter("dismiss|"+packet);
            return false;
        }
        // The native inbox stores only the latest WQ1. Cancel the previous
        // proposal locally; its eventual receipt must never select this one.
        s.Ticket=null;
        s.Floor=req.Nonce.tointeger();
        local q=s.Codec.hostCohort(s.RT,s.World,req,s.Gate), night=!s.World.getTime().IsDaytime,
            wire=s.Codec.build(req,q,s.Catalog,night);
        if(wire==null)
        {
            s.RT.coopNativeDecideGuestWorldEncounter("dismiss|"+packet);
            return false;
        }
        local pub=s.RT.coopNativePublishNpcEntityStream(wire);
        if(typeof pub!="string" || pub.find("QUEUED:")!=0)
        {
            s.RT.coopNativeDecideGuestWorldEncounter("dismiss|"+packet);
            return false;
        }
        s.Ticket={Req=req,Stock=q.StockId.tostring(),Wire=wire,Revision=pub.slice(7),SentAt=now,Parties=q.Parties};
        return true;
    },

    function advanceHost(ready,now)
    {
        local s=this.m, h=s.Ticket;
        if(h==null) return null;
        if(!this.available() || s.Role!="party_A" || now<h.SentAt || now-h.SentAt>9)
        {
            s.RT.coopNativeDecideGuestWorldEncounter("dismiss|"+h.Req.Wire);
            s.Ticket=null;
            return null;
        }
        if(ready!=s.Codec.prepared(h.Req.Seed,h.Stock,h.Req.Nonce,h.Req.Opponent)) return null;
        s.Ticket=null;
        local id=s.Codec.finalize(s.RT,s.World,h,ready,s.Gate,s.Catalog,now);
        if(id==null)
        {
            s.RT.coopNativeDecideGuestWorldEncounter("dismiss|"+h.Req.Wire);
            return null;
        }
        return {Encounter=id,Opponent=h.Req.Opponent,Stock=h.Stock,Parties=h.Parties};
    },

    // Use the WQ1 emitted by the actual guest world marker after arrival.
    function stageGuest(packet,now)
    {
        local s=this.m;
        if(!this.available() || s.Role!="party_B") return false;
        local req=s.Codec.request(packet,s.Seed);
        if(req==null || req.Nonce.tointeger()<=s.Floor) return false;
        s.Floor=req.Nonce.tointeger();
        s.Guest={Req=req,At=now,Field=null,Ready=false,Own=null};
        return true;
    },

    function advanceGuest(wire,tile,now,localRoster,readyScene)
    {
        local s=this.m, g=s.Guest;
        if(g==null) return null;
        if(!this.available() || s.Role!="party_B" || now<g.At || now-g.At>13)
        {
            s.Guest=null;
            return null;
        }
        if(g.Field==null)
        {
            g.Field=s.Codec.resolve(wire,g.Req,s.World,tile,s.Catalog);
            if(g.Field==null) return null;
            g.Wire<-wire;
        }
        else if(s.Codec.resolve(g.Wire,g.Req,s.World,tile,s.Catalog)==null)
        {
            s.Guest=null;
            return null;
        }
        if(!g.Ready)
        {
            if(typeof localRoster!="array" || localRoster.len()<1 || localRoster.len()>12 ||
               typeof readyScene!="function" || !readyScene(g.Field,localRoster)) return null;
            local f=g.Field, packet=s.Codec.prepared(f.Seed,f.Stock,f.Nonce,f.Opponent);
            if(s.RT.coopNativePublishGuestTactical(packet)!="QUEUED") return null;
            g.Own=localRoster;
            g.Ready=true;
            return null;
        }
        local codec=this.new("scripts/coop_encounter_snapshot"),
            a=s.Codec.assignment(codec.decode(s.RT.coopNativeEncounterSnapshot()),g.Field);
        if(a==null) return null;
        s.Guest=null;
        return {Admission=a,Field=g.Field,Own=g.Own};
    }
};