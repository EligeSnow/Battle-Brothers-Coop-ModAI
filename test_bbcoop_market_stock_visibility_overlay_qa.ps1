[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod,[switch]$ShareSale,[switch]$ApplicationLane,[switch]$LiveFacade,[switch]$ReverseTrade,[string]$StockTownSource,[ValidateSet('Spear','Surcoat','Bolts')][string]$FixtureItem='Spear')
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
			if (!rootCold.CoopMarketStockProbe.configure(__SHARE_TEST__,__APP_TEST__,__REVERSE_TEST__,__NATIVE_SHOP_TEST__,"__FIXTURE_ITEM__"))
				throw "MARKET_VISIBILITY_QA_CONFIGURATION";
		}
		rootCold.CoopMarketStockProbe.update(rootCold,this);
'@
if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw 'Missing isolated stock market seam.'}
if($LiveFacade){
    if(!$ApplicationLane -or (Test-Path -LiteralPath $dst)){throw 'Only a fresh isolated live-facade probe can be staged.'}
    $probe=[IO.File]::ReadAllText($src)
    $keys=@{
        coopNativeArmApplicationLaneQA='coopNativeArmApplicationLane'
        coopNativePublishApplicationQA='coopNativePublishApplication'
        coopNativeTakeApplicationQA='coopNativeTakeApplication'
        coopNativeApplicationAckedQA='coopNativeApplicationAcked'
        'BB-COOP-APPLICATION-LANE-QA-1'='BB-COOP-APPLICATION-LANE-1'
    }
    foreach($key in $keys.Keys){
        if(!$probe.Contains($key)){throw 'Expected isolated native-facade seam.'}
        $probe=$probe.Replace($key,$keys[$key])
    }
    [IO.File]::WriteAllText($dst,$probe)
}else{
    [IO.File]::Copy($src,$dst,$false)
}
foreach($name in @('coop_market_item_codec.nut','coop_market_sale_observer.nut','coop_market_native_purchase.nut')){
    $from=Join-Path $PSScriptRoot "src\scripts\$name"
    $to=Join-Path $r.FullName "scripts\$name"
    if((Get-Item -LiteralPath $from).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected market adapter.'}
    [IO.File]::Copy($from,$to,$false)
}
$flag=if($ShareSale){'true'}else{'false'}
$app=if($ApplicationLane){'true'}else{'false'}
$reverse=if($ReverseTrade){'true'}else{'false'}
$nativeShop='false'
if($StockTownSource){
    & (Join-Path $PSScriptRoot 'stage_bbcoop_market_native_shop_qa.ps1') -Mod $r.FullName -StockTownSource $StockTownSource
    $nativeShop='true'
}
[IO.File]::WriteAllText($f,$s.Replace($a,$b.Replace([string][char]13,'').Replace('__SHARE_TEST__',$flag).Replace('__APP_TEST__',$app).Replace('__REVERSE_TEST__',$reverse).Replace('__NATIVE_SHOP_TEST__',$nativeShop).Replace('__FIXTURE_ITEM__',$FixtureItem)))
