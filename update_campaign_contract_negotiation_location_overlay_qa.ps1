param([Parameter(Mandatory=$true)][string]$World)
$ErrorActionPreference='Stop'
$s=[IO.File]::ReadAllText($World).Replace([Environment]::NewLine,[string][char]10)
function Replace-Unique([string]$a,[string]$b) {
    $a=$a.Replace([Environment]::NewLine,[string][char]10)
    $b=$b.Replace([Environment]::NewLine,[string][char]10)
    if ([regex]::Matches($script:s,[regex]::Escape($a)).Count -ne 1) {throw 'Expected contract negotiation gate seam missing'}
    $script:s=$script:s.Replace($a,$b)
}
Replace-Unique '    function coopQAContractVote( _root, _s )' @'
    function coopQANegotiationLocation( _root, _s, _v, _offer, _seed )
    {
        local candidate = null;
        foreach (c in this.World.Contracts.getOpenContracts())
            if (c != null && c.getID() == _offer && c.isValid() && !c.isTimedOut()) { candidate = c; break; }
        if (candidate == null) return { Code="NOT_OPEN", Town=0 };
        local town = this.getCurrentTown();
        local ui = this.getTownScreen();
        local inTownMenu = ui != null && ui.isVisible() && !ui.isAnimating();
        local opening = candidate.getHome();
        if (opening != null && "isNull" in opening && opening.isNull()) opening = null;
        if (opening == null && inTownMenu && town != null)
        {
            foreach (listed in town.getContracts())
                if (listed != null && listed.getID() == _offer) { opening = town; break; }
        }
        if (opening == null) opening = candidate.getOrigin();
        if (opening != null && "isNull" in opening && opening.isNull()) opening = null;
        if (opening == null && candidate.getFaction() > 0)
        {
            local faction = this.World.FactionManager.getFaction(candidate.getFaction());
            if (faction != null)
            {
                local towns = faction.getSettlements();
                if (towns.len() == 1) opening = towns[0];
            }
        }
        if (opening == null || !("getID" in opening)) return { Code="EMPLOYER_UNCLEAR", Town=0 };
        local offerTown = opening.getID();
        local current = town == null ? 0 : town.getID();
        local active = this.World.Contracts.getActiveContract();
        local observed = {
            Seed=_seed, Revision="2", Phase=_root.coopNativeWorldPhase(),
            HostHasTownMenu=inTownMenu,
            HostTown=current, OfferTown=offerTown, Offer=_offer, StillOpen=true,
            ActiveContract=active == null ? null : active.getID(),
            JobBusy=this.getEventScreen().isVisible() || this.World.Events.hasActiveEvent()
        };
        local a = { Seed=_seed, Revision="2", Offer=_offer, Role="party_A", Agreed=_v.Choice == 1 };
        local b = { Seed=_seed, Revision="2", Offer=_offer, Role="party_B", Agreed=_v.Guest == 1 };
        local evaluator = this.new("scripts/coop_contract_negotiation_gate");
        local stream = this.new("scripts/coop_contract_stream");
        return { Code=evaluator.evaluate(stream,observed,a,b), Town=offerTown };
    }

    function coopQAContractVote( _root, _s )
'@
Replace-Unique '                Time=this.Time.getRealTimeF(), Choice=null, Guest=null, Sent=false, Revision=null, Done=false' @'
                Time=this.Time.getRealTimeF(), Choice=null, Guest=null, Sent=false, Revision=null, Done=false,
                Location=null
'@
Replace-Unique '                    local sent = _root.coopNativePublishNpcEntityStream(reply + (v.Choice == 1 ? "AGREED" : "DECLINED"));' @'
                    if (v.Location == null)
                        v.Location = v.Choice == 1 ? this.coopQANegotiationLocation(_root,_s,v,offer,seed) : { Code="DECLINED", Town=0 };
                    local sent = _root.coopNativePublishNpcEntityStream(reply +
                        (v.Choice == 1 ? "AGREED" : "DECLINED") +
                        ";gate=" + v.Location.Code + ";town=" + v.Location.Town);
'@
$a=@'
                if ((result != reply + "AGREED" && result != reply + "DECLINED") ||
                    (v.Choice == 0 && result == reply + "AGREED")) throw "contract-vote-invalid-result";
                v.Choice = result == reply + "AGREED" ? 1 : 0;
'@
$b=@'
                local end = result.find(";gate=");
                if (end == null) throw "contract-negotiation-separator";
                local prefix = result.slice(0,end);
                if ((prefix != reply + "AGREED" && prefix != reply + "DECLINED") ||
                    (v.Choice == 0 && prefix == reply + "AGREED")) throw "contract-vote-invalid-result";
                v.Choice = prefix == reply + "AGREED" ? 1 : 0;
                local townAt = result.find(";town=",end + 6);
                if (townAt == null) throw "contract-negotiation-town-field";
                local code = result.slice(end+6,townAt);
                local codec = this.new("scripts/coop_contract_stream");
                local town = codec.parseNumber(result.slice(townAt+6),"2147483647");
                local expected = v.Choice == 1 ? ["ALLOW_NEGOTIATION","VISIT_EMPLOYER","NOT_OPEN",
                    "EMPLOYER_UNCLEAR","ACTIVE_CONTRACT","HOST_BUSY"] : ["DECLINED"];
                if (town == null || expected.find(code) == null ||
                    ((code == "ALLOW_NEGOTIATION" || code == "VISIT_EMPLOYER") && town <= 0))
                    throw "contract-negotiation-invalid-gate";
                v.Location = { Code=code, Town=town };
'@
Replace-Unique $a $b
Replace-Unique '            if (this.World.Contracts.getActiveContract() != null) throw "contract-vote-unexpected-activation";' @'
            if (this.World.Contracts.getActiveContract() != null) throw "contract-vote-unexpected-activation";
            this.logInfo("COOP_QA_CAMPAIGN_CONTRACT_NEGOTIATION_GATE role=" + _s.Role + " offer=" + offer +
                " gate=" + v.Location.Code + " town=" + v.Location.Town + " active=0");
'@
[IO.File]::WriteAllText($World,$s)
