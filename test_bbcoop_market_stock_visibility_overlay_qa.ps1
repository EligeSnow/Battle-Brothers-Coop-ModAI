[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod,[switch]$ShareSale)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if($r.Name -cne 'mod' -or $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only an isolated QA role can check market visibility.'
}
$src=Join-Path $PSScriptRoot 'src\scripts\coop_market_stock_probe.nut'
$dst=Join-Path $r.FullName 'scripts\coop_market_stock_probe.nut'
$f=Join-Path $r.FullName 'scripts\states\world_state.nut'
foreach($p in @($src,$f,(Split-Path -Parent $f),(Split-Path -Parent $dst),$r.FullName)){
    if((Get-Item -LiteralPath $p).Attributes -band [IO.FileAttributes]::ReparsePoint){
        throw 'Redirected market probe file.'
    }
}
$s=[IO.File]::ReadAllText($f).Replace([string][char]13,'')
$a='		this.coopUpdateMapClockAndCompany(rootCold);'
$b=@'
		this.coopUpdateMapClockAndCompany(rootCold);
		if (!("CoopMarketStockProbe" in rootCold))
		{
			rootCold.CoopMarketStockProbe <- this.new("scripts/coop_market_stock_probe");
			if (!rootCold.CoopMarketStockProbe.configure(__SHARE_TEST__))
				throw "MARKET_VISIBILITY_QA_CONFIGURATION";
		}
		rootCold.CoopMarketStockProbe.update(rootCold,this);
'@
if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw 'Missing isolated stock market seam.'}
[IO.File]::Copy($src,$dst,$false)
$flag=if($ShareSale){'true'}else{'false'}
[IO.File]::WriteAllText($f,$s.Replace($a,$b.Replace([string][char]13,'').Replace('__SHARE_TEST__',$flag)))
