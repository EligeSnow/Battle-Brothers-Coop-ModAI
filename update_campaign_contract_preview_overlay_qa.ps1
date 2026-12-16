param([Parameter(Mandatory=$true)][string]$World)
$ErrorActionPreference='Stop'
$s=[IO.File]::ReadAllText($World).Replace(([string][char]13+[char]10),[string][char]10)
function Replace-Unique([string]$from,[string]$to) {
    $from=$from.Replace(([string][char]13+[char]10),[string][char]10)
    $to=$to.Replace(([string][char]13+[char]10),[string][char]10)
    if ([regex]::Matches($script:s,[regex]::Escape($from)).Count -ne 1) {throw 'Expected contract preview seam missing'}
    $script:s=$script:s.Replace($from,$to)
}
$a=@'
	// Bounded map-travel QA. No production clock or encounter policy is implied.
'@
$b=@'
	function coopQAContractPreview( _root, _s )
	{
		local state = _s.ContractsQA;
		try
		{
			if (!("Preview" in state)) state.Preview <- {
				Step=0, Started=this.Time.getRealTimeF(), Pending=null, Sent=false
			};
			local p = state.Preview;
			if (p.Step == 2) return true;
			if (this.Time.getRealTimeF() - p.Started > 20.0) throw "contract-preview-timeout";
			if (_root.coopNativeWorldPhase() != "WORLD") throw "contract-preview-phase";
			local seed = _root.coopNativeSessionSeed();
			local requestedRevision = p.Step == 0 ? 1 : 2;
			local nonce = 41 + p.Step;
			local responsePrefix = "NPSB1;rev=0;CONTRACT_PREVIEW1;seed=" + seed + ";nonce=" + nonce;
			if (_s.Role == "party_A")
			{
				if (p.Pending != null)
				{
					if (_root.coopNativeNpcEntityStreamAckedRevision() != p.Pending) return false;
					p.Pending = null;
					p.Step++;
					return p.Step == 2;
				}
				local request = _root.coopNativeTakeGuestTactical();
				if (request == "UNAVAILABLE") return false;
				local parser = this.new("scripts/coop_tactical_roster_manifest");
				local fields = parser.splitChar(request,59);
				if (fields.len() != 5 || fields[0] != "QC1" || fields[1] != "seed=" + seed ||
					fields[2] != "rev=" + requestedRevision || fields[3].slice(0,6) != "offer=" ||
					fields[4] != "nonce=" + nonce)
					throw "contract-preview-invalid-request";
				local id = parser.parseNumber(fields[3].slice(6),2147483647);
				if (id == null || id <= 0) throw "contract-preview-invalid-offer-id";
				local book = this.new("scripts/coop_contract_stream");
				local doc = book.decodeAll(state.UpdatedDoc,seed);
				local offer = null;
				if (doc == null || doc.Revision != "2") throw "contract-preview-host-catalog";
				foreach (item in doc.Offers)
					if (item.ID == id) { offer = item; break; }
				if (offer == null) throw "contract-preview-not-offered";
				local reply = responsePrefix + ";offer=" + id +
					(p.Step == 0 ? ";status=STALE" : ";status=OK;len=" + offer.Wire.len() + ":" + offer.Wire);
				local sent = _root.coopNativePublishNpcEntityStream(reply);
				if (sent.slice(0,7) != "QUEUED:") throw "contract-preview-response";
				p.Pending = sent.slice(7);
				this.logInfo("COOP_QA_CAMPAIGN_CONTRACT_PREVIEW role=party_A nonce=" + nonce +
					" offer=" + id + " status=" + (p.Step == 0 ? "STALE" : "OK"));
				return false;
			}
			else
			{
				local mirror = state.Mirror;
				local key = mirror.getKeys()[0];
				local item = mirror.getOffer(key.slice(5).tointeger());
				if (item == null || mirror.getRevision() != "2") throw "contract-preview-mirror-offer";
				if (!p.Sent)
				{
					local packet = "QC1;seed=" + seed + ";rev=" + requestedRevision + ";offer=" + item.HostID +
						";nonce=" + nonce;
					if (_root.coopNativePublishGuestTactical(packet) != "QUEUED") return false;
					p.Sent = true;
					return false;
				}
				local data = _root.coopNativeNextNpcEntityStream();
				if (data == "UNAVAILABLE") return false;
				local expected = responsePrefix + ";offer=" + item.HostID +
					(p.Step == 0 ? ";status=STALE" : ";status=OK;len=" + item.Wire.len() + ":" + item.Wire);
				if (data != expected) throw "contract-preview-host-response-mismatch";
				this.logInfo("COOP_QA_CAMPAIGN_CONTRACT_PREVIEW role=party_B nonce=" + nonce +
					" offer=" + item.HostID + " status=" + (p.Step == 0 ? "STALE" : "OK"));
				p.Sent = false;
				p.Step++;
				return p.Step == 2;
			}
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
Replace-Unique '&& this.coopQAContractCatalogRefresh(root,s) && this.coopQAIndependentTravel(root, s)' '&& this.coopQAContractCatalogRefresh(root,s) && this.coopQAContractPreview(root,s) && this.coopQAIndependentTravel(root, s)'
[IO.File]::WriteAllText($World,$s)
