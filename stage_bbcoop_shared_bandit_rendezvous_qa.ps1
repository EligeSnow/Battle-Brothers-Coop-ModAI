[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if($r.Name -cne 'mod' -or $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only an isolated QA role can check two native shared-contract offers.'
}
$f=Join-Path $r.FullName 'scripts\states\world_state.nut'
foreach($p in @($r.FullName,(Split-Path -Parent $f),$f)){
    if((Get-Item -LiteralPath $p).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected contract QA file.'}
}
$names=@('coop_shared_bandit_rendezvous_qa.nut','coop_shared_bandit_bootstrap_qa.nut',
    'coop_shared_bandit_contract.nut','coop_shared_bandit_contract_wire.nut',
    'coop_shared_bandit_acceptance.nut','coop_shared_bandit_event_overlay.nut',
    'coop_shared_bandit_application_provider.nut','coop_location_encounter_plan.nut')
foreach($n in $names){
    $src=Join-Path $PSScriptRoot "src\scripts\$n"
    $dst=Join-Path $r.FullName "scripts\$n"
    if((Get-Item -LiteralPath $src).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected contract module.'}
    if(!(Test-Path -LiteralPath $dst)){[IO.File]::Copy($src,$dst,$false)}
    elseif((Get-FileHash -LiteralPath $src).Hash -cne (Get-FileHash -LiteralPath $dst).Hash){
        throw 'Existing generated module differs from the QA source.'
    }
}
$s=[IO.File]::ReadAllText($f).Replace([string][char]13,'')
$a=@'
		this.coopUpdateMapClockAndCompany(rootCold);
'@
$b=@'
		this.coopUpdateMapClockAndCompany(rootCold);
		if ("CoopScopedNative" in rootCold && rootCold.CoopScopedNative!=null &&
			"Checkpoint" in rootCold.CoopScopedNative && rootCold.CoopScopedNative.Checkpoint.Done &&
			this.isVisible() && !this.isInLoadingScreen() &&
			rootCold.coopNativeWorldPhase()=="WORLD" && rootCold.coopNativePeerLink()=="LIVE")
		{
			if (!("CoopSharedStockRendezvousQA" in rootCold))
			{
				local runner=this.new("scripts/coop_shared_bandit_rendezvous_qa");
				if (!runner.start(rootCold,this.World,"BB-COOP-SHARED-STOCK-RENDEZVOUS-QA-1"))
					throw "COOP_SHARED_STOCK_RENDEZVOUS_NOT_AVAILABLE";
				rootCold.CoopSharedStockRendezvousQA <- runner;
			}
			rootCold.CoopSharedStockRendezvousQA.tick();
		}
'@
$a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw 'Missing isolated shared-contract phase seam.'}
[IO.File]::WriteAllText($f,$s.Replace($a,$b))
'BB_COOP_SHARED_BANDIT_RENDEZVOUS_STAGE=PASS guarded_real_stock'
