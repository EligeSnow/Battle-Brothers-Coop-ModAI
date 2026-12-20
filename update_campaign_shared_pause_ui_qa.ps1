[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$World)
$ErrorActionPreference='Stop'
$t=[IO.File]::ReadAllText($World).Replace("`r`n","`n")
function Replace-Unique([string]$Old,[string]$New) {
    if([regex]::Matches($script:t,[regex]::Escape($Old)).Count -ne 1){
        throw 'Shared pause overlay does not match the reviewed world state'
    }
    $script:t=$script:t.Replace($Old,$New)
}
$marker='		CoopQAClockSamples = 0,'
Replace-Unique $marker ($marker+"`n		CoopQASharedPaused = false,`n		CoopQASharedPauseSince = 0.0,")
$fn=@'
	function coopUsesSharedClock( _root )
	{
		return this.m.CoopWorldSync != null && "coopNativeWorldPauseState" in _root &&
			"coopNativeWorldController" in _root;
	}

	function coopReadSharedPause( _root )
	{
		if (!this.coopUsesSharedClock(_root)) return;
		local status = _root.coopNativeWorldPauseState();
		if (status != "PAUSED" && status != "RUNNING") return;
		local paused = status == "PAUSED";
		if (paused == this.m.CoopQASharedPaused)
		{
			if (this.coopLivePreviewWorld(_root) && _root.coopNativePeerLink() == "LIVE" &&
				(this.m.IsGamePaused != paused || (!paused && !this.m.IsGameAutoPaused && this.World.getSpeedMult() != 1.0)))
				this.setPause(paused);
			return;
		}
		local now = this.Time.getRealTimeF();
		if (paused)
		{
			this.m.CoopQASharedPauseSince = now;
		}
		else if ("CoopQABootstrap" in _root)
		{
			local elapsed = now - this.m.CoopQASharedPauseSince;
			local stage = _root.CoopQABootstrap;
			foreach (key in ["Travel", "WorldEncounterSource"])
				if (key in stage && "Started" in stage[key]) stage[key].Started += elapsed;
		}
		this.m.CoopQASharedPaused = paused;
		this.setPause(paused);
		this.logInfo("COOP_QA_CAMPAIGN_SHARED_PAUSE role=" + _root.coopNativeLocalPartyId() + " state=" + status);
	}

	function coopRequestSharedPause( _paused )
	{
		local root = this.getroottable();
		if (!this.coopUsesSharedClock(root)) return false;
		local ready = this.m.CoopQAReadyBoth ||
			("CoopQABootstrap" in root && root.CoopQABootstrap.Done) ||
            (this.coopLivePreviewWorld(root) && "coopNativePeerLink" in root && root.coopNativePeerLink()=="LIVE");
		if (root.coopNativeLocalPartyId() == "party_A" && ready &&
			root.coopNativeWorldPhase() == "WORLD" &&
			root.coopNativeWorldController(_paused ? "pause" : "resume") == "ACK")
			this.coopReadSharedPause(root);
		return true;
	}

	function coopLivePreviewWorld( _root )
	{
		if (this.m.CoopWorldSync == null || !("coopNativeWorldPhase" in _root) ||
			_root.coopNativeWorldPhase() != "WORLD") return false;
		if ("CoopPreviewResumed" in _root && _root.CoopPreviewResumed) return true;
		if (!("CoopScopedNative" in _root) || _root.CoopScopedNative == null) return false;
		local s=_root.CoopScopedNative;
		return "Returned" in s && "Checkpoint" in s && s.Checkpoint.Done;
	}

	function coopReleasePreviewBootstrap( _root )
	{
		// Fresh installs enter through the harness's cold/bootstrap loop.
		// After the agreed save, keep the real world update and economy alive.
		if (!this.isVisible() || this.isInLoadingScreen() ||
			!("CoopLiveApplicationMux" in _root) ||
			!("CoopQABootstrap" in _root) || !_root.CoopQABootstrap.Done ||
			!this.coopLivePreviewWorld(_root) || _root.coopNativePeerLink() != "LIVE")
			return false;
		_root.CoopQAColdRestart=false;
		this.logInfo("COOP_PREVIEW_STOCK_WORLD_RELEASED role="+_root.coopNativeLocalPartyId());
		return true;
	}

	function coopUpdateMapClockAndCompany( _root )
	{
		if (!this.coopLivePreviewWorld(_root) || _root.coopNativePeerLink() != "LIVE") return;
		// The cold-preview entry returns before vanilla's one-frame unpause.
		// Expire the deadline even if the close animation skipped the frame.
		if (this.m.AutoUnpauseFrame > 0 && this.Time.getFrame() >= this.m.AutoUnpauseFrame &&
			!this.m.MenuStack.hasBacksteps())
		{
			this.m.AutoUnpauseFrame = 0;
			this.setAutoPause(false);
		}
		if (!this.m.IsGameAutoPaused && this.m.AutoUnpauseFrame == 0 &&
			!this.m.MenuStack.hasBacksteps()) this.coopReadSharedPause(_root);
		local doc=_root.coopNativeWorldSnapshot();
		if (doc != "UNAVAILABLE") this.m.CoopWorldSync.acceptSnapshotText(doc,true);
		this.m.CoopWorldSync.updateRemoteMotion();
	}

	function setPause( _f )
	{
		if (this.m.CoopQASharedPaused) _f = true;
'@
Replace-Unique ("	function setPause( _f )"+"`n"+"	{") $fn
$cursorOld=[string]::Join([char]10,@(
    "		local cursorX = this.Cursor.getX();",
    "		local cursorY = this.Cursor.getY();"
))
$cursorNew=$cursorOld+[char]10+[string]::Join([char]10,@(
    "		// A minimized client has no pointer; never stop the world tick on a tooltip.",
    "		if (cursorX == null || cursorY == null)",
    "		{",
    "			if (this.m.LastEntityHovered != null || this.m.LastTileHovered != null)",
    "			{",
    "				this.m.LastEntityHovered = null;",
    "				this.m.LastTileHovered = null;",
    "				this.Tooltip.mouseLeaveTile();",
    "			}",
    "			return;",
    "		}"
))
Replace-Unique $cursorOld $cursorNew
Replace-Unique '			this.World.EntityManager.update();
			// The guest receives NPC observations from the host. Do not let its
			// faction action deck create independent NPCs after the ready barrier.
			if (!("CoopQAGuestWorldAuthority" in this.getroottable()) ||
				!this.getroottable().CoopQAGuestWorldAuthority)
				this.World.FactionManager.update(this.m.IsRunningUpdatesWhilePaused);' '			// In stock GOG the EntityManager''s background update manages roaming
			// mercenaries. Gate it with faction patrols, not the local world clock,
			// so the guest cannot spawn a second copy of either group.
			if (!("CoopQAGuestWorldAuthority" in root) || !root.CoopQAGuestWorldAuthority)
			{
				this.World.EntityManager.update();
				this.World.FactionManager.update(this.m.IsRunningUpdatesWhilePaused);
			}'

$old=@'
		local rootCold = this.getroottable();
		if ("CoopQAColdRestart" in rootCold && rootCold.CoopQAColdRestart)
		{
			this.coopQAColdRoundTripTick();
'@
$new=@'
		local rootCold = this.getroottable();
		this.coopReadSharedPause(rootCold);
		this.coopUpdateMapClockAndCompany(rootCold);
		if ("CoopQAColdRestart" in rootCold && rootCold.CoopQAColdRestart &&
			!this.coopReleasePreviewBootstrap(rootCold))
		{
			if (!this.m.CoopQASharedPaused || !("CoopQABootstrap" in rootCold) || !rootCold.CoopQABootstrap.Done)
				this.coopQAColdRoundTripTick();
'@
Replace-Unique $old $new
# The Preview already has its own paired boot, roster and map movement.
# Never replay legacy QA actions when handing control back to the stock loop.
$legacy=@(
    @('if (this.m.CoopQAIntroState == 0 && this.m.EventScreen','if (!("CoopLiveApplicationMux" in rootCold) && this.m.CoopQAIntroState == 0 && this.m.EventScreen'),
    @('else if (this.m.CoopQAIntroState == 1 && !this.m.EventScreen','else if (!("CoopLiveApplicationMux" in rootCold) && this.m.CoopQAIntroState == 1 && !this.m.EventScreen'),
    @('if (this.m.CoopQATravelState == 0 && !this.isPaused()','if (!("CoopLiveApplicationMux" in rootCold) && this.m.CoopQATravelState == 0 && !this.isPaused()'),
    @('else if (this.m.CoopQATravelState == 1 && this.m.Player','else if (!("CoopLiveApplicationMux" in rootCold) && this.m.CoopQATravelState == 1 && this.m.Player')
)
foreach($entry in $legacy){Replace-Unique $entry[0] $entry[1]}
$stockUpdate=[string]::Join([char]10,@("		this.World.update();","		if (this.m.CoopWorldSync != null)"))
$stockUpdateLive=[string]::Join([char]10,@("		this.World.update();",'		if (this.m.CoopWorldSync != null && !("CoopLiveApplicationMux" in rootCold))'))
Replace-Unique $stockUpdate $stockUpdateLive
$old=@'
	function topbar_daytime_module_onPauseButtonClicked()
	{
		if (!this.m.MenuStack.hasBacksteps())
		{
			this.setPause(!this.isPaused());
		}
	}

	function setPausedTime()
	{
		if (!this.m.MenuStack.hasBacksteps())
		{
			this.setPause(true);
		}
	}
'@
$new=@'
	function topbar_daytime_module_onPauseButtonClicked()
	{
		if (!this.m.MenuStack.hasBacksteps())
		{
			if (this.coopRequestSharedPause(!this.m.CoopQASharedPaused)) return;
			this.setPause(!this.isPaused());
		}
	}

	function setPausedTime()
	{
		if (!this.m.MenuStack.hasBacksteps())
		{
			if (this.coopRequestSharedPause(true)) return;
			this.setPause(true);
		}
	}
'@
Replace-Unique $old $new
$old="	function setNormalTime()"+"`n	{`n		if (!this.m.MenuStack.hasBacksteps())`n		{"
Replace-Unique $old ($old+"`n"+"			if (this.coopRequestSharedPause(false)) return;")
$old="	function setFastTime()"+"`n	{`n		if (!this.m.MenuStack.hasBacksteps())`n		{"
Replace-Unique $old ($old+"`n"+"			// Co-op keeps a common speed until speed changes are replicated."+"`n"+"			if (this.coopUsesSharedClock(this.getroottable())) return;")
$old="					this.setPause(!this.isPaused());"+"`n"+"					return true;"
$new="					this.topbar_daytime_module_onPauseButtonClicked();"+"`n"+"					return true;"
Replace-Unique $old $new
$old='			this.World.setSpeedMult(this.m.LastWorldSpeedMult != 0 ? this.m.LastWorldSpeedMult : 1.0);'
$new='			this.World.setSpeedMult(this.coopLivePreviewWorld(this.getroottable()) ? 1.0 : (this.m.LastWorldSpeedMult != 0 ? this.m.LastWorldSpeedMult : 1.0));'
Replace-Unique $old $new
$old='		this.World.save(_campaignFileName, _campaignLabel);'
$new=@'
		if (this.m.CoopWorldSync != null && !this.m.CoopWorldSync.detachBeforeSave())
			throw "COOP_PREVIEW_REMOTE_MARKER_STILL_PRESENT";
		this.World.save(_campaignFileName, _campaignLabel);
'@
Replace-Unique $old $new
$a=@'
		if (_mouse.getID() == 7)
		{
			if (_mouse.getState() == 3)
'@
$b=@'
		if (_mouse.getID() == 7 && this.coopUsesSharedClock(this.getroottable()) &&
			(_mouse.getState() == 3 || _mouse.getState() == 4))
		{
			local camera=this.World.getCamera();
			// WorldState can be locally auto-paused while a party is on the map.
			// Set the camera scale directly instead of scheduling a virtual-time zoom.
			camera.Zoom=this.Math.maxf(1.0,this.Math.minf(5.0,camera.Zoom+(_mouse.getState() == 3 ? -0.35 : 0.35)));
			return true;
		}
		if (_mouse.getID() == 7)
		{
			if (_mouse.getState() == 3)
'@
Replace-Unique $a $b
$a=@'
		this.logDebug("Location entered: " + _location.getName());
'@
$b=@'
		if (this.coopUsesSharedClock(this.getroottable()) &&
			!_location.isEnterable() && _location.isAttackable() && !_location.isAlliedWithPlayer())
		{
			// A stock location battle would load an unrelated tactical scene
			// without an encounter assignment on either co-op client.
			this.m.Player.setDestination(null);
			this.m.Player.setPath(null);
			this.m.AutoEnterLocation = null;
			this.m.AutoAttack = null;
			this.logWarning("COOP_PREVIEW_LOCATION_BATTLE_BLOCKED " + _location.getName());
			this.showDialogPopup("Co-op preview",
				"Battles in hostile locations are not synchronized in this build. No battle was started.",
				function(){}, null);
			return false;
		}
		this.logDebug("Location entered: " + _location.getName());
'@
Replace-Unique $a $b
$before='this.m.CoopWorldSync.acceptSnapshotText(snapshot) &&'
if($t.Contains($before)){
    Replace-Unique $before 'this.m.CoopWorldSync.acceptSnapshotText(snapshot,this.coopLivePreviewWorld(root)) &&'
}
# Modify only the generated role copy; original source is pinned by the
# installation extraction recipe.
$sync=Join-Path (Split-Path -Parent (Split-Path -Parent $World)) 'coop_world_sync.nut'
$mirror=[IO.File]::ReadAllText($sync).Replace([string][char]13,'')
$before=@'
        if (order == 0) return _text == this.m.LastSnapshotText;
        if (order < 0) return false;
'@
$after=@'
        if (order < 0 || (order == 0 && _text != this.m.LastSnapshotText)) return false;
        // A save removes the render-only company. Recreate it from exactly
        // the latest verified document even if the sequence did not move.
        if (order == 0 && this.m.RemoteEntity != null && this.m.RemoteEntity.isAlive()) return true;
'@
if([regex]::Matches($mirror,[regex]::Escape($before)).Count -ne 1){throw 'Map company mirror seam changed'}
$mirror=$mirror.Replace($before,$after)
$before='    function acceptSnapshotText( _text )'
$after=@'
    function updateRemoteMotion()
    {
        local a=this.m.RemoteEntity;
        if (a != null && a.isAlive()) a.advanceRemoteMotion();
    }

    function acceptSnapshotText( _text, _smooth=false )
'@
if([regex]::Matches($mirror,[regex]::Escape($before)).Count -ne 1){throw 'Map motion reader seam changed'}
$mirror=$mirror.Replace($before,$after)
$before='remote.applyRemotePosition(this.m.RemoteId, sequence, tile.Pos.X, tile.Pos.Y)'
if([regex]::Matches($mirror,[regex]::Escape($before)).Count -ne 1){throw 'Map motion position seam changed'}
$mirror=$mirror.Replace($before,'remote.applyRemotePosition(this.m.RemoteId, sequence, tile.Pos.X, tile.Pos.Y, _smooth && !spawned)')
$remote=Join-Path (Split-Path -Parent $sync) 'coop_remote_party.nut'
$party=[IO.File]::ReadAllText($remote).Replace([string][char]13,'')
$before='        LastRemoteSequence = "0"'
$after=@'
        LastRemoteSequence = "0",
        RemoteAnimation = null,
        RemoteTile = null,
        RemoteSeenAt = null
'@
if([regex]::Matches($party,[regex]::Escape($before)).Count -ne 1){throw 'Map motion data seam changed'}
$party=$party.Replace($before,$after)
$before='    function applyRemotePosition( _id, _sequence, _x, _y )'
$after=@'
    function advanceRemoteMotion()
    {
        local a=this.m.RemoteAnimation;
        if (a == null) return;
        local t=(this.Time.getRealTimeF()-a.At)/a.Duration;
        if (t >= 1.0)
        {
            this.setPos(a.To);
            this.m.RemoteAnimation=null;
        }
        else if (t > 0.0)
            this.setPos(this.createVec(a.From.X+(a.To.X-a.From.X)*t,a.From.Y+(a.To.Y-a.From.Y)*t));
    }

    function applyRemotePosition( _id, _sequence, _x, _y, _smooth=false )
'@
if([regex]::Matches($party,[regex]::Escape($before)).Count -ne 1){throw 'Map motion function seam changed'}
$party=$party.Replace($before,$after)
$before='        this.setPos(position);'
$after=@'
        local now=this.Time.getRealTimeF(), last=this.m.RemoteTile;
        // Nearby changes animate the display marker only. Ship journeys,
        // restorations and large jumps go straight to the new position.
        if (last == null || last.X != tile.X || last.Y != tile.Y || !_smooth)
        {
            if (_smooth && last != null && this.m.RemoteSeenAt != null &&
                this.Math.abs(last.X-tile.X) <= 1 && this.Math.abs(last.Y-tile.Y) <= 1)
            {
                this.advanceRemoteMotion();
                local from=this.getPos();
                this.m.RemoteAnimation={From=this.createVec(from.X,from.Y),To=position,At=now,
                    Duration=this.Math.minf(1.0,this.Math.maxf(0.18,now-this.m.RemoteSeenAt))};
            }
            else
            {
                this.m.RemoteAnimation=null;
                this.setPos(position);
            }
            this.m.RemoteTile={X=tile.X,Y=tile.Y};
            this.m.RemoteSeenAt=now;
        }
'@
if([regex]::Matches($party,[regex]::Escape($before)).Count -ne 1){throw 'Map motion render seam changed'}
$party=$party.Replace($before,$after)
[IO.File]::WriteAllText($remote,$party)
[IO.File]::WriteAllText($sync,$mirror)
[IO.File]::WriteAllText($World,$t)
