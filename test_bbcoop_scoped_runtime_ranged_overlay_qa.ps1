[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath $Mod).ProviderPath
if ((Split-Path -Leaf $root) -cne 'mod' -or
    (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $root))) -cne 'role-qa') {
    throw 'Only a disposable role-qa mod may receive the scoped ranged fixture.'
}
$f=Join-Path $root 'scripts\states\tactical_state.nut'
$t=[IO.File]::ReadAllText($f).Replace([string][char]13,'')
function Replace-One([string]$Text,[string]$Old,[string]$New) {
    if([regex]::Matches($Text,[regex]::Escape($Old)).Count -ne 1){throw "Scoped ranged fixture seam missing: $Old"}
    $Text.Replace($Old,$New)
}
$t=Replace-One $t 'Rows=rows,Enemies=[{Slot=1,Actor=target}]},root,this.Tactical,this.Const))' 'Rows=rows,Enemies=[{Slot=1,Actor=target}],AllowBoundedCrossbow=true},root,this.Tactical,this.Const))'
$a=@'
						d.Phase=5;
					}
				}
			}
			local controlsLive=
'@
$b=@'
						d.Phase=5;
						d.At=this.Time.getRealTimeF();
					}
				}
				else if (d.Phase == 5)
				{
					if (this.Time.getRealTimeF()-d.At > 16.0) throw "SCOPED_RANGED_QA_TIMEOUT";
					if (d.Attempted != 5)
					{
						d.Attempted=5;
						if (!target.isAlive() || this.coopConfirmScopedAttackFromUI(actor,actor.getTile(),"actives.shoot_bolt") ||
							this.coopConfirmScopedAttackFromUI(actor,target.getTile(),"actives.shoot_bolt") != (state.Role == "party_B") ||
							this.coopConfirmScopedAttackFromUI(actor,target.getTile(),"actives.shoot_bolt"))
							throw "SCOPED_RANGED_QA_TARGET_INPUT";
					}
					local result=d.Driver.tick(root,this.Tactical,this.Time,this.Const,this.updateCurrentEntity.bindenv(this),
						function(seed){this.Math.seedRandomString(seed);}.bindenv(this),
						function(_ignored){this.Math.seedRandomString("BB-QA-CAMPAIGN-RANGED-1");}.bindenv(this));
					if (result != null)
					{
						local before=result.Order.Before, after=result.After;
						if (result.Kind != "melee" || result.Order.Query.Owner != "party_B" || result.Order.Query.Slot != 3 ||
							result.Order.Query.Skill != "actives.shoot_bolt" || before.Weapon == null || !("Ammo" in after) ||
							after.Loaded || after.Ammo != before.Count || after.AP != before.AP-3 || after.HP >= before.HP)
							throw "SCOPED_RANGED_QA_NATIVE_RESULT";
						this.logInfo("COOP_SCOPED_RANGED_QA_FINISHED role="+state.Role+" BOLT1;hp="+before.HP+":"+after.HP+
							";ap="+before.AP+":"+after.AP+";ammo="+before.Count+":"+after.Ammo+";unloaded=true");
						d.Phase=6;
					}
				}
			}
			local controlsLive=
'@
$t=Replace-One $t $a $b
[IO.File]::WriteAllText($f,$t)
