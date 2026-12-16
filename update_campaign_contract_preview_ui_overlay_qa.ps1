param([Parameter(Mandatory=$true)][string]$World)
$ErrorActionPreference='Stop'
$s=[IO.File]::ReadAllText($World).Replace(([string][char]13+[char]10),[string][char]10)
function Replace-Unique([string]$from,[string]$to) {
    $from=$from.Replace(([string][char]13+[char]10),[string][char]10)
    $to=$to.Replace(([string][char]13+[char]10),[string][char]10)
    if ([regex]::Matches($script:s,[regex]::Escape($from)).Count -ne 1) {throw 'Expected contract preview choice seam missing'}
    $script:s=$script:s.Replace($from,$to)
}
$a=@'
			_root.CoopQAContractCatalogScreen <- { Count=mirror.getCount(), Summary=text + ".", Closed=false };
'@
$b=@'
			local choices = [];
			foreach (key in mirror.getKeys())
			{
				local offer = mirror.getOffer(key.slice(5).tointeger());
				if (offer != null) choices.push(offer.HostID);
				if (choices.len() >= 2) break;
			}
			if (choices.len() != 2) throw "contract-preview-choice-count";
			_root.CoopQAContractCatalogScreen <- { Count=mirror.getCount(), Summary=text + ".",
				Closed=false, Choices=choices, Selected=null };
'@
Replace-Unique $a $b
Replace-Unique 'screen.onButtonPressed(0);' 'screen.onButtonPressed(1);'
$a=@'
		delete _root.CoopQAContractCatalogScreen;
		_state.Presented <- true;
'@
$b=@'
		if (data.Selected == null || _state.Mirror.getOffer(data.Selected) == null)
			throw "contract-preview-choice-invalid";
		_state.SelectedOffer <- data.Selected;
		this.logInfo("COOP_QA_CAMPAIGN_CONTRACT_PREVIEW_SELECTED role=party_B offer=" + data.Selected);
		delete _root.CoopQAContractCatalogScreen;
		_state.Presented <- true;
'@
Replace-Unique $a $b
$a=@'
				local key = mirror.getKeys()[0];
				local item = mirror.getOffer(key.slice(5).tointeger());
'@
$b=@'
				local item = "SelectedOffer" in state ? mirror.getOffer(state.SelectedOffer) : null;
'@
Replace-Unique $a $b
[IO.File]::WriteAllText($World,$s)
