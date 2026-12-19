[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$DryRun)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if($r.FullName -cnotmatch '^C:\\Games\\Battle Brothers Co-op GUI regression [a-f0-9]{32}\\local\\coop-campaign-1\.5\.0\.15-build\\role-qa\\[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}\\mod$'){throw 'Not a disposable v9 role'}
function Plain($p){for($i=$p;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected disposable test path'}}}
$f=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\world_state.nut')
Plain $f
$w=[IO.File]::ReadAllText($f.FullName)
if(([regex]::Matches($w,'COOP_LIVE_SHARED_CONTRACT_SETTLEMENT')).Count -ne 1){throw 'Expected the original packaged shared payout hook'}
$resources='coop_contract_menu_live_probe.nut','coop_shared_bandit_bootstrap_qa.nut'
$files=@(foreach($name in $resources){
    $from=Get-Item -LiteralPath (Join-Path $PSScriptRoot "src\scripts\$name")
    Plain $from
    $to=Join-Path $r.FullName "scripts\$name"
    if(Test-Path -LiteralPath $to){throw 'Refusing to overwrite an existing probe'}
    @{Source=$from.FullName;Destination=$to}
})
$witness=@'
this.coopSharedPayoutObserve(rootCold);
		this.coopLocationPilotTick(rootCold);
'@
$witnessLoc='this.coopLocationPilotTick(rootCold);'
$signature='function coopLocationPilotLobby(_root)'
$observer=@'
function coopSharedPayoutObserve(_root)
	{
		if (!this.isVisible() || this.isInLoadingScreen() ||
			!("CoopLiveContractView" in _root) || !("CoopScopedNative" in _root)) return;
		local state=_root.CoopScopedNative;
		if (state==null || !("Returned" in state) || !state.Returned ||
			!("Checkpoint" in state) || state.Checkpoint==null || !state.Checkpoint.Done) return;
		if (!("CoopLiveContractMenuProbe" in _root))
		{
			local fixture=this.new("scripts/coop_contract_menu_live_probe");
			if (!fixture.start(this.World,"contract.drive_away_bandits,66,100,R,73,85"))
				throw "BB_SHARED_PAYOUT_QA_NO_MATCHING_STOCK_OFFER";
			_root.CoopLiveContractMenuProbe <- fixture;
		}
		local fixture=_root.CoopLiveContractMenuProbe;
		fixture.tick(_root,this);
		if (fixture.m.Stage!=5) return;
		local l=this.coopLocationPilotLobby(_root), boot=fixture.m;
		if (l==null) return;
		if (!("CoopSharedPayoutProbe" in _root))
			_root.CoopSharedPayoutProbe <- {Stage=0,Start=this.Time.getRealTimeF(),AtHome=false,Before=null,Expected=null,Pressed=false,ConfirmedAt=null};
		local p=_root.CoopSharedPayoutProbe, now=this.Time.getRealTimeF(), event=this.getEventScreen();
		if (p.Stage==9) return;
		if (now-p.Start>155.0) throw "BB_SHARED_PAYOUT_QA_TIMEOUT stage="+p.Stage;
		local mgr=this.World.Contracts, money=this.World.Assets.getMoney(), player=this.getPlayer();
		local ctl=_root.CoopLiveContractView.m.Control;
		if ("LocationResult" in state)
		{
			if (!("SharedContractPolicy" in state) || state.SharedContractPolicy!=ctl.m.Policy)
				throw "BB_SHARED_PAYOUT_QA_NOT_SHARED";
			local auto="SharedSettlementFinal" in state && state.SharedSettlementFinal=="paid";
			if (auto || p.Pressed)
			{
				if (!p.AtHome || mgr.getActiveContract()!=null ||
					mgr.getContractsDone()!=boot.Done+1 || money!=p.Before+p.Expected ||
					(auto && state.SharedContractPolicy.m.Flags.getAsInt(state.SharedContractPolicy.receiptKey())!=2))
					throw "BB_SHARED_PAYOUT_QA_WRONG_REWARD";
				if (p.ConfirmedAt==null) p.ConfirmedAt=now;
				if (now-p.ConfirmedAt<2.0) return;
				p.Stage=9;
				this.logInfo("BB_SHARED_PAYOUT_QA_RECEIPT role="+l.m.Role+" amount="+p.Expected+
					" before="+p.Before+" after="+money+" mode="+(auto?"auto":"stock-dialog")+" objective="+boot.Key+" encounter="+state.Encounter);
				return;
			}
			if (mgr.getActiveContract()!=boot.Offer || mgr.getContractsDone()!=boot.Done)
				throw "BB_SHARED_PAYOUT_QA_CONTRACT_CHANGED";
			if (event.isAnimating()) return;
			if (event.isVisible())
			{
				local screen=boot.Offer.m.ActiveScreen;
				if (screen!=null)
				{
					if (screen.ID=="Survivors1" || screen.ID=="Volunteer1") event.onButtonPressed(1);
					else if (screen.ID=="Survivors3" || screen.ID=="Volunteer3") event.onButtonPressed(0);
					else if (screen.ID=="Success1")
					{
						if (!p.AtHome || money!=p.Before || boot.Offer.getActiveState().ID!="Return" ||
							!boot.Offer.isPlayerAt(boot.Offer.getHome()) || this.World.Contracts.m.LastShown!=boot.Offer)
							throw "BB_SHARED_PAYOUT_QA_BAD_SUCCESS_DIALOG";
						p.Pressed=true;
						event.onButtonPressed(0);
					}
				}
				return;
			}
			if (!p.AtHome && boot.Offer.getActiveState().ID=="Return")
			{
				p.Before=money;
				p.Expected=boot.Offer.m.Payment.getOnCompletion();
				if (p.Expected<=0) throw "BB_SHARED_PAYOUT_QA_EMPTY_REWARD";
				p.AtHome=true;
				local tile=boot.Town.getTile();
				player.setPath(null);
				player.setPos(this.createVec(tile.Pos.X,tile.Pos.Y));
			}
			return;
		}
		local town=this.m.WorldTownScreen;
		if (p.Stage==0)
		{
			if (ctl.m.Stage!="READY" || ctl.m.Policy==null || !ctl.m.Provider.mayAdmit() ||
				event.isVisible() || event.isAnimating() || town.isAnimating()) return;
			p.Stage=1;
			if (town.isVisible()) this.town_screen_main_dialog_module_onLeaveButtonClicked();
			return;
		}
		if (town.isVisible() || town.isAnimating() || this.getCurrentTown()!=null ||
			(p.Stage==1 && this.getMenuStack().hasBacksteps())) return;
		if (p.Stage>=4) return;
		local site=ctl.m.Policy.destination(boot.Offer);
		if (mgr.getActiveContract()!=boot.Offer || site==null)
			throw "BB_SHARED_PAYOUT_QA_WRONG_SITE";
		if (l.m.Role=="party_B" && l.m.Ticket==null) return;
		if (p.Stage==1)
		{
			local tile=site.getTile();
			player.setPath(null);
			player.setPos(this.createVec(tile.Pos.X,tile.Pos.Y));
			if (l.m.Role=="party_A")
			{
				local q=tile.Coords;
				if (_root.coopNativePublishPosition(q.X+","+q.Y)!="ACK") return;
				if (site.getTroops().len()==0) throw "BB_SHARED_PAYOUT_QA_EMPTY_GARRISON";
				site.getTroops().resize(1);
				this.enterLocation(site);
			}
			p.Stage=2;
			return;
		}
		if (p.Stage==2 && l.m.Role=="party_B")
		{
			local t=l.m.Ticket.Plan;
			if (t.Site.isNull() || t.Site.get()!=site) throw "BB_SHARED_PAYOUT_QA_MISMATCHED_INVITE";
			if (_root.coopNativePublishPosition(t.X+","+t.Y)!="ACK") return;
			p.Stage=3;
		}
		if ((l.m.Role=="party_A" && p.Stage==2 || l.m.Role=="party_B" && p.Stage==3 && "Prompted" in l.m.Ticket) &&
			this.DialogScreen.isVisible() && !this.DialogScreen.isAnimating())
		{
			this.DialogScreen.onOkPressed();
			p.Stage=4;
		}
	}

	function coopLocationPilotLobby(_root)
'@
foreach($seam in @($witnessLoc,$signature)){
    if(([regex]::Matches($w,[regex]::Escape($seam))).Count -ne 1){throw "Missing unique stage seam: $seam"}
}
$w=$w.Replace($signature,$observer).Replace($witnessLoc,$witness)
if(!$DryRun){
    foreach($file in $files){[IO.File]::Copy($file.Source,$file.Destination,$false)}
    [IO.File]::WriteAllText($f.FullName,$w)
}
'BB_SHARED_PAYOUT_QA_STAGE=PASS dry='+[bool]$DryRun
