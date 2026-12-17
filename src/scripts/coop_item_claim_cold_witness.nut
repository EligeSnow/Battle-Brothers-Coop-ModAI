// Cold QA proof only: read one role's shadow-save receipt and verify the
// exact expected fixture item. Never reconstruct or deposit anything here.
this.coop_item_claim_cold_witness <- {
    function split(_text,_ch)
    {
        local a=[], start=0;
        for(local i=0;i<_text.len();++i)
            if(_text[i]==_ch) {a.push(_text.slice(start,i)); start=i+1;}
        a.push(_text.slice(start));
        return a;
    },

    function check(_flags,_stash,_seed,_role,_commands)
    {
        if(_flags==null || _stash==null || _commands==null ||
           (_role!="party_A" && _role!="party_B")) return null;
        local receipt=_flags.get("BBCoopTrophyReceiptQA");
        if(typeof receipt!="string" || receipt.len()<20 || receipt.len()>240) return null;
        local parts=this.split(receipt,59);
        if(parts.len()!=3 || parts[1]!=_role) return null;
        local key=this.split(parts[0],58), claim=this.split(parts[2],58);
        if(key.len()!=3 || claim.len()!=6 || key[0]!=_seed || !_commands.key(key[0],key[1],key[2]) ||
           claim[0]!=key[0] || claim[1]!=key[1] || claim[2]!=key[2] || claim[3]!=_role ||
           (claim[4]!="1" && claim[4]!="2") || !_commands.decimal(claim[5],"64")) return null;
        local id=claim[4]=="1" ? "weapon.wooden_stick" : "weapon.militia_spear";
        local condition=claim[4]=="1" ? 32.0 : 48.0, count=0;
        foreach(item in _stash.getItems())
            if(item!=null && item.getID()==id && item.m.Condition==condition &&
                item.getVariant()==0 && item.getAmmo()==0) ++count;
        if(count!=1) return null;
        return {Board=parts[0],Role=_role,Serial=claim[4],ID=id,Count=count};
    }
};
