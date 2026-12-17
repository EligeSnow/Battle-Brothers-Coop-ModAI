[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$World)
$ErrorActionPreference='Stop'
$t=[IO.File]::ReadAllText($World).Replace("`r`n","`n")
function Replace-Unique([string]$Old,[string]$New) {
    if([regex]::Matches($script:t,[regex]::Escape($Old)).Count -ne 1){
        throw 'Harbor overlay does not match the reviewed world state'
    }
    $script:t=$script:t.Replace($Old,$New)
}
$marker='		CoopQAClockSamples = 0,'
Replace-Unique $marker ($marker+"`n		CoopHarborPending = null,")
$old=@'
	function town_screen_main_dialog_module_onLeaveButtonClicked()
	{
		this.m.MenuStack.pop();
	}
'@
$new=@'
	function coopHarborMaySync( _root )
	{
		if (this.m.CoopWorldSync == null || !("CoopQAPostPatrol" in _root)) return false;
		local stage = _root.CoopQAPostPatrol;
		return stage.Done && "Agreement" in stage && stage.Agreement.Allowed == true &&
			_root.coopNativeWorldPhase() == "WORLD" && _root.coopNativePeerLink() != "LOST";
	}

	function coopRememberHarborArrival()
	{
		local root = this.getroottable();
		if (!this.coopHarborMaySync(root)) return;
		local source = this.getCurrentTown();
		local player = this.getPlayer();
		local tile = player == null ? null : player.getTile();
		if (tile == null || source == null || !source.isCoastal() ||
			source.getTile().ID == tile.ID) return;
		foreach (destination in this.World.EntityManager.getSettlements())
		{
			if (destination.isCoastal() && destination.getTile().ID == tile.ID)
			{
				this.m.CoopHarborPending = tile.Coords.X + "," + tile.Coords.Y;
				this.logInfo("COOP_QA_HARBOR_ARRIVAL role=" + root.coopNativeLocalPartyId() + " at=" +
					this.m.CoopHarborPending);
				return;
			}
		}
	}

	function coopSyncHarborArrival( _root )
	{
		if (!this.coopHarborMaySync(_root)) return;
		if (this.m.CoopHarborPending != null && _root.coopNativePublishPosition(this.m.CoopHarborPending) == "ACK")
		{
			this.logInfo("COOP_QA_HARBOR_PUBLISHED role=" + _root.coopNativeLocalPartyId() + " at=" +
				this.m.CoopHarborPending);
			this.m.CoopHarborPending = null;
		}
		local doc = _root.coopNativeWorldSnapshot();
		if (doc != "UNAVAILABLE") this.m.CoopWorldSync.acceptSnapshotText(doc,this.coopLivePreviewWorld(_root));
	}

	function town_screen_main_dialog_module_onLeaveButtonClicked()
	{
		// Native travel updates the local tile before it closes the travel sub-menu.
		// The native harbor handler alone owns payment and changes the active town.
		this.coopRememberHarborArrival();
		this.m.MenuStack.pop();
	}
'@
Replace-Unique $old $new
$old='		local rootCold = this.getroottable();'
Replace-Unique $old ($old+"`n"+"		this.coopSyncHarborArrival(rootCold);")
[IO.File]::WriteAllText($World,$t)
