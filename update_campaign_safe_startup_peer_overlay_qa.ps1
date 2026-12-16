param([Parameter(Mandatory=$true)][string]$World)
$ErrorActionPreference='Stop'
$s=[IO.File]::ReadAllText($World).Replace(([string][char]13+[char]10),[string][char]10)
$a=@'
		if ("CoopQAPeerWatchHeld" in root || root.coopNativePeerLink() == "LOST")
'@
$b=@'
		local peer = root.coopNativePeerLink();
		// During initialization a loading peer may miss pulses. Wait while
		// nothing has been committed; re-enter only on an authenticated pulse.
		// Once a private bootstrap save exists, preserve the forced rejoin.
		local early = !("CoopQABootstrap" in root) || root.CoopQABootstrap.Save == null;
		if (peer == "LOST" && early && !("CoopQAPeerWatchHeld" in root))
		{
			if (!("CoopQAWaitingStartupPeer" in root))
			{
				root.CoopQAWaitingStartupPeer <- true;
				this.logInfo("COOP_QA_CAMPAIGN_STARTUP_PEER_WAIT role=" + role);
			}
			this.setPause(true);
			return;
		}
		if (peer == "LIVE" && "CoopQAWaitingStartupPeer" in root)
		{
			delete root.CoopQAWaitingStartupPeer;
			this.logInfo("COOP_QA_CAMPAIGN_STARTUP_PEER_LIVE role=" + role);
		}
		if ("CoopQAPeerWatchHeld" in root || peer == "LOST")
'@
$a=$a.Replace(([string][char]13+[char]10),[string][char]10)
$b=$b.Replace(([string][char]13+[char]10),[string][char]10)
if ([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1) {throw 'Expected world peer-watch startup seam not found'}
[IO.File]::WriteAllText($World,$s.Replace($a,$b))
