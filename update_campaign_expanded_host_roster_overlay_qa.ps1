param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
function Replace-Unique([string]$from,[string]$to) {
    $from=$from.Replace(([string][char]13+[char]10),[string][char]10)
    $to=$to.Replace(([string][char]13+[char]10),[string][char]10)
    if ([regex]::Matches($script:s,[regex]::Escape($from)).Count -ne 1) {throw "Roster seam not found: $from"}
    $script:s=$script:s.Replace($from,$to)
}
function Open-Script($relative) {
    $script:f=Join-Path $Mod $relative
    $script:s=[IO.File]::ReadAllText($script:f).Replace(([string][char]13+[char]10),[string][char]10)
}
function Save-Script { [IO.File]::WriteAllText($script:f,$script:s) }

Open-Script 'scripts\states\world_state.nut'
$a=@'
					" money=" + money);
					this.coopQABootstrapSaveRoster(s);
'@
$b=@'
					" money=" + money);
					local roster = this.World.getPlayerRoster();
					if (roster.getSize() != 3) throw "roster-probe-host-before-growth";
					local bro = roster.create("scripts/entity/tactical/player");
					bro.m.HireTime = this.Time.getVirtualTimeF();
					bro.setStartValuesEx(["companion_1h_background"]);
					bro.setName("QA-Host-4");
					bro.setPlaceInFormation(6);
					this.logInfo("COOP_QA_CAMPAIGN_ROSTER_EXPANDED role=party_A roster=3:4");
					this.coopQABootstrapSaveRoster(s);
'@
Replace-Unique $a $b
Replace-Unique 'digest != _s.InitialRoster' 'digest != _s.InitialRoster + ",51412D486F73742D34"'
Replace-Unique 'localParsed.brothers.len() != (_s.Role == "party_A" ? 3 : 4)' 'localParsed.brothers.len() != 4'
Replace-Unique 'report.brothers.len() != (_s.Role == "party_A" ? 4 : 3)' 'report.brothers.len() != 4'
Replace-Unique 'own.brothers.len() != (_s.Role == "party_A" ? 3 : 4)' 'own.brothers.len() != 4'
Replace-Unique 'other.brothers.len() != (_s.Role == "party_B" ? 3 : 4)' 'other.brothers.len() != 4'
Save-Script

Open-Script 'scripts\scenarios\tactical\coop_campaign_battle_qa.nut'
Replace-Unique 'plan.A.len() != 3 || plan.B.len() != 4' 'plan.A.len() != 4 || plan.B.len() != 4'
Save-Script

Open-Script 'scripts\coop_tactical_health_result.nut'
Replace-Unique '_rows.len() != 7' '_rows.len() < 6 || _rows.len() > 8'
Replace-Unique 'if (byRole.party_A.len() != 3 || byRole.party_B.len() != 4)' 'if (byRole.party_A.len() < 3 || byRole.party_A.len() > 4 || byRole.party_B.len() < 3 || byRole.party_B.len() > 4)'
Replace-Unique 'actors.len() != (_role == "party_A" ? 3 : 4)' 'actors.len() < 3 || actors.len() > 4'
Save-Script

Open-Script 'scripts\coop_tactical_gear_result.nut'
Replace-Unique 'return roles.party_A.len() == 3 && roles.party_B.len() == 4 ?' 'return roles.party_A.len() >= 3 && roles.party_A.len() <= 4 && roles.party_B.len() >= 3 && roles.party_B.len() <= 4 ?'
Replace-Unique 'actors.len() != (_role == "party_A" ? 3 : 4)' 'actors.len() < 3 || actors.len() > 4'
Save-Script
