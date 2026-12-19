[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$BerserkBench,[switch]$DryRun)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if($r.Name -cne 'mod' -or $r.Parent.Name -cnotmatch '^\d{8}-\d{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Name -cne 'role-qa' -or $r.Parent.Parent.Parent.Name -cne 'coop-campaign-1.5.0.15-build' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$' -or
   $r.Parent.Parent.Parent.Parent.Parent.Parent.FullName -cne 'C:\Games'){
    throw 'Only generated tactical QA roles are supported'
}
function Plain($p){for($v=$p;$v;$v=if($v -is [IO.FileInfo]){$v.Directory}else{$v.Parent}){
    if($v.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected perk-suite QA path'}
}}
Plain $r
$files=@{}
function Read($rel){$p=Get-Item -LiteralPath (Join-Path $r.FullName ('scripts\'+$rel));Plain $p;[IO.File]::ReadAllText($p.FullName).Replace([string][char]13,'')}
function One($s,$a,$b){
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw "Missing exact full perk QA seam: $a"}
    $s.Replace($a,$b)
}
foreach($n in 'coop_stock_perk_replica_import.nut','coop_stock_perk_catalog.nut','coop_stock_perk_import_plan.nut'){
    $rel='scripts\'+$n
    if(Test-Path -LiteralPath (Join-Path $r.FullName $rel)){throw 'Perk-suite modules already staged'}
    $p=Get-Item -LiteralPath (Join-Path $PSScriptRoot ('src\scripts\'+$n));Plain $p
    $files[$rel]=[IO.File]::ReadAllText($p.FullName)
}
# Use the reviewed live code for the ordinary melee POST as well as importing perks.
foreach($n in 'coop_scoped_melee_order.nut','coop_scoped_player_controls.nut'){
    $rel='scripts\'+$n
    $dst=Get-Item -LiteralPath (Join-Path $r.FullName $rel);Plain $dst
    $p=Get-Item -LiteralPath (Join-Path $PSScriptRoot ('src\scripts\'+$n));Plain $p
    $files[$rel]=[IO.File]::ReadAllText($p.FullName)
}
$n='states\world_state.nut'
$s=Read $n
$s=One $s '				local captureProbe = rm.captureLocal(roster);' @'
                if(!("CoopFullPerkWorldGrant" in _root))
                {
                    local owner=_root.coopNativeLocalPartyId(), fighters=roster.getAll();
                    if(fighters.len()<3 || (owner!="party_A" && owner!="party_B"))
                        throw "BB_COOP_FULL_PERK_WORLD_ROSTER";
                    local openPerk=function(path){return this.new(path);}.bindenv(this);
                    local n=0, cat=openPerk("scripts/coop_stock_perk_catalog").fromLocal(this.Const,openPerk);
                    if(cat==null) throw "BB_COOP_FULL_PERK_CATALOG";
                    foreach(row in cat)
                    {
                        if(row.Id=="perk.gifted" || row.Id=="perk.student" || row.Id=="perk.colossus") continue;
                        local target=n%6; ++n;
                        if((target<3)!=(owner=="party_A")) continue;
                        local fighter=fighters[target%3], skills=fighter.getSkills(), perk=this.Const.Perks.findById(row.Id);
                        if(perk==null || perk.ID!=row.Id) throw "BB_COOP_FULL_PERK_UNKNOWN_LOCAL";
                        if(!skills.hasSkill(row.Id)) skills.add(this.new(perk.Script));
                        skills.update();
                        if(!skills.hasSkill(row.Id) || (row.Active!=null && !skills.hasSkill(row.Active)))
                            throw "BB_COOP_FULL_PERK_GIVE_FAILED";
                    }
                    if(n!=47) throw "BB_COOP_FULL_PERK_INVENTORY_DRIFT";
                    _root.CoopFullPerkWorldGrant<-true;
                }
				local captureProbe = rm.captureLocal(roster);
'@
$files['scripts\'+$n]=$s
$n='scenarios\tactical\coop_campaign_battle_qa.nut'
$s=Read $n
$s=One $s '                if(!this.new("scripts/coop_tactical_stock_perks").restore(actor,list[i]))
                    throw "COOP_SCOPE_COULD_NOT_RESTORE_REVIEWED_STOCK_PERKS";' @'
                local openPerk=function(path){return this.new(path);}.bindenv(this);
                local ribbon=openPerk("scripts/coop_stock_perk_replica_import").restore(actor,list[i],this.Const,openPerk);
                if(ribbon==null) throw "BB_COOP_FULL_PERK_NATIVE_RESTORE_FAILED";
                local n=0, cat=openPerk("scripts/coop_stock_perk_catalog").fromLocal(this.Const,openPerk), s=actor.getSkills();
                if(cat==null) throw "BB_COOP_FULL_PERK_CATALOG_INVALID";
                foreach(row in cat)
                {
                    if(row.Id=="perk.gifted" || row.Id=="perk.student" || row.Id=="perk.colossus") continue;
                    local slot=n%6; ++n;
                    if((slot<3)!=(side==0) || slot%3!=i) continue;
                    if(!s.hasSkill(row.Id) || (row.Active!=null && !s.hasSkill(row.Active)))
                        throw "BB_COOP_FULL_PERK_WRONG_FIGHTER:"+row.Id;
                    this.logInfo("BB_COOP_FULL_PERK_REPLICA role="+plan.Role+" fighter="+company+":"+(i+1)+
                        " id="+row.Id+" active="+(row.Active==null?"-":row.Active));
                }
'@
$s=One $s '        this.Tactical.getTileSquare(12,15).removeObject();' @'
        this.logInfo("BB_COOP_FULL_PERK_DONE role="+plan.Role+" count=47");
        this.Tactical.getTileSquare(12,15).removeObject();
'@
$files['scripts\'+$n]=$s
$n='states\tactical_state.nut'
$s=Read $n
$s=One $s '					if (outcome != null)' @'
                    if(outcome!=null && outcome.Kind=="melee" && "BerserkRefund" in outcome.After)
                    {
                        local prev=outcome.Order.Before, now=outcome.After;
                        this.logInfo("BB_COOP_FULL_PERK_BERSERK_REFUND role="+state.Role+
                            " actor="+outcome.Order.Query.Owner+":"+outcome.Order.Query.Slot+
                            " ap="+prev.AP+":"+now.AP+" hp="+prev.HP+":"+now.HP);
                    }
					if (outcome != null)
'@
$files['scripts\'+$n]=$s
if($BerserkBench){
    # The host owns the first turn in this scenario. Exercise the refund
    # before any unrelated native enemy action can stop the run.
    $key='scripts\states\world_state.nut'
    $files[$key]=One $files[$key] 'local target=n%6; ++n;' 'local target=row.Id=="perk.berserk"?0:n%6; ++n;'
    $key='scripts\scenarios\tactical\coop_campaign_battle_qa.nut'
    $files[$key]=One $files[$key] 'local slot=n%6; ++n;' 'local slot=row.Id=="perk.berserk"?0:n%6; ++n;'
    $n='scenarios\tactical\coop_campaign_battle_qa.nut'
    $s=$files['scripts\'+$n]
    $s=One $s 'this.Tactical.getTileSquare(12,15).removeObject();' @'
        local berserkStart=null, berserkTarget=null;
        foreach(testRow in this.m.Rows)
            if(testRow.Company=="party_A" && testRow.Slot==1) berserkStart=testRow.Actor.getTile();
        if(berserkStart==null) throw "BB_COOP_BERSERK_BENCH_NO_AUTHOR";
        for(local i=0;i<6;++i)
        {
            if(!berserkStart.hasNextTile(i)) continue;
            local cell=berserkStart.getNextTile(i);
            if(cell==null || cell.IsOccupiedByActor || this.Math.abs(cell.Level-berserkStart.Level)>1) continue;
            berserkTarget=cell;break;
        }
        if(berserkTarget==null) throw "BB_COOP_BERSERK_BENCH_NO_TARGET_PLACE";
        berserkTarget.removeObject();
'@
    $s=One $s 'local enemy = this.Tactical.spawnEntity("scripts/entity/tactical/enemies/coop_scoped_departure_thug",12,15-12/2);' @'
        local bcc=berserkTarget.SquareCoords;
        local enemy=this.Tactical.spawnEntity("scripts/entity/tactical/enemies/coop_scoped_departure_thug",bcc.X,bcc.Y-bcc.X/2);
        if(enemy==null || berserkStart.getDistanceTo(enemy.getTile())!=1)
            throw "BB_COOP_BERSERK_BENCH_BAD_ADJACENCY";
        enemy.setHitpoints(1);
'@
    $files['scripts\'+$n]=$s
    $n='states\tactical_state.nut'
    $s=$files['scripts\'+$n]
    $s=One $s '				state.Enemies <- enemies;' @'
                state.Enemies <- enemies;
                state.BerserkQA <- {Actor=null,Target=this.m.Scenario.getQAEnemy(),Done=false};
                foreach(testRow in roster)
                    if(testRow.Company=="party_A" && testRow.Slot==1) state.BerserkQA.Actor=testRow.Actor;
                local qaActor=state.BerserkQA.Actor;
                if(qaActor==null || state.BerserkQA.Target==null ||
                    !qaActor.getSkills().hasSkill("perk.berserk"))
                    throw "BB_COOP_BERSERK_BENCH_PERK_OR_TARGET_MISSING";
                // The mixed encounter restores the real opponent HP after
                // scenario construction. Apply this one QA-only HP setting
                // only after that restoration and after the roster witness.
                state.BerserkQA.Target.setHitpoints(1);
                qaActor.getBaseProperties().MeleeSkill=115;
                qaActor.getSkills().update();
'@
    $s=One $s '							foreach(skill in ["actives.thrust","actives.chop","actives.slash","actives.stab"])' @'
                            local bench=state.BerserkQA;
                            if(!bench.Done && state.Role=="party_A" && current==bench.Actor && bench.Target.isAlive())
                            {
                                local t=bench.Target.getTile(), observed=[];
                                foreach(id in ["actives.thrust","actives.chop","actives.slash","actives.stab"])
                                {
                                    local skill=current.getSkills().getSkillByID(id), req=controls.query(current,current,1,t,id);
                                    if(skill==null) continue;
                                    local cost=skill.getActionPointCost()+current.getCurrentProperties().AdditionalActionPointCost;
                                    local valid=req!=null && controls.proposal("melee",req,this.Tactical,this.Const)!=null;
                                    observed.push(id+":"+cost+":"+valid+":"+skill.isInRange(t)+":"+skill.isAffordable());
                                    if(cost!=4 || !valid) continue;
                                    this.setActionStateBySkill(current,skill);
                                    this.executeEntitySkill(current,t);
                                    if(controls.pending()==null) throw "BB_COOP_BERSERK_BENCH_INPUT_REFUSED";
                                    sent=true;break;
                                }
                                if(!sent && (!("LastWarn" in bench) || bench.LastWarn!=q.Epoch))
                                {
                                    bench.LastWarn<-q.Epoch;
                                    local detail="";
                                    foreach(row in observed) detail+=" "+row;
                                    this.logInfo("BB_COOP_BERSERK_BENCH_NO_ORDER epoch="+q.Epoch+" hp="+bench.Target.getHitpoints()+
                                        " dist="+current.getTile().getDistanceTo(t)+" ap="+current.getActionPoints()+detail);
                                }
                            }
                            foreach(skill in sent || !bench.Done ? [] : ["actives.thrust","actives.chop","actives.slash","actives.stab"])
'@
    $s=One $s '                        local prev=outcome.Order.Before, now=outcome.After;' @'
                        local prev=outcome.Order.Before, now=outcome.After;
                        if(outcome.Order.Query.Owner=="party_A" && outcome.Order.Query.Slot==1 &&
                            prev.Target==state.BerserkQA.Target && now.AP==prev.AP && !prev.Target.isAlive())
                            state.BerserkQA.Done=true;
'@
    $files['scripts\'+$n]=$s
}
if($DryRun){'BB_COOP_FULL_PERK_BENCH_DRY=PASS no_write';return}
foreach($entry in $files.GetEnumerator()){[IO.File]::WriteAllText((Join-Path $r.FullName $entry.Key),$entry.Value,[Text.UTF8Encoding]::new($false))}
'BB_COOP_FULL_PERK_BENCH_STAGE=PASS test_only'