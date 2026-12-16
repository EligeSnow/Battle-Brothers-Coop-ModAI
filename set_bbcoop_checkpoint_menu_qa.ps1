[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Menu,[Parameter(Mandatory=$true)][ValidateSet('bbcoop_qa_campaign_result','bbcoop_qa_campaign_result2','bbcoop_qa_campaign_journey')][string]$Stem)
$ErrorActionPreference='Stop'
$s=[IO.File]::ReadAllText($Menu).Replace(([string][char]13+[char]10),[string][char]10)
$a=@'
				local stem = "CoopQAColdSeriesResult" in root && root.CoopQAColdSeriesResult ?
					"bbcoop_qa_campaign_result2_" : "bbcoop_qa_campaign_result_";
				this.m.SelectedCampaignFileName = stem + (role == "party_A" ? "A" : "B");
'@
$a=$a.Replace(([string][char]13+[char]10),[string][char]10)
if ([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1) {
    throw 'The verified QA menu checkpoint selector was not found. The game was not started.'
}
# Use the same whitelisted stem used to stage the exact save file.
$indent=[string][char]9 * 4
$b=$indent+'this.m.SelectedCampaignFileName = "'+$Stem+'_" + (role == "party_A" ? "A" : "B");'
[IO.File]::WriteAllText($Menu,$s.Replace($a,$b))
