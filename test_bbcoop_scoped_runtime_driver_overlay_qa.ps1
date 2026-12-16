[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath $Mod).ProviderPath
if ((Split-Path -Leaf $root) -cne 'mod' -or
    (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $root))) -cne 'role-qa') {
    throw 'Only a disposable role-qa mod may receive the battle driver fixture.'
}
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'coop_scoped_battle_driver.nut') -Destination (Join-Path $root 'scripts\coop_scoped_battle_driver.nut')
$f=Join-Path $root 'scripts\states\tactical_state.nut'
$t=[IO.File]::ReadAllText($f).Replace([string][char]13,'')
function Replace-One([string]$Text,[string]$Old,[string]$New) {
    if([regex]::Matches($Text,[regex]::Escape($Old)).Count -ne 1){throw "Scoped runtime fixture seam missing"}
    $Text.Replace($Old,$New)
}
$i=$t.IndexOf('					state.ActionDriver <- { Phase=0, Attempted=-1, At=this.Time.getRealTimeF(),',[StringComparison]::Ordinal)
$j=$t.IndexOf([char]10+'				}'+[char]10+'				local d=state.ActionDriver;',$i,[StringComparison]::Ordinal)
if($i -lt 0 -or $j -le $i){throw 'Scoped driver setup seam missing'}
$b=@'
					if (!this.coopBlocksLocalRetreat()) throw "SCOPED_DRIVER_QA_UNSAFE_RETREAT";
					this.flee();
					if (this.m.IsFleeing || this.m.IsBattleEnded || this.World.State.isVisible())
						throw "SCOPED_DRIVER_QA_RETREAT_CHANGED_SCENE";
					local driver=this.new("scripts/coop_scoped_battle_driver");
					if (!driver.start({Gate=gate,Battle=state.Encounter,Role=state.Role,
						Rows=rows,Enemies=[{Slot=1,Actor=target}]},root,this.Tactical,this.Const))
						throw "SCOPED_DRIVER_QA_SETUP";
					state.ActionDriver <- { Phase=0, Attempted=-1, At=this.Time.getRealTimeF(),
						Driver=driver,Controls=driver.m.Controls,Channel=driver.m.Channel };
'@
$t=$t.Substring(0,$i)+$b+$t.Substring($j)
$a=@'
					local result=d.Channel.tick(root,this.Tactical,this.Const,this.Time,
						function(_ignored){this.Math.seedRandomString("BBATTACKQA3");}.bindenv(this));
'@
$b=@'
					local result=d.Driver.tick(root,this.Tactical,this.Time,this.Const,this.updateCurrentEntity.bindenv(this),
						function(seed){this.Math.seedRandomString(seed);}.bindenv(this),
						function(_ignored){this.Math.seedRandomString("BBATTACKQA3");}.bindenv(this));
'@
$t=Replace-One $t $a $b
$i=$t.IndexOf('					if (!("EnemyTurn" in d))',[StringComparison]::Ordinal)
$j=$t.IndexOf('					if (finished != null)',$i,[StringComparison]::Ordinal)
if($i -lt 0 -or $j -le $i){throw 'Scoped driver enemy seam missing'}
$b=@'
					local outcome=d.Driver.tick(root,this.Tactical,this.Time,this.Const,this.updateCurrentEntity.bindenv(this),
						function(seed){this.Math.seedRandomString(seed);}.bindenv(this));
					local finished=outcome == null ? null : outcome.After;
'@
$t=$t.Substring(0,$i)+$b+[char]10+$t.Substring($j)
$a=@'
			this.setInputLocked(true); // Engine witness, never a user session.
			this.Tactical.CameraDirector.update();
'@
$b=@'
			local controlsLive="ActionDriver" in state && state.ActionDriver.Driver.localInput(this.Tactical);
			if (!this.coopCanLocalInput(this.Tactical.TurnSequenceBar.getActiveEntity())) this.cancelCurrentAction();
			this.setInputLocked(!controlsLive);
			this.Tactical.CameraDirector.update();
'@
$t=Replace-One $t $a $b
$i=$t.IndexOf('	function executeEntityTravel(', [StringComparison]::Ordinal)
$j=$t.IndexOf('		if ("CoopQACampaignEncounter" in root)', $i, [StringComparison]::Ordinal)
if($i -lt 0 -or $j -lt $i -or $j-$i -gt 400){throw 'Scoped ordinary movement hook missing'}
$old='		if ("CoopQACampaignEncounter" in root)'
$t=$t.Substring(0,$j)+'		if ("CoopQACampaignEncounter" in root || "CoopScopedNative" in root)'+$t.Substring($j+$old.Length)
[IO.File]::WriteAllText($f,$t)
