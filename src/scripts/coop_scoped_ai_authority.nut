// Ordered scoped AI journal. Host records stock outcomes; the guest only projects them.
// The transport and native projection adapters must validate their own event payloads.
this.coop_scoped_ai_authority <- {
    m={Role=null, Key=null, Next=1, Pending=null, Last=null, Applying=null, Failed=false, End=false, ImpactEnabled=false, WindupEnabled=false},

    function token(v,limit)
    {
        if(typeof v!="string" || v.len()<1 || v.len()>limit) return false;
        foreach(c in v)
            if(!((c>=48 && c<=57)||(c>=65 && c<=90)||(c>=97 && c<=122)||c==45||c==95)) return false;
        return true;
    },

    function setup(role,session,battle,epoch,enemy,impactEnabled=false,windupEnabled=false)
    {
        if(this.m.Role!=null || (role!="party_A" && role!="party_B") ||
            !this.token(session,48) || !this.token(battle,48) || !this.token(epoch,6) ||
            typeof enemy!="integer" || enemy<1 || enemy>64) return false;
        foreach(c in epoch)if(c<48||c>57)return false;
        local n=epoch.tointeger();
        if(n<1 || n.tostring()!=epoch) return false;
        this.m.Role=role;
        this.m.ImpactEnabled=impactEnabled==true;
        this.m.WindupEnabled=windupEnabled==true && this.m.ImpactEnabled;
        this.m.Key="AIA1;"+session+";"+battle+";"+epoch+";"+enemy+";";
        return true;
    },

    function payload(p)
    {
        if(typeof p!="string" || p.len()<1 || p.len()>8192) return false;
        // An event is one bounded ASCII record, not another transport message.
        foreach(c in p)
            if(c<32 || c>126 || c==59) return false;
        return true;
    },

    function kind(k){ return k=="move" || k=="skill" || k=="riposte" || k=="finish" || (k=="impact" && this.m.ImpactEnabled) || (k=="windup" && this.m.WindupEnabled); },

    function hostRecord(kind,payload)
    {
        local m=this.m;
        if(m.Role!="party_A" || m.Failed || m.End || m.Pending!=null ||
           m.Next>256 || !this.kind(kind) || !this.payload(payload)) return null;
        local wire=m.Key+m.Next+";"+kind+";"+payload;
        m.Pending={Ordinal=m.Next,Kind=kind,Wire=wire};
        return wire;
    },

    function hostAck(wire)
    {
        local m=this.m;
        if(m.Role!="party_A" || m.Failed || m.Pending==null || wire!=m.Pending.Wire) return false;
        m.End=m.Pending.Kind=="finish";
        ++m.Next;
        m.Pending=null;
        return true;
    },

    function guestBegin(wire)
    {
        local m=this.m;
        if(m.Role!="party_B" || m.Failed || m.Applying!=null ||
            typeof wire!="string" || wire.len()>8400 || wire.find(m.Key)!=0) return "REJECT";
        if(m.Last==wire) return "DUPLICATE";
        if(m.End || m.Next>256) return "REJECT";
        local expected=m.Key+m.Next+";";
        if(wire.find(expected)!=0) return "REJECT";
        local rest=wire.slice(expected.len());
        local i=rest.find(";");
        if(i==null) return "REJECT";
        local kind=rest.slice(0,i), payload=rest.slice(i+1);
        if(!this.kind(kind) || !this.payload(payload)) return "REJECT";
        // A running native operation cannot be replayed or overlapped.
        m.Failed=true;
        m.Applying={Wire=wire,Kind=kind,Payload=payload,Ordinal=m.Next};
        return m.Applying;
    },

    function guestFinish(ticket,ok)
    {
        local m=this.m;
        if(m.Applying==null || ticket!=m.Applying || !m.Failed)return "REJECT";
        m.Applying=null;
        if(ok!=true)return "PROJECTION_FAILED";
        m.Last=ticket.Wire;
        ++m.Next;
        m.End=ticket.Kind=="finish";
        m.Failed=false;
        return "APPLIED";
    },

    function guestApply(wire,apply)
    {
        if(typeof apply!="function")return "REJECT";
        local ticket=this.guestBegin(wire);
        if(typeof ticket!="table")return ticket;
        return this.guestFinish(ticket,apply(ticket.Kind,ticket.Payload)==true);
    },

    function canRelease()
    {
        return this.m.End && !this.m.Failed && this.m.Pending==null;
    }
};