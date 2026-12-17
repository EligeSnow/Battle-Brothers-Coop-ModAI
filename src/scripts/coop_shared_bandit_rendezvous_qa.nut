// Isolated QA rendezvous for an existing shared brigand contract.
// Both peers advertise only keys they can resolve locally. No new stock
// contract, battle, payout, or normal campaign behavior is created here.
this.coop_shared_bandit_rendezvous_qa <- {
    m={Root=null,World=null,Role=null,Wire=null,Policy=null,Bootstrap=null,
       Local=null,Sent=null,Peer=null,Proposal=null,Ack="0",Status="OFF",Deadline=null},

    function describe(_root,_world)
    {
        local probe=this.new("scripts/coop_shared_bandit_bootstrap_qa"), picks={}, drop={};
        probe.m.World=_world;
        probe.m.Policy=this.m.Policy;
        foreach(c in _world.Contracts.getOpenContracts())
        {
            local objective=probe.describe(c), key=this.m.Policy.objectiveKey(objective);
            if(key==null) continue;
            if(key in picks) {delete picks[key];drop[key] <- true;}
            else if(!(key in drop)) picks[key] <- objective;
        }
        local keys=[];
        foreach(k,v in picks) keys.push(k);
        keys.sort(@(a,b) a<=>b);
        if(keys.len()==0 || keys.len()>12) return null;
        return {ByKey=picks,Keys=keys};
    },

    function listText(_seed,_keys)
    {
        if(typeof _keys!="array" || _keys.len()==0 || _keys.len()>12) return null;
        local out="CAB_BOOTSTRAP_KEYS1;seed="+_seed+";keys=", previous=null;
        foreach(k in _keys)
        {
            if(typeof k!="string" || k.len()>70 || k.find("contract.drive_away_bandits,")!=0 ||
                k.find("|")!=null || k.find(";")!=null || previous!=null && previous>=k) return null;
            if(previous!=null) out+="|";
            out+=k;
            previous=k;
        }
        return out.len()<=900 ? out : null;
    },

    function readKeys(_seed,_doc)
    {
        if(typeof _doc!="string" || _doc.len()>900) return null;
        local prefix="CAB_BOOTSTRAP_KEYS1;seed="+_seed+";keys=";
        if(_doc.find(prefix)!=0) return null;
        local keys=this.new("scripts/coop_encounter_snapshot").pieces(_doc.slice(prefix.len()),124);
        return this.listText(_seed,keys)==_doc ? keys : null;
    },

    function start(_root,_world,_marker)
    {
        if(this.m.Status!="OFF" || _marker!="BB-COOP-SHARED-STOCK-RENDEZVOUS-QA-1" ||
           _root==null || _world==null || _world.Contracts.getActiveContract()!=null) return false;
        local role=_root.coopNativeLocalPartyId();
        if((role!="party_A" && role!="party_B") || !("coopNativeArmApplicationLaneQA" in _root))
            return false;
        this.m.Policy=this.new("scripts/coop_shared_bandit_contract");
        this.m.Wire=this.new("scripts/coop_shared_bandit_contract_wire");
        if(!this.m.Wire.available(_root,role)) return false;
        this.m.Root=_root; this.m.World=_world; this.m.Role=role;
        this.m.Local=this.describe(_root,_world);
        if(this.m.Local==null || _root.coopNativeArmApplicationLaneQA("BB-COOP-APPLICATION-LANE-QA-1")!="READY")
            return false;
        this.m.Bootstrap=this.new("scripts/coop_shared_bandit_bootstrap_qa");
        this.m.Deadline=this.Time.getRealTimeF()+45.0;
        this.m.Status="WAIT";
        return true;
    },

    function reject(_why)
    {
        this.m.Status="REFUSED";
        this.logWarning("COOP_SHARED_STOCK_RENDEZVOUS_REFUSED role="+this.m.Role+" reason="+_why);
        return this.m.Status;
    },

    function push(_doc)
    {
        local q=this.m.Root.coopNativePublishApplicationQA("c|"+_doc);
        if(typeof q!="string" || q.find("QUEUED:")!=0) return null;
        local rev=q.slice(7);
        return this.m.Wire.positive(rev,"18446744073709551615") ? rev : null;
    },

    function pick(_peerKeys)
    {
        if(_peerKeys==null) return null;
        foreach(k in this.m.Local.Keys) if(_peerKeys.find(k)!=null) return this.m.Local.ByKey[k];
        return null;
    },

    function tick()
    {
        local m=this.m, root=m.Root;
        if(m.Status=="OFF" || m.Status=="REFUSED" || m.Status=="READY") return m.Status;
        if(!m.Wire.available(root,m.Role) || this.Time.getRealTimeF()>m.Deadline)
            return this.reject("deadline-or-world");
        if(m.Status=="BOOTSTRAP")
        {
            local status=m.Bootstrap.tick();
            if(status=="REFUSED") return this.reject("native-offer-or-barrier");
            if(status=="READY") m.Status="READY";
            return m.Status;
        }
        local seed=root.coopNativeSessionSeed();
        if(m.Role=="party_B")
        {
            if(m.Sent==null)
            {
                m.Sent=this.push(this.listText(seed,m.Local.Keys));
                return m.Status;
            }
            if(root.coopNativeApplicationAckedQA("c")!=m.Sent) return m.Status;
            local received=root.coopNativeTakeApplicationQA("c");
            if(received=="UNAVAILABLE") return m.Status;
            if(received=="CAB_BOOTSTRAP_NO_MATCH1;seed="+seed) return this.reject("no-common-stock-offer");
            m.Proposal=m.Wire.readHostOffer(root,received,m.Policy);
            if(m.Proposal==null || !(m.Proposal.Key in m.Local.ByKey)) return this.reject("unexpected-host-offer");
        }
        else
        {
            if(m.Sent==null && m.Peer==null)
            {
                local received=root.coopNativeTakeApplicationQA("c");
                if(received=="UNAVAILABLE") return m.Status;
                m.Peer=this.readKeys(seed,received);
                if(m.Peer==null) return this.reject("peer-offers");
            }
            if(m.Sent==null)
            {
                local winner=this.pick(m.Peer);
                m.Proposal=winner==null ? null : m.Wire.make(seed,"791","1","1",winner,m.Policy);
                local doc=m.Proposal==null ? "CAB_BOOTSTRAP_NO_MATCH1;seed="+seed : m.Wire.proposalText(m.Proposal);
                m.Sent=this.push(doc);
                return m.Status;
            }
            if(root.coopNativeApplicationAckedQA("c")!=m.Sent) return m.Status;
            if(m.Proposal==null) return this.reject("no-common-stock-offer");
        }
        if(!m.Bootstrap.prepare(root,m.World,m.Proposal,"BB-COOP-SHARED-STOCK-BOOTSTRAP-QA-1"))
            return this.reject("native-prepare");
        this.logInfo("COOP_SHARED_STOCK_RENDEZVOUS_MATCH role="+m.Role+" objective="+m.Proposal.Key);
        m.Status="BOOTSTRAP";
        return m.Status;
    }
};
