[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod,[switch]$VerifyWanderers)
$ErrorActionPreference='Stop'
$r=(Resolve-Path -LiteralPath $Mod).ProviderPath
if((Split-Path -Leaf $r) -cne 'mod' -or
   (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $r))) -cne 'role-qa'){
    throw 'Only an isolated location combat role may receive this test.'
}
$src=Join-Path $PSScriptRoot 'src\scripts\scenarios\tactical\coop_location_siege_scene.nut'
Copy-Item -LiteralPath $src -Destination (Join-Path $r 'scripts\scenarios\tactical\coop_location_siege_scene.nut')
function Patch-Exact([string]$s,[string]$a,[string]$b){
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw "Location combat seam: $a"}
    $s.Replace($a,$b)
}
$wf=Join-Path $r 'scripts\states\world_state.nut'
$tf=Join-Path $r 'scripts\states\tactical_state.nut'
$w=[IO.File]::ReadAllText($wf).Replace([string][char]13,'')
$t=[IO.File]::ReadAllText($tf).Replace([string][char]13,'')
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'src\scripts\coop_location_lobby.nut') -Destination (Join-Path $r 'scripts\coop_location_lobby.nut')
$w=Patch-Exact $w 'Data=data,Seed=seed,At=this.Time.getRealTimeF(),Sent=false,' 'Data=data,Wire=wire,Seed=seed,At=this.Time.getRealTimeF(),Sent=false,'
$start=$w.IndexOf('	function coopQAVerifyLocationAdmission(_root)',[StringComparison]::Ordinal)
$end=if($start -ge 0){$w.IndexOf('	function coopUpdateMapClockAndCompany( _root )',$start+1,[StringComparison]::Ordinal)}else{-1}
if($start -lt 0 -or $end -le $start){throw 'Expected generated world admission seam'}
$hook=@'
	// Use the same invitation/ready-to-launch controller intended for
	// the LAN entry point; only the move to the test site is fixture-only.
	function coopQAVerifyLocationAdmission(_root)
	{
		if (!("CoopScopedNative" in _root) ||
			!("LocationAdmission" in _root.CoopScopedNative)) return;
		local prev=_root.CoopScopedNative, p=prev.LocationAdmission;
		if (p.Entered) return;
		if (this.Time.getRealTimeF()-p.At > 35.0) throw "LOCATION_SIEGE_LOBBY_TIMEOUT";
		local data=p.Data, player=this.getPlayer(), expected=this.World.getTile(data.X,data.Y);
		if (!("Lobby" in p))
		{
			p.Lobby <- this.new("scripts/coop_location_lobby");
			if (!p.Lobby.configure(prev.Role,p.Seed) ||
				!p.Lobby.stage(p.Wire,this.World.EntityManager.getLocations(),this.World,this.Time,prev.Role == "party_A"))
				throw "LOCATION_SIEGE_LOBBY_SETUP";
			if (prev.Role == "party_B" && p.Lobby.answer(data.Offer,true,player.getTile(),this.World))
				throw "LOCATION_SIEGE_LOBBY_FAR_ACCEPTED";
			player.setPath(null);
			// This is an isolated generated world, not user campaign travel.
			player.setPos(this.createVec(expected.Pos.X,expected.Pos.Y));
			return;
		}
		if (player.getTile().ID != expected.ID) return;
		if (!p.Published)
		{
			p.Published=_root.coopNativePublishPosition(data.X+","+data.Y) == "ACK";
			return;
		}
		if (prev.Role == "party_A" &&
			_root.coopNativeWorldSnapshot().find(";B="+data.X+","+data.Y+";") == null)
			return;
		local change=p.Lobby.tick(_root,this.World,this.Time,player.getTile(),this.World.getPlayerRoster());
		if (change == null) return;
		if (change.Status == "pending-consent")
		{
			if (!("Displayed" in p) && !this.DialogScreen.isAnimating() && !this.DialogScreen.isVisible())
			{
				local offer=change.Offer;
				this.showDialogPopup("Co-op siege", "Join this assault on the ruins?",function()
				{
					if (!p.Lobby.answer(offer,true,this.getPlayer().getTile(),this.World))
						throw "LOCATION_SIEGE_LOBBY_CONSENT_REJECTED";
				}.bindenv(this),function()
				{
					p.Lobby.answer(offer,false,this.getPlayer().getTile(),this.World);
				}.bindenv(this));
				p.Displayed <- true;
				return;
			}
			if ("Displayed" in p && this.DialogScreen.isVisible() && !this.DialogScreen.isAnimating())
				this.DialogScreen.onOkPressed();
			return;
		}
		if (change.Status != "launch") throw "LOCATION_SIEGE_LOBBY_"+change.Status;
		p.Entered=true;
		this.logInfo("COOP_LOCATION_ADMISSION_PASS role="+prev.Role+" encounter="+change.Encounter+
			" opponent="+data.Opponent);
		if ("CoopTacticalOwnership" in _root) delete _root.CoopTacticalOwnership;
		_root.CoopScopedNative={ Role=prev.Role, Encounter=change.Encounter, Opponent=data.Opponent, Noted=false };
		_root.CoopLocationCombatProbe <- true;
		local scene=this.new("scripts/scenarios/tactical/coop_location_siege_scene");
		if (!scene.configure(change.Plan,p.Seed,prev.Role,change.A,change.B)) throw "LOCATION_SIEGE_CONFIG";
		this.m.CombatStartTime=this.Time.getVirtualTimeF();
		this.Time.setVirtualTime(0);
		this.Stash.setLocked(true);
		local layer=this.RootState.add("TacticalFromWorldState","scripts/states/tactical_state");
		layer.setScenario(scene);
		this.hide();
	}

