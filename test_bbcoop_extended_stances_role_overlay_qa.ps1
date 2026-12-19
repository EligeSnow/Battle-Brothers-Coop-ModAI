[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$GuestAuthor,[switch]$ReactionWitness,[switch]$DryRun,[switch]$FromPacked,[switch]$BothRoleTransport,[switch]$MitigationWitness,[switch]$FatalReactionWitness,[switch]$FinalReactionWitness,[switch]$RecoveryWitness)
$ErrorActionPreference='Stop'
if($BothRoleTransport -and (!$GuestAuthor -or !$FromPacked -or $ReactionWitness)){
    throw 'The combined transport module may only be staged for the explicit paired QA bench'
}
if($RecoveryWitness -and (!$ReactionWitness -or !$FromPacked -or $GuestAuthor -or $MitigationWitness)){throw 'Ordinary patched Riposte regression uses its own role pair'}
if($FinalReactionWitness -and !$FatalReactionWitness){throw 'Last enemy requires the fatal reaction pilot'}
if($FatalReactionWitness -and (!$ReactionWitness -or $MitigationWitness -or $GuestAuthor -or !$FromPacked)){
    throw 'Fatal reaction is a separate host Riposte fixture'
}
if($MitigationWitness){
    if($GuestAuthor -or !$FromPacked){throw 'Isolated host mitigation fixture requires packed mode'}
    $ReactionWitness=$true
}
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only an isolated generated BB role may receive this stance bench.'
}
function Plain($p){
    for($i=$p;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
        if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected stance bench path'}
    }
}
function One($s,$a,$b){
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw "Missing exact stance bench seam: $a"}
    $s.Replace($a,$b)
}
$f=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\tactical_state.nut')
Plain $f
$packedRecovery=$FromPacked -and [IO.File]::ReadAllText($f.FullName).Contains('EnemyFallRecovery=true,Enemies=enemies')
$all=@('coop_scoped_player_controls.nut','coop_scoped_melee_order.nut','coop_scoped_battle_driver.nut','coop_ability_origin.nut','coop_scoped_ai_turn.nut')
$copies=@{}
foreach($name in $all){
    $src=Get-Item -LiteralPath (Join-Path $PSScriptRoot ('src\scripts\'+$name));Plain $src
    $dst=Join-Path $r.FullName ('scripts\'+$name)
    if(Test-Path -LiteralPath $dst){Plain (Get-Item -LiteralPath $dst)}
    if($packedRecovery -and !$BothRoleTransport -and $name -in @('coop_scoped_ai_turn.nut','coop_scoped_battle_driver.nut')){
        if((Get-FileHash -LiteralPath $dst).Hash -cne (Get-FileHash -LiteralPath $src.FullName).Hash){
            throw "Packaged recovery source mismatched: $name"
        }
    }else{$copies[$dst]=[IO.File]::ReadAllBytes($src.FullName)}
}
$t=[IO.File]::ReadAllText($f.FullName).Replace([string][char]13,'')
if($FromPacked){
    if(!$ReactionWitness -and !$GuestAuthor){throw 'Only scoped stance tests use the installed packed gear seam'}
    $tail=if($t.Contains('AllowDirectGear=!raid}')){'AllowDirectGear=!raid}'}elseif($t.Contains('AllowSplitMan=!raid}')){'AllowSplitMan=!raid}'}elseif($BothRoleTransport){'RecoverRaidAI=raid}'}else{'AllowSplitMan=!raid}'}
    $t=One $t $tail ($tail.TrimEnd('}')+',AllowHostExtendedStances=!raid}')
}else{
    $t=One $t 'AllowRetreat=!raid,AllowBoundedCrossbow=true,AllowKitActions=true,RecoverRaidAI=raid}' 'AllowRetreat=!raid,AllowBoundedCrossbow=true,AllowKitActions=true,RecoverRaidAI=raid,AllowHostExtendedStances=!raid}'
}
$a='				state.Enemies <- enemies;'
$b=@"
				state.Enemies <- enemies;
                state.StanceBench <- {};
                local blade=function(a) {
                    local inv=a.getItems(), prior=inv.getItemAtSlot(this.Const.ItemSlot.Mainhand),
                        sword=this.new("scripts/items/weapons/arming_sword");
                    return sword!=null && (prior==null || inv.unequip(prior)) && inv.equip(sword);
                }.bindenv(this);
                foreach(r in roster)
                {
                    if(r.Company!="party_A" || (r.Slot!=1 && r.Slot!=2)) continue;
                    local actor=r.Actor, rip=r.Slot==1, id=rip?"actives.riposte":"actives.indomitable";
                    if(rip)
                    {
                        if(!blade(actor)) throw "BB_COOP_EXTENDED_STANCE_BENCH_NO_SWORD";
                        if(state.Role=="party_A")
                        {
                            local w=this.World.getPlayerRoster().getAll()[r.Slot-1];
                            if(w.getID()!=r.WorldActorId || w==actor || !blade(w))
                                throw "BB_COOP_EXTENDED_STANCE_BENCH_NO_MATCHING_WORLD_SWORD";
                        }
                    }
                    else if(!actor.getSkills().hasSkill("perk.indomitable"))
                        actor.getSkills().add(this.new("scripts/skills/perks/perk_indomitable"));
                    if(!actor.getSkills().hasSkill(id)) throw "BB_COOP_EXTENDED_STANCE_BENCH_SKILL_MISSING";
                    state.StanceBench[actor.getID()] <- {Skill=id,Done=false};
                }
                if(state.StanceBench.len()!=2) throw "BB_COOP_EXTENDED_STANCE_BENCH_NO_ACTORS";
"@
$t=One $t $a $b
$a='							foreach(skill in ["actives.thrust","actives.chop","actives.slash","actives.stab"])'
$b=@"
                            local idq=current.getID();
                            if(idq in state.StanceBench && !state.StanceBench[idq].Done)
                            {
                                local id=state.StanceBench[idq].Skill, req=controls.query(current,current,1,own,id);
                                if(controls.proposal("stance",req,this.Tactical,this.Const)==null)
                                    throw "BB_COOP_EXTENDED_STANCE_BENCH_STOCK_REFUSED:"+id;
                                this.setActionStateBySkill(current,current.getSkills().getSkillByID(id));
                                if(controls.pending()==null) throw "BB_COOP_EXTENDED_STANCE_BENCH_INPUT_REFUSED:"+id;
                                sent=true;
                            }
                            local allStances=true;
                            foreach(row in state.StanceBench) if(!row.Done) allStances=false;
							foreach(skill in sent || !allStances ? [] : ["actives.thrust","actives.chop","actives.slash","actives.stab"])
"@
$t=One $t $a $b
$a='					if (outcome != null)'
$b=@"
                    if(outcome!=null && outcome.Kind=="stance" && outcome.Order.Query.Actor.getID() in state.StanceBench)
                    {
                        local source=outcome.Order.Query.Actor, row=state.StanceBench[source.getID()];
                        if(row.Done || row.Skill!=outcome.Order.Query.Skill || outcome.Order.Query.Owner!="party_A" ||
                            !source.getSkills().hasSkill(outcome.After.Effect))
                            throw "BB_COOP_EXTENDED_STANCE_BENCH_RESULT_MISMATCH";
                        row.Done=true;
                        this.logInfo("BB_COOP_EXTENDED_STANCE_BENCH_PASS role="+state.Role+" action="+row.Skill+
                            " effect="+outcome.After.Effect+" ap="+outcome.After.AP+" fat="+outcome.After.Fat);
                    }
					if (outcome != null)
"@
$t=One $t $a $b
if($GuestAuthor){
    $t=One $t 'AllowHostExtendedStances=!raid}' 'AllowHostExtendedStances=!raid,AllowGuestExtendedStances=!raid}'
    $t=One $t 'r.Company!="party_A" || (r.Slot!=1 && r.Slot!=2)' 'r.Company!="party_B" || (r.Slot!=1 && r.Slot!=4)'
    $t=One $t 'if(state.Role=="party_A")' 'if(state.Role=="party_B")'
    $t=One $t 'outcome.Order.Query.Owner!="party_A"' 'outcome.Order.Query.Owner!="party_B"'
}
$sc=$null
if($ReactionWitness){
    if($GuestAuthor){throw 'Observe host Riposte in the separate first reaction fixture'}
    $sc=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\scenarios\tactical\coop_campaign_battle_qa.nut')
    Plain $sc
    $scene=[IO.File]::ReadAllText($sc.FullName).Replace([string][char]13,'')
    $scene=One $scene '(i == 0 ? 9 : 11)' '11'
    $scene=One $scene ' : 14+i;' ' : (i == 0 ? 9 : 14+i);'
    if($FromPacked){
        $scene=One $scene 'this.Tactical.getTileSquare(12,15).removeObject();' @"
        local ripFrom=this.m.Rows[0].Actor.getTile(), ripNear=null;
        for(local d=0;d<6;++d)
        {
            if(!ripFrom.hasNextTile(d))continue;
            local cell=ripFrom.getNextTile(d);
            if(cell==null || cell.IsOccupiedByActor || this.Math.abs(cell.Level-ripFrom.Level)>1)continue;
            ripNear=cell;break;
        }
        if(ripNear==null)throw "BB_COOP_RIPOSTE_TEST_NO_ADJACENT_CELL";
        ripNear.removeObject();
"@
        $scene=One $scene 'local enemy = this.Tactical.spawnEntity("scripts/entity/tactical/enemies/coop_scoped_departure_thug",12,15-12/2);' @"
        local ripXY=ripNear.SquareCoords;
        local enemy=this.Tactical.spawnEntity("scripts/entity/tactical/enemies/coop_scoped_departure_thug",ripXY.X,ripXY.Y-ripXY.X/2);
        if(enemy==null || ripFrom.getDistanceTo(enemy.getTile())!=1)
            throw "BB_COOP_RIPOSTE_TEST_INVALID_ADJACENCY";
"@
    }
    $t=One $t 'AllowHostExtendedStances=!raid}' 'AllowHostExtendedStances=!raid,CompareEnemyReactions=!raid}'
    $t=One $t 'if(!blade(actor)) throw "BB_COOP_EXTENDED_STANCE_BENCH_NO_SWORD";' @'
                        if(!blade(actor)) throw "BB_COOP_EXTENDED_STANCE_BENCH_NO_SWORD";
                        actor.getBaseProperties().MeleeDefense=130;
                        actor.getBaseProperties().MeleeSkill=90;
                        actor.getSkills().update();
                        local npc=enemies[0].Actor;
                        npc.getBaseProperties().Hitpoints=120;
                        npc.getSkills().update();
                        npc.setHitpoints(120);
'@
    $t=One $t '					if (outcome != null)' @'
                    if(outcome!=null && outcome.Kind=="enemy" && outcome.After!=null &&
                        "Before" in outcome.After && outcome.After.Before!=null &&
                        "After" in outcome.After && outcome.After.After!=null &&
                        "ReactionVitals" in outcome.After.Before && "ReactionVitals" in outcome.After.After)
                    {
                        local p=outcome.After.Before.ReactionVitals, c=outcome.After.After.ReactionVitals;
                        if(c.HP<p.HP || c.Head<p.Head || c.Body<p.Body)
                            this.logInfo("BB_COOP_RIPOSTE_COUNTER_CANDIDATE role="+state.Role+
                                " hp="+p.HP+":"+c.HP+" armor="+p.Head+":"+c.Head+","+p.Body+":"+c.Body);
                    }
					if (outcome != null)
'@
}
if($FatalReactionWitness || $RecoveryWitness){
    if($FatalReactionWitness){$t=One $t 'npc.setHitpoints(120);' 'npc.setHitpoints(1);'}
    if($FinalReactionWitness){
        $scene=One $scene 'this.m.EnemyWitness.push({ Actor=enemy, Declared=row });' 'this.m.EnemyWitness.push({ Actor=enemy, Declared=row }); break;'
        $scene=One $scene 'this.m.EnemyWitness.len() != 3' 'this.m.EnemyWitness.len() != 1'
        $t=One $t 'types.len() != 2 || tiles.len() != 3' 'types.len() != 1 || tiles.len() != 1'
    }
    $t=One $t '(enemiesDefeated || routed) && state.Driver.m.Channel.m.Flight == null)' '(enemiesDefeated || routed) && state.Driver.m.Channel.m.Flight == null && state.Driver.m.AI == null)'
    $plain='if (lootReady && state.Flow.m.Result == null && (enemiesDefeated || routed) &&'
    $t=One $t $plain 'if (lootReady && state.Driver.m.Result == null && state.Flow.m.Result == null && (enemiesDefeated || routed) &&'
    $t=One $t 'state.Driver.m.Result == null && state.Flow.m.Result' 'state.Driver.m.AI == null && state.Flow.m.Result'
    $flagFile=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\config\coop_qa_autostart.nut')
    Plain $flagFile
    $flags=[IO.File]::ReadAllText($flagFile.FullName)
    if($flags.Contains('CoopEnemyFallRecoveryPilot')){throw 'Duplicate isolated enemy fall pilot'}
    if($packedRecovery){
        $src=Get-Item -LiteralPath (Join-Path $PSScriptRoot 'src\scripts\coop_scoped_enemy_fall_evidence.nut');Plain $src
        $dst=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\coop_scoped_enemy_fall_evidence.nut');Plain $dst
        if((Get-FileHash -LiteralPath $dst.FullName).Hash -cne (Get-FileHash -LiteralPath $src.FullName).Hash){
            throw 'Packaged fall witness differs'
        }
        'BB_COOP_PACKAGED_ENEMY_FALL_RECOVERY=PASS no_test_flag' | Out-Host
    }else{
    foreach($name in 'coop_scoped_ai_turn.nut','coop_scoped_enemy_fall_evidence.nut'){
        $src=Get-Item -LiteralPath (Join-Path $PSScriptRoot "src\scripts\$name");Plain $src
        $dst=Join-Path $r.FullName "scripts\$name"
        if(Test-Path -LiteralPath $dst){Plain (Get-Item -LiteralPath $dst)}
        $copies[$dst]=[IO.File]::ReadAllBytes($src.FullName)
    }
    if(!$DryRun){[IO.File]::AppendAllText($flagFile.FullName,[Environment]::NewLine+'this.getroottable().CoopEnemyFallRecoveryPilot <- true;'+[Environment]::NewLine)}
    }
}
if($MitigationWitness){
    $t=One $t 'if(r.Company!="party_A" || (r.Slot!=1 && r.Slot!=2)) continue;' 'if(r.Company!="party_A" || r.Slot!=1) continue;'
    $t=One $t 'if(state.StanceBench.len()!=2) throw "BB_COOP_EXTENDED_STANCE_BENCH_NO_ACTORS";' 'if(state.StanceBench.len()!=1) throw "BB_COOP_EXTENDED_STANCE_BENCH_NO_ACTORS";'
    $t=One $t 'local actor=r.Actor, rip=r.Slot==1, id=rip?"actives.riposte":"actives.indomitable";' @"
                    local actor=r.Actor, rip=r.Slot==2, id=rip?"actives.riposte":"actives.indomitable";
                    if(!rip)
                    {
                        actor.getBaseProperties().MeleeDefense=-30;
                        actor.getSkills().update();
                    }
"@
    & (Join-Path $PSScriptRoot 'test_bbcoop_indomitable_trace_qa.ps1') -Mod $r.FullName -DryRun:$DryRun | Out-Host
}
if($DryRun){'BB_COOP_EXTENDED_STANCE_BENCH_OVERLAY_DRY=PASS no_write';return}
if($null -ne $sc){[IO.File]::WriteAllText($sc.FullName,$scene)}
foreach($dst in $copies.Keys){[IO.File]::WriteAllBytes($dst,$copies[$dst])}
[IO.File]::WriteAllText($f.FullName,$t)
'BB_COOP_EXTENDED_STANCE_BENCH_OVERLAY_STAGE=PASS test_only'