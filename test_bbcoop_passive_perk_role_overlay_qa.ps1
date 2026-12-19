[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$DryRun,[switch]$CheckCosts)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if($r.Name -cne 'mod' -or $r.Parent.Name -cnotmatch '^\d{8}-\d{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Name -cne 'role-qa' -or $r.Parent.Parent.Parent.Name -cne 'coop-campaign-1.5.0.15-build' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only generated tactical QA roles are supported'
}
function Node($p){
    $v=Get-Item -LiteralPath $p
    for($i=$v;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
        if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected passive test path'}
    }
    $v
}
function ReadText($v){[IO.File]::ReadAllText($v.FullName).Replace([string][char]13,'')}
function One($s,$a,$b){
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw "Missing exact passive bench seam: $a"}
    $s.Replace($a,$b)
}
$world=Node (Join-Path $r.FullName 'scripts\states\world_state.nut')
$scene=Node (Join-Path $r.FullName 'scripts\scenarios\tactical\coop_campaign_battle_qa.nut')
$perks=Node (Join-Path $r.FullName 'scripts\coop_tactical_stock_perks.nut')
$spec=@(
    @('axe','Axes'),@('bow','Bows'),@('cleaver','Cleavers'),@('crossbow','Crossbows'),@('dagger','Daggers'),
    @('flail','Flails'),@('hammer','Hammers'),@('mace','Maces'),@('polearm','Polearms'),@('spear','Spears'),
    @('sword','Swords'),@('throwing','Throwing')
)
$rows=@(foreach($row in $spec){
    [pscustomobject]@{Id=('perk.mastery.'+$row[0]);Path=('scripts/skills/perks/perk_mastery_'+$row[0]);Field=('IsSpecializedIn'+$row[1])}
})
$w=ReadText $world
$w=One $w '				local captureProbe = rm.captureLocal(roster);' @'
                if(!("CoopPerkWorldGrant" in _root))
                {
                    local role=_root.coopNativeLocalPartyId(), fighters=roster.getAll();
                    if(fighters.len()<3 || (role!="party_A" && role!="party_B"))
                        throw "BB_COOP_MASTERY_BAD_CAMPAIGN";
                    foreach(idx,key in __MASTERIES__)
                    {
                        if((idx<6)!=(role=="party_A")) continue;
                        local ar=fighters[(idx%6)/2], list=ar.getSkills(), perk=this.new(key[1]);
                        if(perk==null || perk.getID()!=key[0] || list.hasSkill(key[0]))
                            throw "BB_COOP_MASTERY_GRANT_REFUSED";
                        list.add(perk);
                        list.update();
                        if(!ar.getCurrentProperties()[key[2]]) throw "BB_COOP_MASTERY_NOT_ACTIVE";
                    }
                    _root.CoopPerkWorldGrant<-true;
                }
				local captureProbe = rm.captureLocal(roster);
'@
$s=ReadText $scene
$s=One $s '                local worn = kit.apply(actor, list[i].items);' @'
                local signature="", native=actor.getCurrentProperties(), sk=actor.getSkills();
                foreach(idx,key in __MASTERIES__)
                {
                    local active=(idx<6)==(side==0) && (idx%6)/2==i;
                    if(sk.hasSkill(key[0])!=active || native[key[2]]!=active)
                        throw "BB_COOP_MASTERY_REPLICA_MISMATCH";
                    signature+=(active?"1":"0");
                }
                this.logInfo("BB_COOP_MASTERY_REPLICA role="+plan.Role+" fighter="+company+":"+(i+1)+" mask="+signature);
                local worn = kit.apply(actor, list[i].items);
'@
$s=One $s '        this.Tactical.getTileSquare(12,15).removeObject();' @'
        this.logInfo("BB_COOP_MASTERY_BENCH_DONE role="+plan.Role+" owners=2 masteries=12");
        this.Tactical.getTileSquare(12,15).removeObject();
