[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod,[switch]$AdjacentFirst,[switch]$RecoverFirst,[switch]$SplitShieldFirst,[switch]$DepartureFeedback,[switch]$MissFirst,[switch]$DryRun)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only an existing isolated generated BB role is permitted.'
}
$f=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\tactical_state.nut')
for($n=$f;$n;$n=if($n -is [IO.FileInfo]){$n.Directory}else{$n.Parent}){
    if($n.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected BB test path.'}
}
function Replace-One([string]$Text,[string]$Old,[string]$New) {
    $Old=$Old.Replace([string][char]13,''); $New=$New.Replace([string][char]13,'')
    if([regex]::Matches($Text,[regex]::Escape($Old)).Count -ne 1){throw "Secondary native probe seam changed: $Old"}
    return $Text.Replace($Old,$New)
}
$s=[IO.File]::ReadAllText($f.FullName).Replace([string][char]13,'')
if($s.Contains('BB_COOP_SECONDARY_NATIVE_')){throw 'Secondary native probe is already staged.'}
foreach($record in @(
    @('coop_scoped_melee_order.nut','actives.knock_back','planStance('),
    @('coop_scoped_player_controls.nut','planStance(','applyStance(')
)){
    $scriptFile=Get-Item -LiteralPath (Join-Path $r.FullName ('scripts\'+$record[0]))
    if($scriptFile.PSIsContainer -or ($scriptFile.Attributes -band [IO.FileAttributes]::ReparsePoint)){
        throw 'Invalid secondary skill script'
    }
    $part=[IO.File]::ReadAllText($scriptFile.FullName)
    if(!$part.Contains($record[1]) -or !$part.Contains($record[2])){
        throw ('Secondary test requires the current ability scripts, not an earlier release: '+$record[0])
    }
}
$a=@'
						if (q != null)
						{
							foreach(skill in ["actives.thrust","actives.chop","actives.slash","actives.stab"])
'@
$b=@'
						if (q != null)
						{
							if (!("SecondaryProof" in state)) state.SecondaryProof <- {};
							foreach (id in ["actives.spearwall","actives.shieldwall","actives.knock_back"])
							{
								if (id in state.SecondaryProof) continue;
								local skill=current.getSkills().getSkillByID(id), push=id=="actives.knock_back";
								if (skill == null) continue;
								local dest=push ? tile : own;
								if (push && (nearest != 1 || !skill.isUsableOn(dest) || !skill.isUsable() || !skill.isAffordable())) continue;
								if (push && skill.findTileToKnockBackTo(own,dest) == null) continue;
								local request=controls.query(current,current,1,dest,id);
								if (controls.proposal(push ? "melee" : "stance", request,this.Tactical,this.Const) == null) continue;
								this.setActionStateBySkill(current,skill);
								if (push) this.executeEntitySkill(current,dest);
								if (controls.pending() == null) throw "BB_COOP_SECONDARY_NATIVE_INPUT_REFUSED:"+id;
								sent=true;
								break;
							}
							foreach(skill in sent || state.SecondaryProof.len() < 3 ? [] : ["actives.thrust","actives.chop","actives.slash","actives.stab"])
'@
$s=Replace-One $s $a $b
$a='					if (outcome != null)'
$b=@'
					if (outcome != null && (outcome.Kind == "stance" || outcome.Kind == "melee"))
					{
						if (!("SecondaryProof" in state)) state.SecondaryProof <- {};
						local q2=outcome.Order.Query, before=outcome.Order.Before, after=outcome.After, id=q2.Skill;
						if ((outcome.Kind == "stance" || id == "actives.knock_back") && !(id in state.SecondaryProof))
						{
							if (after.AP >= before.AP) throw "BB_COOP_SECONDARY_NATIVE_NO_AP:"+id;
							if (outcome.Kind == "stance")
							{
								if (after.Effect != before.Effect || !before.Actor.getSkills().hasSkill(after.Effect))
									throw "BB_COOP_SECONDARY_NATIVE_EFFECT_MISSING:"+id;
								state.SecondaryProof[id] <- true;
								this.logInfo("BB_COOP_SECONDARY_NATIVE_PASS role="+state.Role+" action="+id+" owner="+q2.Owner+" ap="+after.AP+" fat="+after.Fat+" effect="+after.Effect);
							}
							else
							{
								local w=outcome.Order.Wire, expect=w.slice(w.find(";push=")+6,w.find(";targetState="))+",";
								if (after.TargetState.find(expect)==0)
								{
									state.SecondaryProof[id] <- true;
									this.logInfo("BB_COOP_SECONDARY_NATIVE_PASS role="+state.Role+" action="+id+" owner="+q2.Owner+" ap="+after.AP+" fat="+after.Fat+" hp="+before.HP+":"+after.HP+" head="+after.Head+" body="+after.Body+" target="+after.TargetState);
								}
								else this.logInfo("BB_COOP_SECONDARY_NATIVE_NO_PUSH role="+state.Role+" target="+after.TargetState);
							}
						}
					}
					if (outcome != null)
'@
$s=Replace-One $s $a $b
if($SplitShieldFirst){
    if($AdjacentFirst -or $RecoverFirst){throw 'Shield destruction needs a separate battle'}
    $s=Replace-One $s '["actives.spearwall","actives.shieldwall","actives.knock_back"]' '["actives.split_shield"]'
    $s=Replace-One $s 'state.SecondaryProof.len() < 3' 'state.SecondaryProof.len() < 1'
    $s=Replace-One $s 'push=id=="actives.knock_back"' 'push=id=="actives.split_shield"'
    $s=Replace-One $s 'if (push && skill.findTileToKnockBackTo(own,dest) == null) continue;' 'if (push && q.Owner != "party_B") continue;'
    $s=Replace-One $s '|| id == "actives.knock_back")' '|| id == "actives.split_shield")'
    $s=Replace-One $s 'local w=outcome.Order.Wire, expect=w.slice(w.find(";push=")+6,w.find(";targetState="))+",";' 'local w=outcome.Order.Wire, codec=this.new("scripts/coop_encounter_snapshot"), p=codec.pieces(w.slice(w.find(";shield=")+8,w.find(";targetState=")),44), n=codec.pieces(after.ShieldState,44), oldCondition=p[p.len()-2].tointeger(), newCondition=n[1].tointeger();'
    $s=Replace-One $s 'if (after.TargetState.find(expect)==0)' 'if (oldCondition>newCondition)'
    $s=Replace-One $s '+" ap="+after.AP+" fat="+after.Fat+" hp="+before.HP+":"+after.HP+" head="+after.Head+" body="+after.Body+" target="+after.TargetState' '+" ap="+after.AP+" fat="+after.Fat+" shieldBefore="+oldCondition+" shieldAfter="+newCondition'
    $s=Replace-One $s 'else this.logInfo("BB_COOP_SECONDARY_NATIVE_NO_PUSH role="+state.Role+" target="+after.TargetState);' 'else throw "BB_COOP_SECONDARY_NATIVE_SHIELD_NOT_DAMAGED";'
    $where='this.logInfo("BB_COOP_SECONDARY_NATIVE_PASS role="+state.Role+" action="+id+" owner="+q2.Owner+" ap="+after.AP+" fat="+after.Fat+" shieldBefore="+oldCondition+" shieldAfter="+newCondition);'
    $restore='local bench=this.getroottable().CoopWeaponBenchRestore; if(!bench.restore()) throw "BB_COOP_WEAPON_BENCH_RESTORE"; '
    $s=Replace-One $s $where ($restore+$where)
}
if($RecoverFirst){
    if($AdjacentFirst){throw 'Recover and adjacent shield use need separate runs'}
    $s=Replace-One $s '["actives.spearwall","actives.shieldwall","actives.knock_back"]' '["actives.recover"]'
    $s=Replace-One $s 'state.SecondaryProof.len() < 3' 'state.SecondaryProof.len() < 1'
    $guard='after.Effect != before.Effect || !before.Actor.getSkills().hasSkill(after.Effect)'
    $s=Replace-One $s $guard ($guard+' || after.Fat >= before.Fat')
    $a='+" fat="+after.Fat+" effect="+after.Effect'
    $s=Replace-One $s $a '+" fatBefore="+before.Fat+" fat="+after.Fat+" effect="+after.Effect'
}
if($DepartureFeedback){
    if(!$AdjacentFirst -or $RecoverFirst -or $SplitShieldFirst){throw 'Use the dedicated adjacent departure fixture'}
    $s=Replace-One $s '["actives.spearwall","actives.shieldwall","actives.knock_back"]' '[]'
    $s=Replace-One $s 'state.SecondaryProof.len() < 3' 'state.SecondaryProof.len() < 0'
    $anchor='if (!("SecondaryProof" in state)) state.SecondaryProof <- {};'
    $action='if (state.Role=="party_A" && !("DepartureBenchSent" in state)) { local dest=this.Tactical.getTileSquare(9,15), move=controls.query(current,current,1,dest,null), wire=controls.proposal("move",move,this.Tactical,this.Const); this.Tactical.getNavigator().clearPath(); if(wire==null || wire.find(";reaction=")==null || !this.coopConfirmMoveFromUI(current,dest)) throw "BB_COOP_DEPARTURE_BENCH_INPUT"; state.DepartureBenchSent <- true; sent=true; }'
    $first=$s.IndexOf($anchor)
    if($first -lt 0){throw 'Missing departure witness input seam'}
    $s=$s.Insert($first,$action+[char]10)
    $line='if (outcome != null && (outcome.Kind == "stance" || outcome.Kind == "melee"))'
    $check='if (outcome!=null && outcome.Kind=="move" && ("Reaction" in outcome.After)) { this.logInfo("BB_COOP_DEPARTURE_BENCH_RESULT role="+state.Role+" target="+outcome.After.X+","+outcome.After.Y+" hit="+outcome.After.Reaction.slice(0,1)); }'
    $s=Replace-One $s $line ($check+[char]10+$line)
    $log='(reached ? " Movement completed." : " Movement interrupted."));'
    $trace='this.logInfo("BB_COOP_DEPARTURE_BENCH_LOG hit="+hit+" reached="+reached);'
    $s=Replace-One $s $log ($log+[char]10+$trace)
}

if($AdjacentFirst){
    # Real stock enemy subclass remains unchanged; only the spawn cell differs.
    $scene=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\scenarios\tactical\coop_campaign_battle_qa.nut')
    for($n=$scene;$n;$n=if($n -is [IO.FileInfo]){$n.Directory}else{$n.Parent}){
        if($n.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected BB scene path.'}
    }
    $content=[IO.File]::ReadAllText($scene.FullName).Replace([string][char]13,'')
    $content=Replace-One $content 'this.Tactical.getTileSquare(12,15).removeObject();' 'this.Tactical.getTileSquare(10,14).removeObject(); this.Tactical.getTileSquare(11,14).removeObject();'
    $stock='this.Tactical.spawnEntity(plan.EnemyScript,12,15-12/2);'
    $departure='this.Tactical.spawnEntity(this.new("scripts/coop_departure_spawn_map").resolve(plan.EnemyScript),12,15-12/2);'
    $fixed='this.Tactical.spawnEntity("scripts/entity/tactical/enemies/coop_scoped_departure_thug",12,15-12/2);'
    $matches=@($stock,$departure,$fixed|Where-Object {$content.Contains($_)})
    if($matches.Count -ne 1){throw 'Only one reviewed enemy adapter spawn may be moved'}
    $spawn=$matches[0]
    $content=Replace-One $content $spawn ($spawn.Replace(',12,15-12/2',',10,14-10/2'))
    if(!$DepartureFeedback){$s=Replace-One $s '["actives.spearwall","actives.shieldwall","actives.knock_back"]' '["actives.knock_back","actives.spearwall","actives.shieldwall"]'}
    if($MissFirst){
        if(!$DepartureFeedback){throw 'Miss fixture requires native departure feedback'}
        $needle='this.Tactical.getTileSquare(10,14).removeObject(); this.Tactical.getTileSquare(11,14).removeObject();'
        $hook='local defender=null; foreach(row in this.m.Rows) if(row.Company=="party_A" && row.Slot==1) defender=row.Actor; if(defender==null) throw "BB_COOP_DEPARTURE_MISS_FIXTURE_NO_DEFENDER"; defender.getBaseProperties().MeleeDefense=300; defender.getSkills().update();'
        $content=Replace-One $content $needle ($hook+[char]10+$needle)
    }
    if(!$DryRun){[IO.File]::WriteAllText($scene.FullName,$content)}
}
if($DryRun){'BB_COOP_SECONDARY_NATIVE_DRY=PASS no_write'; return}
[IO.File]::WriteAllText($f.FullName,$s)
'BB_COOP_SECONDARY_NATIVE_STAGE=PASS established stock selection and committed outcome seams'
