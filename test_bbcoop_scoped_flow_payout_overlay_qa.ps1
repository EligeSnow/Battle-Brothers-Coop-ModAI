[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath $Mod).ProviderPath
if ((Split-Path -Leaf $root) -cne 'mod' -or
    (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $root))) -cne 'role-qa') {
    throw 'Only a disposable role-qa mod may receive the reusable scoped settlement fixture.'
}
$leaf='coop_scoped_victory_flow.nut'
Copy-Item -LiteralPath (Join-Path $PSScriptRoot $leaf) -Destination (Join-Path $root "scripts\$leaf")
$wf=Join-Path $root 'scripts\states\world_state.nut'
$tf=Join-Path $root 'scripts\states\tactical_state.nut'
$w=[IO.File]::ReadAllText($wf).Replace([string][char]13,'')
$t=[IO.File]::ReadAllText($tf).Replace([string][char]13,'')
$i=$t.IndexOf('				if (!("VictoryArm" in state))',[StringComparison]::Ordinal)
$j=$t.IndexOf([char]10+'			}'+[char]10+'			local controlsLive=',$i,[StringComparison]::Ordinal)
if($i -lt 0 -or $j -le $i){throw 'Scoped flow tactical seam missing'}
$body=@'
				if (!("Flow" in state))
				{
					state.Flow <- this.new("scripts/coop_scoped_victory_flow");
					if (!state.Flow.arm(root,{Role=state.Role,Encounter=state.Encounter,Opponent=state.Opponent,
						Money=state.Money,Loot=state.Source.LootTotal})) throw "DRIVER_PAYOUT_QA_FLOW_ARM";
				}
				if (runtime.Phase == 6 && !("Victory" in state))
				{
					local enemy=this.m.Scenario.getQAEnemy();
					this.Tactical.Entities.checkCombatFinished(true);
					if (enemy == null || enemy.isAlive() ||
						!state.Flow.acceptNative(root,this.m.Scenario.getQARows(),this.Tactical.Entities,this.Const,
							gate,this.World.Assets,this.World.Statistics.getFlags(),this.Tactical.getRetreatRoster()))
						throw "DRIVER_PAYOUT_QA_FLOW_ACCEPT";
					state.Victory <- state.Flow.m.Result;
					runtime.Driver.stop(root);
					this.logInfo("COOP_SCOPED_END_QA_VICTORY role="+state.Role+" "+state.Victory);
				}
				if (state.Flow.readyToReturn(root))
				{
					state.Left <- true;
					this.exitTactical();
					return;
				}
'@
$t=$t.Substring(0,$i)+$body+$t.Substring($j)
$i=$w.IndexOf('			local survivor=this.new("scripts/coop_scoped_survivor_state");',[StringComparison]::Ordinal)
$j=$w.IndexOf('			opponent.die();',$i,[StringComparison]::Ordinal)
if($i -lt 0 -or $j -le $i){throw 'Scoped flow world seam missing'}
$body=@'
			local survivor=this.new("scripts/coop_scoped_survivor_state"), flags=this.World.Statistics.getFlags();
			local settled=state.Flow.settleOwn(root,this.World.getPlayerRoster(),this.World.Assets,flags);
			if (settled == null || state.Flow.settleOwn(root,this.World.getPlayerRoster(),this.World.Assets,flags) != null ||
				flags.getAsInt(state.Flow.m.Credit.Key) != 1)
				throw "DRIVER_PAYOUT_QA_FLOW_SETTLEMENT";
			local result=settled.Local, paid=settled.Paid;
'@
$w=$w.Substring(0,$i)+$body+[char]10+$w.Substring($j)
[IO.File]::WriteAllText($wf,$w)
[IO.File]::WriteAllText($tf,$t)
