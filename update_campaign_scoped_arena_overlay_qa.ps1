[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod,[switch]$Tournament)
$ErrorActionPreference='Stop'
function Replace-One([string]$Text,[string]$Old,[string]$New) {
    if([regex]::Matches($Text,[regex]::Escape($Old)).Count -ne 1){throw 'Arena fixture anchor missing or ambiguous'}
    $Text.Replace($Old,$New)
}
$root=Join-Path $Mod 'scripts'
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'coop_arena_native_entry.nut') -Destination (Join-Path $root 'coop_arena_native_entry.nut')
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'coop_arena_fixture.nut') -Destination (Join-Path $root 'scenarios\tactical\coop_arena_fixture.nut')
$wf=Join-Path $root 'states\world_state.nut'
$tf=Join-Path $root 'states\tactical_state.nut'
$w=[IO.File]::ReadAllText($wf).Replace("`r`n","`n")
$t=[IO.File]::ReadAllText($tf).Replace("`r`n","`n")
$a=@'
					if (root.coopNativeScopedLoopbackFixture("beginA") != "ACK" ||
						root.coopNativeScopedLoopbackFixture("beginB") != "ACK")
'@
$b=@'
					if (root.coopNativeScopedLoopbackFixture("arena") != "ACK")
'@
$w=Replace-One $w $a $b
$w=Replace-One $w ';A=4101,5101,0,0,A;B=4102,5102,0,0,B' ';A=4101,5101,0,0,A;B=4101,5101,1,0,A'
$w=Replace-One $w 'scripts/scenarios/tactical/coop_scoped_battle_fixture' 'scripts/scenarios/tactical/coop_arena_fixture'
if($Tournament){$w=Replace-One $w 'scene.configure(s.Role);' 'scene.configure(s.Role,"tournament");'}
$a='				layer.setScenario(scene);'
$b=@'
				local arena = this.Const.Tactical.CombatInfo.getClone();
				arena.IsArenaMode = true;
				arena.IsFleeingProhibited = true;
				arena.IsLootingProhibited = true;
				layer.setStrategicProperties(arena);
				layer.setScenario(scene);
'@
$w=Replace-One $w $a $b
$w=Replace-One $w '		if ("CoopScopedScene" in root && root.CoopScopedScene.Role == "party_A")' '		if ("CoopScopedScene" in root)'
$w=Replace-One $w ';A=0,0,0,0,A;B=4102,5102,0,0,B' ';A=0,0,0,0,A;B=0,0,0,0,A'
$w=Replace-One $w '			this.logInfo("COOP_SCOPED_QA_HOST_WORLD other=4102 opponent=5102");' '			this.logInfo("COOP_ARENA_QA_WORLD role=" + scene.Role + " reward=0");'

$a='		if (this.m.Scenario != null && "CoopScopedScene" in root)'
$b='		local isCampaignQA = this.m.Scenario != null && "CoopQACampaignEncounter" in root;'
$i=$t.IndexOf($a,[StringComparison]::Ordinal)
$j=$t.IndexOf($b,[StringComparison]::Ordinal)
if($i -lt 0 -or $j -le $i){throw 'Arena tactical update seam missing'}
$replacement=@'
		if (this.m.Scenario != null && "CoopScopedScene" in root)
		{
			local trial = root.CoopScopedScene, fixture = this.m.Scenario;
			local actor = fixture.m.Fighter, foe = fixture.m.Opponent;
			local wire = root.coopNativeEncounterSnapshot();
			local proof = "QC1;seed=" + root.coopNativeSessionSeed() + ";rev=1;offer=5101;nonce=2";
			if ("Victory" in trial)
			{
				if (trial.Role == "party_B" && !trial.Sent)
				{
					if (root.coopNativePublishGuestTactical(proof) != "QUEUED") throw "ARENA_QA_GUEST_RESULT";
					trial.Sent = true;
				}
				if (trial.Role == "party_A" && !trial.Sent)
				{
					local report = root.coopNativeTakeGuestTactical();
					if (report == proof)
					{
						if (root.coopNativeScopedLoopbackFixture("endA") != "ACK") throw "ARENA_QA_SETTLEMENT";
						trial.Sent = true;
					}
					else if (report != "UNAVAILABLE") throw "ARENA_QA_WRONG_RESULT";
				}
				if (!trial.Left && wire.find(";A=0,0,0,0,A;B=0,0,0,0,A") != null)
				{
					trial.Left = true;
					this.exitTactical();
				}
				this.Tactical.update();
				return;
			}
			if (actor == null || foe == null || this.m.IsBattleEnded ||
				this.Tactical.TurnSequenceBar.getActiveEntity() != actor)
			{
				this.Tactical.update();
				return;
			}
			if (!trial.Proved)
			{
				if (this.World.State.isVisible() || !this.m.StrategicProperties.IsArenaMode ||
					!this.m.StrategicProperties.IsLootingProhibited || fixture.m.Proof == null ||
					this.Tactical.getMapSize().X != 26 || this.Tactical.getMapSize().Y != 26 ||
					wire.find(";A=4101,5101,0,0,A;B=4101,5101,1,0,A") == null)
					throw "ARENA_QA_WRONG_SCENE";
				this.flee();
				if (this.m.IsBattleEnded || this.m.IsFleeing || !this.m.StrategicProperties.IsFleeingProhibited)
					throw "ARENA_QA_FLEE_NOT_BLOCKED";
				trial.Proved = true;
				this.logInfo("COOP_ARENA_QA_ENTERED role=" + trial.Role + " " + fixture.m.Proof);
			}
			if (!foe.isAlive())
			{
				this.Tactical.Entities.checkCombatFinished(true);
				if (!this.m.IsBattleEnded && this.Tactical.Entities.getCombatResult() == this.Const.Tactical.CombatResult.EnemyDestroyed)
					this.onBattleEnded();
				return;
			}
			if (trial.Swings == 0)
			{
				local skill = actor.getSkills().getSkillByID("actives.thrust");
				if (skill == null || !skill.isUsable() || !skill.onVerifyTarget(actor.getTile(),foe.getTile()))
					throw "ARENA_QA_ATTACK_TARGET";
				++trial.Swings;
				this.Math.seedRandomString("BBATTACKQA3");
				skill.use(foe.getTile());
			}
			this.Tactical.update();
			return;
		}
'@
$t=$t.Substring(0,$i)+$replacement+"`n"+$t.Substring($j)
$a=@'
			if (trial.Role != "party_A" || !trial.Sent || !isVictory || trial.Swings == 0 ||
				this.m.Scenario.m.Opponent.isAlive() || root.coopNativeScopedLoopbackFixture("endA") != "ACK")
				throw "SCOPED_QA_NATIVE_OUTCOME";
			trial.Left = true;
			this.logInfo("COOP_SCOPED_QA_NATIVE_VICTORY encounter=4101 opponent=5101");
			this.exitTactical();
'@
$b=@'
			if (!isVictory || !trial.Proved || trial.Swings == 0 || this.m.Scenario.m.Opponent.isAlive())
				throw "ARENA_QA_NATIVE_OUTCOME";
			trial.Victory <- true;
			this.logInfo("COOP_ARENA_QA_VICTORY role=" + trial.Role);
'@
$t=Replace-One $t $a $b
[IO.File]::WriteAllText($wf,$w)
[IO.File]::WriteAllText($tf,$t)
