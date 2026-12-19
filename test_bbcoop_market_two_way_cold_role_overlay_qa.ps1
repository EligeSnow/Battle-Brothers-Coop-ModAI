[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$DryRun)
$ErrorActionPreference='Stop'
function Plain([string]$p){
  $f=Get-Item -LiteralPath (Resolve-Path -LiteralPath $p).ProviderPath
  for($n=$f;$n;$n=if($n -is [IO.FileInfo]){$n.Directory}else{$n.Parent}){if($n.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected market witness'}}
  $f
}
$r=Plain $Mod
$game=$r.Parent.Parent.Parent.Parent.Parent
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Name -cnotmatch '^\d{8}-\d{6}-[AB]-[a-f0-9]{8}$' -or $game.Parent.FullName -cne 'C:\Games' -or
   $game.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){throw 'Market test needs a disposable role'}
$w=Plain (Join-Path $r.FullName 'scripts\states\world_state.nut')
$module=Plain (Join-Path $PSScriptRoot 'src\scripts\coop_market_menu_live_probe.nut')
$target=Join-Path $r.FullName 'scripts\coop_market_menu_live_probe.nut'
if(Test-Path -LiteralPath $target){throw 'Unexpected earlier market test module'}
$s=[IO.File]::ReadAllText($w.FullName).Replace([string][char]13,'')
$a='\t\tthis.coopUpdateMapClockAndCompany(rootCold);'.Replace('\t',[string][char]9)
$b=@'
		this.coopUpdateMapClockAndCompany(rootCold);
        if(this.coopLivePreviewWorld(rootCold) && "CoopLiveMarketRuntime" in rootCold &&
           rootCold.coopNativePeerLink()=="LIVE")
        {
            local time=this.Time.getRealTimeF();
            if(!("CoopColdMarketQAClock" in rootCold) && !this.isPaused() &&
               rootCold.coopNativeWorldPauseState()=="RUNNING")
                rootCold.CoopColdMarketQAClock<-time;
            if("CoopColdMarketQAClock" in rootCold && !("CoopColdMarketQA" in rootCold) &&
               time-rootCold.CoopColdMarketQAClock>=15.0 && !this.m.MenuStack.hasBacksteps())
            {
                local trial=this.new("scripts/coop_market_menu_live_probe");
                if(!trial.start(this.World,false))throw "BB_COOP_COLD_MARKET_NO_STOCK_TOWN";
                rootCold.CoopColdMarketQA<-trial;
            }
            if("CoopColdMarketQA" in rootCold)rootCold.CoopColdMarketQA.tick(rootCold,this);
        }
'@
if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw 'Missing isolated live market update seam'}
if($DryRun){'BB_COOP_COLD_MARKET_TWO_WAY_OVERLAY_DRY=PASS';return}
[IO.File]::Copy($module.FullName,$target,$false)
[IO.File]::WriteAllText($w.FullName,$s.Replace($a,$b.Replace([string][char]13,'')),[Text.UTF8Encoding]::new($false))
'BB_COOP_COLD_MARKET_TWO_WAY_OVERLAY=PASS'
