param([Parameter(Mandatory=$true)][string]$World)
$ErrorActionPreference='Stop'
$s=[IO.File]::ReadAllText($World).Replace(([string][char]13+[char]10),[string][char]10)
function Replace-Unique([string]$from,[string]$to) {
    $from=$from.Replace(([string][char]13+[char]10),[string][char]10)
    $to=$to.Replace(([string][char]13+[char]10),[string][char]10)
    if ([regex]::Matches($script:s,[regex]::Escape($from)).Count -ne 1) {throw 'Expected encounter source revision not found'}
    $script:s=$script:s.Replace($from,$to)
}
$a=@'
			local no = _s.Role == "party_B" && "CoopQADeclineOffer" in _root && _root.CoopQADeclineOffer;
'@
$b=@'
			local no = (_s.Role == "party_B" && "CoopQADeclineOffer" in _root && _root.CoopQADeclineOffer) ||
			(_s.Role == "party_A" && "CoopQAHostDeclinesOffer" in _root && _root.CoopQAHostDeclinesOffer);
'@
Replace-Unique $a $b
$a=@'
			local offer = "NPSB1;rev=0;WORLD_PARTY_ENCOUNTER1;seed=" + seed;
'@
$b=@'
			local offer = "NPSB1;rev=0;WORLD_PARTY_ENCOUNTER1;seed=" + seed;
			local cancelPrefix = "NPSB1;rev=0;WORLD_PARTY_ENCOUNTER_CANCEL1;seed=" + seed + ";id=";
			if ("CancelledByHost" in source)
			{
				if (_root.coopNativeWorldPhase() != "WORLD") return false;
				source.Declined <- true;
				this.logInfo("COOP_QA_CAMPAIGN_OFFER_DECLINED_BY_HOST guest=" + source.CancelledByHost + " phase=WORLD");
				return false;
			}
'@
Replace-Unique $a $b
$a=@'
				local parser = this.new("scripts/coop_tactical_roster_manifest");
				local fields = parser.splitChar(wire,59);
				if (wire.len() > 200 || fields.len() != 11
'@
$b=@'
				local parser = this.new("scripts/coop_tactical_roster_manifest");
				if (wire.find(cancelPrefix) == 0)
				{
					local cancelledID = parser.parseNumber(wire.slice(cancelPrefix.len()),2147483647);
					if (cancelledID == null || cancelledID <= 0 || cancelledID.tostring() != wire.slice(cancelPrefix.len()))
						throw "world-party-encounter-cancel-id";
					source.CancelledByHost <- cancelledID;
					return false;
				}
				local fields = parser.splitChar(wire,59);
				if (wire.len() > 200 || fields.len() != 11
'@
Replace-Unique $a $b
$a=@'
			if (!choice && _s.Role == "party_A")
			{
				source.Declined <- true;
				if (_root.coopNativeWorldPhase() == "BATTLE") _root.coopNativeWorldController("end");
				this.logInfo("COOP_QA_CAMPAIGN_OFFER_DECLINED_LOCAL role=party_A");
				return false;
			}
'@
$b=@'
			if (!choice && _s.Role == "party_A")
			{
				if (!("CancelRevision" in source))
				{
					local answer = _root.coopNativePublishNpcEntityStream(cancelPrefix + source.HostID);
					if (answer.slice(0,7) == "QUEUED:") source.CancelRevision <- answer.slice(7);
					return false;
				}
				if (_root.coopNativeNpcEntityStreamAckedRevision() != source.CancelRevision) return false;
				if (_root.coopNativeWorldPhase() == "BATTLE" && _root.coopNativeWorldController("end") != "ACK")
					throw "world-party-encounter-cancel-phase";
				if (_root.coopNativeWorldPhase() != "WORLD") return false;
				source.Declined <- true;
				this.logInfo("COOP_QA_CAMPAIGN_OFFER_DECLINED_LOCAL role=party_A host=" + source.HostID +
					" alive=" + source.NPC.isAlive() + " phase=WORLD");
				return false;
			}
'@
Replace-Unique $a $b
$a=@"
			state.setScenario(scenario);
"@
$b=@"
			state.setScenario(scenario);
			// Scenario combat bypasses loading_screen_onScreenShown, which normally hides WorldState.
			// Use the full state lifecycle: it hides world rendering, HUD and world entry points.
			this.hide();
			if (this.isVisible()) throw "campaign-world-still-visible";
			this.logInfo("COOP_QA_CAMPAIGN_WORLD_HIDDEN role=" + _s.Role);
"@
Replace-Unique $a $b
[IO.File]::WriteAllText($World,$s)
