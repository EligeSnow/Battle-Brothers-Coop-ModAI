param([Parameter(Mandatory=$true)][string]$World,[switch]$AfterRefresh)
$ErrorActionPreference='Stop'
$s=[IO.File]::ReadAllText($World).Replace(([string][char]13+[char]10),[string][char]10)
function Replace-Unique([string]$from,[string]$to) {
    $from=$from.Replace(([string][char]13+[char]10),[string][char]10)
    $to=$to.Replace(([string][char]13+[char]10),[string][char]10)
    if ([regex]::Matches($script:s,[regex]::Escape($from)).Count -ne 1) {throw 'Expected contract catalog presentation seam missing'}
    $script:s=$script:s.Replace($from,$to)
}
$a=@'
	function coopQAContractCatalogDigest( _text )
'@
$b=@'
	function coopQAContractCatalogPresentation( _root, _s, _state )
	{
		if (_s.Role != "party_B" || "Presented" in _state) return true;
		if (!("CoopQAContractCatalogScreen" in _root))
		{
			local mirror = _state.Mirror;
			local labels = [], groups = {};
			foreach (key in mirror.getKeys())
			{
				local offer = mirror.getOffer(key.slice(5).tointeger());
				if (offer == null) throw "contract-catalog-missing-offer";
				local name = offer.Type;
				local label = "";
				// Display only bounded ASCII label text, not peer-provided markup.
				for (local i = 9; i < name.len() && label.len() < 45; i = ++i)
				{
					local c = name[i];
					if (c >= 97 && c <= 122 || c >= 48 && c <= 57) label += name.slice(i,i+1);
					else if (c == 95 || c == 46 || c == 45) label += " ";
				}
				if (label == "") label = "other";
				if (!(label in groups)) { groups[label] <- 0; labels.push(label); }
				groups[label]++;
			}
			labels.sort();
			local text = "";
			foreach (label in labels) text += (text == "" ? "" : ", ") + label + " (" + groups[label] + ")";
			_root.CoopQAContractCatalogScreen <- { Count=mirror.getCount(), Summary=text + ".", Closed=false };
			if (!this.World.Events.fire("event.bbcoop_contract_catalog",false))
			{
				delete _root.CoopQAContractCatalogScreen;
				throw "contract-catalog-screen-not-available";
			}
			this.logInfo("COOP_QA_CAMPAIGN_CONTRACT_SCREEN_SHOWN role=party_B count=" + mirror.getCount() + " groups=" + labels.len());
			return false;
		}
		local screen = this.getEventScreen();
		local manual = "CoopQACampaignManualAttack" in _root && _root.CoopQACampaignManualAttack;
		local data = _root.CoopQAContractCatalogScreen;
		if (!manual && !data.Closed && screen.isVisible() && !screen.isAnimating())
			screen.onButtonPressed(0);
		if (!data.Closed || this.m.MenuStack.hasBacksteps()) return false;
		delete _root.CoopQAContractCatalogScreen;
		_state.Presented <- true;
		this.logInfo("COOP_QA_CAMPAIGN_CONTRACT_SCREEN_CLOSED role=party_B");
		return true;
	}

	function coopQAContractCatalogDigest( _text )
'@
Replace-Unique $a $b
if ($AfterRefresh) {
    Replace-Unique 'if ("RefreshDone" in state) return true;' 'if ("RefreshDone" in state) return this.coopQAContractCatalogPresentation(_root,_s,state);'
    $a=@"
			state.RefreshDone <- true;
			return true;
"@
    $b=@"
			state.RefreshDone <- true;
			return this.coopQAContractCatalogPresentation(_root,_s,state);
"@
    Replace-Unique $a $b
} else {
Replace-Unique 'if (state.Done) return true;' 'if (state.Done) return this.coopQAContractCatalogPresentation(_root,_s,state);'
$a=@'
			state.Done = true;
			return true;
		}
		catch(e)
		{
			_s.RosterReceived = false;
			_s.Save.Phase = "failed";
			this.setPause(true);
'@
$b=@'
			state.Done = true;
			return this.coopQAContractCatalogPresentation(_root,_s,state);
		}
		catch(e)
		{
			_s.RosterReceived = false;
			_s.Save.Phase = "failed";
			this.setPause(true);
'@
Replace-Unique $a $b
}
[IO.File]::WriteAllText($World,$s)
