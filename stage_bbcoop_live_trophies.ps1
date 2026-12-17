[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
# This stage extends installed game classes from the scoped co-op role.
# The shared path writes a new candidate; it never treats that write as
# evidence that both inventories have survived a cold read.
$ErrorActionPreference='Stop'
function Checked([string]$Path) {
    $f=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Path).ProviderPath
    for($i=$f;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
        if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected trophy source or role.'}
    }
    $f
}
$layout=& (Join-Path $PSScriptRoot 'get_bbcoop_layout_qa.ps1')
$r=Checked $Mod
$marker=Checked (Join-Path $PSScriptRoot 'scoped-v9-live.marker')
if($marker.PSIsContainer -or [IO.File]::ReadAllText($marker.FullName).Trim() -cne 'BB-COOP-SCOPED-V9-LIVE-MENUS-1' -or
   !$r.PSIsContainer -or $r.Name -cne 'mod' -or $r.Parent.Parent.FullName -cne (Join-Path $layout.Build 'role-qa') -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$'){throw 'Only a generated live role may stage shared loot.'}
$tactical=Checked (Join-Path $r.FullName 'scripts\states\tactical_state.nut')
$world=Checked (Join-Path $r.FullName 'scripts\states\world_state.nut')
if($tactical.Length -gt 1MB -or $world.Length -gt 1MB){throw 'Unexpected generated state size.'}
$t=[IO.File]::ReadAllText($tactical.FullName).Replace([string][char]13,'')
$w=[IO.File]::ReadAllText($world.FullName).Replace([string][char]13,'')
function Change([string]$text,[string]$a,[string]$b){
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($text,[regex]::Escape($a)).Count -ne 1){throw 'Unexpected scoped shared-trophy seam.'}
    $text.Replace($a,$b)
}
$t=Change $t 'this.m.TacticalCombatResultScreen <- this.new("scripts/ui/screens/tactical/tactical_combat_result_screen");' 'this.m.TacticalCombatResultScreen <- this.new("scripts/coop_item_claim_result_screen");'
$before=@'
					if (state.Flow.readyToReturn(root))
					{
						state.Left <- true;
						this.exitTactical();
						return;
					}
'@
$after=@'
					local sharedResult="LocationResult" in state;
					if ((sharedResult && state.Flow.m.Closed) || state.Flow.readyToReturn(root))
					{
						if ("Left" in state && state.Left) return;
						if (sharedResult)
						{
							if (!("CoopTrophyServices" in state))
								state.CoopTrophyServices <- {
									m=this.m, World=this.World, Stash=this.World.Assets.getStash(), Tactical=this.Tactical,
									Const=this.Const, IO=this.IO, Time=this.Time, Tooltip=this.Tooltip, Cursor=this.Cursor,
									new=function(path){return this.new(path);}.bindenv(this),
									setInputLocked=function(value){this.setInputLocked(value);}.bindenv(this),
									isInLoadingScreen=function(){return this.isInLoadingScreen();}.bindenv(this),
									tactical_combat_result_screen_onQueryCombatInformation=
										function(){return this.tactical_combat_result_screen_onQueryCombatInformation();}.bindenv(this),
									logWarning=function(message){this.logWarning(message);}.bindenv(this)
								};
							if (!("CoopLiveTrophyCampaign" in state))
							{
								local pilot=this.new("scripts/coop_trophy_live_campaign"), services=state.CoopTrophyServices;
								local verify=function(seed,role,flags){
									return root.coopNativePeerLink()=="LIVE" && root.coopNativeSessionSeed()==seed &&
										root.coopNativeLocalPartyId()==role && services.World.Statistics.getFlags()==flags &&
										state.Flow!=null && state.Flow.m.Closed && state.Flow.m.Result!=null;
								};
								local readDiskPair=function(scope,seq){
									if(!("CoopV9ReadVerifiedTrophyPair" in root)) return null;
									return root.CoopV9ReadVerifiedTrophyPair(scope,seq);
								};
								if (!pilot.start(root,services,state,verify,readDiskPair))
								{
									if (!("CoopTrophyStartFailed" in state)){
										state.CoopTrophyStartFailed <- true;
										this.logWarning("COOP_LIVE_TROPHY_START_REFUSED role="+state.Role);
									}
									return;
								}
								state.CoopLiveTrophyCampaign <- pilot;
							}
							local status=state.CoopLiveTrophyCampaign.tick(root,state.CoopTrophyServices,state);
							if (status!="READY"){
								this.setInputLocked(true);
								return;
							}
						}
						state.Left <- true;
						this.exitTactical();
						return;
					}
