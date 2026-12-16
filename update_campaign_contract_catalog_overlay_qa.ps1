param([Parameter(Mandatory=$true)][string]$World)
$ErrorActionPreference='Stop'
$s=[IO.File]::ReadAllText($World).Replace(([string][char]13+[char]10),[string][char]10)
function Replace-Unique([string]$from,[string]$to) {
    $from=$from.Replace(([string][char]13+[char]10),[string][char]10)
    $to=$to.Replace(([string][char]13+[char]10),[string][char]10)
    if ([regex]::Matches($script:s,[regex]::Escape($from)).Count -ne 1) {throw 'Expected contract catalog seam missing'}
    $script:s=$script:s.Replace($from,$to)
}
$a=@'
	// Bounded map-travel QA. No production clock or encounter policy is implied.
'@
$b=@'
	function coopQAContractCatalogNativeWitness()
	{
		local names = "";
		foreach (c in this.World.Contracts.getOpenContracts())
			names += ";" + c.getID() + ":" + c.ClassNameHash;
		local active = this.World.Contracts.getActiveContract();
		return (active == null ? "none" : ""+active.getID()) + names;
	}

	function coopQAContractCatalogDigest( _text )
	{
		local fold = 1;
		for (local i = 0; i < _text.len(); i = ++i) fold = (fold * 131 + _text[i]) % 65521;
		return fold;
	}

	function coopQAContractCatalog( _root, _s )
	{
		if (!("RosterReceived" in _s) || !_s.RosterReceived) return false;
		try
		{
			if (!("ContractsQA" in _s)) _s.ContractsQA <- { Started=this.Time.getRealTimeF(), Done=false };
			local state = _s.ContractsQA;
			if (state.Done) return true;
			if (this.Time.getRealTimeF() - state.Started > 20.0) throw "contract-catalog-timeout";
			if (_root.coopNativeWorldPhase() != "WORLD") throw "contract-catalog-phase";
			local seed = _root.coopNativeSessionSeed();
			local codec = this.new("scripts/coop_contract_stream");
			if (_s.Role == "party_A")
			{
				local baseline = this.coopQAContractCatalogNativeWitness();
				local all = codec.captureAllOpenOffers();
				if (all == null || all.Total <= 0 || all.Captured != all.Total ||
					this.coopQAContractCatalogNativeWitness() != baseline)
					throw "contract-catalog-native-read";
				local doc = codec.encodeAll(all,seed,"1");
				if (doc == null) throw "contract-catalog-bounds";
				local r = _root.coopNativePublishContractSet(doc);
				if (r != "QUEUED") throw "contract-catalog-publish-" + r;
				this.logInfo("COOP_QA_CAMPAIGN_CONTRACT_CATALOG role=party_A rev=1 count=" + all.Total +
					" bytes=" + doc.len() + " digest=" + this.coopQAContractCatalogDigest(doc) + " nativeUnchanged=true");
			}
			else
			{
				local doc = _root.coopNativeRemoteContractSet();
				if (doc == "UNAVAILABLE") return false;
				local baseline = this.coopQAContractCatalogNativeWitness();
				local mirror = this.new("scripts/coop_contract_mirror");
				if (!mirror.configure(seed,codec) || !mirror.acceptSet(doc) || mirror.getRevision() != "1" ||
					mirror.getCount() <= 0 || !mirror.acceptSet(doc) ||
					this.coopQAContractCatalogNativeWitness() != baseline)
					throw "contract-catalog-guest-mirror";
				state.Mirror <- mirror;
				this.logInfo("COOP_QA_CAMPAIGN_CONTRACT_CATALOG role=party_B rev=1 count=" + mirror.getCount() +
					" bytes=" + doc.len() + " digest=" + this.coopQAContractCatalogDigest(doc) + " nativeUnchanged=true");
			}
			state.Done = true;
			return true;
		}
		catch(e)
		{
			_s.RosterReceived = false;
			_s.Save.Phase = "failed";
			this.setPause(true);
			this.logWarning("COOP_QA_BOOTSTRAP_FAILED " + e);
			return false;
		}
	}

	// Bounded map-travel QA. No production clock or encounter policy is implied.
'@
Replace-Unique $a $b
$a=@'
			if (this.coopQAIndependentTravel(root, s) && this.coopQAWorldEncounterSource(root, s))
'@
$b=@'
			if (this.coopQAContractCatalog(root,s) && this.coopQAIndependentTravel(root, s) && this.coopQAWorldEncounterSource(root, s))
'@
Replace-Unique $a $b
[IO.File]::WriteAllText($World,$s)