'@
$w=$w.Substring(0,$start)+$hook.Replace([string][char]13,'')+[char]10+$w.Substring($end)
$a='		this.coopQAVerifyLocationAdmission(rootCold);'
$b=@'
		this.coopQAVerifyLocationAdmission(rootCold);
		// If we handed the frame to tactics, the world must not
		// replace its background AI callback later in onUpdate().
		if ("CoopLocationCombatProbe" in rootCold && !this.isVisible()) return;
'@
$w=Patch-Exact $w $a $b
if($VerifyWanderers){
    $a=@'
	function coopQAVerifyLocationPlan(_root)
	{
'@
    $b=@'
	function coopQAVerifyLocationPlan(_root)
	{
		if (!("CoopScopedNative" in _root) || !this.coopLivePreviewWorld(_root)) return;
		if (_root.coopNativeLocalPartyId() == "party_A" &&
			_root.coopNativeWorldPauseState() != "RUNNING") this.setNormalTime();
		if (this.m.CoopLiveWanderersQA == null || !this.m.CoopLiveWanderersQA.Done) return;
'@
    $w=Patch-Exact $w $a $b
}
$a=@'
		if (this.m.Scenario != null && "CoopLocationEngineProbe" in root)
'@
$b=@'
		if (this.m.Scenario != null && "CoopLocationCombatProbe" in root)
		{
			// The native mailbox is polled by this entry point. Merely
			// reading the queued action/ack does not progress the link.
			root.coopNativeWorldSnapshot();
			local s=root.CoopScopedNative, bar=this.Tactical.TurnSequenceBar;
			local current=bar.getActiveEntity();
			if (!("Driver" in s) && current != null)
			{
				local gate=this.new("scripts/coop_tactical_ownership"), rows=this.m.Scenario.getQARows();
				if (!gate.configure(s.Role,s.Encounter)) throw "LOCATION_SIEGE_OWNERSHIP";
				foreach(row in rows)
					if (!gate.bindActor(row.Actor,row.Company)) throw "LOCATION_SIEGE_ACTOR_BINDING";
				if (!gate.recordHostTurn(current,"1")) throw "LOCATION_SIEGE_FIRST_TURN";
				root.CoopTacticalOwnership <- gate;
				s.Driver <- this.new("scripts/coop_scoped_battle_driver");
				if (!s.Driver.start({Role=s.Role,Battle=s.Encounter,Gate=gate,Rows=rows,
					Enemies=this.m.Scenario.m.Enemies,AllowKitActions=true,AllowBoundedCrossbow=true},
					root,this.Tactical,this.Const)) throw "LOCATION_SIEGE_DRIVER";
				if (this.Const.AI.ParallelizationMode)
					this.Root.setBackgroundTaskCallback(this.onProcessAI.bindenv(this));
				s.Start <- this.Time.getRealTimeF();
				s.Witness <- [];
				s.Participant <- {party_A=false,party_B=false,enemy=false};
			}
			if ("Driver" in s && !("CombatProof" in s))
			{
				if (this.Time.getRealTimeF()-s.Start > 75.0) throw "LOCATION_SIEGE_TURNS_TIMEOUT";
				this.setInputLocked(!s.Driver.localInput(this.Tactical));
				if (s.Driver.localInput(this.Tactical) && this.Time.getRealTimeF()-s.Start >= 1.0)
					bar.onNextTurnButtonPressed();
				local outcome=s.Driver.tick(root,this.Tactical,this.Time,this.Const,this.updateCurrentEntity.bindenv(this),
					function(seed){this.Math.seedRandomString(seed);}.bindenv(this));
				if (outcome != null)
				{
					local owner=outcome.Kind == "enemy" ? "enemy" : outcome.Order.Query.Owner;
					local token=owner+":"+outcome.After.Owner+":"+outcome.After.Slot+":"+outcome.After.Epoch;
					s.Witness.push(token);
					if (s.Witness.len() <= 12) this.logInfo("COOP_RAID_SCOPED_TURNTRACE role="+s.Role+" "+token);
					s.Participant[owner]=true;
					if (s.Participant.party_A && s.Participant.party_B && s.Participant.enemy)
					{
						s.CombatProof <- true;
						local list="";
						foreach(x in s.Witness) list+=(list == "" ? "" : "|")+x;
						this.logInfo("COOP_LOCATION_SIEGE_COMBAT_PASS role="+s.Role+" "+list);
					}
				}
			}
			this.Tactical.CameraDirector.update();
			this.Tactical.getCamera().update();
			this.Tactical.update();
			this.updateScene();
			this.updateOrientationOverlays();
			this.updateCameraScrolling();
			this.m.Factions.update();
			return;
		}
		if (this.m.Scenario != null && "CoopLocationEngineProbe" in root)
'@
$t=Patch-Exact $t $a $b
[IO.File]::WriteAllText($wf,$w)
[IO.File]::WriteAllText($tf,$t)