'@
$t=Change $t $before $after
$before=@'
			local raid="LocationResult" in state;
'@
$after=@'
			local raid="LocationResult" in state;
			local trophy=raid && "CoopTrophyDeposit" in state ? state.CoopTrophyDeposit : null;
			if (trophy!=null && (trophy.m.State!="READY" || !trophy.preflight(this.World.Assets.getStash()) ||
				state.NativeLocationLoot.m.ItemsWritten)) throw "COOP_LIVE_TROPHY_UNVERIFIED_WORLD_RETURN";
'@
$w=Change $w $before $after
$w=Change $w '(raid && !state.NativeLocationLoot.canStash(this.Stash))' '(raid && trophy==null && !state.NativeLocationLoot.canStash(this.Stash))'
$before=@'
				if (!state.LocationResult.retire(root,state.Flow) ||
					!state.NativeLocationLoot.writeOwnerItems(this.Stash)) throw "LOCATION_PILOT_SITE_NOT_SETTLED";
'@
$after=@'
				if (!state.LocationResult.retire(root,state.Flow)) throw "LOCATION_PILOT_SITE_NOT_SETTLED";
				if(trophy==null){
					if(!state.NativeLocationLoot.writeOwnerItems(this.Stash)) throw "LOCATION_PILOT_SITE_NOT_SETTLED";
				}
				else state.NativeLocationLoot.m.ItemsWritten=true;
'@
$w=Change $w $before $after
$before=@'
		local s=_state.Checkpoint;
		if (s.Done) return;
'@
$after=@'
		local s=_state.Checkpoint;
		if (s.Done) return;
		if ("CoopTrophyDeposit" in _state && !("CoopTrophyDeposit" in s))
			s.CoopTrophyDeposit <- _state.CoopTrophyDeposit;
'@
$w=Change $w $before $after
$before=@'
			flags.set("BBCoopScopedCheckpointOwn",witness);
'@
$after=@'
			flags.set("BBCoopScopedCheckpointOwn",witness);
			local latestKey="NONE";
			if ("CoopTrophyDeposit" in _s)
			{
				local trophy=_s.CoopTrophyDeposit, activeStash=this.World.Assets.getStash();
				if(trophy==null || !trophy.preflight(activeStash) ||
					trophy.writeOnce(activeStash,seq.tostring())==null)
					throw "COOP_LIVE_TROPHY_CANDIDATE_REFUSED";
				latestKey=trophy.m.Receipt.key(_root.coopNativeSessionSeed(),trophy.m.StateRef.Encounter,_s.Role);
				if(latestKey==null || !flags.has(latestKey)) throw "COOP_LIVE_TROPHY_RECEIPT_MISSING";
			}
			flags.set("BBCoopV9LatestTrophyReceipt",latestKey);
			if(flags.get("BBCoopV9LatestTrophyReceipt")!=latestKey) throw "COOP_LIVE_TROPHY_SAVE_MARKER_REFUSED";
			stem+="_v9_"+seq;
'@
$w=Change $w $before $after
$modules=@('coop_trophy_live_campaign.nut','coop_trophy_live_runtime.nut','coop_trophy_live_deposit.nut',
    'coop_item_trophy_screen_driver.nut','coop_item_claim_production_ledger.nut','coop_item_trophy_lifecycle.nut',
    'coop_item_trophy_receipt.nut','coop_trophy_live_agreement.nut','coop_item_claim_stock_factory.nut',
    'coop_item_claim_native_provider.nut','coop_item_claim_live_bind.nut','coop_item_claim_projection_wire.nut',
    'coop_item_claim_phase.nut','coop_item_claim_wire.nut','coop_item_trophy_split.nut',
    'coop_item_claim_ledger.nut','coop_item_claim_screen.nut','coop_item_claim_result_screen.nut')
foreach($name in $modules){
    $from=Checked (Join-Path $PSScriptRoot "src\scripts\$name")
    $to=Join-Path $r.FullName "scripts\$name"
    if(Test-Path -LiteralPath $to){
        $other=Checked $to
        if((Get-FileHash -LiteralPath $from.FullName).Hash -cne (Get-FileHash -LiteralPath $other.FullName).Hash){
            throw 'Unexpected existing trophy module.'
        }
    }else{[IO.File]::Copy($from.FullName,$to,$false)}
}
[IO.File]::WriteAllText($tactical.FullName,$t)
[IO.File]::WriteAllText($world.FullName,$w)
'BB_COOP_LIVE_TROPHY_STAGE=PASS guarded_candidate'
