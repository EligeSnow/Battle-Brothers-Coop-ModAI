param([Parameter(Mandatory=$true)][string]$World)
$ErrorActionPreference='Stop'
$s=[IO.File]::ReadAllText($World).Replace([Environment]::NewLine,[string][char]10)
function One([string]$a,[string]$b){
    $a=$a.Replace([Environment]::NewLine,[string][char]10)
    $b=$b.Replace([Environment]::NewLine,[string][char]10)
    if([regex]::Matches($script:s,[regex]::Escape($a)).Count -ne 1){throw 'Expected free-map seam missing'}
    $script:s=$script:s.Replace($a,$b)
}
One '	// Bounded map-travel QA. No production clock or encounter policy is implied.' @'
    function coopQAChooseFreeMapTile( _root, _s, _x, _y )
    {
        if (!("FreeMap" in _s)) return false;
        local t = _s.FreeMap;
        if (t.Lost)
        {
            this.logInfo("COOP_QA_FREE_MAP_REJECT role=" + _s.Role + " target=" + _x + "," + _y + " reason=FROZEN");
            return false;
        }
        local player = this.getPlayer();
        local here = player == null ? null : player.getTile();
        if (here == null) return false;
        local tile = this.World.isValidTile(_x,_y) ? this.World.getTile(_x,_y) : null;
        local gate = t.Policy.evaluate({
                Phase=_root.coopNativeWorldPhase(), Peer=_root.coopNativePeerLink(),
                Menu=this.m.MenuStack.hasBacksteps(),
                TargetKnown=tile != null && tile.IsDiscovered,
                Escorting=this.m.EscortedEntity != null && !this.m.EscortedEntity.isNull()
            }, {X=here.Coords.X,Y=here.Coords.Y}, {X=_x,Y=_y}, t.Min, t.Max);
        if (gate != "ROUTE" && gate != "STOP")
        {
            this.logInfo("COOP_QA_FREE_MAP_REJECT role=" + _s.Role + " target=" + _x + "," + _y + " reason=" + gate);
            return false;
        }
        // "Stop here" clears the route without creating a move command.
        if (gate == "STOP")
        {
            player.setPath(null);
            this.setPause(true);
            t.Target=null;
            return true;
        }
        local nav = this.World.getNavigator();
        local settings = nav.createSettings();
        settings.ActionPointCosts=this.Const.World.TerrainTypeNavCost;
        settings.RoadMult=1.0/this.Const.World.MovementSettings.RoadMult;
        local path = nav.findPath(here,tile,settings,0);
        if (path.isEmpty()) return false;
        player.setPath(path);
        t.Target=tile;
        this.setPause(false);
        this.World.setSpeedMult(2.0);
        this.logInfo("COOP_QA_FREE_MAP_ROUTE role=" + _s.Role + " target=" + _x + "," + _y);
        return true;
    }

    function coopQAFreeMapHandleLoss( _root, _s )
    {
        if (!("FreeMap" in _s) || _s.FreeMap.Lost) return;
        _s.FreeMap.Lost=true;
        local player=this.getPlayer();
        if (player == null || player.getTile() == null) return;
        player.setPath(null);
        this.setPause(true);
        local here=player.getTile();
        this.logInfo("COOP_QA_FREE_MAP_STOPPED role=" + _s.Role + " reason=peer-lost at=" + here.Coords.X + "," + here.Coords.Y);
        if ("CoopQAFreeMapProbeAfterLoss" in _root && _root.CoopQAFreeMapProbeAfterLoss)
        {
            local accepted=this.coopQAChooseFreeMapTile(_root,_s,here.Coords.X-1,here.Coords.Y);
            this.logInfo("COOP_QA_FREE_MAP_LOST_INPUT role=" + _s.Role + " accepted=" + accepted + " pathCleared=" + (player.getPath() == null));
        }
    }

    function coopQAFreeMapStep( _root, _s )
    {
        if (!("RosterReceived" in _s) || !_s.RosterReceived) return;
        local player = this.getPlayer();
        local tile = player == null ? null : player.getTile();
        if (tile == null) return;
        if (!("FreeMap" in _s))
        {
            local sync = this.new("scripts/coop_world_sync");
            if (!sync.configure(_s.Role,_root.coopNativeSessionSeed())) return;
            _s.FreeMap <- {
                Sync=sync, Policy=this.new("scripts/coop_free_map_route"),
                Min={X=119,Y=-7}, Max={X=127,Y=-1}, Pending=null, Acknowledged=null,
                Target=null, Remote=null, Leg=0, Lost=false, Final=false, Started=this.Time.getRealTimeF()
            };
            if (_s.Role == "party_B") _root.CoopQAGuestWorldAuthority <- true;
            this.setPause(true);
            this.logInfo("COOP_QA_FREE_MAP_READY role=" + _s.Role);
        }
        local t = _s.FreeMap;
        if (t.Lost) return;
        if (_root.coopNativePeerLink() == "LOST")
        {
            this.coopQAFreeMapHandleLoss(_root,_s);
            return;
        }
        if (_root.coopNativeWorldPhase() != "WORLD") return;
        local own = tile.Coords.X + "," + tile.Coords.Y;
        if (t.Pending == null && own != t.Acknowledged) t.Pending=own;
        if (t.Pending != null && _root.coopNativePublishPosition(t.Pending) == "ACK")
        {
            t.Acknowledged=t.Pending;
            t.Pending=null;
        }
        local snapshot = _root.coopNativeWorldSnapshot();
        if (snapshot != "UNAVAILABLE" && t.Sync.acceptSnapshotText(snapshot))
        {
            local marker = t.Sync.getRemoteEntity();
            local remote = marker == null ? null : marker.getTile();
            if (remote != null)
            {
                local remoteName=remote.Coords.X + "," + remote.Coords.Y;
                if (remoteName != t.Remote)
                {
                    t.Remote=remoteName;
                    this.logInfo("COOP_QA_FREE_MAP_REMOTE role=" + _s.Role + " at=" + t.Remote);
                }
            }
        }
        if (t.Target != null && tile.ID == t.Target.ID)
        {
            t.Target=null;
            player.setPath(null);
            this.setPause(true);
            this.logInfo("COOP_QA_FREE_MAP_ARRIVED role=" + _s.Role + " at=" + own);
        }
        if (!("CoopQAFreeMapAutoRoute" in _root) || !_root.CoopQAFreeMapAutoRoute || t.Final || t.Target != null)
            return;
        local xA = t.Leg == 0 ? 124 : 125;
        local xB = t.Leg == 0 ? 122 : 121;
        if (t.Leg < 2 && t.Remote != null && t.Acknowledged == own)
        {
            if (this.coopQAChooseFreeMapTile(_root,_s,_s.Role == "party_A" ? xA : xB,-4)) t.Leg++;
            return;
        }
        if (t.Leg == 2 && t.Acknowledged == own &&
            own == (_s.Role == "party_A" ? "125,-4" : "121,-4") &&
            t.Remote == (_s.Role == "party_A" ? "121,-4" : "125,-4"))
        {
            t.Final=true;
            this.logInfo("COOP_QA_FREE_MAP_PASS role=" + _s.Role + " own=" + own + " remote=" + t.Remote);
        }
    }

	// Bounded map-travel QA. No production clock or encounter policy is implied.
