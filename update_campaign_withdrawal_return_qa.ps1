[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$World)
$ErrorActionPreference='Stop'
$t=[IO.File]::ReadAllText($World).Replace("`r`n","`n")
function Replace-Unique([string]$Old,[string]$New) {
    if([regex]::Matches($script:t,[regex]::Escape($Old)).Count -ne 1){
        throw 'Withdrawal return overlay does not match the reviewed world state'
    }
    $script:t=$script:t.Replace($Old,$New)
}
$old="	function onReturnedFromTactical()"+"`n	{`n		local root = this.getroottable();"
$new=@'
	function coopReturnAfterVerifiedWithdrawal( _root, _p )
	{
		if ("Returned" in _p) return;
		local certificate = _p.RetreatWorldExit;
		local role = _root.coopNativeLocalPartyId();
		if (certificate.Role != role || certificate.Battle != _p.Battle ||
			_root.coopNativeWorldPhase() != "BATTLE")
			throw "retreat-world-certificate-mismatch";
		local before = this.World.Assets.getMoney();
		local settlement = this.new("scripts/coop_retreat_world_settlement");
		local outcome = settlement.applyOwn(certificate.Snapshot, certificate.Receipt,
			role, _p.Battle, this.World.getPlayerRoster());
		if (outcome == null || this.World.Assets.getMoney() != before)
			throw "retreat-world-settlement-failed";
		_p.Returned <- true;
		_root.CoopLocalRoleWithdrawn <- { Role=role, Battle=_p.Battle };
		this.initLoadingScreenHandler();
		this.sendMessageToSiblings("FullyLoaded");
		this.Tactical.setActive(false);
		this.Time.setVirtualTime(this.m.CombatStartTime);
		this.m.CombatStartTime = 0;
		this.setPause(true);
		this.Stash.setLocked(false);
		this.show();
		if (!this.isVisible() || _root.coopNativeWorldPhase() != "BATTLE")
			throw "retreat-world-local-transition-failed";
		this.logInfo("COOP_QA_RETREAT_WORLD_RETURN role=" + role + " survivors=" + outcome.Count +
			" moneyBefore=" + before + " moneyAfter=" + this.World.Assets.getMoney());
	}

	function onReturnedFromTactical()
	{
		local root = this.getroottable();
		if ("CoopQACampaignEncounter" in root && "RetreatWorldExit" in root.CoopQACampaignEncounter)
		{
			this.coopReturnAfterVerifiedWithdrawal(root,root.CoopQACampaignEncounter);
			return;
		}
'@
Replace-Unique $old $new
# The bounded victory fixture must not run again on a withdrawn local role.
$old='		local rootCold = this.getroottable();'
Replace-Unique $old ($old+"`n"+"		if (`"CoopLocalRoleWithdrawn`" in rootCold) { rootCold.coopNativeWorldSnapshot(); return; }")
[IO.File]::WriteAllText($World,$t)
