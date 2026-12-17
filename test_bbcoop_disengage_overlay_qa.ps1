[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$Mod,
    [Parameter(Mandatory=$true)][ValidateSet('Hit','ShieldMiss')][string]$Variant
)
# Apply after the V9 production role and the installed preview's real-click
# verifier have been prepared. This test is intentionally not an installer file.
$ErrorActionPreference='Stop'
function Check-Path([string]$Path) {
    $i=Get-Item -LiteralPath $Path
    for($n=$i;$n;$n=if($n -is [IO.FileInfo]){$n.Directory}else{$n.Parent}){
        if($n.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected disengagement test path.'}
    }
    $i
}
function Replace-One([string]$Text,[string]$Old,[string]$New) {
    if([regex]::Matches($Text,[regex]::Escape($Old)).Count -ne 1){throw "Disengagement test seam differs: $Old"}
    $Text.Replace($Old,$New)
}
$root=Check-Path $Mod
$ordinary=$env:BB_QA_ZOC_STOCK -ceq '1'
$generated=$env:BB_QA_ZOC_GENERATED -ceq '1'
if($ordinary -and $generated){throw 'Choose only one departure witness.'}
$role=$root.Parent
$runs=$role.Parent
if(!$root.PSIsContainer -or $root.Name -cne 'mod' -or
   $role.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or $runs.Name -cne 'role-qa'){
    throw 'Only an isolated generated role may receive the V9 disengagement check.'
}
# Test fixture must be a named disposable clean install or a dry staging lab.
$outer=$runs.Parent
if($outer.Name -ceq 'coop-campaign-1.5.0.15-build'){
    $fixture=$outer.Parent.Parent
    if($fixture.Parent.FullName -cne 'C:\Games' -or $fixture.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
        throw 'Not an isolated installed co-op fixture.'
    }
}elseif($outer.Name -cnotmatch '^v9-zoc-stage-qa-[a-f0-9]{32}$'){
    throw 'Not an isolated V9 dry staging lab.'
}
if($generated){ & (Join-Path $PSScriptRoot 'stage_bbcoop_departure_actors.ps1') -Mod $root.FullName }
$enemyLeaf=if($generated){'coop_departure_bandit_thug.nut'}else{'coop_scoped_departure_thug.nut'}
$enemy=Check-Path (Join-Path $root.FullName ('scripts\entity\tactical\enemies\'+$enemyLeaf))
$scene=Check-Path (Join-Path $root.FullName 'scripts\scenarios\tactical\coop_campaign_battle_qa.nut')
$tactical=Check-Path (Join-Path $root.FullName 'scripts\states\tactical_state.nut')
if(!([IO.File]::ReadAllText($enemy.FullName).Contains('function coopHasDepartureWitness()'))){
    throw 'Run this test only with the production V9 departure class.'
}
$c=[IO.File]::ReadAllText($scene.FullName).Replace([string][char]13,'')
$t=[IO.File]::ReadAllText($tactical.FullName).Replace([string][char]13,'')
if(!$c.Contains('COOP_PREVIEW_DEPARTURE_READY') -or !$t.Contains('PreviewTacticalClickProof')){
    throw 'Enable the V9 departure gate and the installed preview real-click verifier first.'
}
$c=Replace-One $c 'this.Tactical.getTileSquare(12,15).removeObject();' 'this.Tactical.getTileSquare(10,14).removeObject();'
$c=Replace-One $c 'scripts/entity/tactical/enemies/coop_scoped_departure_thug",12,15-12/2);' 'scripts/entity/tactical/enemies/coop_scoped_departure_thug",10,14-10/2);'
if($ordinary){$c=Replace-One $c 'scripts/entity/tactical/enemies/coop_scoped_departure_thug",10,14-10/2);' 'scripts/entity/tactical/enemies/bandit_thug",10,14-10/2);';$c=Replace-One $c 'enemy == null || !("coopHasDepartureWitness" in enemy) || !enemy.coopHasDepartureWitness()' 'enemy == null'}
if($generated){$c=Replace-One $c 'scripts/entity/tactical/enemies/coop_scoped_departure_thug",10,14-10/2);' 'scripts/entity/tactical/enemies/coop_departure_bandit_thug",10,14-10/2);'}
$c=Replace-One $c 'local x=12+idx, y=17;' 'local x=18+idx, y=18;'
if($Variant -eq 'ShieldMiss'){
    # Keep stock Bash and rolls; a very inaccurate foe exercises the
    # continuation path. This seed/hex yields a 1-point shield block.
    $c=Replace-One $c 'enemy.getBaseProperties().MeleeSkill = 90;' 'enemy.getBaseProperties().MeleeSkill = 1;'
}
$t=Replace-One $t '(state.Role != "party_A" || "PreviewTacticalClickProof" in state))' '(state.Role != "party_A" || "PreviewTacticalClickProof" in state) && !("PreviewTacticalClickProof" in state))'
$a='				this.logInfo("COOP_PREVIEW_INPUT_READY role="+state.Role);'
$b=@'
				local mover=this.Tactical.TurnSequenceBar.getActiveEntity(), controls=state.Driver.m.Controls;
				local from=mover.getTile(), target=this.Tactical.getTileSquare(__TARGET__);
				local q=controls.query(mover,mover,1,target,null), move=controls.proposal("move",q,this.Tactical,this.Const);
				this.Tactical.getNavigator().clearPath();
				if (from.SquareCoords.X != 9 || from.SquareCoords.Y != 14 ||
					!("coopHasDepartureWitness" in enemy) || !enemy.coopHasDepartureWitness() ||
					move == null || move.find(";reaction=") == null)
					throw "ZOC_FIXTURE_NO_NATIVE_REACTION_ROUTE";
				this.logInfo("COOP_ZOC_QA_CLICK role="+state.Role+" variant=__VARIANT__ source=9,14 target=__TARGET__"+
					" hp="+mover.getHitpoints()+" ap="+mover.getActionPoints());
				this.logInfo("COOP_PREVIEW_INPUT_READY role="+state.Role);
'@
if($ordinary){$b=$b.Replace('!("coopHasDepartureWitness" in enemy) || !enemy.coopHasDepartureWitness() ||','typeof enemy != "table" || ("coopHasDepartureWitness" in enemy) ||')}
$target=if($Variant -eq 'Hit'){'8,15'}else{'9,15'}
$t=Replace-One $t $a ($b.Replace('__VARIANT__',$Variant).Replace('__TARGET__',$target))
$a='						state.PreviewTacticalClickProof <- true;'
$b=@'
						if (outcome.Order.Wire.find(";to=__TARGET__;") == null || !("Reaction" in outcome.After) ||
							!(outcome.After.Reaction.find("__REPORT__,") == 0) || outcome.After.X != __X__ || outcome.After.Y != __Y__ ||
							outcome.After.AP != 7)
							throw "ZOC_FIXTURE_NATIVE_CLICK_OUTCOME_DIFFERS";
						this.logInfo("COOP_ZOC_QA_PAIRED_PASS role="+state.Role+" variant=__VARIANT__ tile="+
							outcome.After.X+","+outcome.After.Y+" ap="+outcome.After.AP+" fat="+outcome.After.Fat+
							" state="+outcome.After.Reaction);
						state.PreviewTacticalClickProof <- true;
'@
$report=if($Variant -eq 'Hit'){'1,4800,2400,57,45,51,3,900,-1,50,0,0,3'}else{'0,4800,2300,60,45,65,3,900,-1,50,0,0,3'}
$b=$b.Replace('find("__REPORT__,") == 0','find("__REPORT__") == 0 && outcome.After.Reaction == "__REPORT__"')
$b=$b.Replace('__TARGET__',$target).Replace('__VARIANT__',$Variant).Replace('__REPORT__',$report)
$b=if($Variant -eq 'Hit'){$b.Replace('__X__','9').Replace('__Y__','14')}else{$b.Replace('__X__','9').Replace('__Y__','15')}
$t=Replace-One $t $a $b
[IO.File]::WriteAllText($scene.FullName,$c)
[IO.File]::WriteAllText($tactical.FullName,$t)
