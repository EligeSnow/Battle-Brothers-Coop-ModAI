param([Parameter(Mandatory=$true)][string]$World)
$ErrorActionPreference='Stop'
$s=[IO.File]::ReadAllText($World).Replace(([string][char]13+[char]10),[string][char]10)
$a=@'
		root.CoopQAColdLogged <- true;
		this.setPause(true);
		local health = "";
'@
$b=@'
		if ("CoopQAColdMarketGood" in root)
		{
			local count = 0;
			local flags = this.World.Statistics.getFlags();
			foreach (item in this.World.Assets.getStash().getItems())
				if (item != null && item.getID() == root.CoopQAColdMarketGood) count++;
			if (role == "party_B" && (!flags.has("BBQAMarketGood") ||
				flags.get("BBQAMarketGood") != root.CoopQAColdMarketGood ||
				count != flags.getAsInt("BBQAMarketGoodCount")))
				throw "cold-market-purchase-missing";
			if (role == "party_A" && (count != 0 || flags.has("BBQAMarketGood")))
				throw "cold-guest-market-purchase-in-host-stash";
			this.logInfo("COOP_QA_CAMPAIGN_REJOIN_MARKET role=" + role + " item=" +
				root.CoopQAColdMarketGood + " count=" + count);
		}
		root.CoopQAColdLogged <- true;
		this.setPause(true);
		local health = "";
'@
$a=$a.Replace(([string][char]13+[char]10),[string][char]10)
$b=$b.Replace(([string][char]13+[char]10),[string][char]10)
if ([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1) {throw 'Exact result-rejoin market seam missing'}
[IO.File]::WriteAllText($World,$s.Replace($a,$b))
