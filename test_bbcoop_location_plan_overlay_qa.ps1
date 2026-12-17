[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod,[switch]$VerifyMap,[switch]$VerifyAdmission)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath $Mod).ProviderPath
$role=Split-Path -Parent $root
if((Split-Path -Leaf $root) -cne 'mod' -or
   (Split-Path -Leaf (Split-Path -Parent $role)) -cne 'role-qa' -or
   (Split-Path -Leaf $role) -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$'){
    throw 'Only an isolated generated role may receive the location-plan regression.'
}
foreach($p in @($root,$role,(Join-Path $root 'scripts'))){
    if((Get-Item -LiteralPath $p).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected role directory.'}
}
foreach($leaf in @('coop_location_encounter_plan.nut','coop_hostile_troop_manifest.nut')){
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot "src\scripts\$leaf") -Destination (Join-Path $root "scripts\$leaf") -Force
}
if($VerifyMap){
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'src\scripts\coop_location_tactical_map.nut') -Destination (Join-Path $root 'scripts\coop_location_tactical_map.nut') -Force
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'src\scripts\qa\coop_location_native_scene_probe.nut') -Destination (Join-Path $root 'scripts\scenarios\tactical\coop_location_native_scene_probe.nut')
    $tf=Join-Path $root 'scripts\states\tactical_state.nut'
    $t=[IO.File]::ReadAllText($tf).Replace([string][char]13,'')
    $a='		if (this.m.Scenario != null && "CoopScopedNative" in root)'
    $b=@'
		if (this.m.Scenario != null && "CoopLocationEngineProbe" in root)
		{
			this.setInputLocked(true);
			this.Tactical.update();
			return;
		}
		if (this.m.Scenario != null && "CoopScopedNative" in root)
'@
    if([regex]::Matches($t,[regex]::Escape($a)).Count -ne 1){throw 'Location map tactical overlay seam missing'}
    [IO.File]::WriteAllText($tf,$t.Replace($a,$b))
}
if($VerifyAdmission){
    if(!$VerifyMap){throw 'The admission proof also requires the native map proof.'}
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'src\scripts\coop_location_admission.nut') -Destination (Join-Path $root 'scripts\coop_location_admission.nut') -Force
}
$world=Join-Path $root 'scripts\states\world_state.nut'
$s=[IO.File]::ReadAllText($world).Replace([string][char]13,'')
$a=@'
		this.coopUpdateMapClockAndCompany(rootCold);
'@
$b=@'
		this.coopUpdateMapClockAndCompany(rootCold);
		this.coopQAVerifyLocationPlan(rootCold);
'@
if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw 'Location regression clock seam missing'}
$s=$s.Replace($a,$b)
$a=@'
	function coopUpdateMapClockAndCompany( _root )
