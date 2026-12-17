dofile("coop_item_claim_wire.nut");
local w=coop_item_claim_wire;
function check(v,m){if(!v) throw m;}
local seed="18446744073709551615", battle="89", site="9";
foreach(r in ["party_A","party_B"]) {
    foreach(act in ["pick","committed","no_write","leave"]) {
        local n=2147483647, i=act=="leave" ? 0 : 32;
        local p=w.encode(seed,battle,site,r,n,i,act), d=w.decode(p,seed,battle,site,r);
        check(d!=null && d.Nonce==n && d.Serial==i && d.Action==act,"canonical "+act);
        check(w.decode(p,seed,"90",site,r)==null && w.decode(p,seed,battle,"8",r)==null,"no stale encounter");
        check(w.decode(p,seed,battle,site,r=="party_A" ? "party_B" : "party_A")==null,"reject claimed sender");
        check(w.decode(p+";extra=1",seed,battle,site,r)==null,"reject trailing field");
    }
}
check(w.encode(seed,battle,site,"party_B",7,0,"pick")==null,"not an item");
check(w.encode(seed,battle,site,"party_B",7,1,"leave")==null,"leave has no item");
check(w.decode("ITC1;seed="+seed+";battle=89;site=9;role=party_B;no=01;item=8;action=pick",
    seed,battle,site,"party_B")==null,"reject duplicate representation");
print("BB_COOP_ITEM_CLAIM_WIRE=PASS\n");
