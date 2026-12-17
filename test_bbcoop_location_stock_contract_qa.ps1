[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod,[switch]$TrophyFixture)
$ErrorActionPreference='Stop'
$r=(Resolve-Path -LiteralPath $Mod).ProviderPath
$role=Split-Path -Parent $r
if((Split-Path -Leaf $r) -cne 'mod' -or
   (Split-Path -Leaf (Split-Path -Parent $role)) -cne 'role-qa' -or
   (Split-Path -Leaf $role) -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$'){
    throw 'Only an isolated role may receive the stock contract regression.'
}
$dir=Join-Path $r 'scripts'
$f=Join-Path $dir 'states\world_state.nut'
$leaf='coop_stock_location_contract_qa.nut'
$src=Join-Path $PSScriptRoot "src\scripts\$leaf"
$to=Join-Path $dir $leaf
foreach($p in @($role,$r,$dir,(Split-Path -Parent $f),$f,$src)){
    if((Get-Item -Force -LiteralPath $p).Attributes -band [IO.FileAttributes]::ReparsePoint){
        throw 'Redirected stock contract fixture sources or targets are not allowed.'
    }
}
if(Test-Path -LiteralPath $to){throw 'Stock contract fixture already staged.'}
$t=[IO.File]::ReadAllText($f).Replace([string][char]13,'')
function Replace-One([string]$Old,[string]$New) {
    $Old=$Old.Replace([string][char]13,'')
    $New=$New.Replace([string][char]13,'')
    if([regex]::Matches($script:t,[regex]::Escape($Old)).Count -ne 1){
        throw "Stage test_bbcoop_location_map_entry_qa.ps1 before this isolated fixture: $Old"
    }
    $script:t=$script:t.Replace($Old,$New)
}
$a=@'
		this.coopLocationPilotExerciseWorldEntry(rootCold);
'@
$b=@'
		this.coopLocationPilotExerciseWorldEntry(rootCold);
		if ("CoopStockRaidContractQA" in rootCold)
			rootCold.CoopStockRaidContractQA.tick(this,rootCold);
'@
Replace-One $a $b
$a=@'
		local p=_root.CoopPilotEntryFixture;
		if (at-p.At > 55.0) throw "LOCATION_ENTRY_QA_TIMEOUT";
'@
$b=@'
		local p=_root.CoopPilotEntryFixture;
		if (p.HasPressed) return;
		if (at-p.At > 55.0) throw "LOCATION_ENTRY_QA_TIMEOUT";
		if (!("CoopStockRaidContractQA" in _root))
		{
			// Always use the actual campaign per-company contract managers.
			// A fresh role must not have a prior host courier QA enabled.
			local trial=this.new("scripts/coop_stock_location_contract_qa"), raidTile=null;
			if (l.m.Role == "party_B")
			{
				local ticket=l.m.Ticket;
				if (ticket == null) return;
				raidTile=this.World.getTile(ticket.Plan.X,ticket.Plan.Y);
			}
			if (!trial.prepare(l.m.Role,raidTile)) throw "STOCK_BANDIT_QA_COULD_NOT_ACCEPT "+l.m.Role;
			_root.CoopStockRaidContractQA <- trial;
		}
		if (!_root.CoopStockRaidContractQA.driveAcceptance(this)) return;
'@
Replace-One $a $b
$a=@'
				foreach (e in this.World.EntityManager.getLocations())
				{
					if (model.kind(e) != "R" || model.scene(e,"R") == null) continue;
					if (e.getTroops().len() == 0) e.createDefenders();
'@
$b=@'
				local target=_root.CoopStockRaidContractQA.site();
				foreach (e in [target])
				{
					local kind=model.kind(e);
					// The stock contract already set the exact garrison.
					if ((kind != "R" && kind != "C") || model.scene(e,kind) == null ||
						e.getTroops().len() == 0) continue;
					if (__TROPHY_FIXTURE__)
					{
						// Focused isolated UI/checkpoint check: keep one actual stock defender.
						e.getTroops().resize(1);
						this.logInfo("COOP_TROPHY_QA_FOCUSED_GARRISON");
					}
'@
Replace-One $a ($b.Replace('__TROPHY_FIXTURE__',$(if($TrophyFixture){'true'}else{'false'})))
[IO.File]::Copy($src,$to,$false)
[IO.File]::WriteAllText($f,$t)
