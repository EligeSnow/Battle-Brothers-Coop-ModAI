[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath $Mod).ProviderPath
if ((Split-Path -Leaf $root) -cne 'mod' -or
    (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $root))) -cne 'role-qa') {
    throw 'Only a disposable role-qa mod may receive the hostile map fixture.'
}
foreach($leaf in @('coop_hostile_world_markers.nut','coop_remote_hostile_marker.nut')){
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot $leaf) -Destination (Join-Path $root "scripts\$leaf")
}
$f=Join-Path $root 'scripts\states\world_state.nut'
$t=[IO.File]::ReadAllText($f).Replace("`r`n","`n")
function Replace-One([string]$Old,[string]$New) {
    if([regex]::Matches($script:t,[regex]::Escape($Old)).Count -ne 1){throw 'Hostile map fixture seam missing'}
    $script:t=$script:t.Replace($Old,$New)
}
$a=@'
			if (_s.Role == "party_B" && !source.Seen)
			{
				local wire = _root.coopNativeNextNpcEntityStream();
'@
$b=@'
			if (_s.Role == "party_A" && !("VisibleMapPublished" in source))
			{
				if (!("SideTarget" in source))
				{
					local square=this.World.getTile(125,-4);
					local template=[{Cost=9,MovementSpeedMult=1.0,VisibilityMult=1.0,VisionMult=1.0,
						Body="figure_bandit_01",Troops=[{Type=this.Const.World.Spawn.Troops.BanditThug,Num=1}]}];
					source.SideTarget <- faction.spawnEntity(square,"Co-op fixture second hostile",false,template,9);
					source.HostileMap <- this.new("scripts/coop_hostile_world_markers");
					if (source.SideTarget == null || !source.HostileMap.configure(seed)) throw "HOSTILE_MAP_QA_HOST_SETUP";
				}
				local wire=source.HostileMap.capture("1",[source.NPC,source.SideTarget]);
				if (wire == null || wire.find(";count=2;") == null) return false;
				if (_root.coopNativePublishHostileMap(wire) != "QUEUED") return false;
				source.VisibleMapPublished <- true;
				this.logInfo("COOP_HOSTILE_MAP_QA_HOST count=2 seq=1");
			}
			if (_s.Role == "party_B" && !source.Seen)
			{
				if (!("HostileMap" in source))
				{
					source.HostileMap <- this.new("scripts/coop_hostile_world_markers");
					if (!source.HostileMap.configure(seed)) throw "HOSTILE_MAP_QA_GUEST_SETUP";
				}
				local pinned=_root.coopNativeRemoteHostileMap();
				if (pinned == "UNAVAILABLE") return false;
				if (source.HostileMap.apply(pinned+";junk=1",this.World) ||
					!source.HostileMap.apply(pinned,this.World)) throw "HOSTILE_MAP_QA_DECODE";
				local wire = _root.coopNativeNextNpcEntityStream();
'@
Replace-One $a $b
$a='				local marker = this.World.spawnEntity("scripts/coop_remote_party",origin.Coords);'
$b=@'
				local marker=source.HostileMap.get(id);
				local batch=source.HostileMap.decode(_root.coopNativeRemoteHostileMap(),this.World);
				if (batch == null || batch.Rows.len() != 2 || marker == null || marker.getCoopHostileId() != id)
					throw "HOSTILE_MAP_QA_MARKERS";
				foreach(row in batch.Rows)
				{
					if (row.Id == id) continue;
					source.SideKey <- row.Id;
					local side=source.HostileMap.get(row.Id);
					if (side == null || side.getID() == marker.getID() || side.isAttackable())
						throw "HOSTILE_MAP_QA_MARKER_INERT";
					source.SideMarkerId <- side.getID();
					source.SideStart <- side.getTile().Coords;
				}
				if (!("SideKey" in source)) throw "HOSTILE_MAP_QA_MISSING_SECOND";
'@
Replace-One $a $b
$a='							source.WorldIntentWire <- wire;'
$b=@'
							local next=this.World.getTile(125,-3);
							if (next == null) throw "HOSTILE_MAP_QA_TARGET_TILE";
							source.SideTarget.setPos(this.createVec(next.Pos.X,next.Pos.Y));
							local updated=source.HostileMap.capture("2",[source.NPC,source.SideTarget]);
							if (updated == null || updated.find(";count=2;") == null ||
								_root.coopNativePublishHostileMap(updated) != "QUEUED")
								throw "HOSTILE_MAP_QA_HOST_UPDATE";
							this.logInfo("COOP_HOSTILE_MAP_QA_HOST count=2 seq=2");
							source.WorldIntentWire <- wire;
'@
Replace-One $a $b
$a='		local src=_s.WorldEncounterSource;'
$b=@'
		local src=_s.WorldEncounterSource;
		if (_s.Role == "party_B" && !("MapUpdated" in src))
		{
			local networkMap=_root.coopNativeRemoteHostileMap();
			local update=src.HostileMap.decode(networkMap,this.World);
			if (update == null || update.Seq != "2") return;
			if (!src.HostileMap.apply(networkMap,this.World) || src.HostileMap.get(src.HostID) != src.Marker)
				throw "HOSTILE_MAP_QA_KEEP_PRIMARY";
			local side=src.HostileMap.get(src.SideKey);
			local current=side == null ? null : side.getTile().Coords;
			if (current == null || side.getID() != src.SideMarkerId || current.X != 125 ||
				current.Y != -3 || current.X == src.SideStart.X && current.Y == src.SideStart.Y)
				throw "HOSTILE_MAP_QA_MOVE_SECOND";
			src.MapUpdated <- true;
			this.logInfo("COOP_HOSTILE_MAP_QA_GUEST count=2 moved=1 primary=unchanged");
		}
'@
Replace-One $a $b
[IO.File]::WriteAllText($f,$t)
