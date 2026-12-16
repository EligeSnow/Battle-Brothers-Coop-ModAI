param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
function Replace-Unique([string]$from,[string]$to) {
    $from=$from.Replace(([string][char]13+[char]10),[string][char]10)
    $to=$to.Replace(([string][char]13+[char]10),[string][char]10)
    if ([regex]::Matches($script:s,[regex]::Escape($from)).Count -ne 1) {throw 'Expected result-settlement seam not found'}
    $script:s=$script:s.Replace($from,$to)
}
function Open-Script($relative) {
    $script:f=Join-Path $Mod $relative
    $script:s=[IO.File]::ReadAllText($script:f).Replace(([string][char]13+[char]10),[string][char]10)
}
function Save-Script { [IO.File]::WriteAllText($script:f,$script:s) }

Open-Script 'scripts\states\world_state.nut'
$a=@'
			local scenario = this.new("scripts/scenarios/tactical/coop_campaign_battle_qa");
'@
$b=@'
			_root.CoopQACampaignEncounter.CanSettle <- function (_result)
			{
				local r = this.getroottable(), state = r.CoopQABootstrap;
				if ("CoopQARejectHostSettlement" in r && r.CoopQARejectHostSettlement)
				{
					this.World.Assets.addMoney(1);
					this.logInfo("COOP_QA_CAMPAIGN_SETTLEMENT_FIXTURE_UNSAVED_BALANCE role=" + _result.Role);
				}
				if (this.coopQABootstrapRosterWitness(state.Probe) != state.Save.Digest ||
					this.World.Assets.getMoney() != state.Save.Money)
					return "private-world-state-changed";
				local loot = this.new("scripts/coop_campaign_loot_qa");
				if (loot.prepare(this.World.Assets,_result.LootTotal,_result.Role) == null)
					return "loot-cannot-fit";
				if (_result.Role == "party_A" &&
					(("" + state.WorldEncounterSource.NPC.getID()) != _result.EnemySourceID ||
					 loot.key(loot.native(state.WorldEncounterSource.NPC)) != loot.key(_result.LootTotal)))
					return "encounter-source-changed";
				local current = this.World.getPlayerRoster();
				if (this.new("scripts/coop_tactical_gear_result").prepareOwn(_result.FinalGear,_result.Role,current) == null)
					return "gear-result-does-not-fit";
				local health = this.new("scripts/coop_tactical_health_result");
				local approved = _result.Health.byRole[_result.Role], actors = current.getAll();
				local codec = this.new("scripts/coop_tactical_roster_manifest");
				if (approved.len() != actors.len()) return "health-roster-does-not-fit";
				foreach (i, actor in actors)
				{
					local next = approved[i];
					if (actor == null || !actor.isAlive() || actor.getID() != next.id ||
						codec.hexName(actor.getName()) != next.nameHex || actor.getHitpointsMax() != next.max ||
						!health.boundedHealth(next.hp,next.max) ||
						!health.boundedHealth(actor.getHitpoints(),actor.getHitpointsMax()))
						return "health-result-does-not-fit";
				}
				return "READY";
			}.bindenv(this);
			local scenario = this.new("scripts/scenarios/tactical/coop_campaign_battle_qa");
'@
Replace-Unique $a $b
Save-Script

Open-Script 'scripts\states\tactical_state.nut'
$a=@'
			local phase = s.ResultPhase;
			if (this.Time.getRealTimeF() - phase.Started > 15.0) throw "campaign-result-agreement-timeout";
'@
$b=@'
			local phase = s.ResultPhase;
			if (!("LocalPrepared" in phase))
			{
				if (!("CanSettle" in p)) throw "campaign-result-no-local-preflight";
				local reason = p.CanSettle(p);
				if (reason != "READY")
				{
					this.logWarning("COOP_QA_CAMPAIGN_SETTLEMENT_REJECTED role=" + p.Role + " reason=" + reason);
					throw "campaign-result-local-preflight-" + reason;
				}
				phase.LocalPrepared <- true;
				this.logInfo("COOP_QA_CAMPAIGN_SETTLEMENT_PREFLIGHT role=" + p.Role + " status=READY");
			}
			if (this.Time.getRealTimeF() - phase.Started > 15.0) throw "campaign-result-agreement-timeout";
'@
Replace-Unique $a $b
Save-Script
