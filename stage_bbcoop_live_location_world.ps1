[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$layout=& (Join-Path $PSScriptRoot 'get_bbcoop_layout_qa.ps1')
$record=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
$marker=Get-Item -LiteralPath (Join-Path $PSScriptRoot 'scoped-v9-live.marker')
if($marker.PSIsContainer -or ($marker.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
   [IO.File]::ReadAllText($marker.FullName).Trim() -cne 'BB-COOP-SCOPED-V9-LIVE-MENUS-1' -or
   !$record.PSIsContainer -or $record.Name -cne 'mod' -or
   $record.Parent.Parent.FullName -cne (Join-Path $layout.Build 'role-qa') -or
   $record.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$'){
    throw 'Only the generated role in the verified v9 installation may stage locations.'
}
foreach($entry in @($record,(Get-Item -LiteralPath (Join-Path $record.FullName 'scripts\states\world_state.nut')),
    (Get-Item -LiteralPath (Join-Path $record.FullName 'scripts\states\tactical_state.nut')))){
    for($i=$entry;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
        if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected authored location path.'}
    }
}
$r=$record.FullName
foreach($leaf in @('coop_location_encounter_plan.nut','coop_location_admission.nut','coop_location_lobby.nut','coop_location_victory.nut')){
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot "src\scripts\$leaf") -Destination (Join-Path $r "scripts\$leaf") -Force
}
$f=Join-Path $r 'scripts\states\world_state.nut'
$s=[IO.File]::ReadAllText($f).Replace([string][char]13,'')
function Replace-One([string]$Old,[string]$New){
    $Old=$Old.Replace([string][char]13,'');$New=$New.Replace([string][char]13,'')
    if([regex]::Matches($script:s,[regex]::Escape($Old)).Count -ne 1){throw "Location pilot seam: $Old"}
    $script:s=$script:s.Replace($Old,$New)
}
$a=@'
		this.coopUpdateMapClockAndCompany(rootCold);
'@
$b=@'
		this.coopUpdateMapClockAndCompany(rootCold);
		this.coopLocationPilotTick(rootCold);
'@
Replace-One $a $b
$a=@'
			this.logWarning("COOP_PREVIEW_LOCATION_BATTLE_BLOCKED " + _location.getName());
'@
$b=@'
			if (this.coopLocationPilotClicked(_location)) return false;
			this.logWarning("COOP_PREVIEW_LOCATION_BATTLE_BLOCKED " + _location.getName());
'@
Replace-One $a $b
$a=@'
	function coopUpdateMapClockAndCompany( _root )
'@
$b=@'
	function coopLocationPilotLobby(_root)
	{
		// The click handler remains fenced until a verified battle launcher
		// and result settlement adapter are explicitly installed together.
		if (!("CoopLocationPilotLaunch" in _root) ||
			!("CoopLocationPilotSettlement" in _root) ||
			!("CoopScopedNative" in _root) || !this.coopLivePreviewWorld(_root) || _root.coopNativePeerLink() != "LIVE")
			return null;
		if (!("CoopLocationPilotLobby" in _root))
		{
			local lobby=this.new("scripts/coop_location_lobby");
			if (!lobby.configure(_root.coopNativeLocalPartyId(),_root.coopNativeSessionSeed())) return null;
			_root.CoopLocationPilotLobby <- lobby;
		}
		return _root.CoopLocationPilotLobby;
	}

	function coopLocationPilotClicked(_site)
	{
		local root=this.getroottable(), lobby=this.coopLocationPilotLobby(root);
		if (lobby == null || lobby.m.Role != "party_A" || lobby.m.Ticket != null ||
			this.DialogScreen.isAnimating() || this.DialogScreen.isVisible()) return false;
		local model=this.new("scripts/coop_location_encounter_plan");
		local kind=model.kind(_site);
		if (kind == null || model.scene(_site,kind) == null || _site.getTile() == null ||
			this.getPlayer().getTile().getDistanceTo(_site.getTile()) > 2) return false;
		local ref=this.WeakTableRef(_site);
		this.showDialogPopup("Co-op siege", "Invite your nearby partner to attack "+_site.getName()+"?",function()
		{
			if (ref.isNull() || this.getPlayer().getTile().getDistanceTo(ref.get().getTile()) > 2)
				return;
			local manifest=this.new("scripts/coop_hostile_troop_manifest");
			local nonce=(lobby.m.LastOffer.tointeger()+1).tostring();
			// Do not reroll defenders or fire scripted encounters in the lobby.
			local doc=model.capture(ref.get(),lobby.m.Seed,nonce,manifest.localCatalog(this.Const.World.Spawn.Troops));
			if (doc == null || !lobby.stage(doc,this.World.EntityManager.getLocations(),this.World,this.Time,true))
			{
				this.logWarning("COOP_LOCATION_PILOT_UNSUPPORTED_GARRISON");
				return;
			}
			local t=lobby.m.Ticket;
			if (!this.new("scripts/coop_location_victory").prepare(t.Plan,"party_A","1"))
			{
				lobby.resetBeforeAdmission(root);
				this.logWarning("COOP_LOCATION_PILOT_UNSUPPORTED_CONTRACT");
				return;
			}
			this.logInfo("COOP_LOCATION_PILOT_HOST_INVITED offer="+t.Plan.Offer);
		}.bindenv(this), function(){});
		return true;
	}

	function coopLocationPilotTick(_root)
	{
		local lobby=this.coopLocationPilotLobby(_root);
		if (lobby == null || !this.isVisible() || this.isInLoadingScreen()) return;
		local player=this.getPlayer(), tile=player == null ? null : player.getTile();
		if (tile == null) return;
		if (lobby.m.Role == "party_B" && lobby.m.Ticket == null)
		{
			local doc=_root.coopNativeNextNpcEntityStream();
			if (doc == "UNAVAILABLE") return;
			if (!lobby.stage(doc,this.World.EntityManager.getLocations(),this.World,this.Time,false)) return;
			if (!this.new("scripts/coop_location_victory").prepare(lobby.m.Ticket.Plan,"party_B","1"))
			{
				lobby.resetBeforeAdmission(_root);
				this.logWarning("COOP_LOCATION_PILOT_GUEST_CONTRACT_CONFLICT");
				return;
			}
		}
		if (lobby.m.Ticket == null) return;
		local event=lobby.tick(_root,this.World,this.Time,tile,this.World.getPlayerRoster());
		if (event == null) return;
		if (event.Status == "pending-consent")
		{
			local p=lobby.m.Ticket, gate=this.new("scripts/coop_location_admission");
			if ("Prompted" in p || !gate.near(this.World,p.Plan,tile) ||
				p.Plan.Site.isNull() || this.m.MenuStack.hasBacksteps() ||
				this.DialogScreen.isVisible() || this.DialogScreen.isAnimating()) return;
			p.Prompted <- true;
			local name=p.Plan.Site.get().getName(), nonce=event.Offer;
			this.showDialogPopup("Co-op siege", "Join your partner at "+name+"?",function()
			{
				lobby.answer(nonce,true,this.getPlayer().getTile(),this.World);
			}.bindenv(this),function()
			{
				lobby.answer(nonce,false,this.getPlayer().getTile(),this.World);
			}.bindenv(this));
			return;
		}
		if (event.Status == "launch")
		{
			local result=this.new("scripts/coop_location_victory");
			if (!result.prepare(event.Plan,lobby.m.Role,event.Encounter))
				throw "Location changed after admission; no stock battle was started.";
			_root.CoopLocationPilotLaunch(this,event,result,lobby.m.Role,lobby.m.Seed);
			return;
		}
		if (event.Status != "out-of-range")
		{
			lobby.resetBeforeAdmission(_root);
			this.logInfo("COOP_LOCATION_PILOT_CANCELLED reason="+event.Status);
		}
	}

	function coopUpdateMapClockAndCompany( _root )
'@
Replace-One $a $b
[IO.File]::WriteAllText($f,$s)
