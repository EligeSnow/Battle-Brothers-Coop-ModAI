[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath $Mod).ProviderPath
if ((Split-Path -Leaf $root) -cne 'mod' -or
    (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $root))) -cne 'role-qa') {
    throw 'Only a disposable role-qa mod may receive the scoped payout fixture.'
}
$f=Join-Path $root 'scripts\coop_scoped_campaign_payout.nut'
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'coop_scoped_campaign_payout.nut') -Destination $f
$wf=Join-Path $root 'scripts\states\world_state.nut'
$tf=Join-Path $root 'scripts\states\tactical_state.nut'
$w=[IO.File]::ReadAllText($wf).Replace("`r`n","`n")
$t=[IO.File]::ReadAllText($tf).Replace("`r`n","`n")
function Replace-One([string]$Text,[string]$Old,[string]$New) {
    if([regex]::Matches($Text,[regex]::Escape($Old)).Count -ne 1){throw 'Scoped payout fixture seam missing'}
    $Text.Replace($Old,$New)
}
$a='			this.logInfo("COOP_SCOPED_END_QA_VICTORY role="+state.Role+" "+state.Victory);'
$b=@'
			local flags=this.World.Statistics.getFlags();
			local payout=this.new("scripts/coop_scoped_campaign_payout");
			state.Payout <- { Role=state.Role, Seed=root.coopNativeSessionSeed(), Encounter=state.Encounter,
				Opponent=state.Opponent, Receipt=state.Victory, Total=state.Source.LootTotal };
			state.Credit <- payout.prepare(state.Payout,this.World.Assets,flags);
			local view=this.new("scripts/coop_encounter_snapshot").decode(root.coopNativeEncounterSnapshot());
			if (state.Credit == null || view == null || view.A.Id != state.Encounter || view.B.Id != state.Encounter ||
				payout.apply(state.Payout,state.Credit,view,this.World.Assets,flags) != null ||
				flags.getAsInt(state.Credit.Key) != 0 || this.World.Assets.getMoney() != state.Money)
				throw "SCOPED_PAYOUT_QA_PREMATURE_CREDIT";
			this.logInfo("COOP_SCOPED_END_QA_VICTORY role="+state.Role+" "+state.Victory);
'@
$t=Replace-One $t $a $b
$a='			native.die();'
$b=@'
			local flags=this.World.Statistics.getFlags(), payout=this.new("scripts/coop_scoped_campaign_payout");
			local loot=this.new("scripts/coop_campaign_loot_qa");
			local invalid=clone state.Payout;
			invalid.Receipt=invalid.Receipt+";extra=1";
			if (payout.apply(invalid,state.Credit,view,this.World.Assets,flags) != null)
				throw "SCOPED_PAYOUT_QA_ALTERED_RESULT";
			local paid=payout.apply(state.Payout,state.Credit,view,this.World.Assets,flags);
			if (paid == null || flags.getAsInt(state.Credit.Key) != 1 ||
				payout.apply(state.Payout,state.Credit,view,this.World.Assets,flags) != null ||
				loot.show(loot.read(this.World.Assets)) != loot.show(paid.After))
				throw "SCOPED_PAYOUT_QA_IDEMPOTENCE";
			local expected=state.Role == "party_A" ? "11,2,2,1" : "17,2,1,1";
			if (loot.show(paid.Share) != expected) throw "SCOPED_PAYOUT_QA_SHARE";
			native.die();
'@
$w=Replace-One $w $a $b
$a='			this.logInfo("COOP_SCOPED_END_QA_WORLD role="+state.Role+" payout=0 "+state.Victory);'
$b=@'
			local saveName=state.Role == "party_A" ? "bbcoop_qa_scoped_result_A" : "bbcoop_qa_scoped_result_B";
			local hostileMap=null;
			if (state.Role == "party_B" && "HostileMap" in state.Source)
			{
				hostileMap=state.Source.HostileMap;
				if (!hostileMap.noteConfirmedRetired(state.Opponent) ||
					hostileMap.get(state.Source.SideKey) == null || !hostileMap.detachBeforeSave())
					throw "SCOPED_PAYOUT_QA_HOSTILE_DETACH";
			}
			this.saveCampaign(saveName,saveName);
			if (hostileMap != null)
			{
				if (!hostileMap.restoreAfterSave(this.World) || hostileMap.get(state.Opponent) != null ||
					hostileMap.get(state.Source.SideKey) == null)
					throw "SCOPED_PAYOUT_QA_HOSTILE_RESTORE";
				this.logInfo("COOP_SCOPED_PAYOUT_QA_MARKERS restored=1 retired=1");
			}
			this.logInfo("COOP_SCOPED_PAYOUT_QA_WORLD role="+state.Role+" share="+loot.show(paid.Share)+
				" money="+paid.Before[0]+":"+paid.After[0]+" "+state.Victory);
'@
$w=Replace-One $w $a $b
[IO.File]::WriteAllText($wf,$w)
[IO.File]::WriteAllText($tf,$t)
