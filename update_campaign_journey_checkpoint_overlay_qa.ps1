param([Parameter(Mandatory=$true)][string]$World)
$ErrorActionPreference='Stop'
$s=[IO.File]::ReadAllText($World)
$a='			_s.Done = true;' + [char]10 + '			this.logInfo("COOP_QA_CAMPAIGN_POST_PATROL_ARRIVED role=" + _s.Role + " local=" + x +'
$b=@'
			local stem = _s.Role == "party_A" ? "bbcoop_qa_campaign_journey_A" : "bbcoop_qa_campaign_journey_B";
			this.saveCampaign(stem,stem);
			this.logInfo("COOP_QA_CAMPAIGN_JOURNEY_SAVED role=" + _s.Role + " stem=" + stem + " local=" + x + ",-4");
			_s.Done = true;
			this.logInfo("COOP_QA_CAMPAIGN_POST_PATROL_ARRIVED role=" + _s.Role + " local=" + x +
'@
$b=$b.Replace(([string][char]13+[char]10),[string][char]10)
if ([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1) {throw 'Expected journey checkpoint insertion seam missing'}
[IO.File]::WriteAllText($World,$s.Replace($a,$b))
