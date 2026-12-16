param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
function Replace-Unique([string]$from,[string]$to) {
    $from=$from.Replace(([string][char]13+[char]10),[string][char]10)
    $to=$to.Replace(([string][char]13+[char]10),[string][char]10)
    if ([regex]::Matches($script:s,[regex]::Escape($from)).Count -ne 1) {throw 'Expected shared patrol seam missing'}
    $script:s=$script:s.Replace($from,$to)
}
function Open-Script($relative) {
    $script:f=Join-Path $Mod $relative
    $script:s=[IO.File]::ReadAllText($script:f).Replace(([string][char]13+[char]10),[string][char]10)
}
function Save-Script { [IO.File]::WriteAllText($script:f,$script:s) }

Open-Script 'scripts\events\events\coop_battle_offer_event.nut'
Replace-Unique 'A hostile company is nearby. Both companies must accept before entering the shared battle.' 'Shared patrol: defeat the identified hostile company. Both companies must join. The normal battle loot is shared; there is no extra quest reward.'
Replace-Unique 'Text = "Join battle"' 'Text = "Join patrol"'
Replace-Unique 'Co-op battle offer (' 'Co-op patrol ('
Save-Script

Open-Script 'scripts\states\world_state.nut'
$a=@'
			source.Done = true;
			this.logInfo("COOP_QA_CAMPAIGN_WORLD_OPPONENT_COMMITTED role=" + _s.Role + " host=" + source.HostID);
'@
$b=@'
			local patrol = this.new("scripts/coop_shared_patrol_qa");
			if (!patrol.configure(source.HostID.tointeger(),"309002") ||
				!patrol.vote("party_A",true) || !patrol.vote("party_B",true) ||
				patrol.getState() != "ACTIVE")
				throw "shared-patrol-activation";
			source.Patrol <- patrol;
			this.logInfo("COOP_QA_CAMPAIGN_PATROL_ACTIVE role=" + _s.Role + " proof=" + patrol.key());
			source.Done = true;
			this.logInfo("COOP_QA_CAMPAIGN_WORLD_OPPONENT_COMMITTED role=" + _s.Role + " host=" + source.HostID);
'@
Replace-Unique $a $b
$a=@'
			local origin = s.WorldEncounterSource;
			if (payout == null || (p.Role == "party_A" &&
'@
$b=@'
			local origin = s.WorldEncounterSource;
			if (!("Patrol" in origin) || !origin.Patrol.complete(p.EnemySourceID.tointeger(),p.Battle,true))
			{
				this.logWarning("COOP_QA_CAMPAIGN_TACTICAL_FAILED shared-patrol-result");
				return;
			}
			if (payout == null || (p.Role == "party_A" &&
'@
Replace-Unique $a $b
$a=@'
			local stem = p.Role == "party_A" ? "bbcoop_qa_campaign_result_A" : "bbcoop_qa_campaign_result_B";
			this.saveCampaign(stem,stem);
'@
$b=@'
			local flags = this.World.Statistics.getFlags();
			flags.set("BBQASharedPatrol",origin.Patrol.key());
			this.logInfo("COOP_QA_CAMPAIGN_PATROL_COMPLETE role=" + p.Role + " proof=" + origin.Patrol.key() + " extraReward=0");
			local stem = p.Role == "party_A" ? "bbcoop_qa_campaign_result_A" : "bbcoop_qa_campaign_result_B";
			this.saveCampaign(stem,stem);
'@
Replace-Unique $a $b
Save-Script
