[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod,[switch]$UseLiveMenu)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if($r.Name -cne 'mod' -or $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only an isolated QA role can check shared stock siege settlement.'
}
$f=Join-Path $r.FullName 'scripts\states\world_state.nut'
foreach($p in @($r.FullName,(Split-Path -Parent $f),$f)){
    if((Get-Item -LiteralPath $p).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected shared siege QA file.'}
}
$script:s=[IO.File]::ReadAllText($f).Replace([string][char]13,'')
function Change([string]$a,[string]$b) {
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($script:s,[regex]::Escape($a)).Count -ne 1){throw "Missing exact shared siege seam: $a"}
    $script:s=$script:s.Replace($a,$b)
}
Change @'
		this.coopLocationPilotExerciseWorldEntry(rootCold);
'@ @'
		this.coopSharedSiegeProbe(rootCold);
'@
Change @'
	function coopLocationPilotExerciseWorldEntry(_root)
'@ @'
	// Never installed by Setup. Only the isolated exercise drives UI and
	// places local parties; the normal location/contract paths own the result.
	function coopSharedSiegeWitness(_root)
	{
		if (__USE_LIVE_MENU__)
		{
			if (!("CoopLiveContractMenuProbe" in _root) || _root.CoopLiveContractMenuProbe.m.Stage!=5 ||
				!("CoopLiveContractView" in _root)) return null;
			local probe=_root.CoopLiveContractMenuProbe.m, c=_root.CoopLiveContractView.m.Control;
			if (c.m.Stage!="READY" && c.m.Stage!="ADMITTED") return null;
			return {Policy=c.m.Policy,Provider=c.m.Provider,Contract=probe.Offer,Town=probe.Town,
				Done=probe.Done,P=c.m.Proposal,Live=c};
		}
		if (!("CoopSharedStockRendezvousQA" in _root) ||
			_root.CoopSharedStockRendezvousQA.m.Status!="READY") return null;
		return _root.CoopSharedStockRendezvousQA.m.Bootstrap.m;
	}

	function coopSharedSiegeProbe(_root)
	{
		local boot=this.coopSharedSiegeWitness(_root);
		if (boot==null || !this.isVisible() || this.isInLoadingScreen()) return;
		local policy=boot.Policy;
		local l=this.coopLocationPilotLobby(_root), state=_root.CoopScopedNative;
		if (l==null || state==null) return;
		local event=this.getEventScreen(), town=this.m.WorldTownScreen, now=this.Time.getRealTimeF();
		if (!("CoopSharedSiegeQA" in _root))
			_root.CoopSharedSiegeQA <- {Start=now,Stage=0,PaidAt=null,Pay=0,Final=0};
		local p=_root.CoopSharedSiegeQA;
		if (p.Stage==9) return;
		if (now-p.Start>160.0) throw "COOP_SHARED_SIEGE_QA_TIMEOUT stage="+p.Stage;
		if ("LocationResult" in state)
		{
			if (!("Returned" in state) || !("Checkpoint" in state) ||
				!("SharedSiegeSaved" in state.Checkpoint) || !state.Checkpoint.SharedSiegeSaved) return;
			if (policy.m.Location!=state.LocationResult || state.Flow==null)
				throw "COOP_SHARED_SIEGE_QA_WRONG_RESULT";
			local mgr=this.World.Contracts, money=this.World.Assets.getMoney();
			if (p.PaidAt!=null)
			{
				if (mgr.getActiveContract()!=null || mgr.getContractsDone()!=boot.Done+1 ||
					money!=p.Final || policy.settle(_root,this,state.Flow)!="already-paid")
					throw "COOP_SHARED_SIEGE_QA_DUPLICATE_OR_WRONG_PAYOUT";
				if (now-p.PaidAt<1.0) return;
				p.Stage=9;
				this.logInfo("COOP_SHARED_SIEGE_QA_PAID role="+l.m.Role+" crowns="+p.Pay+
					" objective="+boot.P.Key+" encounter="+state.Encounter);
				return;
			}
			if (mgr.getActiveContract()!=boot.Contract || mgr.getContractsDone()!=boot.Done)
				throw "COOP_SHARED_SIEGE_QA_CONTRACT_LOST";
			if (event.isAnimating()) return;
			if (event.isVisible())
			{
				local screen=boot.Contract.m.ActiveScreen;
				if (screen!=null)
				{
					if (screen.ID=="Survivors1" || screen.ID=="Volunteer1") event.onButtonPressed(1);
					else if (screen.ID=="Survivors3" || screen.ID=="Volunteer3") event.onButtonPressed(0);
				}
				return;
			}
			local ret=policy.advanceStockReturn(_root,this,state.Flow);
			if (ret=="wait-world" || ret=="wait-stock-return") return;
			if (ret!="returned") throw "COOP_SHARED_SIEGE_QA_RETURN_"+ret;
			local tile=boot.Town.getTile(), player=this.getPlayer();
			if (!boot.Contract.isPlayerAt(boot.Contract.getHome()))
			{
				player.setPath(null);
				player.setPos(this.createVec(tile.Pos.X,tile.Pos.Y));
				return;
			}
			p.Pay=boot.Contract.m.Payment.getOnCompletion();
			local paid=policy.settle(_root,this,state.Flow);
			if (paid!="paid" || p.Pay<=0 || this.World.Assets.getMoney()!=money+p.Pay)
				throw "COOP_SHARED_SIEGE_QA_PAYMENT_"+paid;
			p.Final=money+p.Pay;
			p.PaidAt=now;
			return;
		}
		if (p.Stage==0)
		{
			if (!boot.Provider.mayAdmit()) throw "COOP_SHARED_SIEGE_QA_LOST_ACCEPTANCE";
			if (event.isVisible() || event.isAnimating() || town.isAnimating()) return;
			p.Stage=1;
			this.logInfo("COOP_SHARED_SIEGE_QA_LEAVING_TOWN role="+l.m.Role);
			if (town.isVisible()) this.town_screen_main_dialog_module_onLeaveButtonClicked();
			this.logInfo("COOP_SHARED_SIEGE_QA_TOWN_CALLBACK_RETURNED role="+l.m.Role);
			return;
		}
		if (town.isVisible() || town.isAnimating() || this.getCurrentTown()!=null ||
			(p.Stage==1 && this.getMenuStack().hasBacksteps())) return;
		local site=policy.destination(boot.Contract);
		if (this.World.Contracts.getActiveContract()!=boot.Contract || site==null ||
			policy.objectiveKey(policy.stockObjective(boot.Contract))!=boot.P.Key)
			throw "COOP_SHARED_SIEGE_QA_CHANGED_TARGET";
		if (l.m.Role=="party_B" && l.m.Ticket==null) return;
		if (p.Stage==1)
		{
			local tile=site.getTile(), player=this.getPlayer();
			player.setPath(null);
			player.setPos(this.createVec(tile.Pos.X,tile.Pos.Y));
			if (l.m.Role=="party_A")
			{
				local q=tile.Coords;
				if (_root.coopNativePublishPosition(q.X+","+q.Y)!="ACK") return;
				if (site.getTroops().len()==0) throw "COOP_SHARED_SIEGE_QA_EMPTY_GARRISON";
				site.getTroops().resize(1);
				this.logInfo("COOP_SHARED_SIEGE_QA_HOST_CLICK objective="+boot.P.Key);
				this.enterLocation(site);
				this.logInfo("COOP_SHARED_SIEGE_QA_HOST_CALLBACK_RETURNED");
			}
			p.Stage=2;
			return;
		}
		if (p.Stage==2 && l.m.Role=="party_B")
		{
			local t=l.m.Ticket.Plan;
			if (t.X!=boot.P.Objective.TX || t.Y!=boot.P.Objective.TY ||
				t.Kind!=boot.P.Objective.Kind || t.Site.isNull() || t.Site.get()!=site)
				throw "COOP_SHARED_SIEGE_QA_UNEXPECTED_INVITE";
			if (_root.coopNativePublishPosition(t.X+","+t.Y)!="ACK") return;
			p.Stage=3;
		}
		if ((l.m.Role=="party_A" && p.Stage==2 ||
			 l.m.Role=="party_B" && p.Stage==3 && "Prompted" in l.m.Ticket) &&
			this.DialogScreen.isVisible() && !this.DialogScreen.isAnimating())
		{
			this.DialogScreen.onOkPressed();
			p.Stage=4;
			this.logInfo("COOP_LOCATION_ENTRY_CONFIRMED role="+l.m.Role);
		}
	}

	function coopLocationPilotExerciseWorldEntry(_root)
