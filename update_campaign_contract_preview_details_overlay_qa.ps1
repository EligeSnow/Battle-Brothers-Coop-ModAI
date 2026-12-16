param([Parameter(Mandatory=$true)][string]$World)
$ErrorActionPreference='Stop'
$s=[IO.File]::ReadAllText($World).Replace(([string][char]13+[char]10),[string][char]10)
function Replace-Unique([string]$from,[string]$to) {
    $from=$from.Replace(([string][char]13+[char]10),[string][char]10)
    $to=$to.Replace(([string][char]13+[char]10),[string][char]10)
    if ([regex]::Matches($script:s,[regex]::Escape($from)).Count -ne 1) {throw 'Expected contract details seam missing'}
    $script:s=$script:s.Replace($from,$to)
}
$a=@'
	function coopQAContractPreview( _root, _s )
'@
$b=@'
	function coopQAContractDetailTitle( _source )
	{
		local label = "";
		for (local i = 0; i < _source.len() && label.len() < 90; i = ++i)
		{
			local c = _source[i];
			if (c >= 65 && c <= 90 || c >= 97 && c <= 122 ||
				c >= 48 && c <= 57 || c == 32 || c == 39 || c == 45 || c == 46)
				label += _source.slice(i,i+1);
		}
		return label == "" ? "Contract" : label;
	}

	function coopQAContractPreviewDetails( _root, _s, _state )
	{
		if (_s.Role != "party_B" || "DetailShown" in _state) return true;
		if (!("CoopQAContractDetail" in _root))
		{
			local ui = this.getEventScreen();
			if (ui.isVisible() || ui.isAnimating() || this.m.MenuStack.hasBacksteps() ||
				this.World.Events.hasActiveEvent()) return false;
			local item = _state.Mirror.getOffer(_state.SelectedOffer);
			local codec = this.new("scripts/coop_contract_stream");
			local doc = item == null ? null : codec.decodeOffer(item.Wire);
			if (doc == null || doc.ID != _state.SelectedOffer || !("ServerTitle" in _state))
				throw "contract-details-source";
			local label = _state.ServerTitle;
			_root.CoopQAContractDetail <- { ID=doc.ID, Name=label, Faction=doc.Faction, Closed=false };
			if (!this.World.Events.fire("event.bbcoop_contract_preview_detail",false))
			{
				delete _root.CoopQAContractDetail;
				throw "contract-details-view";
			}
			this.logInfo("COOP_QA_CAMPAIGN_CONTRACT_DETAIL_SHOWN role=party_B offer=" + doc.ID +
				" faction=" + doc.Faction + " nameLength=" + label.len());
			return false;
		}
		local data = _root.CoopQAContractDetail;
		local screen = this.getEventScreen();
		local manual = "CoopQACampaignManualAttack" in _root && _root.CoopQACampaignManualAttack;
		if (!manual && !data.Closed && screen.isVisible() && !screen.isAnimating())
			screen.onButtonPressed(0);
		if (!data.Closed || this.m.MenuStack.hasBacksteps()) return false;
		delete _root.CoopQAContractDetail;
		_state.DetailShown <- true;
		this.logInfo("COOP_QA_CAMPAIGN_CONTRACT_DETAIL_CLOSED role=party_B");
		return true;
	}

	function coopQAContractPreview( _root, _s )
'@
Replace-Unique $a $b
Replace-Unique 'if (p.Step == 2) return true;' 'if (p.Step == 2) return this.coopQAContractPreviewDetails(_root,_s,state);'
$a=@'
				p.Sent = false;
				p.Step++;
				return p.Step == 2;
'@
$b=@'
				p.Sent = false;
				p.Step++;
				return p.Step == 2 && this.coopQAContractPreviewDetails(_root,_s,state);
'@
Replace-Unique $a $b
$a=@"
				local reply = responsePrefix + ";offer=" + id +
					(p.Step == 0 ? ";status=STALE" : ";status=OK;len=" + offer.Wire.len() + ":" + offer.Wire);
"@
$b=@"
				local title = "";
				if (p.Step != 0)
				{
					foreach (c in this.World.Contracts.getOpenContracts())
						if (c != null && c.getID() == id) { title = this.coopQAContractDetailTitle(c.getName()); break; }
					if (title == "") throw "contract-details-no-live-offer";
				}
				local reply = responsePrefix + ";offer=" + id +
					(p.Step == 0 ? ";status=STALE" : ";status=OK;title=" + title + ";len=" + offer.Wire.len() + ":" + offer.Wire);
"@
Replace-Unique $a $b
$a=@"
				if (data != expected) throw "contract-preview-host-response-mismatch";
"@
$b=@"
				if (p.Step == 0)
				{
					if (data != expected) throw "contract-preview-host-response-mismatch";
				}
				else
				{
					local start = responsePrefix + ";offer=" + item.HostID + ";status=OK;title=";
					if (data.find(start) != 0) throw "contract-details-preview-identity";
					local end = data.find(";len=",start.len());
					if (end == null || end <= start.len()) throw "contract-details-preview-title-separator";
					local title = data.slice(start.len(),end);
					if (this.coopQAContractDetailTitle(title) != title ||
						data.slice(end) != ";len=" + item.Wire.len() + ":" + item.Wire)
						throw "contract-details-preview-response";
					state.ServerTitle <- title;
				}
"@
Replace-Unique $a $b
[IO.File]::WriteAllText($World,$s)
