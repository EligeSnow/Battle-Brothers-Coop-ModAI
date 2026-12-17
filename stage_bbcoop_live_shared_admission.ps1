[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$layout=& (Join-Path $PSScriptRoot 'get_bbcoop_layout_qa.ps1')
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
$marker=Get-Item -LiteralPath (Join-Path $PSScriptRoot 'scoped-v9-live.marker')
if($marker.PSIsContainer -or ($marker.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
   [IO.File]::ReadAllText($marker.FullName).Trim() -cne 'BB-COOP-SCOPED-V9-LIVE-MENUS-1' -or
   !$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Parent.FullName -cne (Join-Path $layout.Build 'role-qa') -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$'){
    throw 'Only the verified live role may stage shared siege admission.'
}
$f=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\world_state.nut')
for($i=$f;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
    if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected shared siege path.'}
}
$script:s=[IO.File]::ReadAllText($f.FullName).Replace([string][char]13,'')
function Change([string]$a,[string]$b){
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($script:s,[regex]::Escape($a)).Count -ne 1){throw 'Unexpected shared siege runtime seam.'}
    $script:s=$script:s.Replace($a,$b)
}
Change @'
	function coopLocationPilotClicked(_site)
'@ @'
	function coopLiveSharedControl(_root,_plan,_requireReady)
	{
		if (!("CoopLiveContractView" in _root) || _plan==null || _plan.Site==null ||
			_plan.Site.isNull()) return null;
		local c=_root.CoopLiveContractView.m.Control;
		if (c==null || c.m.Policy==null || c.m.Proposal==null || c.m.Stage!="READY") return null;
		local p=c.m.Policy, target=p.destination(p.m.Contract), o=c.m.Proposal.Objective;
		if (target==null || target.getID()!=_plan.Site.get().getID() || o.TX!=_plan.X ||
			o.TY!=_plan.Y || o.Kind!=_plan.Kind || _requireReady && !c.mayAdmit(o)) return null;
		return c;
	}

	function coopLocationPilotClicked(_site)
'@
Change @'
			local t=lobby.m.Ticket;
			if (!this.new("scripts/coop_location_victory").prepare(t.Plan,"party_A","1"))
'@ @'
			local t=lobby.m.Ticket, live=this.coopLiveSharedControl(root,t.Plan,true);
			if(live!=null) t.LiveContract <- live;
			if (!this.new("scripts/coop_location_victory").prepare(t.Plan,"party_A","1"))
'@
Change @'
			if (!this.new("scripts/coop_location_victory").prepare(lobby.m.Ticket.Plan,"party_B","1"))
'@ @'
			local live=this.coopLiveSharedControl(_root,lobby.m.Ticket.Plan,true);
			if(live!=null) lobby.m.Ticket.LiveContract <- live;
			if (!this.new("scripts/coop_location_victory").prepare(lobby.m.Ticket.Plan,"party_B","1",live!=null))
'@
Change @'
		if (lobby.m.Ticket == null) return;
		local event=lobby.tick(_root,this.World,this.Time,tile,this.World.getPlayerRoster());
'@ @'
		if (lobby.m.Ticket == null) return;
		local armed=lobby.m.Ticket;
		if ("LiveContract" in armed)
		{
			local snap=this.new("scripts/coop_encounter_snapshot").decode(_root.coopNativeEncounterSnapshot());
			if (snap==null) return;
			if (snap.A.Id=="0" && snap.B.Id=="0" &&
				this.coopLiveSharedControl(_root,armed.Plan,true)!=armed.LiveContract)
			{
				lobby.resetBeforeAdmission(_root);
				return;
			}
		}
		local event=lobby.tick(_root,this.World,this.Time,tile,this.World.getPlayerRoster());
'@
Change @'
			if (!result.prepare(event.Plan,lobby.m.Role,event.Encounter))
				throw "Location changed after admission; no stock battle was started.";
			_root.CoopLocationPilotLaunch(this,event,result,lobby.m.Role,lobby.m.Seed);
'@ @'
			local live="LiveContract" in armed ? armed.LiveContract : null;
			if (!result.prepare(event.Plan,lobby.m.Role,event.Encounter,live!=null))
				throw "Location changed after admission; no stock battle was started.";
			if (live!=null && (this.coopLiveSharedControl(_root,event.Plan,false)!=live ||
				!live.m.Policy.bindBattle(_root,result) || live.admitted()!=live.m.Policy))
				throw "Shared contract consent no longer matches the admitted siege.";
			_root.CoopLocationPilotLaunch(this,event,result,lobby.m.Role,lobby.m.Seed);
			if (live!=null) _root.CoopScopedNative.SharedContractPolicy <- live.m.Policy;
'@
Change @'
		if (lastRaid != null && "LocationResult" in lastRaid && lastRaid.Role == "party_A" &&
'@ @'
		if (lastRaid != null && "LocationResult" in lastRaid &&
			(lastRaid.Role == "party_A" || "SharedContractPolicy" in lastRaid) &&
'@
Change @'
			rootCold.CoopLiveContractView.tick(this.getEventScreen());
'@ @'
		{
			local beforeAdmission=true;
			if ("CoopLocationPilotLobby" in rootCold && rootCold.CoopLocationPilotLobby.m.Ticket!=null &&
				"LiveContract" in rootCold.CoopLocationPilotLobby.m.Ticket)
			{
				local snap=this.new("scripts/coop_encounter_snapshot").decode(rootCold.coopNativeEncounterSnapshot());
				beforeAdmission=snap!=null && snap.A.Id=="0" && snap.B.Id=="0";
			}
			if(beforeAdmission) rootCold.CoopLiveContractView.tick(this.getEventScreen());
		}
'@
Change @'
		local lastRaid="CoopScopedNative" in rootCold ? rootCold.CoopScopedNative : null;
'@ @'
		local lastRaid="CoopScopedNative" in rootCold ? rootCold.CoopScopedNative : null;
		if (lastRaid!=null && "SharedContractPolicy" in lastRaid && "Returned" in lastRaid &&
			lastRaid.Returned && lastRaid.Flow!=null && lastRaid.Flow.m.Applied &&
			!("SharedSettlementFinal" in lastRaid) &&
			(!("SharedSettlementCheck" in lastRaid) || this.Time.getRealTimeF()>=lastRaid.SharedSettlementCheck))
		{
			if ("SharedSettlementCheck" in lastRaid) lastRaid.SharedSettlementCheck=this.Time.getRealTimeF()+0.3;
			else lastRaid.SharedSettlementCheck <- this.Time.getRealTimeF()+0.3;
			local policy=lastRaid.SharedContractPolicy, back=policy.advanceStockReturn(rootCold,this,lastRaid.Flow);
			local pay=back=="returned" ? policy.settle(rootCold,this,lastRaid.Flow):back;
			if (pay=="paid" || pay=="already-paid" || pay=="needs-review" || pay=="owner-changed")
			{
				lastRaid.SharedSettlementFinal <- pay;
				this.logInfo("COOP_LIVE_SHARED_CONTRACT_SETTLEMENT role="+lastRaid.Role+" result="+pay);
			}
		}
'@
[IO.File]::WriteAllText($f.FullName,$script:s)
'BB_COOP_RELEASE_SHARED_ADMISSION_STAGE=PASS guarded_stock_siege'
