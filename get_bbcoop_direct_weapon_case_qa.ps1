[CmdletBinding()]
param([Parameter(Mandatory)][string]$Case)
$rows=@{
    DaggerMasteryGuestStab=@('actives.stab','dagger','DAMAGE',1); DaggerMasteryStab=@('actives.stab','dagger','DAMAGE',1); DaggerMasteryDeathblow=@('actives.deathblow','oriental/qatal_dagger','DAMAGE',1); DaggerMasteryPuncture=@('actives.puncture','dagger','BYPASS',1); Puncture=@('actives.puncture','dagger','BYPASS',1); Hammer=@('actives.hammer','warhammer','ARMOR',1); CrushArmor=@('actives.crush_armor','warhammer','ARMOR',1);
    Impale=@('actives.impale','pike','DAMAGE',2); Strike=@('actives.strike','billhook','DAMAGE',2);
    Prong=@('actives.prong','spetum','DAMAGE',2); Flail=@('actives.flail','flail','DAMAGE',1);
    Lash=@('actives.lash','flail','HEAD',1); PolehammerBatter=@('actives.batter','polehammer','DAMAGE',2);
    DemolishArmor=@('actives.demolish_armor','polehammer','ARMOR',2); Crumble=@('actives.crumble','oriental/polemace','DAMAGE',2);
    OverheadStrike=@('actives.overhead_strike','greatsword','DAMAGE',1);
    Cleave=@('actives.cleave','military_cleaver','DAMAGE',1);
    Decapitate=@('actives.decapitate','military_cleaver','DAMAGE',1);
    Pound=@('actives.pound','two_handed_flail','DAMAGE',1);
    KnockOut=@('actives.knock_out','winged_mace','DAMAGE',1);
    Deathblow=@('actives.deathblow','oriental/qatal_dagger','DAMAGE',1)
}
if(!$rows.ContainsKey($Case)){throw 'Unknown native direct weapon case'}
$v=$rows[$Case]
[pscustomobject]@{Skill=$v[0];Weapon=$v[1];ItemId=('weapon.'+($v[1].Split('/')[-1]));Effect=$v[2];
    Range=[int]$v[3];Expanded=($Case -cnotin @('DaggerMasteryGuestStab','DaggerMasteryStab','DaggerMasteryPuncture','Puncture','Hammer','CrushArmor'))}