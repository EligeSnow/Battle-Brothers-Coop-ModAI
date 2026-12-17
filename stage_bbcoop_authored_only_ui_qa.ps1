[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod,[switch]$ExerciseMarket,[switch]$ExerciseContract)
$ErrorActionPreference='Stop'
function Checked([string]$Path) {
    $file=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Path).ProviderPath
    for($i=$file;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
        if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected authored UI path.'}
    }
    $file
}
$r=Checked $Mod
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only an isolated generated BB role can stage this authored UI test.'
}
$world=Checked (Join-Path $r.FullName 'scripts\states\world_state.nut')
$before=[IO.File]::ReadAllText($world.FullName).Replace([string][char]13,'')
function Change([string]$value,[string]$a,[string]$b) {
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($value,[regex]::Escape($a)).Count -ne 1){throw 'Unexpected authored UI constructor seam.'}
    $value.Replace($a,$b)
}
$after=Change $before 'this.new("scripts/ui/screens/world/world_event_screen")' 'this.new("scripts/coop_live_contract_event_screen")'
$after=Change $after 'this.new("scripts/ui/screens/world/world_town_screen")' 'this.new("scripts/coop_live_market_town_screen")'
$point='this.coopUpdateMapClockAndCompany(rootCold);'
$snippet=@'
this.coopUpdateMapClockAndCompany(rootCold);
		if (this.coopLivePreviewWorld(rootCold) && rootCold.coopNativeWorldPhase()=="WORLD" &&
			rootCold.coopNativePeerLink()=="LIVE" && "coopNativeArmApplicationLane" in rootCold)
		{
			if (!("CoopLiveApplicationMux" in rootCold))
			{
				local mux=this.new("scripts/coop_live_application_mux");
				if(mux.configure(rootCold)) rootCold.CoopLiveApplicationMux <- mux;
			}
			if("CoopLiveApplicationMux" in rootCold && rootCold.CoopLiveApplicationMux.ready() &&
				!("CoopLiveContractView" in rootCold))
			{
				local wire=this.new("scripts/coop_contract_live_transport"),
					control=this.new("scripts/coop_shared_bandit_ui_controller"),
					view=this.new("scripts/coop_contract_event_view");
				local labels={Invite="Invite partner", Select="Match partner's contract",
					Accept="Accept as a shared contract"};
				local refresh=function(screen,item) {
					if(screen.m.JSHandle!=null && screen.isVisible() && !screen.isAnimating())
						screen.m.JSHandle.asyncCall("loadEvent",screen.convertEventToUIData(item));
				};
				if(!("coopVanillaButton" in this.getEventScreen()))
					throw "COOP_AUTHORED_CONTRACT_CLASS_NOT_ACTIVE";
				if(wire.setup(rootCold,rootCold.CoopLiveApplicationMux) &&
					control.attach(rootCold,this.World,wire,true) && view.attach(control,rootCold,refresh,labels))
				{
					rootCold.CoopLiveContractView <- view;
					this.logInfo("COOP_AUTHORED_CONTRACT_CLASS_READY role="+rootCold.coopNativeLocalPartyId());
				}
			}
			if("CoopLiveApplicationMux" in rootCold && rootCold.CoopLiveApplicationMux.ready() &&
				!("CoopLiveMarketRuntime" in rootCold))
			{
				if(!("coopStockShopSwap" in this.m.WorldTownScreen.getShopDialogModule()))
					throw "COOP_AUTHORED_MARKET_CLASS_NOT_ACTIVE";
				local market=this.new("scripts/coop_market_live_runtime");
				if(market.start(rootCold,this.World,rootCold.CoopLiveApplicationMux))
				{
					rootCold.CoopLiveMarketRuntime <- market;
					this.logInfo("COOP_AUTHORED_MARKET_CLASS_READY role="+rootCold.coopNativeLocalPartyId());
				}
			}
		}
		if (this.isVisible() && !this.isInLoadingScreen())
		{
			if ("CoopLiveContractView" in rootCold) rootCold.CoopLiveContractView.tick(this.getEventScreen());
			if ("CoopLiveMarketRuntime" in rootCold) rootCold.CoopLiveMarketRuntime.tick();
		}