'@
if($CheckCosts){
    $rowsForCost=@(
        @('hand_axe','chop',0),@('short_bow','quick_shot',0),@('military_cleaver','cleave',0),
        @('light_crossbow','shoot_bolt',0),@('dagger','puncture',1),@('flail','flail',0),
        @('warhammer','hammer',0),@('morning_star','knock_out',0),@('pike','impale',1),
        @('militia_spear','thrust',0),@('arming_sword','slash',0),@('javelin','throw_javelin',0),@('dagger','stab',1),@('oriental/qatal_dagger','deathblow',1)
    )
    $fees='['+(@($rowsForCost|%{'["scripts/items/weapons/'+$_[0]+'","actives.'+$_[1]+'",'+$_[2]+']'})-join ',')+']'
    $s=One $s '                if(!this.new("scripts/coop_tactical_stock_perks").restore(actor,list[i]))' @'
                local fees=__MASTERY_FEES__, beforeFees={}, inv=actor.getItems(), use=actor.getSkills();
                local measure=function(rule)
                {
                    if(inv.getItemAtSlot(this.Const.ItemSlot.Mainhand)!=null ||
                       inv.getItemAtSlot(this.Const.ItemSlot.Offhand)!=null)
                        throw "BB_COOP_MASTERY_COST_DIRTY_FIXTURE";
                    local prop=this.new(rule[0]);
                    if(!inv.equip(prop)) throw "BB_COOP_MASTERY_COST_WEAPON_REFUSED";
                    use.update();
                    local action=use.getSkillByID(rule[1]);
                    if(action==null) throw "BB_COOP_MASTERY_COST_SKILL_MISSING";
                    local r={AP=action.getActionPointCost(),Fat=action.getFatigueCost()};
                    if(!inv.unequip(prop)) throw "BB_COOP_MASTERY_COST_FIXTURE_RESTORE";
                    use.update();
                    return r;
                }.bindenv(this);
                foreach(idx,rule in fees)
                {
                    local ownerIndex=idx>=12 ? 4 : idx;
                    if((ownerIndex<6)==(side==0) && (ownerIndex%6)/2==i) beforeFees[idx]<-measure(rule);
                }
                if(!this.new("scripts/coop_tactical_stock_perks").restore(actor,list[i]))
'@
    $s=One $s '                local signature="", native=actor.getCurrentProperties(), sk=actor.getSkills();' @'
                foreach(idx,rule in fees)
                {
                    if(!(idx in beforeFees)) continue;
                    local first=beforeFees[idx], discounted=measure(rule);
                    local expected=this.Math.ceil(first.Fat*this.Const.Combat.WeaponSpecFatigueMult);
                    if(first.AP<1 || first.Fat<1 || discounted.Fat!=expected || discounted.Fat>=first.Fat ||
                       discounted.AP!=first.AP-rule[2] || ((idx==4 || idx>=12) && (first.AP!=4 || discounted.AP!=3))) throw "BB_COOP_MASTERY_COST_BAD_NATIVE_RESULT:"+rule[1];
                    this.logInfo("BB_COOP_MASTERY_COST role="+plan.Role+" fighter="+company+":"+(i+1)+
                        " idx="+idx+" skill="+rule[1]+" ap="+first.AP+":"+discounted.AP+" fatigue="+first.Fat+":"+discounted.Fat);
                }
                local signature="", native=actor.getCurrentProperties(), sk=actor.getSkills();
'@
    $s=$s.Replace('__MASTERY_FEES__',$fees)
}
$table='['+(@($rows|%{'["'+$_.Id+'","'+$_.Path+'","'+$_.Field+'"]'})-join ',')+']'
$allow=@($rows|%{'        {Path="'+$_.Path+'",Id="'+$_.Id+'",Active=null}'})-join (','+[char]10)
$p=ReadText $perks
if($p.Contains('Id="perk.mastery.dagger"')){
    $allow=@($rows|Where-Object Id -cne 'perk.mastery.dagger'|%{'        {Path="'+$_.Path+'",Id="'+$_.Id+'",Active=null}'})-join (','+[char]10)
}
$p=One $p '    Allowed=[' ('    Allowed=['+[char]10+$allow+',' )
$package=@{}
$package[$world.FullName]=$w.Replace('__MASTERIES__',$table)
$package[$scene.FullName]=$s.Replace('__MASTERIES__',$table)
$package[$perks.FullName]=$p
if($DryRun){'BB_COOP_MASTERY_BENCH_DRY=PASS no_write';return}
foreach($entry in $package.GetEnumerator()){[IO.File]::WriteAllText($entry.Key,$entry.Value,[Text.UTF8Encoding]::new($false))}
'BB_COOP_MASTERY_BENCH_STAGE=PASS test_only'