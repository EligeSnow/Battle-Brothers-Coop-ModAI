[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath $Mod).ProviderPath
if ((Split-Path -Leaf $root) -cne 'mod' -or
    (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $root))) -cne 'role-qa') {
    throw 'Only a disposable role-qa mod may receive the retreat outcome fixture.'
}
$tf=Join-Path $root 'scripts\states\tactical_state.nut'
$cf=Join-Path $root 'scripts\scenarios\tactical\coop_campaign_battle_qa.nut'
$t=[IO.File]::ReadAllText($tf).Replace([string][char]13,'')
$c=[IO.File]::ReadAllText($cf).Replace([string][char]13,'')
function Replace-One([string]$Text,[string]$Old,[string]$New) {
    if([regex]::Matches($Text,[regex]::Escape($Old)).Count -ne 1){throw "Retreat result seam missing: $Old"}
    $Text.Replace($Old,$New)
}
$c=Replace-One $c 'if (side == 0 && i == 1) actor.getBaseProperties().Initiative=189;' 'if (side == 0 && i == 1) { actor.getBaseProperties().Initiative=189; actor.getBaseProperties().MeleeSkill=95; }'
$c=Replace-One $c 'enemy.setHitpoints(50);' 'enemy.setHitpoints(1);'
$t=Replace-One $t 'AllowRetreat=true},root,this.Tactical,this.Const))' 'AllowRetreat=true,AllowSplitMan=true},root,this.Tactical,this.Const))'
$i=$t.IndexOf('				else if (d.Phase == 44)',[StringComparison]::Ordinal)
$j=$t.IndexOf([char]10+'			}'+[char]10+'			if (state.Noted && "ActionDriver" in state)',$i,[StringComparison]::Ordinal)
if($i -lt 0 -or $j -le $i){throw 'Retreat outcome action seam missing'}
$b=@'
				else if (d.Phase == 4)
				{
					if (this.Time.getRealTimeF()-d.At > 14.0) throw "SCOPED_RETREAT_RESULT_QA_TIMEOUT";
					if (d.Attempted != 4)
					{
						d.Attempted=4;
						local choice=null;
						foreach (skill in ["actives.thrust","actives.chop","actives.slash","actives.stab","actives.split_man"])
							if (d.Controls.proposal("melee",d.Controls.query(actor,actor,3,target.getTile(),skill),
								this.Tactical,this.Const) != null){choice=skill;break;}
						if (choice == null ||
							this.coopConfirmScopedAttackFromUI(actor,target.getTile(),choice) != (state.Role == "party_A"))
							throw "SCOPED_RETREAT_RESULT_QA_FINISH_INPUT role="+state.Role+
								" picked="+choice+" actor="+actor.getTile().SquareCoords.X+","+actor.getTile().SquareCoords.Y+
								" enemy="+target.getTile().SquareCoords.X+","+target.getTile().SquareCoords.Y;
					}
					local final=d.Driver.tick(root,this.Tactical,this.Time,this.Const,this.updateCurrentEntity.bindenv(this),
						function(seed){this.Math.seedRandomString(seed);}.bindenv(this),
						function(_ignored){this.Math.seedRandomString("BBATTACKQA3");}.bindenv(this));
					if (final != null)
					{
						if (final.Kind != "melee" || final.Order.Query.Owner != "party_A" || target.isAlive() ||
							d.Departing.isPlacedOnMap() || !d.Departing.isAlive())
							throw "SCOPED_RETREAT_RESULT_QA_FINAL_HIT";
						this.logInfo("COOP_SCOPED_RETREAT_RESULT_QA_FINISHED role="+state.Role+
							" withdrawn=party_B:1 hp="+d.Departing.getHitpoints());
						d.Phase=6;
					}
				}
'@
$t=$t.Substring(0,$i)+$b+$t.Substring($j)
[IO.File]::WriteAllText($tf,$t)
[IO.File]::WriteAllText($cf,$c)
