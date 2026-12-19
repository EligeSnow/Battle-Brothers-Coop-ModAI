[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod)
$ErrorActionPreference='Stop'
function Once($t,$a,$b){if([regex]::Matches($t,[regex]::Escape($a)).Count -ne 1){throw "Missing exact combat exclusion seam: $a"};$t.Replace($a,$b)}
function Plain($p){for($n=$p;$n;$n=if($n -is [IO.FileInfo]){$n.Directory}else{$n.Parent}){
    if($n.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected combat exclusion path'}
}}
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
Plain $r
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only an isolated regression profile may stage the map combat rule'
}
$state=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\world_state.nut')
$rel='scripts\entity\world\combat_manager.nut'
$stock=Get-Item -LiteralPath (Join-Path (Split-Path -Parent $PSScriptRoot) "vanilla-1.5.0.15\$rel")
Plain $stock;Plain $state
if((Get-FileHash -LiteralPath $stock.FullName).Hash -cne 'D0AD089179A48FE5A1A76273F070B4C89A75AE28C042525B819E5A0575535861'){
    throw 'Unexpected stock world combat manager'
}
$j=[IO.File]::ReadAllText($stock.FullName).Replace([string][char]13,'')
$w=[IO.File]::ReadAllText($state.FullName).Replace([string][char]13,'')
$j=Once $j '		if (!p1.isAttackable() || !p2.isAttackable())' @'
		local rt=this.getroottable();
		if("CoopReservedWorldCombat" in rt && (rt.CoopReservedWorldCombat(p1) || rt.CoopReservedWorldCombat(p2)))
			return;
		if (!p1.isAttackable() || !p2.isAttackable())
'@
$j=Once $j '		local troops = _party.getTroops();' @'
		local rt=this.getroottable();
		if("CoopReservedWorldCombat" in rt && (rt.CoopReservedWorldCombat(_party) ||
			this.coopHasReservedParty(_combat,rt))) return;
		local troops = _party.getTroops();
'@
$j=Once $j '	function tickCombat( _combat )' @'
	function coopHasReservedParty(_combat,rt)
	{
		foreach(side in _combat.Factions)
			foreach(unit in side)
				if(unit!=null && rt.CoopReservedWorldCombat(unit)) return true;
		return false;
	}

	function tickCombat( _combat )
'@
$j=Once $j '		local attackOccured = false;' @'
		local rt=this.getroottable();
		if("CoopReservedWorldCombat" in rt && this.coopHasReservedParty(_combat,rt)) return;
		local attackOccured = false;
'@
$w=Once $w '		this.coopUpdateMapClockAndCompany(rootCold);' @'
		this.coopUpdateMapClockAndCompany(rootCold);
		if(!("CoopReservedWorldCombat" in rootCold) && this.coopLivePreviewWorld(rootCold) &&
			rootCold.coopNativePeerLink()=="LIVE")
		{
			local gate=this.new("scripts/coop_world_combat_exclusion"), world=this.World;
			rootCold.CoopReservedWorldCombat<-function(unit){return gate.blocksEntity(rootCold,world,unit);};
		}
'@
$w=Once $w '				if (this.m.AutoAttack.isAlliedWithPlayer() && this.World.Contracts.getActiveContract() == null)' @'
				local rt=this.getroottable();
				if("CoopReservedWorldCombat" in rt && rt.CoopReservedWorldCombat(this.m.AutoAttack))
				{
					this.m.AutoAttack=null;
					this.m.Player.setPath(null);
					this.m.Player.setDestination(null);
					return;
				}
				if (this.m.AutoAttack.isAlliedWithPlayer() && this.World.Contracts.getActiveContract() == null)
'@
$w=Once $w '							if (!isEscorting && entity.isAttackable() && entity.getVisibilityMult() != 0 && !entity.isHiddenToPlayer() && (!entity.isAlliedWith(this.m.Player) || forceAttack))' @'
							local rt=this.getroottable();
							if("CoopReservedWorldCombat" in rt && rt.CoopReservedWorldCombat(entity)) continue;
							if (!isEscorting && entity.isAttackable() && entity.getVisibilityMult() != 0 && !entity.isHiddenToPlayer() && (!entity.isAlliedWith(this.m.Player) || forceAttack))
'@
# A player can also implicitly pull nearby parties into a different stock
# engagement. Filter both radii before the stock scan or any stock mutation.
$w=Once $w @"
	function getLocalCombatProperties( _pos, _ignoreNoEnemies = false )
	{
		local raw_parties = this.World.getAllEntitiesAtPos(_pos, this.Const.World.CombatSettings.CombatPlayerDistance);
"@ @"
	function coopFilterUnreservedWorldParties(_parties)
	{
		local rt=this.getroottable();
		if(!("CoopReservedWorldCombat" in rt)) return _parties;
		local available=[];
		foreach(p in _parties)
			if(p==null || !rt.CoopReservedWorldCombat(p)) available.push(p);
		return available;
	}

	function getLocalCombatProperties( _pos, _ignoreNoEnemies = false )
	{
		local raw_parties = this.coopFilterUnreservedWorldParties(this.World.getAllEntitiesAtPos(_pos, this.Const.World.CombatSettings.CombatPlayerDistance));
"@
$w=Once $w 'raw_parties = this.World.getAllEntitiesAtPos(_pos, this.Const.World.CombatSettings.CombatPlayerDistance * 2.0);' 'raw_parties = this.coopFilterUnreservedWorldParties(this.World.getAllEntitiesAtPos(_pos, this.Const.World.CombatSettings.CombatPlayerDistance * 2.0));'
$dst=Join-Path $r.FullName $rel
if(Test-Path -LiteralPath $dst){throw 'Unexpected stock combat override already staged'}
$parent=[IO.Directory]::CreateDirectory((Split-Path -Parent $dst))
Plain $parent
$modFile=Get-Item -LiteralPath (Join-Path $PSScriptRoot 'src\scripts\coop_world_combat_exclusion.nut')
Plain $modFile
[IO.File]::Copy($modFile.FullName,(Join-Path $r.FullName 'scripts\coop_world_combat_exclusion.nut'),$false)
[IO.File]::WriteAllText($dst,$j)
[IO.File]::WriteAllText($state.FullName,$w)
'BB_COOP_NPC_BATTLE_EXCLUSION_STAGED'
