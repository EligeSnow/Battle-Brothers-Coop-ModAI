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
			("CoopQABootstrap" in root && root.CoopQABootstrap.Done);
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
		if (doc != "UNAVAILABLE") this.m.CoopWorldSync.acceptSnapshotText(doc);
	}

	function setPause( _f )
	{
		if (this.m.CoopQASharedPaused) _f = true;
'@
Replace-Unique ("	function setPause( _f )"+"`n"+"	{") $fn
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
		if ("CoopQAColdRestart" in rootCold && rootCold.CoopQAColdRestart)
		{
			if (!this.m.CoopQASharedPaused || !("CoopQABootstrap" in rootCold) || !rootCold.CoopQABootstrap.Done)
				this.coopQAColdRoundTripTick();
'@
Replace-Unique $old $new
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
[IO.File]::WriteAllText($sync,$mirror.Replace($before,$after))
[IO.File]::WriteAllText($World,$t)
