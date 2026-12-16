param([Parameter(Mandatory=$true)][string]$World)
$ErrorActionPreference='Stop'
$s=[IO.File]::ReadAllText($World).Replace(([string][char]13+[char]10),[string][char]10)
function Replace-Unique([string]$from,[string]$to) {
    $from=$from.Replace(([string][char]13+[char]10),[string][char]10)
    $to=$to.Replace(([string][char]13+[char]10),[string][char]10)
    if ([regex]::Matches($script:s,[regex]::Escape($from)).Count -ne 1) {throw 'Expected shared checkpoint consent seam missing'}
    $script:s=$script:s.Replace($from,$to)
}
$a=@'
	function coopQAPostPatrolStep( _root, _s )
'@
$b=@'
	function coopQAJourneySaveAgreement( _root, _s )
	{
		local state = _s.Agreement;
		if (this.Time.getRealTimeF() - state.At > 18.0) throw "journey-agreement-timeout";
		if (_root.coopNativeWorldPhase() != "WORLD" || !this.isPaused() ||
			_root.coopNativeWorldSnapshot() != state.World) throw "journey-agreement-world-changed";
		local seqEnd = state.World.find(";seed=");
		if (seqEnd == null || seqEnd < 8) throw "journey-agreement-no-sequence";
		local seq = state.World.slice(7,seqEnd);
		if (!_s.Sync.validU64(seq) || seq == "0") throw "journey-agreement-bad-sequence";
		local askPrefix = "NPSB1;rev=0;SAVE_READY1;generation=2;" + state.World + ";frontier=";
		local go = "NPSB1;rev=0;SAVE_READY_COMMIT1;generation=2;" + state.World;
		local no = "NPSB1;rev=0;SAVE_READY_REJECT1;generation=2;" + state.World;
		local receipt = "QS1;seed=" + _root.coopNativeSessionSeed() + ";generation=2;snapshot=" + seq + ";nonce=1";
		if (_s.Role == "party_A")
		{
			if (state.Proposed == null)
			{
				local frontier = _root.coopNativeCheckpointTransportStamp();
                if (frontier == "UNAVAILABLE") return;
                local answer = _root.coopNativePublishNpcEntityStream(askPrefix + frontier);
                if (answer.slice(0,7) == "QUEUED:") state.Frontier = frontier;
				if (answer.slice(0,7) == "QUEUED:") state.Proposed = answer.slice(7);
				return;
			}
			if (state.Commit == null)
			{
				if (_root.coopNativeNpcEntityStreamAckedRevision() != state.Proposed) return;
				if (state.Allowed == null)
				{
					local doc = _root.coopNativeTakeGuestTactical();
					if (doc == "UNAVAILABLE") return;
					state.Allowed = doc == receipt;
				}
				local answer = _root.coopNativePublishNpcEntityStream(state.Allowed ? go : no);
				if (answer.slice(0,7) == "QUEUED:") state.Commit = answer.slice(7);
				return;
			}
			if (_root.coopNativeNpcEntityStreamAckedRevision() != state.Commit) return;
		}
		else
		{
			if (!state.Seen)
			{
				local doc = _root.coopNativeNextNpcEntityStream();
				if (doc == "UNAVAILABLE") return;
				if (doc.slice(0,askPrefix.len()) != askPrefix) throw "journey-agreement-proposal-mismatch";
                state.Frontier = doc.slice(askPrefix.len());
				state.Seen = true;
			}
			if (!state.Sent)
			{
				local frontier = _root.coopNativeCheckpointTransportStamp();
                if (frontier == "UNAVAILABLE") return;
                if (frontier != state.Frontier) throw "journey-agreement-transport-frontier-mismatch";
                local actual = receipt;
				if ("CoopQARejectJourneyAgreement" in _root && _root.CoopQARejectJourneyAgreement)
					actual = "QS1;seed=" + _root.coopNativeSessionSeed() + ";generation=2;snapshot=" + (seq.tointeger()+1) + ";nonce=1";
				if (_root.coopNativePublishGuestTactical(actual) != "QUEUED") return;
				state.Sent = true;
				this.logInfo("COOP_QA_CAMPAIGN_JOURNEY_CONSENT_SENT role=party_B matching=" + (actual == receipt));
				return;
			}
			local final = _root.coopNativeNextNpcEntityStream();
			if (final == "UNAVAILABLE") return;
			if (final != go && final != no) throw "journey-agreement-answer-mismatch";
			state.Allowed = final == go;
		}
		_s.Done = true;
		if (!state.Allowed)
		{
			this.logInfo("COOP_QA_CAMPAIGN_JOURNEY_AGREEMENT_REJECT role=" + _s.Role + " seq=" + seq);
			return;
		}
		this.logInfo("COOP_QA_CAMPAIGN_JOURNEY_FRONTIER role=" + _s.Role + " " + state.Frontier);
        this.logInfo("COOP_QA_CAMPAIGN_JOURNEY_AGREEMENT_PASS role=" + _s.Role + " seq=" + seq);
		local x = _s.Role == "party_A" ? 125 : 121;
		local remoteEnd = _s.Role == "party_A" ? 121 : 125;
		local stem = _s.Role == "party_A" ? "bbcoop_qa_campaign_journey_A" : "bbcoop_qa_campaign_journey_B";
		this.saveCampaign(stem,stem);
		this.logInfo("COOP_QA_CAMPAIGN_JOURNEY_SAVED role=" + _s.Role + " stem=" + stem + " local=" + x + ",-4");
		this.logInfo("COOP_QA_CAMPAIGN_POST_PATROL_ARRIVED role=" + _s.Role + " local=" + x +
			",-4 remote=" + remoteEnd + ",-4 entity=" + _s.Marker + " phase=WORLD");
	}

	function coopQAPostPatrolStep( _root, _s )
'@
Replace-Unique $a $b
$a=@'
			if (this.Time.getRealTimeF() - _s.Started > 35.0) throw "post-patrol-travel-timeout";
'@
$b=@'
			if ("Agreement" in _s) { this.coopQAJourneySaveAgreement(_root,_s); return; }
			if (this.Time.getRealTimeF() - _s.Started > 35.0) throw "post-patrol-travel-timeout";
'@
Replace-Unique $a $b
$a=@'
			local stem = _s.Role == "party_A" ? "bbcoop_qa_campaign_journey_A" : "bbcoop_qa_campaign_journey_B";
			this.saveCampaign(stem,stem);
			this.logInfo("COOP_QA_CAMPAIGN_JOURNEY_SAVED role=" + _s.Role + " stem=" + stem + " local=" + x + ",-4");
			_s.Done = true;
			this.logInfo("COOP_QA_CAMPAIGN_POST_PATROL_ARRIVED role=" + _s.Role + " local=" + x +
				",-4 remote=" + remoteEnd + ",-4 entity=" + _s.Marker + " phase=WORLD");
'@
$b=@'
			_s.Agreement <- { World=doc, At=this.Time.getRealTimeF(), Frontier=null, Proposed=null, Commit=null, Allowed=null, Seen=false, Sent=false };
'@
Replace-Unique $a $b
[IO.File]::WriteAllText($World,$s)
