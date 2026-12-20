[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod,[switch]$Cold)
$ErrorActionPreference='Stop'
function Checked([string]$Path) {
    $file=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Path).ProviderPath
    for($i=$file;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
        if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected authored UI path.'}
    }
    $file
}
$layout=& (Join-Path $PSScriptRoot 'get_bbcoop_layout_qa.ps1')
$marker=Checked (Join-Path $PSScriptRoot 'scoped-v9-live.marker')
$r=Checked $Mod
if($marker.PSIsContainer -or [IO.File]::ReadAllText($marker.FullName).Trim() -cne 'BB-COOP-SCOPED-V9-LIVE-MENUS-1' -or
   !$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.FullName -cne (Join-Path $layout.Build 'role-qa')){
    throw 'Only a generated role inside this co-op installation may stage live UI.'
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
				local market=this.new("scripts/coop_market_live_runtime"), saved=null;
				if ("CoopPreviewResumed" in rootCold && rootCold.CoopPreviewResumed)
				{
					local f=this.World.Statistics.getFlags();
					local key="BBCoopScopedCheckpointFrontier";
					saved=this.new("scripts/coop_market_campaign_checkpoint").resumeSpec(rootCold,
						this.World,f.has(key) ? f.get(key):null);
					if (saved==null)
					{
						if (!("CoopLiveMarketRestoreRefused" in rootCold))
						{
							rootCold.CoopLiveMarketRestoreRefused <- true;
							this.logWarning("COOP_LIVE_MARKET_RESTORE_REFUSED paired market flags missing");
						}
					}
				}
				if((!("CoopLiveMarketRestoreRefused" in rootCold)) &&
					market.start(rootCold,this.World,rootCold.CoopLiveApplicationMux,saved))
				{
					rootCold.CoopLiveMarketRuntime <- market;
					this.logInfo("COOP_AUTHORED_MARKET_CLASS_READY role="+rootCold.coopNativeLocalPartyId());
				}
			}
		}
		if (this.isVisible() && !this.isInLoadingScreen())
		{
			if ("CoopLiveContractView" in rootCold)
			rootCold.CoopLiveContractView.tick(this.getEventScreen());
			if ("CoopLiveMarketRuntime" in rootCold) rootCold.CoopLiveMarketRuntime.tick();
		}
'@
if($Cold){
    # Start the application lanes only after both loaded worlds have sent
    # their existing native ready event. A later real link loss must still
    # freeze the mux; never re-arm a potentially unsettled transaction.
    $seam='if (this.coopLivePreviewWorld(rootCold) && rootCold.coopNativeWorldPhase()=="WORLD" &&'
    $coldGateSnippet=@'
local coldAppReady=false;
        if ("CoopPreviewResumed" in rootCold && rootCold.CoopPreviewResumed &&
            this.isVisible() && !this.isInLoadingScreen() && rootCold.coopNativePeerLink()=="LIVE")
        {
            if (!("CoopColdAppsLocalReady" in rootCold) && rootCold.coopNativeSetWorldReady()=="ACK")
            {
                rootCold.CoopColdAppsLocalReady<-true;
                this.logInfo("COOP_COLD_APPLICATION_LOCAL_READY role="+rootCold.coopNativeLocalPartyId());
            }
            coldAppReady=("CoopColdAppsLocalReady" in rootCold) && rootCold.coopNativeWorldReady()=="READY";
            if(coldAppReady&&!("CoopColdAppsPairReady" in rootCold))
            {
                rootCold.CoopColdAppsPairReady<-true;
                this.logInfo("COOP_COLD_APPLICATION_PAIRED_READY role="+rootCold.coopNativeLocalPartyId());
            }
        }
        if (coldAppReady && this.coopLivePreviewWorld(rootCold) && rootCold.coopNativeWorldPhase()=="WORLD" &&
'@
    $snippet=Change $snippet $seam $coldGateSnippet
}
$after=Change $after $point $snippet
if(!$Cold){
    # The market must be ready before starting the first paired checkpoint.
    # The ordinary world UI only opens after that checkpoint, so waiting for
    # the usual world refresh here would make each wait for the other.
    $point=@'
		if (!("Checkpoint" in _state))
'@
    $marketBeforeCheckpoint=@'
		if (!("CoopLiveMarketRuntime" in _root))
		{
			if(_root.coopNativePeerLink()!="LIVE" || !("coopNativeArmApplicationLane" in _root)) return;
			if(!("CoopLiveApplicationMux" in _root))
			{
				local mux=this.new("scripts/coop_live_application_mux");
				if(!mux.configure(_root)) return;
				_root.CoopLiveApplicationMux <- mux;
			}
			if(!_root.CoopLiveApplicationMux.ready()) return;
			if(!("coopStockShopSwap" in this.m.WorldTownScreen.getShopDialogModule()))
				throw "COOP_AUTHORED_MARKET_CLASS_NOT_ACTIVE";
			local market=this.new("scripts/coop_market_live_runtime");
			if(!market.start(_root,this.World,_root.CoopLiveApplicationMux)) return;
			_root.CoopLiveMarketRuntime <- market;
			this.logInfo("COOP_AUTHORED_MARKET_CLASS_READY role="+_root.coopNativeLocalPartyId());
		}
		if (!("Checkpoint" in _state))
'@
    $after=Change $after $point $marketBeforeCheckpoint
    $point=@'
			flags.set("BBCoopScopedCheckpointOwn",witness);
'@
    $checkpoint=@'
			local checkpointMarket=this.new("scripts/coop_market_campaign_checkpoint");
			if (!("CoopLiveMarketRuntime" in _root)) throw "COOP_MARKET_PAIRED_CHECKPOINT_NOT_READY missing-runtime";
			if (!checkpointMarket.record(_root,this.World,_root.CoopLiveMarketRuntime,state,seq))
				throw "COOP_MARKET_PAIRED_CHECKPOINT_NOT_READY "+checkpointMarket.m.Reason;
			flags.set("BBCoopScopedCheckpointOwn",witness);
'@
    $after=Change $after $point $checkpoint
}
$modules=@('coop_live_contract_event_screen.nut','coop_live_market_shop_screen.nut','coop_live_market_town_screen.nut',
    'coop_live_application_mux.nut','coop_contract_event_view.nut','coop_contract_live_transport.nut',
    'coop_shared_bandit_ui_controller.nut','coop_shared_bandit_contract.nut','coop_shared_bandit_contract_wire.nut',
    'coop_shared_bandit_acceptance.nut','coop_shared_bandit_event_overlay.nut',
    'coop_shared_bandit_application_provider.nut','coop_location_encounter_plan.nut',
    'coop_market_live_runtime.nut','coop_market_live_wire.nut','coop_market_item_codec.nut',
    'coop_market_seller_escrow.nut','coop_market_sale_observer.nut','coop_market_resale.nut',
    'coop_market_live_view.nut','coop_market_live_host.nut','coop_market_live_guest.nut',
    'coop_market_native_purchase.nut','coop_market_ledger_storage.nut','coop_market_escrow_storage.nut',
    'coop_market_campaign_checkpoint.nut')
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
& (Join-Path $PSScriptRoot 'stage_bbcoop_world_role_hud.ps1') -Mod $r.FullName
'BB_COOP_AUTHORED_ONLY_UI_STAGE=PASS no_stock_files_copied'
