[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath $Mod).ProviderPath
if ((Split-Path -Leaf $root) -cne 'mod' -or
    (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $root))) -cne 'role-qa') {
    throw 'Only a disposable role-qa mod may receive the map selection fixture.'
}
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'coop_guest_world_attack.nut') -Destination (Join-Path $root 'scripts\coop_guest_world_attack.nut')
$f=Join-Path $root 'scripts\states\world_state.nut'
$t=[IO.File]::ReadAllText($f).Replace("`r`n","`n")
function Replace-One([string]$Old,[string]$New) {
    if([regex]::Matches($script:t,[regex]::Escape($Old)).Count -ne 1){throw 'Map attack selection fixture seam missing'}
    $script:t=$script:t.Replace($Old,$New)
}
$a=@'
						if (entity.isParty())
						{
							if (!isEscorting && entity.isAttackable() && entity.getVisibilityMult() != 0 && !entity.isHiddenToPlayer() && (!entity.isAlliedWith(this.m.Player) || forceAttack))
'@
$b=@'
						if (!isEscorting && this.coopConfirmOpponentFromMap(entity)) return true;
						if (entity.isParty())
						{
							if (!isEscorting && entity.isAttackable() && entity.getVisibilityMult() != 0 && !entity.isHiddenToPlayer() && (!entity.isAlliedWith(this.m.Player) || forceAttack))
'@
Replace-One $a $b
$a='	function coopQADynamicEntry( _root, _s )'
$b=@'
	function coopConfirmOpponentFromMap( _entity )
	{
		local root=this.getroottable();
		return _entity != null && "CoopWorldAttackSelection" in root &&
			root.coopNativeLocalPartyId() == "party_B" && root.CoopWorldAttackSelection(_entity);
	}

	function coopQADynamicEntry( _root, _s )
'@
Replace-One $a $b
$a=@'
				local view=this.new("scripts/coop_encounter_snapshot").decode(_root.coopNativeEncounterSnapshot());
				local xy=source.Marker.getTile().Coords;
				if (view == null || view.B.Id != "0" || _root.coopNativeArmWorldEncounterInbox() != "UNAVAILABLE")
					throw "WORLD_INTENT_QA_GUEST_SCOPE";
				local wire="WQ1;seed="+seed+";rev="+view.Revision+";opponent="+source.HostID+
					";x="+xy.X+";y="+xy.Y+";join=0;nonce=77";
				if (_root.coopNativePublishWorldEncounter(wire+";company=A") == "QUEUED")
					throw "WORLD_INTENT_QA_INVALID_SENT";
				if (_root.coopNativePublishWorldEncounter(wire) != "QUEUED") return false;
				source.WorldIntentSent <- true;
'@
$b=@'
				if (!("ClickDriver" in source))
				{
					local codec=this.new("scripts/coop_encounter_snapshot");
					local view=codec.decode(_root.coopNativeEncounterSnapshot());
					source.ClickDriver <- this.new("scripts/coop_guest_world_attack");
					local driver=source.ClickDriver;
					_root.CoopWorldAttackSelection <- function(entity)
					{
						if (entity == null || source.Marker == null || !source.Seen ||
							entity.getID() != source.Marker.getID()) return false;
						return driver.select({ Role=_s.Role, Marker=entity, View=view, Reinforce=false,
							VerifiedHostile=true, LocalMarkerId=source.Marker.getID(), HostOpponent=source.HostID },this.Time);
					}.bindenv(this);
					// Exercise the actual map confirmation entry point without desktop input.
					if (this.coopConfirmOpponentFromMap(this.getPlayer()) ||
						!this.coopConfirmOpponentFromMap(source.Marker))
						throw "MAP_CLICK_QA_WRONG_TARGET";
					this.logInfo("COOP_MAP_CLICK_QA_SELECTED role=party_B");
				}
				local status=source.ClickDriver.update(_root,this.World,this.Time,this.getPlayer());
				if (status == "expired" || status == "missing" || status == "invalid-map")
					throw "MAP_CLICK_QA_STALE_SOURCE";
				if (status != "requested") return false;
				delete _root.CoopWorldAttackSelection;
				source.WorldIntentSent <- true;
'@
Replace-One $a $b
Replace-One 'fields[6] != "join=0" || fields[7] != "nonce=77" ||' 'fields[6] != "join=0" || fields[7] != "nonce=1" ||'
Replace-One 'source.WorldIntentWire.find(";nonce=77")' 'source.WorldIntentWire.find(";nonce=1")'
[IO.File]::WriteAllText($f,$t)
