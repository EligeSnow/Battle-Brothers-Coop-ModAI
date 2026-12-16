[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath $Mod).ProviderPath
if ((Split-Path -Leaf $root) -cne 'mod' -or
    (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $root))) -cne 'role-qa') {
    throw 'Only a disposable role-qa mod may receive the world pursuit fixture.'
}
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'coop_world_pursuit.nut') -Destination (Join-Path $root 'scripts\coop_world_pursuit.nut')
$f=Join-Path $root 'scripts\states\world_state.nut'
$script:t=[IO.File]::ReadAllText($f).Replace("`r`n","`n")
function Replace-One([string]$Old,[string]$New) {
    if([regex]::Matches($script:t,[regex]::Escape($Old)).Count -ne 1){throw 'World pursuit fixture seam missing'}
    $script:t=$script:t.Replace($Old,$New)
}
Replace-One 'localTile.getDistanceTo(origin) > 2)' 'localTile.getDistanceTo(origin) > (_s.Role == "party_B" && "Pursuit" in source ? 8 : 2))'
$a='				if (_root.coopNativePublishHostileMap(wire) != "QUEUED") return false;'
$b=@'
				// Stationary test target: a moving troop needs an updated marker.
				source.NPC.stun(30.0);
				if (_root.coopNativePublishHostileMap(wire) != "QUEUED") return false;
'@
Replace-One $a $b
$a='					if (this.coopConfirmOpponentFromMap(this.getPlayer()) ||'
$b=@'
					local start=this.World.getTile(119,-4), actor=this.getPlayer();
					if (start == null || start.getDistanceTo(source.Marker.getTile()) <= 2)
						throw "PURSUIT_QA_FIXTURE_DISTANCE";
					actor.setPos(this.createVec(start.Pos.X,start.Pos.Y));
					actor.setPath(null);
					source.Pursuit <- this.new("scripts/coop_world_pursuit");
					source.PursuitStart <- start.ID;
					if (this.coopConfirmOpponentFromMap(this.getPlayer()) ||
'@
Replace-One $a $b
$a='				local status=source.ClickDriver.update(_root,this.World,this.Time,this.getPlayer());'
$b=@'
				local actor=this.getPlayer(), clock=_root.coopNativeWorldPauseState();
				if (!("PursuitReadySent" in source))
				{
					local request="QC1;seed="+seed+";rev=1;offer="+source.HostID+";nonce=771";
					if (_root.coopNativePublishGuestTactical(request) == "QUEUED") source.PursuitReadySent <- true;
					return false;
				}
				if (!("PauseReceipt" in source) || clock != "RUNNING") return false;
				local stage=source.Pursuit.chase(actor,source.Marker,this.World,this.Const,this.Time,clock,1);
				if (stage == "blocked" || stage == "unavailable" || stage == "wrong-company")
					throw "PURSUIT_QA_NATIVE_PATH";
				if (!("ArrivedByPursuit" in source))
				{
					if (stage != "in-range") return false;
					local here=actor.getTile(), xy=here.Coords;
					if (here.ID == source.PursuitStart) throw "PURSUIT_QA_NO_NATIVE_MOVE";
					if (_root.coopNativePublishPosition(xy.X+","+xy.Y) != "ACK") return false;
					source.ArrivedByPursuit <- true;
					this.logInfo("COOP_PURSUIT_QA_GUEST_ARRIVED x="+xy.X+" y="+xy.Y);
				}
				local status=source.ClickDriver.update(_root,this.World,this.Time,actor);
'@
Replace-One $a $b
$a='						if (!("WorldIntentSeen" in source))'
$b=@'
						if (!("PursuitPauseArmed" in source))
						{
							local observed=_root.coopNativeTakeGuestTactical();
							if (observed == "UNAVAILABLE") return false;
							local expected="QC1;seed="+seed+";rev=1;offer="+source.HostID+";nonce=771";
							if (observed != expected || _root.coopNativeWorldController("pause") != "ACK")
								throw "PURSUIT_QA_HOST_PAUSE";
							source.PursuitPauseArmed <- true;
							this.Time.scheduleEvent(this.TimeUnit.Real,1400,function(_ignored)
							{
								if (_root.coopNativeWorldPauseState() != "PAUSED" ||
									_root.coopNativeWorldController("resume") != "ACK")
									throw "PURSUIT_QA_HOST_RESUME";
								source.AuthorizedPursuit <- true;
								this.logInfo("COOP_PURSUIT_QA_HOST_RESUMED");
							}.bindenv(this),null);
							return false;
						}
						if (!("AuthorizedPursuit" in source)) return false;
						if (!("WorldIntentSeen" in source))
'@
Replace-One $a $b
$a='		this.m.CoopQASharedPaused = paused;'
$b=@'
		this.m.CoopQASharedPaused = paused;
		if (paused && _root.coopNativeLocalPartyId() == "party_B" && "CoopQABootstrap" in _root &&
			"WorldEncounterSource" in _root.CoopQABootstrap &&
			"Pursuit" in _root.CoopQABootstrap.WorldEncounterSource)
		{
			local source=_root.CoopQABootstrap.WorldEncounterSource;
			local actor=this.getPlayer();
			local result=source.Pursuit.chase(actor,source.Marker,this.World,this.Const,this.Time,"PAUSED");
			if (result != "paused" || actor.getTile().ID != source.PursuitStart || actor.getPath() != null)
				throw "PURSUIT_QA_DID_NOT_PAUSE";
			source.PauseReceipt <- true;
			this.logInfo("COOP_PURSUIT_QA_GUEST_STILL_PAUSED");
		}
'@
Replace-One $a $b
[IO.File]::WriteAllText($f,$script:t)