'@
$b=@'
	function coopQAVerifyLocationPlan(_root)
	{
		if (!("CoopScopedNative" in _root) || !this.coopLivePreviewWorld(_root)) return;
		local state=_root.CoopScopedNative;
		if ("LocationPlanDone" in state || _root.coopNativePeerLink() != "LIVE") return;
		if (!("LocationPlanAt" in state)) state.LocationPlanAt <- this.Time.getRealTimeF();
		if (this.Time.getRealTimeF()-state.LocationPlanAt > 18.0)
		{
			state.LocationPlanDone <- true;
			throw "LOCATION_PLAN_QA_TIMEOUT";
		}
		local module=this.new("scripts/coop_location_encounter_plan");
		local manifest=this.new("scripts/coop_hostile_troop_manifest");
		local catalog=manifest.localCatalog(this.Const.World.Spawn.Troops);
		local sites=this.World.EntityManager.getLocations(), seed=_root.coopNativeSessionSeed(), offer="1";
		local wire=null;
		if (state.Role == "party_A")
		{
			if (!("LocationPlanWire" in state))
			{
				local good=0;
				foreach (e in sites)
				{
					if (module.kind(e) != "R" || module.scene(e,"R") == null) continue;
					++good;
					// This is an isolated generated campaign, not a user save.
					if (e.getTroops().len() == 0) e.createDefenders();
					wire=module.capture(e,seed,offer,catalog);
					if (wire != null) break;
					this.logInfo("COOP_LOCATION_UNSUPPORTED_FIXTURE_GARRISON count="+e.getTroops().len());
				}
				if (wire == null) {state.LocationPlanDone <- true; throw "LOCATION_PLAN_QA_CAPTURE candidates="+good;}
				state.LocationPlanWire <- wire;
			}
			wire=state.LocationPlanWire;
			if (!("LocationPlanRevision" in state))
			{
				local sent=_root.coopNativePublishNpcEntityStream(wire);
				if (sent.find("QUEUED:") == 0) state.LocationPlanRevision <- sent.slice(7);
				return;
			}
			if (_root.coopNativeNpcEntityStreamAckedRevision() != state.LocationPlanRevision) return;
		}
		else
		{
			wire=_root.coopNativeNextNpcEntityStream();
			if (wire == "UNAVAILABLE") return;
			// A repeated checkpoint control packet is not a new location plan.
			if (wire.find("NPSB1;rev=0;LOCATION_PLAN1;") != 0) return;
		}
		state.LocationPlanDone <- true;
		local data=module.resolve(wire,seed,offer,sites,catalog);
		if (data == null || data.Kind != "R" || data.Site.isNull() ||
			data.Scene.Template != "tactical.ruins" || data.Troops.len() == 0 ||
			module.resolve(wire,seed,"2",sites,catalog) != null ||
			module.resolve(wire+"|65535,0,0,Unknown",seed,offer,sites,catalog) != null)
			throw "LOCATION_PLAN_QA_SCOPE_OR_GARRISON";
		local localSite=data.Site.get();
		if (module.resolve(wire,seed,offer,[localSite,localSite],catalog) != null ||
			module.resolve(wire,seed,offer,[],catalog) != null)
			throw "LOCATION_PLAN_QA_AMBIGUOUS_SITE";
		local mark=wire.slice(wire.find(";site=")+6);
		this.logInfo("COOP_LOCATION_PLAN_PASS role="+state.Role+" "+mark);
	}

	function coopUpdateMapClockAndCompany( _root )
'@
if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw 'Location regression method seam missing'}
$s=$s.Replace($a,$b)
if($VerifyMap){
    $a='		this.logInfo("COOP_LOCATION_PLAN_PASS role="+state.Role+" "+mark);'
    $b=@'
		this.logInfo("COOP_LOCATION_PLAN_PASS role="+state.Role+" "+mark);
		_root.CoopLocationEngineProbe <- true;
		local scene=this.new("scripts/scenarios/tactical/coop_location_native_scene_probe");
		scene.configure(data,seed,state.Role);
		this.m.CombatStartTime=this.Time.getVirtualTimeF();
		this.Time.setVirtualTime(0);
		this.Stash.setLocked(true);
		local layer=this.RootState.add("TacticalFromWorldState","scripts/states/tactical_state");
		layer.setScenario(scene);
		this.hide();
'@
    if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw 'Location map world overlay seam missing'}
    $s=$s.Replace($a,$b)
}
if($VerifyAdmission){
    $a='		this.coopQAVerifyLocationPlan(rootCold);'
    $b=@'
		this.coopQAVerifyLocationPlan(rootCold);
		this.coopQAVerifyLocationAdmission(rootCold);
'@
    if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw 'Location admission tick seam missing'}
    $s=$s.Replace($a,$b)
    $a=@'
		_root.CoopLocationEngineProbe <- true;
		local scene=this.new("scripts/scenarios/tactical/coop_location_native_scene_probe");
		scene.configure(data,seed,state.Role);
		this.m.CombatStartTime=this.Time.getVirtualTimeF();
		this.Time.setVirtualTime(0);
		this.Stash.setLocked(true);
		local layer=this.RootState.add("TacticalFromWorldState","scripts/states/tactical_state");
		layer.setScenario(scene);
		this.hide();
