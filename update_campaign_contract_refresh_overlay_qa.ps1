param([Parameter(Mandatory=$true)][string]$World)
$ErrorActionPreference='Stop'
$s=[IO.File]::ReadAllText($World).Replace(([string][char]13+[char]10),[string][char]10)
function Replace-Unique([string]$from,[string]$to) {
    $from=$from.Replace(([string][char]13+[char]10),[string][char]10)
    $to=$to.Replace(([string][char]13+[char]10),[string][char]10)
    if ([regex]::Matches($script:s,[regex]::Escape($from)).Count -ne 1) {throw 'Expected contract catalog refresh seam missing'}
    $script:s=$script:s.Replace($from,$to)
}
$a=@'
				local r = _root.coopNativePublishContractSet(doc);
'@
$b=@'
				state.FirstDoc <- doc;
				state.FirstCapture <- all;
				local r = _root.coopNativePublishContractSet(doc);
'@
Replace-Unique $a $b
Replace-Unique 'state.Mirror <- mirror;' ('state.Mirror <- mirror;'+[char]10+([string][char]9 * 4)+'state.FirstDoc <- doc;')
$a=@'
	// Bounded map-travel QA. No production clock or encounter policy is implied.
'@
$b=@'
	function coopQAContractCatalogRefresh( _root, _s )
	{
		local state = _s.ContractsQA;
		if ("RefreshDone" in state) return true;
		try
		{
			if (this.Time.getRealTimeF() - state.Started > 25.0) throw "contract-refresh-timeout";
			if (_root.coopNativeWorldPhase() != "WORLD") throw "contract-refresh-phase";
			local seed = _root.coopNativeSessionSeed();
			local codec = this.new("scripts/coop_contract_stream");
			local first = codec.decodeAll(state.FirstDoc,seed);
			if (first == null || first.Revision != "1" || first.Offers.len() < 2)
				throw "contract-refresh-first-catalog";
			local removed = first.Offers[0].ID;
			if (_s.Role == "party_A")
			{
				local revision = _root.coopNativeContractSetAckedRevision();
				if (!("UpdatedDoc" in state))
				{
					if (revision != "1") return false;
					if (!("InitialAckAt" in state))
					{
						state.InitialAckAt <- this.Time.getRealTimeF();
						return false;
					}
					if (this.Time.getRealTimeF() - state.InitialAckAt < 1.0) return false;
					local prior = state.FirstCapture;
					local filtered = clone prior;
					filtered.Offers = [];
					foreach (offer in prior.Offers)
						if (offer.ID != removed) filtered.Offers.push(offer);
					filtered.Total = filtered.Offers.len();
					filtered.Captured = filtered.Total;
					local input = codec.encodeAll(filtered,seed,"2");
					if (input == null || filtered.Total != first.Offers.len()-1 ||
						_root.coopNativePublishContractSet(input) != "QUEUED")
						throw "contract-refresh-publish";
					state.UpdatedDoc <- input;
					return false;
				}
				if (revision != "2") return false;
				this.logInfo("COOP_QA_CAMPAIGN_CONTRACT_REFRESH role=party_A rev=2 count=" +
					(first.Offers.len()-1) + " removed=" + removed + " digest=" +
					this.coopQAContractCatalogDigest(state.UpdatedDoc) + " ack=true");
			}
			else
			{
				local data = _root.coopNativeRemoteContractSet();
				if (data == "UNAVAILABLE" || data == state.FirstDoc) return false;
				local doc = codec.decodeAll(data,seed);
				local mirror = state.Mirror;
				local native = this.coopQAContractCatalogNativeWitness();
				if (doc == null || doc.Revision != "2" || mirror.getOffer(removed) == null ||
					!mirror.acceptSet(data) || mirror.getOffer(removed) != null ||
					mirror.getCount() != first.Offers.len()-1 || mirror.acceptSet(state.FirstDoc) ||
					!mirror.acceptSet(data) || this.coopQAContractCatalogNativeWitness() != native)
					throw "contract-refresh-guest-monotonicity";
				for (local i = 1; i < first.Offers.len(); i = ++i)
				{
					local old = first.Offers[i];
					local current = mirror.getOffer(old.ID);
					if (current == null || current.Wire != old.Wire) throw "contract-refresh-unrelated-offer";
				}
				this.logInfo("COOP_QA_CAMPAIGN_CONTRACT_REFRESH role=party_B rev=2 count=" +
					mirror.getCount() + " removed=" + removed + " digest=" + this.coopQAContractCatalogDigest(data) +
					" stale=REJECTED nativeUnchanged=true");
			}
			state.RefreshDone <- true;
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
Replace-Unique 'if (this.coopQAContractCatalog(root,s) && this.coopQAIndependentTravel(root, s)' 'if (this.coopQAContractCatalog(root,s) && this.coopQAContractCatalogRefresh(root,s) && this.coopQAIndependentTravel(root, s)'
[IO.File]::WriteAllText($World,$s)
