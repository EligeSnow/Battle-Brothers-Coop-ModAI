[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath $Mod).ProviderPath
if ((Split-Path -Leaf $root) -cne 'mod' -or
    (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $root))) -cne 'role-qa') {
    throw 'Only a disposable role-qa mod may receive the guest movement fixture.'
}
$tf=Join-Path $root 'scripts\states\tactical_state.nut'
$cf=Join-Path $root 'scripts\scenarios\tactical\coop_campaign_battle_qa.nut'
$t=[IO.File]::ReadAllText($tf).Replace([string][char]13,'')
$c=[IO.File]::ReadAllText($cf).Replace([string][char]13,'')
function Replace-One([string]$Text,[string]$Old,[string]$New) {
    if([regex]::Matches($Text,[regex]::Escape($Old)).Count -ne 1){throw "Guest movement fixture seam missing"}
    $Text.Replace($Old,$New)
}
$c=Replace-One $c 'local x = side == 0 ? (i == 0 ? 9 : 11) : (i == 3 ? 16 : (i == 2 ? 12 : 13));' 'local x = side == 0 ? (i == 0 ? 9 : 11) : (i == 0 ? 15 : (i == 3 ? 16 : (i == 2 ? 12 : 13)));'
$i=$t.IndexOf('						if (d.Phase == 2)',[StringComparison]::Ordinal)
$j=$t.IndexOf([char]10+'					}'+[char]10+'					local result=d.Channel.tick',$i,[StringComparison]::Ordinal)
if($i -lt 0 -or $j -le $i){throw 'Guest move action seam missing'}
$b=@'
						if (d.Phase == 2)
						{
							local here=actor.getTile(), chosen=null;
							for (local k=0;k<6;++k)
								if (here.hasNextTile(k))
								{
									local tile=here.getNextTile(k), q=d.Controls.query(actor,actor,1,tile,null);
									if (d.Controls.proposal("move",q,this.Tactical,this.Const) != null){chosen=tile;break;}
								}
							if (chosen == null || this.coopConfirmMoveFromUI(actor,chosen) != (state.Role == "party_B") ||
								this.coopConfirmMoveFromUI(actor,chosen))
								throw "SCOPED_ACTION_QA_GUEST_MOVE_INPUT";
						}
'@
$t=$t.Substring(0,$i)+$b+$t.Substring($j)
$a=@'
							(d.Phase == 2 && (result.Kind != "melee" || result.Order.Query.Owner != "party_B" ||
							 result.After.HP >= result.Order.Before.HP)))
'@
$b=@'
							(d.Phase == 2 && (result.Kind != "move" || result.Order.Query.Owner != "party_B" ||
							 result.After.AP >= 9 || result.After.Fat <= 0)))
'@
$t=Replace-One $t $a $b
[IO.File]::WriteAllText($tf,$t)
[IO.File]::WriteAllText($cf,$c)
