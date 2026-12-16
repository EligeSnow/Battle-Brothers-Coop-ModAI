param([Parameter(Mandatory=$true)][string]$World)
$ErrorActionPreference='Stop'
$s=[IO.File]::ReadAllText($World).Replace(([string][char]13+[char]10),[string][char]10)
$a=@'
		root.CoopQAColdLogged <- true;
		this.setPause(true);
		local health = "";
'@
$b=@'
		local patrol = this.World.Statistics.getFlags().get("BBQASharedPatrol");
		if (typeof patrol != "string" || patrol.find("PATROL1;309002;") != 0 ||
			patrol.find(";COMPLETED") == null)
			throw "cold-shared-patrol-missing";
		this.logInfo("COOP_QA_CAMPAIGN_REJOIN_PATROL role=" + role + " proof=" + patrol);
		root.CoopQAColdLogged <- true;
		this.setPause(true);
		local health = "";
'@
$a=$a.Replace(([string][char]13+[char]10),[string][char]10)
$b=$b.Replace(([string][char]13+[char]10),[string][char]10)
if ([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1) {throw 'Expected shared patrol rejoin seam missing'}
[IO.File]::WriteAllText($World,$s.Replace($a,$b))