'@
    $b=@'
		state.LocationAdmission <- {Data=data,Seed=seed,At=this.Time.getRealTimeF(),Sent=false,
			Published=false, Armed=false, Placed=false, Entered=false};
	}

	function coopQAVerifyLocationAdmission(_root)
	{
		if (!("CoopScopedNative" in _root) ||
			!("LocationAdmission" in _root.CoopScopedNative)) return;
		local state=_root.CoopScopedNative, p=state.LocationAdmission;
		if (p.Entered) return;
		if (this.Time.getRealTimeF()-p.At > 18.0)
		{
			p.Entered=true;
			throw "LOCATION_ADMISSION_QA_TIMEOUT";
		}
		local data=p.Data, gate=this.new("scripts/coop_location_admission");
		local codec=this.new("scripts/coop_encounter_snapshot");
		local view=codec.decode(_root.coopNativeEncounterSnapshot());
		local assigned=gate.agreed(view,data);
		if (assigned != null)
		{
			p.Entered=true;
			this.logInfo("COOP_LOCATION_ADMISSION_PASS role="+state.Role+" encounter="+assigned+" opponent="+data.Opponent);
			_root.CoopLocationEngineProbe <- true;
			local scene=this.new("scripts/scenarios/tactical/coop_location_native_scene_probe");
			scene.configure(data,p.Seed,state.Role);
			this.m.CombatStartTime=this.Time.getVirtualTimeF();
			this.Time.setVirtualTime(0);
			this.Stash.setLocked(true);
			local layer=this.RootState.add("TacticalFromWorldState","scripts/states/tactical_state");
			layer.setScenario(scene);
			this.hide();
			return;
		}
		if (!gate.available(view)) return;
		local player=this.getPlayer(), expected=this.World.getTile(data.X,data.Y);
		if (!p.Placed)
		{
			if (gate.guestIntent(data,p.Seed,view,"93",true,player.getTile(),this.World) != null)
				throw "LOCATION_ADMISSION_QA_FAR_ALLOWED";
			player.setPath(null);
			// Only in this disposable role: place both parties at the known
			// ruins to exercise the real range checks and network assignment.
			player.setPos(this.createVec(expected.Pos.X,expected.Pos.Y));
			p.Placed=true;
			return;
		}
		if (!gate.near(this.World,data,player.getTile())) return;
		if (!p.Published)
		{
			p.Published=_root.coopNativePublishPosition(data.X+","+data.Y) == "ACK";
			return;
		}
		if (state.Role == "party_A")
		{
			if (!p.Armed)
			{
				p.Armed=_root.coopNativeArmWorldEncounterInbox() == "READY";
				return;
			}
			local world=_root.coopNativeWorldSnapshot();
			if (world.find(";B="+data.X+","+data.Y+";") == null) return;
			local request=_root.coopNativeTakeGuestWorldEncounter();
			if (request == "UNAVAILABLE") return;
			if (gate.hostApprove(data,request,p.Seed,view,world,false,player.getTile(),this.World) ||
				!gate.hostApprove(data,request,p.Seed,view,world,true,player.getTile(),this.World) ||
				gate.hostApprove(data,request+";extra=1",p.Seed,view,world,true,player.getTile(),this.World) ||
				_root.coopNativeDecideGuestWorldEncounter("together|"+request).find("ADMITTED:") != 0 ||
				_root.coopNativeDecideGuestWorldEncounter("together|"+request) != "REJECT")
				throw "LOCATION_ADMISSION_QA_AUTHORITY";
		}
		else if (!p.Sent)
		{
			if (gate.guestIntent(data,p.Seed,view,"93",false,player.getTile(),this.World) != null)
				throw "LOCATION_ADMISSION_QA_UNCONSENTED";
			local msg=gate.guestIntent(data,p.Seed,view,"93",true,player.getTile(),this.World);
			if (msg == null) throw "LOCATION_ADMISSION_QA_NEAR_REJECTED";
			p.Sent=_root.coopNativePublishWorldEncounter(msg) == "QUEUED";
		}
'@
    if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw 'Location admission scene seam missing'}
    $s=$s.Replace($a,$b)
}
[IO.File]::WriteAllText($world,$s)
