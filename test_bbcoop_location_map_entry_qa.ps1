[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$r=(Resolve-Path -LiteralPath $Mod).ProviderPath
if((Split-Path -Leaf $r) -cne 'mod' -or
   (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $r))) -cne 'role-qa'){
    throw 'Only an isolated role may receive this world entry regression.'
}
& (Join-Path $PSScriptRoot 'update_campaign_location_combat_runtime_qa.ps1') $r
$wf=Join-Path $r 'scripts\states\world_state.nut'
$w=[IO.File]::ReadAllText($wf).Replace([string][char]13,'')
$a=@'
		this.coopLocationPilotTick(rootCold);
'@
$b=@'
		this.coopLocationPilotExerciseWorldEntry(rootCold);
		this.coopLocationPilotTick(rootCold);
'@
if([regex]::Matches($w,[regex]::Escape($a)).Count -ne 1){throw "Missing world-entry tick seam"}
$w=$w.Replace($a,$b)
$a=@'
	function coopLocationPilotLobby(_root)
'@
$b=@'
	function coopLocationPilotExerciseWorldEntry(_root)
	{
		local l=this.coopLocationPilotLobby(_root);
		if (l == null || !this.isVisible() || this.isInLoadingScreen()) return;
		local at=this.Time.getRealTimeF(), player=this.getPlayer();
		if (!("CoopPilotEntryFixture" in _root))
			_root.CoopPilotEntryFixture <- {At=at,Placed=false,HasPressed=false,Stage=0,Published=false,Site=null};
		local p=_root.CoopPilotEntryFixture;
		if (at-p.At > 55.0) throw "LOCATION_ENTRY_QA_TIMEOUT";
		if (l.m.Role == "party_A")
		{
			if (!p.Placed)
			{
				local model=this.new("scripts/coop_location_encounter_plan");
				local troop=this.new("scripts/coop_hostile_troop_manifest");
				local catalog=troop.localCatalog(this.Const.World.Spawn.Troops);
				foreach (e in this.World.EntityManager.getLocations())
				{
					if (model.kind(e) != "R" || model.scene(e,"R") == null) continue;
					if (e.getTroops().len() == 0) e.createDefenders();
					if (model.capture(e,l.m.Seed,"1",catalog) == null) continue;
					if (!this.new("scripts/coop_location_victory").prepare(
						model.resolve(model.capture(e,l.m.Seed,"1",catalog),l.m.Seed,"1",[e],catalog),
						"party_A","1")) continue;
					p.Site=this.WeakTableRef(e);
					player.setPath(null);
					local tile=e.getTile();
					player.setPos(this.createVec(tile.Pos.X,tile.Pos.Y));
					p.Placed=true;
					break;
				}
				if (!p.Placed) throw "LOCATION_ENTRY_QA_NO_SUPPORTED_RUIN";
				return;
			}
			if (p.HasPressed) return;
			if (p.Stage == 0)
			{
				this.enterLocation(p.Site.get());
				p.Stage=1;
				return;
			}
			if (this.DialogScreen.isVisible() && !this.DialogScreen.isAnimating())
			{
				this.DialogScreen.onOkPressed();
				p.HasPressed=true;
				this.logInfo("COOP_LOCATION_ENTRY_CONFIRMED role=party_A");
			}
		}
		else
		{
			local ticket=l.m.Ticket;
			if (ticket == null || p.HasPressed) return;
			if (!p.Placed)
			{
				local tile=this.World.getTile(ticket.Plan.X,ticket.Plan.Y);
				player.setPath(null);
				player.setPos(this.createVec(tile.Pos.X,tile.Pos.Y));
				p.Placed=true;
			}
			if (!p.Published)
			{
				p.Published=_root.coopNativePublishPosition(ticket.Plan.X+","+ticket.Plan.Y) == "ACK";
				return;
			}
			if ("Prompted" in ticket && this.DialogScreen.isVisible() && !this.DialogScreen.isAnimating())
			{
				this.DialogScreen.onOkPressed();
				p.HasPressed=true;
				this.logInfo("COOP_LOCATION_ENTRY_CONFIRMED role=party_B");
			}
		}
	}

	function coopLocationPilotLobby(_root)
'@
if([regex]::Matches($w,[regex]::Escape($a)).Count -ne 1){throw "Missing world-entry test method seam"}
[IO.File]::WriteAllText($wf,$w.Replace($a,$b))
