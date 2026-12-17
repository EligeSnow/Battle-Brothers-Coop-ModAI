dofile("src/scripts/coop_encounter_snapshot.nut");
dofile("src/scripts/coop_hostile_troop_manifest.nut");
function must(v, s) { if (!v) throw s; }
local m=clone coop_hostile_troop_manifest;
m.new <- function(_path) { return coop_encounter_snapshot; };
local stock={}, troops=[], i=200;
foreach (name,path in m.NomadPaths)
{
    local role=name=="NomadLeader"?1:((name=="DesertDevil" || name=="DesertStalker" || name=="Executioner")?2:0);
    local row={ID=++i,Variant=role,Row=i%3,Script=path};
    stock[name] <- row;
    troops.push(row);
}
stock.ClonedArcher <- stock.NomadArcher;
stock.Bandit <- {ID=24,Variant=0,Row=0,Script="scripts/entity/tactical/enemies/bandit_thug"};
local b=m.localCatalog(stock), n=m.localCatalog(stock,true);
must(b.ByToken.len()==1 && n.ByToken.len()==8,"closed catalogues");
local reordered=troops.slice(4); reordered.extend(troops.slice(0,4));
local wire=m.captureRows("153",troops,n), again=m.captureRows("153",reordered,n);
must(wire!=null && wire==again && wire.find("scripts/")==null,"canonical tokens, no paths");
local decoded=m.decode(wire,"153",n);
must(decoded!=null && decoded.len()==8,"all stock nomad classes");
must(m.decode(wire,"154",n)==null && m.decode(wire,"153",b)==null,"no crossing target/scope");
must(m.captureRows("153",[stock.Bandit],n)==null && m.captureRows("153",troops,b)==null,"reject mixed factions");
local spoof=clone stock.NomadArcher;
spoof.Script="scripts/entity/tactical/humans/another_human";
must(m.captureRows("153",[spoof],n)==null,"unapproved human");
local tampered=clone stock;
tampered.NomadArcher=spoof;
must(m.decode(wire,"153",m.localCatalog(tampered,true))==null,"peer mismatched stock catalogue");
local brigands=m.captureRows("155",[stock.Bandit],b);
must(brigands!=null && m.decode(brigands,"155",b).len()==1,"brigand behaviour unchanged");
print("BB_COOP_NOMAD_DEFENDER_CATALOGUE=PASS\n");