'@
Change @'
			if (!this.new("scripts/coop_location_victory").prepare(lobby.m.Ticket.Plan,"party_B","1"))
'@ @'
			local scope=this.coopSharedSiegeWitness(_root);
			local shared=scope!=null && "CoopSharedSiegeQA" in _root &&
				scope.Provider.m.Bound && scope.Provider.m.PeerBound;
			if (!this.new("scripts/coop_location_victory").prepare(lobby.m.Ticket.Plan,"party_B","1",shared))
'@
Change @'
			if (!result.prepare(event.Plan,lobby.m.Role,event.Encounter))
				throw "Location changed after admission; no stock battle was started.";
'@ @'
			local shared="CoopSharedSiegeQA" in _root && _root.CoopSharedSiegeQA.Stage==4 ?
				this.coopSharedSiegeWitness(_root) : null;
			if (shared==null || !result.prepare(event.Plan,lobby.m.Role,event.Encounter,true) ||
				!shared.Policy.bindBattle(_root,result))
				throw "COOP_SHARED_SIEGE_QA_UNBOUND_ADMISSION";
			if ("Live" in shared && shared.Live.admitted()!=shared.Policy)
				throw "COOP_SHARED_SIEGE_QA_UNBOUND_UI";
'@
Change @'
			this.logInfo("COOP_PREVIEW_CHECKPOINT_SAVED role="+_s.Role+" seq="+seq+" local="+x+","+y);
'@ @'
			_s.SharedSiegeSaved <- true;
			this.logInfo("COOP_PREVIEW_CHECKPOINT_SAVED role="+_s.Role+" seq="+seq+" local="+x+","+y);
'@
if($UseLiveMenu){
    $a='rootCold.CoopLiveContractView.tick(this.getEventScreen());'
    $b=@'
{
		local idles=true;
		if ("CoopSharedSiegeQA" in rootCold && rootCold.CoopSharedSiegeQA.Stage>=4)
		{
			local snap=this.new("scripts/coop_encounter_snapshot").decode(rootCold.coopNativeEncounterSnapshot());
			idles=snap!=null && snap.A.Id=="0" && snap.B.Id=="0";
		}
		if (idles) rootCold.CoopLiveContractView.tick(this.getEventScreen());
	}
'@
    Change $a $b
}
[IO.File]::WriteAllText($f,$script:s.Replace('__USE_LIVE_MENU__',$(if($UseLiveMenu){'true'}else{'false'})))
'BB_COOP_SHARED_SIEGE_STAGE=PASS guarded_native_admission'
