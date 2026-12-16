[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath $Mod).ProviderPath
if ((Split-Path -Leaf $root) -cne 'mod' -or
    (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $root))) -cne 'role-qa') {
    throw 'Only a disposable role-qa mod may receive the encounter-intent fixture.'
}
$f=Join-Path $root 'scripts\states\world_state.nut'
$t=[IO.File]::ReadAllText($f).Replace("`r`n","`n")
function Replace-One([string]$Old,[string]$New) {
    if([regex]::Matches($script:t,[regex]::Escape($Old)).Count -ne 1){throw 'Expected world intent seam not found'}
    $script:t=$script:t.Replace($Old,$New)
}
$a=@'
						if (_root.coopNativeWorldController("begin") != "ACK")
							throw "world-travel-battle-phase-authority";
						approval.Begun = true;
'@
$b=@'
						if (_root.coopNativeArmWorldEncounterInbox() != "READY")
							throw "WORLD_INTENT_QA_HOST_SETUP";
						approval.Begun = true;
'@
Replace-One $a $b
$a=@'
			if (_root.coopNativeWorldPhase() != "BATTLE") return false;
			this.logInfo("COOP_QA_CAMPAIGN_WORLD_PHASE role=" + _s.Role + " phase=BATTLE");
'@
$b=@'
			if (_root.coopNativeWorldPhase() != "WORLD") return false;
			this.logInfo("COOP_QA_CAMPAIGN_WORLD_PHASE role=" + _s.Role + " phase=WORLD");
'@
Replace-One $a $b
$a='			if (choice == null) return false;'
$b=@'
			if (choice == null) return false;
			if (choice && _s.Role == "party_B" && !("WorldIntentSent" in source))
			{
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
				this.logInfo("COOP_WORLD_INTENT_QA_SENT role=party_B");
				return false;
			}
'@
Replace-One $a $b
$a=@'
					if (!source.Accepted)
					{
						local receipt = _root.coopNativeTakeGuestTactical();
'@
$b=@'
					if (!source.Accepted)
					{
						if (!("WorldIntentSeen" in source))
						{
							local wire=_root.coopNativeTakeGuestWorldEncounter();
							if (wire == "UNAVAILABLE") return false;
							local fields=this.new("scripts/coop_encounter_snapshot").pieces(wire,59);
							local coords=source.NPC.getTile().Coords;
							if (fields.len() != 8 || fields[0] != "WQ1" || fields[1] != "seed="+seed ||
								fields[2].slice(0,4) != "rev=" || fields[3] != "opponent="+source.HostID ||
								fields[4] != "x="+coords.X || fields[5] != "y="+coords.Y ||
								fields[6] != "join=0" || fields[7] != "nonce=77" ||
								_root.coopNativeTakeGuestWorldEncounter() != "UNAVAILABLE" ||
								_root.coopNativeWorldPhase() != "WORLD")
								throw "WORLD_INTENT_QA_HOST_WITNESS";
							source.WorldIntentSeen <- true;
							this.logInfo("COOP_WORLD_INTENT_QA_CONSUMED host=party_A phase=WORLD");
						}
						local receipt = _root.coopNativeTakeGuestTactical();
'@
Replace-One $a $b
$a='						source.Accepted = true;'
$b=@'
						if (_root.coopNativeWorldController("begin") != "ACK")
							throw "WORLD_INTENT_QA_HOST_APPLY";
						source.Accepted = true;
'@
Replace-One $a $b
[IO.File]::WriteAllText($f,$t)
