param([Parameter(Mandatory=$true)][string]$World)
$ErrorActionPreference='Stop'
$s=[IO.File]::ReadAllText($World).Replace([Environment]::NewLine,[string][char]10)
function Replace-Unique([string]$a,[string]$b) {
    $a=$a.Replace([Environment]::NewLine,[string][char]10)
    $b=$b.Replace([Environment]::NewLine,[string][char]10)
    if ([regex]::Matches($script:s,[regex]::Escape($a)).Count -ne 1) {throw 'Expected contract vote seam missing'}
    $script:s=$script:s.Replace($a,$b)
}
Replace-Unique 'if (title == "") throw "contract-details-no-live-offer";' @'
if (title == "") throw "contract-details-no-live-offer";
                    state.ServerOffer <- id;
                    state.ServerTitle <- title;
'@
$a=@'
	// Bounded map-travel QA. No production clock or encounter policy is implied.
'@
$b=@'
    function coopQAContractVoteDialog( _root, _s, _offer, _title )
    {
        local screen = this.getEventScreen();
        if (!("CoopQAContractVoteDialog" in _root))
        {
            if (screen.isVisible() || screen.isAnimating() || this.m.MenuStack.hasBacksteps() ||
                this.World.Events.hasActiveEvent()) return null;
            _root.CoopQAContractVoteDialog <- { Role=_s.Role, Offer=_offer, Title=_title, Choice=null };
            if (!this.World.Events.fire("event.bbcoop_contract_vote",false)) throw "contract-vote-screen";
            return null;
        }
        local data = _root.CoopQAContractVoteDialog;
        local manual = "CoopQACampaignManualAttack" in _root && _root.CoopQACampaignManualAttack;
        if (!manual && data.Choice == null && screen.isVisible() && !screen.isAnimating())
        {
            local reject = (_s.Role == "party_A" && "CoopQADeclineContractVote" in _root && _root.CoopQADeclineContractVote) ||
                (_s.Role == "party_B" && "CoopQAGuestDeclinesContractVote" in _root && _root.CoopQAGuestDeclinesContractVote);
            screen.onButtonPressed(reject ? 1 : 0);
        }
        if (data.Choice == null || this.m.MenuStack.hasBacksteps() || screen.isVisible() || screen.isAnimating()) return null;
        local choice = data.Choice;
        delete _root.CoopQAContractVoteDialog;
        this.logInfo("COOP_QA_CAMPAIGN_CONTRACT_VOTE_CAST role=" + _s.Role + " offer=" + _offer + " vote=" + choice);
        return choice;
    }

    function coopQAContractVote( _root, _s )
    {
        local state = _s.ContractsQA;
        try
        {
            if (!("Vote" in state)) state.Vote <- {
                Time=this.Time.getRealTimeF(), Choice=null, Guest=null, Sent=false, Revision=null, Done=false
            };
            local v = state.Vote;
            if (v.Done) return true;
            if (this.Time.getRealTimeF()-v.Time > 35.0) throw "contract-vote-timeout";
            if (_root.coopNativeWorldPhase() != "WORLD") throw "contract-vote-phase";
            local seed = _root.coopNativeSessionSeed();
            local offer = _s.Role == "party_A" ? state.ServerOffer : state.SelectedOffer;
            local header = "QV1;seed=" + seed + ";rev=2;offer=" + offer + ";nonce=43;vote=";
            local reply = "NPSB1;rev=0;CONTRACT_VOTE1;seed=" + seed + ";rev=2;offer=" + offer + ";nonce=43;result=";
            if (_s.Role == "party_A")
            {
                if (v.Guest == null)
                {
                    local request = _root.coopNativeTakeGuestTactical();
                    if (request == "UNAVAILABLE") return false;
                    if (request != header + "0" && request != header + "1") throw "contract-vote-unreviewed-offer";
                    v.Guest = request == header + "1" ? 1 : 0;
                    local live = false;
                    foreach (c in this.World.Contracts.getOpenContracts())
                        if (c != null && c.getID() == offer && c.isValid() && !c.isTimedOut()) { live = true; break; }
                    if (!live || this.World.Contracts.getActiveContract() != null) throw "contract-vote-no-longer-open";
                    this.logInfo("COOP_QA_CAMPAIGN_CONTRACT_VOTE_RECEIVED role=party_A offer=" + offer + " vote=" + v.Guest);
                }
                if (v.Choice == null)
                {
                    v.Choice = v.Guest == 0 ? 0 : this.coopQAContractVoteDialog(_root,_s,offer,state.ServerTitle);
                    if (v.Choice == null) return false;
                }
                if (v.Revision == null)
                {
                    local sent = _root.coopNativePublishNpcEntityStream(reply + (v.Choice == 1 ? "AGREED" : "DECLINED"));
                    if (sent.slice(0,7) == "QUEUED:") v.Revision = sent.slice(7);
                    return false;
                }
                if (_root.coopNativeNpcEntityStreamAckedRevision() != v.Revision) return false;
            }
            else
            {
                if (v.Choice == null)
                {
                    v.Choice = this.coopQAContractVoteDialog(_root,_s,offer,state.ServerTitle);
                    if (v.Choice == null) return false;
                }
                if (!v.Sent)
                {
                    if (_root.coopNativePublishGuestTactical(header + v.Choice) == "QUEUED") v.Sent = true;
                    return false;
                }
                local result = _root.coopNativeNextNpcEntityStream();
                if (result == "UNAVAILABLE") return false;
                if ((result != reply + "AGREED" && result != reply + "DECLINED") ||
                    (v.Choice == 0 && result == reply + "AGREED")) throw "contract-vote-invalid-result";
                v.Choice = result == reply + "AGREED" ? 1 : 0;
            }
            if (this.World.Contracts.getActiveContract() != null) throw "contract-vote-unexpected-activation";
            this.logInfo("COOP_QA_CAMPAIGN_CONTRACT_VOTE_RESULT role=" + _s.Role + " offer=" + offer +
                " result=" + (v.Choice == 1 ? "AGREED" : "DECLINED") + " active=0");
            v.Done = true;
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
Replace-Unique '&& this.coopQAContractPreview(root,s) && this.coopQAIndependentTravel(root, s)' '&& this.coopQAContractPreview(root,s) && this.coopQAContractVote(root,s) && this.coopQAIndependentTravel(root, s)'
[IO.File]::WriteAllText($World,$s)
