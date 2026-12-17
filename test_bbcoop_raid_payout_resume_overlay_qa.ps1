[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if($r.Name -cne 'mod' -or $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only an isolated QA role can check a resumed payout.'
}
$src=Join-Path $PSScriptRoot 'src\scripts\coop_stock_location_contract_qa.nut'
$dst=Join-Path $r.FullName 'scripts\coop_stock_location_contract_qa.nut'
$world=Join-Path $r.FullName 'scripts\states\world_state.nut'
foreach($p in @($src,$world,(Split-Path -Parent $world), (Split-Path -Parent $dst),$r.FullName)){
    if((Get-Item -LiteralPath $p).Attributes -band [IO.FileAttributes]::ReparsePoint){
        throw 'Redirected resumed payout probe file.'
    }
}
$s=[IO.File]::ReadAllText($world).Replace([string][char]13,'')
function Replace-One([string]$a,[string]$b){
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($script:s,[regex]::Escape($a)).Count -ne 1){throw "Missing resumed payout seam: $a"}
    $script:s=$script:s.Replace($a,$b)
}
$a=@'
		root.CoopPreviewResumed <- true;
'@
$b=@'
		root.CoopPreviewResumed <- true;
		local pay=this.new("scripts/coop_stock_location_contract_qa");
		if (!pay.prepareResumedPayout(role,this)) throw "STOCK_BANDIT_QA_RESUMED_CONTRACT_NOT_READY";
		root.CoopRaidResumePayout <- pay;
'@
Replace-One $a $b
$a=@'
		this.coopUpdateMapClockAndCompany(rootCold);
'@
$b=@'
		this.coopUpdateMapClockAndCompany(rootCold);
		if ("CoopRaidResumePayout" in rootCold)
			rootCold.CoopRaidResumePayout.tickResumedPayout(this,rootCold);
'@
Replace-One $a $b
[IO.File]::Copy($src,$dst,$false)
[IO.File]::WriteAllText($world,$s)
