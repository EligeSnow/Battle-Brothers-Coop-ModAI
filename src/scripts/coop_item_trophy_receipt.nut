// Canonical durable trophy receipt, written once to the same stock world
// flags object serialized with the actual recipient stash. No native adds,
// save calls, file reads, or automatic assertions of durability here.
this.coop_item_trophy_receipt <- {
    m={Wire=null,Codec=null,WorldProof=null,ReadDiskPair=null,State="OFF",Txn=null,Body=null,Ack=null},
    function configure(_wire,_codec,_worldProof,_readDiskPair)
    {
        if(this.m.Wire!=null || _wire==null || _codec==null || !_codec.m.Ready ||
           typeof _worldProof!="function" || typeof _readDiskPair!="function") return false;
        this.m.Wire=_wire; this.m.Codec=_codec;
        this.m.WorldProof=_worldProof; this.m.ReadDiskPair=_readDiskPair;
        return true;
    },

    function fields(_s,_sep)
    {
        local a=[], from=0;
        for(local i=0;i<_s.len();++i)
            if(_s[i]==_sep) {a.push(_s.slice(from,i));from=i+1;}
        a.push(_s.slice(from));return a;
    },

    function u(_s,_cap,_allowZero=false)
    {
        return (_allowZero && _s=="0") || this.m.Wire.decimal(_s,_cap);
    },

    function role(_r) { return _r=="party_A" || _r=="party_B"; },

    function win(_seed,_battle,_site,_victory)
    {
        if(typeof _victory!="string" || _victory.len()>140) return null;
        local x=this.fields(_victory,59);
        if(x.len()!=7 || x[0]!="WV1" || x[1]!="seed="+_seed || x[2]!="id="+_battle ||
           x[3]!="opponent="+_site || x[4].find("epoch=")!=0 || x[5].find("digest=")!=0 ||
           x[6].find("nonce=")!=0) return null;
        local a=x[4].slice(6), b=x[5].slice(7), c=x[6].slice(6);
        if(!this.u(a,"18446744073709551615") || !this.u(b,"65520",true) || !this.u(c,"2147483647"))
            return null;
        return a+","+b+","+c;
    },

    function key(_seed,_battle,_role)
    {
        if(this.m.Wire==null || !this.role(_role) || !this.u(_seed,"18446744073709551615") ||
           !this.u(_battle,"18446744073709551615")) return null;
        return "BBCoopTrophyReceipt1_"+_seed+"_"+_battle+(_role=="party_A" ? "_A" : "_B");
    },

    // Absence means fresh ONLY when the flags come from a trusted verified
    // checkpoint; malformed present keys still block an attempted second add.
    function readFlagPrior(_flags,_seed,_battle,_role)
    {
        local key=this.key(_seed,_battle,_role);
        if(key==null || _flags==null) return null;
        try {
            local prior=_flags.has(key);
            return typeof prior=="bool" ? prior : null;
        } catch(_) { return null; }
    },

    function scope(_x)
    {
        if(this.m.Wire==null || typeof _x!="table") return false;
        foreach(k in ["Seed","Battle","Site","Role","Victory"])
            if(!(k in _x)) return false;
        return this.m.Wire.key(_x.Seed,_x.Battle,_x.Site) && this.role(_x.Role) &&
            this.win(_x.Seed,_x.Battle,_x.Site,_x.Victory)!=null;
    },

    function board(_x) { return _x.Seed+":"+_x.Battle+":"+_x.Site; },

    // Rows: canonical stock witness derived from the exact ITL1 item row;
    // ordinal + nonce form its token, physical stash slot binds cold readback.
    function encode(_scope,_seq,_rows)
    {
        if(!this.scope(_scope) || !this.u(_seq,"18446744073709551615") ||
           typeof _rows!="array" || _rows.len()>32) return null;
        local out="ITR1;seed="+_scope.Seed+";battle="+_scope.Battle+";site="+_scope.Site+
            ";role="+_scope.Role+";seq="+_seq+";win="+this.win(_scope.Seed,_scope.Battle,_scope.Site,_scope.Victory)+";items=";
        local last=0, slots={};
        foreach(i,r in _rows)
        {
            if(typeof r!="table") return null;
            foreach(k in ["Serial","Nonce","Slot","Type","HP","Cap","Ammo","AmmoCap","Variant"])
                if(!(k in r) || typeof r[k]!="integer") return null;
            if(r.Serial<=last || r.Serial>32 || r.Nonce<1 || r.Nonce>64 || r.Slot<0 || r.Slot>1023 ||
               r.Slot in slots || !this.m.Codec.validRow(r,r.Serial)) return null;
            last=r.Serial;slots[r.Slot] <- true;
            out += (i==0 ? "" : ":")+r.Serial+","+r.Nonce+","+r.Slot+","+r.Type+","+r.HP+","+
                r.Cap+","+r.Ammo+","+r.AmmoCap+","+r.Variant;
        }
        if(_rows.len()==0) out+="-";
        return out.len()<=1600 ? out : null;
    },

    function decode(_doc)
    {
        if(this.m.Wire==null || typeof _doc!="string" || _doc.len()<48 || _doc.len()>1600 ||
           _doc.find("ITR1;")!=0) return null;
        local p=this.fields(_doc,59), names=["seed=","battle=","site=","role=","seq=","win=","items="], v=[];
        if(p.len()!=8) return null;
        foreach(i,k in names)
        {
            if(p[i+1].find(k)!=0) return null;
            v.push(p[i+1].slice(k.len()));
        }
        local w=this.fields(v[5],44);
        if(w.len()!=3) return null;
        local s={Seed=v[0],Battle=v[1],Site=v[2],Role=v[3],
            Victory="WV1;seed="+v[0]+";id="+v[1]+";opponent="+v[2]+";epoch="+w[0]+";digest="+w[1]+";nonce="+w[2]};
        local rows=[],tokens=[];
        if(v[6]!="-")
        {
            local raw=this.fields(v[6],58), caps=["32","64","1023","32","300000","300000","100","100","255"];
            if(raw.len()>32) return null;
            foreach(record in raw)
            {
                local x=this.fields(record,44), n=[];
                if(x.len()!=9) return null;
                foreach(i,q in x)
                {
                    if(!((i==6 || i==7) && q=="-1") && !this.u(q,caps[i],i>=2)) return null;
                    n.push(q.tointeger());
                }
                rows.push({Serial=n[0],Nonce=n[1],Slot=n[2],Type=n[3],HP=n[4],Cap=n[5],Ammo=n[6],AmmoCap=n[7],Variant=n[8]});
                tokens.push(this.board(s)+":"+s.Role+":"+n[0]+":"+n[1]);
            }
        }
        if(this.encode(s,v[4],rows)!=_doc) return null;
        return {Scope=s,Board=this.board(s),Sequence=v[4],Rows=rows,Tokens=tokens};
    },

    function freeze() { this.m.State="FROZEN"; return false; },

    // Call before inventory mutation. WorldProof checks the actual settled
    // WV1, exact game role/flags/stash/sequence and authorized shared ticket.
    // The supplied expected objects+rows are exact lifecycle-selected items.
    function prepare(_scope,_seq,_flags,_stash,_expected)
    {
        if(this.m.State!="OFF" || !this.scope(_scope) || !this.u(_seq,"18446744073709551615") ||
           _flags==null || _stash==null || typeof _expected!="array" || _expected.len()>32)
            return false;
        if(this.readFlagPrior(_flags,_scope.Seed,_scope.Battle,_scope.Role)!=false) return this.freeze();
        local seen={},objects={},selected=[],board=this.board(_scope), baseline=null;
        try
        {
            if(this.m.WorldProof(clone _scope,_seq,_flags,_stash)!=true) return this.freeze();
            local stashItems=_stash.getItems();
            if(typeof stashItems!="array" || stashItems.len()>1024) return this.freeze();
            baseline=clone stashItems;
            foreach(p in _expected)
            {
                if(typeof p!="table" || !("Token" in p) || !("Row" in p) || !("Object" in p) ||
                   p.Object==null || typeof p.Token!="string" || typeof p.Row!="table" ||
                   !("Serial" in p.Row)) return this.freeze();
                local serial=p.Row.Serial;
                if(typeof serial!="integer" || serial<1 || serial>32 || serial in seen ||
                   !this.m.Codec.validRow(p.Row,serial)) return this.freeze();
                local prefix=board+":"+_scope.Role+":"+serial+":";
                if(p.Token.find(prefix)!=0 || !this.u(p.Token.slice(prefix.len()),"64")) return this.freeze();
                local observed=this.m.Codec.m.Sense(p.Object);
                if(!this.m.Codec.matches(observed,p.Row) || observed.Instance in objects) return this.freeze();
                foreach(o in stashItems) if(o==p.Object) return this.freeze();
                seen[serial] <- true; objects[observed.Instance] <- true;
                selected.push({Object=p.Object,Row=clone p.Row,Nonce=p.Token.slice(prefix.len()).tointeger()});
            }
        } catch(_) { return this.freeze(); }
        selected.sort(@(a,b) a.Row.Serial<=>b.Row.Serial);
        this.m.Txn={Scope=clone _scope,Sequence=_seq,Flags=_flags,Stash=_stash,Selected=selected,
                    Key=this.key(_scope.Seed,_scope.Battle,_scope.Role),Baseline=baseline};
        this.m.State="PREPARED";
        return true;
    },

    // Call after actual stock stash.add has succeeded for every selected
    // item, and before one native checkpoint serialization with those flags.
    // Scans actual slot assignment; does not accept a guessed item-count.
    function recordDeposited()
    {
        if(this.m.State!="PREPARED") return false;
        local t=this.m.Txn, rows=[], deposits={};
        try
        {
            if(this.m.WorldProof(clone t.Scope,t.Sequence,t.Flags,t.Stash)!=true ||
               this.readFlagPrior(t.Flags,t.Scope.Seed,t.Scope.Battle,t.Scope.Role)!=false) return this.freeze();
            local items=t.Stash.getItems();
            if(typeof items!="array" || items.len()>1024) return this.freeze();
            foreach(p in t.Selected)
            {
                local found=null;
                foreach(i,obj in items) if(obj==p.Object) {if(found!=null) return this.freeze(); found=i;}
                if(found==null || !this.m.Codec.matches(this.m.Codec.m.Sense(items[found]),p.Row))
                    return this.freeze();
                local r=clone p.Row;r.Slot <- found;r.Nonce <- p.Nonce;rows.push(r);
                deposits[found] <- true;
            }
            // Native stash.add chooses a free slot or appends if resizable.
            // Reject removal, replacement, resort, or unexpected extra add
            // during this otherwise closed checkpoint transaction.
            if(items.len()<t.Baseline.len()) return this.freeze();
            foreach(i,obj in items)
            {
                local before=i<t.Baseline.len() ? t.Baseline[i] : null;
                if(i in deposits)
                {
                    if(before!=null || obj==null) return this.freeze();
                }
                else if(before!=obj) return this.freeze();
            }
            local body=this.encode(t.Scope,t.Sequence,rows);
            if(body==null) return this.freeze();
            this.m.State="WRITING";
            t.Flags.set(t.Key,body);
            if(!t.Flags.has(t.Key) || t.Flags.get(t.Key)!=body) return this.freeze();
            this.m.Body=body;this.m.State="AWAITING_DISK";
            return true;
        }
        catch(_) { return this.freeze(); }
    },

    // Pure cold verifier. Actual saved role stash is reconstructed by the
    // independent reader; runtime object IDs necessarily change across load.
    function matchCold(_receipt,_stash)
    {
        if(_receipt==null || _stash==null) return false;
        try
        {
            local items=_stash.getItems(), seen={};
            if(typeof items!="array" || items.len()>1024) return false;
            foreach(row in _receipt.Rows)
            {
                if(row.Slot>=items.len() || items[row.Slot]==null) return false;
                local actual=this.m.Codec.m.Sense(items[row.Slot]);
                if(!this.m.Codec.matches(actual,row) || actual.Instance in seen) return false;
                seen[actual.Instance] <- true;
            }
            return true;
        }
        catch(_) { return false; }
    },

    function fileId(_s)
    {
        if(typeof _s!="string" || _s.len()!=64) return false;
        for(local i=0;i<_s.len();++i)
            if(!((_s[i]>=48 && _s[i]<=57) || (_s[i]>=97 && _s[i]<=102))) return false;
        return true;
    },

    // Accepted evidence must originate in the externally verified pair of
    // saved candidate checkpoints. Network receipt is not a disk witness.
    function readCommitted(_scope)
    {
        if(this.m.State=="FROZEN") return false;
        if(this.m.State!="AWAITING_DISK" && this.m.State!="DONE") return null;
        local t=this.m.Txn;
        if(!this.scope(_scope) || this.board(_scope)!=this.board(t.Scope) ||
           _scope.Role!=t.Scope.Role || _scope.Victory!=t.Scope.Victory)
        { this.freeze(); return false; }
        if(this.m.State=="DONE")
        {
            local copy=clone this.m.Ack;copy.Tokens=clone copy.Tokens;return copy;
        }
        try
        {
            local pair=this.m.ReadDiskPair(clone t.Scope,t.Sequence);
            if(pair==null) return null;
            if(typeof pair!="table" || !("Local" in pair) || !("Peer" in pair))
            {this.freeze();return false;}
            local results=[];
            foreach(c in [pair.Local,pair.Peer])
            {
                if(typeof c!="table") {this.freeze();return false;}
                foreach(key in ["Body","Stash","SaveDigest"]) if(!(key in c)) {this.freeze();return false;}
                local receipt=this.decode(c.Body);
                if(!this.fileId(c.SaveDigest) || receipt==null || receipt.Board!=this.board(t.Scope) ||
                   receipt.Scope.Victory!=t.Scope.Victory || receipt.Sequence!=t.Sequence ||
                   !this.matchCold(receipt,c.Stash))
                {this.freeze();return false;}
                results.push(receipt);
            }
            local localReceipt=results[0],peer=results[1],serials={};
            if(pair.Local.Body!=this.m.Body || localReceipt.Scope.Role!=t.Scope.Role ||
               peer.Scope.Role==t.Scope.Role || pair.Local.SaveDigest==pair.Peer.SaveDigest)
            {this.freeze();return false;}
            foreach(r in localReceipt.Rows) serials[r.Serial] <- true;
            foreach(r in peer.Rows) if(r.Serial in serials) {this.freeze();return false;}
            this.m.Ack={Board=localReceipt.Board,Role=t.Scope.Role,Victory=t.Scope.Victory,
                Sequence=t.Sequence,Tokens=clone localReceipt.Tokens,Paired=true};
            // Drop old native object references once checkpoint readback is verified.
            t.Selected=[];t.Stash=null;t.Flags=null;t.Baseline=[];this.m.State="DONE";
            local copy=clone this.m.Ack;copy.Tokens=clone copy.Tokens;return copy;
        }
        catch(_) {this.freeze();return false;}
    }
};
