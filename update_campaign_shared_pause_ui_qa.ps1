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
		if (paused == this.m.CoopQASharedPaused) return;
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
[IO.File]::WriteAllText($World,$t)