'@
One '			if (this.coopQAIndependentTravel(root, s) && this.coopQAWorldEncounterSource(root, s))' @'
            if ("CoopQAFreeMapTravel" in root && root.CoopQAFreeMapTravel)
            {
                this.coopQAFreeMapStep(root,s);
                return;
            }
			if (this.coopQAIndependentTravel(root, s) && this.coopQAWorldEncounterSource(root, s))
'@
One '				local destTile = this.World.worldToTile(dest);' @'
				local destTile = this.World.worldToTile(dest);
                local freeRoot = this.getroottable();
                if ("CoopQAFreeMapTravel" in freeRoot && freeRoot.CoopQAFreeMapTravel)
                {
                    if ("CoopQABootstrap" in freeRoot)
                        this.coopQAChooseFreeMapTile(freeRoot,freeRoot.CoopQABootstrap,destTile.X,destTile.Y);
                    return true; // do not pass to the uncoordinated native encounter branches
                }
'@
One 'this.logWarning("COOP_QA_CAMPAIGN_PEER_LOST role=" + role + " phase=WORLD");' @"
this.logWarning("COOP_QA_CAMPAIGN_PEER_LOST role=" + role + " phase=WORLD");
                if ("CoopQAFreeMapTravel" in root && root.CoopQAFreeMapTravel && "CoopQABootstrap" in root)
                    this.coopQAFreeMapHandleLoss(root,root.CoopQABootstrap);
"@
[IO.File]::WriteAllText($World,$s)
