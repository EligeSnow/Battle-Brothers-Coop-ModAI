[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$f=Join-Path $Mod 'scripts\states\tactical_state.nut'
$t=[IO.File]::ReadAllText($f).Replace("`r`n","`n")
function Insert-After([string]$Old,[string]$New) {
    if([regex]::Matches($script:t,[regex]::Escape($Old)).Count -ne 1){
        throw 'Retreat guard does not match the reviewed tactical overlay'
    }
    $script:t=$script:t.Replace($Old,$Old+"`n"+$New)
}
$fn=@'
	function coopBlocksLocalRetreat()
	{
		// Native scenario flee exits just this client, leaving the other tactically active.
		local root=this.getroottable();
		return "CoopQACampaignEncounter" in root || "CoopScopedNative" in root;
	}

	function coopRequestScopedRetreatFromUI()
	{
		local root=this.getroottable(), actor=this.Tactical.TurnSequenceBar.getActiveEntity();
		if (!("CoopScopedNative" in root) || !("CoopScopedRetreatIntent" in root) ||
			actor == null || !this.coopCanLocalInput(actor)) return false;
		return root.CoopScopedRetreatIntent(actor);
	}

	function coopShowLocalRetreatUnavailable( _tag = null )
	{
		this.logInfo("COOP_QA_LOCAL_RETREAT_BLOCKED");
		this.showDialogPopup("Co-op Retreat", "Shared retreat is not available in this test build. The battle will continue.", function () {}, function () {});
	}
'@
$before="	function flee( _tag = null )"
if([regex]::Matches($t,[regex]::Escape($before)).Count -ne 1){throw 'Retreat insertion anchor mismatch'}
$t=$t.Replace($before,$fn+"`n`n"+$before)
Insert-After ($before+"`n"+"	{") @'
		if (this.coopBlocksLocalRetreat()) return;
'@
Insert-After ("	function tactical_flee_screen_onFleePressed()"+"`n"+"	{") @'
		if (this.coopBlocksLocalRetreat())
		{
			this.tactical_flee_screen_onCancelPressed();
			return;
		}
'@
Insert-After ("	function topbar_options_onFleeButtonClicked()"+"`n"+"	{") @'
		if (this.coopBlocksLocalRetreat() && !this.m.IsEnemyRetreatDialogShown)
		{
			if (this.coopRequestScopedRetreatFromUI()) return;
			return this.coopShowLocalRetreatUnavailable();
		}
'@
Insert-After ("	function main_menu_module_onFleePressed()"+"`n"+"	{") @'
		if (this.coopBlocksLocalRetreat() && !this.m.IsEnemyRetreatDialogShown)
		{
			if (this.coopRequestScopedRetreatFromUI())
			{
				this.m.MenuStack.pop();
				this.setPause(false);
				return;
			}
			this.m.MenuStack.pop();
			this.Time.scheduleEvent(this.TimeUnit.Real, 350, this.coopShowLocalRetreatUnavailable.bindenv(this), null);
			return;
		}
'@
[IO.File]::WriteAllText($f,$t)