'@
$after=Change $after $point $snippet
$modules=@('coop_live_contract_event_screen.nut','coop_live_market_shop_screen.nut','coop_live_market_town_screen.nut',
    'coop_live_application_mux.nut','coop_contract_event_view.nut','coop_contract_live_transport.nut',
    'coop_shared_bandit_ui_controller.nut','coop_shared_bandit_contract.nut','coop_shared_bandit_contract_wire.nut',
    'coop_shared_bandit_acceptance.nut','coop_shared_bandit_event_overlay.nut',
    'coop_shared_bandit_application_provider.nut','coop_location_encounter_plan.nut',
    'coop_market_live_runtime.nut','coop_market_live_wire.nut','coop_market_item_codec.nut',
    'coop_market_seller_escrow.nut','coop_market_sale_observer.nut','coop_market_resale.nut',
    'coop_market_live_view.nut','coop_market_live_host.nut','coop_market_live_guest.nut',
    'coop_market_native_purchase.nut','coop_market_ledger_storage.nut','coop_market_escrow_storage.nut')
if($ExerciseMarket){
    $modules+='coop_market_menu_live_probe.nut'
    $driver=@'
rootCold.CoopLiveMarketRuntime.tick();
        if("CoopLiveMarketRuntime" in rootCold && "CoopScopedNative" in rootCold &&
            rootCold.CoopScopedNative!=null && "Checkpoint" in rootCold.CoopScopedNative &&
            rootCold.CoopScopedNative.Checkpoint.Done && this.isVisible() && !this.isInLoadingScreen())
        {
            if(!("CoopLiveMarketMenuProbe" in rootCold))
            {
                local p=this.new("scripts/coop_market_menu_live_probe");
                if(!p.start(this.World,false)) throw "COOP_AUTHORED_MARKET_QA_NO_TOWN";
                rootCold.CoopLiveMarketMenuProbe <- p;
            }
            rootCold.CoopLiveMarketMenuProbe.tick(rootCold,this);
        }
'@
    $after=Change $after 'rootCold.CoopLiveMarketRuntime.tick();' $driver
}
if($ExerciseContract){
    $modules+=@('coop_contract_menu_live_probe.nut','coop_shared_bandit_bootstrap_qa.nut')
    $anchor='rootCold.CoopLiveContractView.tick(this.getEventScreen());'
    $driver=@'
rootCold.CoopLiveContractView.tick(this.getEventScreen());
        local proceedFromMarket=true;
        if (__EXPECT_MARKET__ && !("CoopMarketBeforeContractQAComplete" in rootCold))
        {
            proceedFromMarket=false;
            if ("CoopLiveMarketMenuProbe" in rootCold && rootCold.CoopLiveMarketMenuProbe.m.Settled)
            {
                local town=this.m.WorldTownScreen;
                if (town.isVisible() && !town.isAnimating())
                    this.town_screen_main_dialog_module_onLeaveButtonClicked();
                proceedFromMarket=!town.isVisible() && !town.isAnimating() &&
                    this.getCurrentTown()==null && !this.getMenuStack().hasBacksteps();
                if (proceedFromMarket) rootCold.CoopMarketBeforeContractQAComplete <- true;
            }
        }
        if (proceedFromMarket && "CoopLiveContractView" in rootCold && "CoopScopedNative" in rootCold &&
            rootCold.CoopScopedNative!=null && "Checkpoint" in rootCold.CoopScopedNative &&
            rootCold.CoopScopedNative.Checkpoint.Done && this.isVisible() && !this.isInLoadingScreen())
        {
            if (!("CoopLiveContractMenuProbe" in rootCold))
            {
                local p=this.new("scripts/coop_contract_menu_live_probe");
                if (!p.start(this.World,"contract.drive_away_bandits,66,100,R,73,85"))
                    throw "COOP_AUTHORED_CONTRACT_QA_NO_NATURAL_OFFER";
                rootCold.CoopLiveContractMenuProbe <- p;
            }
            rootCold.CoopLiveContractMenuProbe.tick(rootCold,this);
        }
'@
    $after=Change $after $anchor ($driver.Replace('__EXPECT_MARKET__',$(if($ExerciseMarket){'true'}else{'false'})))
}
foreach($name in $modules){
    $from=Checked (Join-Path $PSScriptRoot "src\scripts\$name")
    $to=Join-Path $r.FullName "scripts\$name"
    if(Test-Path -LiteralPath $to){
        $existing=Checked $to
        if((Get-FileHash -LiteralPath $from.FullName).Hash -cne (Get-FileHash -LiteralPath $existing.FullName).Hash){
            throw 'Generated role already has a different authored module.'
        }
    }else{
        [IO.File]::Copy($from.FullName,$to,$false)
    }
}
[IO.File]::WriteAllText($world.FullName,$after)
'BB_COOP_AUTHORED_ONLY_UI_STAGE=PASS no_stock_files_copied'
