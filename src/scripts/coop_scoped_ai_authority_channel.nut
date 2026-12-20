// Scoped enemy-event adapter for the existing ordered native lanes.
// A bridge delivery ack alone never lets the host advance: the guest must
// project the event and report the matching live AP, fatigue and state stamp.
this.coop_scoped_ai_authority_channel <- {
    m={Journal=null,Head=null,Pending=null,GuestAck=null,Projection=null,ReleaseRev=null,Released=false},
    function digits(v,max)
    {
        if(typeof v!="string" || v.len()<1 || v.len()>max ||
            (v.len()>1 && v[0]==48))return false;
        foreach(c in v)if(c<48||c>57)return false;
        return true;
    },
    function setup(role,seed,battle,epoch,enemy,impactEnabled=false,windupEnabled=false)
    {
        if(this.m.Journal!=null || !this.digits(seed,20) || !this.digits(battle,20) ||
            battle=="0" || !this.digits(epoch,6) || epoch=="0")return false;
        local j=this.new("scripts/coop_scoped_ai_authority");
        if(!j.setup(role,seed,battle,epoch,enemy,impactEnabled,windupEnabled))return false;
        this.m.Journal=j;
        this.m.Head="TA1;seed="+seed+";battle="+battle+";epoch="+epoch+";company=party_B;slot="+enemy;
        return true;
    },
    function limits(ap,fat,stamp)
    {
        return typeof ap=="integer" && ap>=0 && ap<=20 &&
               typeof fat=="integer" && fat>=0 && fat<=300 &&
               typeof stamp=="integer" && stamp>=0 && stamp<=65520;
    },
    function ack(ordinal,ap,fat,stamp)
    {
        return this.m.Head+";nonce="+(16384+ordinal)+";kind=ai-receipt;ap="+ap+";fat="+fat+";stamp="+stamp;
    },
    function hostQueue(kind,payload,ap,fat,stamp)
    {
        local j=this.m.Journal;
        if(j==null || !this.limits(ap,fat,stamp) || !j.payload(payload) || this.m.Pending!=null)return false;
        local wire=j.hostRecord(kind,ap+","+fat+","+stamp+","+payload);
        if(wire==null)return false;
        this.m.Pending={Wire=wire,Receipt=this.ack(j.m.Next,ap,fat,stamp),Rev=null};
        return true;
    },
    function hostPoll(root)
    {
        local p=this.m.Pending;
        if(p==null)return "IDLE";
        if(p.Rev==null)
        {
            local r=root.coopNativePublishNpcEntityStream("NPSB1;rev=0;"+p.Wire);
            if(r.find("QUEUED:")!=0)return "WAIT_SEND";
            p.Rev=r.slice(7);
            return "WAIT_DELIVERY";
        }
        if(root.coopNativeNpcEntityStreamAckedRevision()!=p.Rev)return "WAIT_DELIVERY";
        local reply=root.coopNativeTakeGuestTactical();
        if(reply=="UNAVAILABLE")return "WAIT_PROJECTION";
        if(reply!=p.Receipt)throw "scoped-ai-guest-projection-differs";
        if(!this.m.Journal.hostAck(p.Wire))throw "scoped-ai-internal-receipt";
        this.m.Pending=null;
        return "CONFIRMED";
    },
    function unpack(p)
    {
        local fields=[], at=0;
        for(local n=0;n<3;++n)
        {
            local i=p.find(",",at);
            if(i==null)return null;
            local number=p.slice(at,i);
            if(!this.digits(number,5))return null;
            fields.push(number.tointeger());
            at=i+1;
        }
        if(at>=p.len() || !this.limits(fields[0],fields[1],fields[2]))return null;
        return {AP=fields[0],Fat=fields[1],Stamp=fields[2],Payload=p.slice(at)};
    },

    function finishProjection(ticket,expected,actual)
    {
        local j=this.m.Journal;
        local same=typeof actual=="table" && "AP" in actual && "Fat" in actual && "Stamp" in actual &&
            actual.AP==expected.AP && actual.Fat==expected.Fat && actual.Stamp==expected.Stamp;
        local result=j.guestFinish(ticket,same);
        if(result!="APPLIED")
        {
            local received=typeof actual=="table"&&"AP" in actual&&"Fat" in actual&&"Stamp" in actual ?
                ""+actual.AP+":"+actual.Fat+":"+actual.Stamp:"none";
            this.logWarning("BB_COOP_HOST_AI_FULL_PROJECTION_MISMATCH kind="+ticket.Kind+" order="+ticket.Ordinal+
                " expected="+expected.AP+":"+expected.Fat+":"+expected.Stamp+" actual="+received);
            throw "scoped-ai-projection-"+result;
        }
        this.m.GuestAck=this.ack(ticket.Ordinal,actual.AP,actual.Fat,actual.Stamp);
    },

    function guestPoll(root,apply)
    {
        local m=this.m,j=m.Journal;
        if(j==null || j.m.Role!="party_B" || typeof apply!="function")throw "scoped-ai-no-projector";
        if(m.Projection!=null)
        {
            local p=m.Projection, value=p.Poll();
            if(value==null)return "WAIT_NATIVE";
            m.Projection=null;
            this.finishProjection(p.Ticket,p.Expected,value);
        }
        else if(m.GuestAck==null)
        {
            local packet=root.coopNativeNextNpcEntityStream();
            if(packet=="UNAVAILABLE")return "WAIT_EVENT";
            local prefix="NPSB1;rev=0;";
            if(packet.find(prefix)!=0)throw "scoped-ai-unexpected-event";
            local ticket=j.guestBegin(packet.slice(prefix.len()));
            if(typeof ticket!="table")throw "scoped-ai-projection-"+ticket;
            local expected=this.unpack(ticket.Payload);
            if(expected==null)throw "scoped-ai-malformed-result";
            local actual=apply(ticket.Kind,expected.Payload);
            if(typeof actual=="table"&&"Poll" in actual&&typeof actual.Poll=="function")
            {
                m.Projection={Ticket=ticket,Expected=expected,Poll=actual.Poll};
                return "WAIT_NATIVE";
            }
            this.finishProjection(ticket,expected,actual);
        }
        if(root.coopNativePublishGuestTactical(m.GuestAck)!="QUEUED")return "WAIT_ACK";
        m.GuestAck=null;
        return "APPLIED";
    },
    function readyToRelease()
    {
        return this.m.Journal!=null && this.m.Journal.canRelease() &&
               this.m.Pending==null && this.m.GuestAck==null && this.m.Projection==null;
    },
    function pollRelease(root)
    {
        if(this.m.Released)return true;
        if(!this.readyToRelease())return false;
        local j=this.m.Journal;
        local doc="NPSB1;rev=0;"+j.m.Key+"RELEASE";
        if(j.m.Role=="party_A")
        {
            if(this.m.ReleaseRev==null)
            {
                local r=root.coopNativePublishNpcEntityStream(doc);
                if(r.find("QUEUED:")!=0)return false;
                this.m.ReleaseRev=r.slice(7);
                return false;
            }
            if(root.coopNativeNpcEntityStreamAckedRevision()!=this.m.ReleaseRev)return false;
        }
        else
        {
            local r=root.coopNativeNextNpcEntityStream();
            if(r=="UNAVAILABLE")return false;
            if(r!=doc)throw "scoped-ai-guest-release-mismatch";
        }
        this.m.Released=true;
        return true;
    },
    function canRelease(){return this.m.Released;}
};