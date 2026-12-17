[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod,[switch]$RuntimePreview)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath $Mod).ProviderPath
if ((Split-Path -Leaf $root) -cne 'mod' -or
    (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $root))) -cne 'role-qa') {
    throw 'Only a disposable role-qa mod may receive the mixed enemy fixture.'
}
if(!$RuntimePreview){
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'coop_hostile_troop_manifest.nut') -Destination (Join-Path $root 'scripts\coop_hostile_troop_manifest.nut')
}
elseif(!(Test-Path -LiteralPath (Join-Path $root 'scripts\coop_hostile_troop_manifest.nut') -PathType Leaf)){
    throw 'The reviewed mixed-preview manifest is missing.'
}
$wf=Join-Path $root 'scripts\states\world_state.nut'
$tf=Join-Path $root 'scripts\states\tactical_state.nut'
$cf=Join-Path $root 'scripts\scenarios\tactical\coop_campaign_battle_qa.nut'
$w=[IO.File]::ReadAllText($wf).Replace("`r`n","`n")
$t=[IO.File]::ReadAllText($tf).Replace("`r`n","`n")
$c=[IO.File]::ReadAllText($cf).Replace("`r`n","`n")
function Replace-One([string]$Text,[string]$Old,[string]$New) {
    if([regex]::Matches($Text,[regex]::Escape($Old)).Count -ne 1){throw 'Mixed enemy fixture seam missing'}
    $Text.Replace($Old,$New)
}

$w=Replace-One $w 'Troops=[{ Type=this.Const.World.Spawn.Troops.BanditThug, Num=1 }]' 'Troops=[{ Type=this.Const.World.Spawn.Troops.BanditThug, Num=2 },{ Type=this.Const.World.Spawn.Troops.BanditRaider, Num=1 }]'
$w=Replace-One $w 'roster == null || roster.len() != 1 ||' 'roster == null || roster.len() != 3 ||'
$a='				source.HostID = "" + npc.getID();'
$b=@'
				source.HostID = "" + npc.getID();
				local manifest=this.new("scripts/coop_hostile_troop_manifest");
				local catalog=manifest.localCatalog(this.Const.World.Spawn.Troops);
				local rendered=manifest.capture(npc,catalog);
				if (rendered == null)
				{
					this.logInfo("COOP_MIXED_ENEMY_QA_CATALOG size="+catalog.ByToken.len()+" party="+npc.isParty()+
						" allied="+npc.isAlliedWithPlayer());
					foreach(row in npc.getTroops())
					{
						local key=manifest.descriptor(row);
						this.logInfo("COOP_MIXED_ENEMY_QA_NATIVE id="+row.ID+" variant="+row.Variant+
							" row="+row.Row+" script="+row.Script+" descriptor="+key+
							" match="+(key != null && (key+"|"+row.Script) in catalog.ByNative ? catalog.ByNative[key+"|"+row.Script] : "absent"));
					}
					throw "MIXED_ENEMY_QA_CAPTURE";
				}
				source.Troops <- manifest.decode(rendered,source.HostID,catalog);
				source.TroopWire <- rendered.slice(rendered.find(";troops=")+1);
'@
$w=Replace-One $w $a $b
$w=Replace-One $w 'contract.key(source.LootTotal) + ";terrain=" + source.Terrain;' 'contract.key(source.LootTotal) + ";terrain=" + source.Terrain + ";" + source.TroopWire;'
$w=Replace-One $w 'if (wire.len() > 200 || fields.len() != 11 || wire.find(offer + ";id=") != 0 ||' 'if (wire.len() > 512 || fields.len() != 12 || wire.find(offer + ";id=") != 0 ||'
$a='				if (number == null || number <= 0) throw "world-party-host-id";'
$b=@'
				if (number == null || number <= 0) throw "world-party-host-id";
				local manifest=this.new("scripts/coop_hostile_troop_manifest");
				local catalog=manifest.localCatalog(this.Const.World.Spawn.Troops);
				local rendered="HT1;opponent="+id+";"+fields[11];
				source.Troops <- manifest.decode(rendered,id,catalog);
				if (source.Troops == null || source.Troops.len() != 3 ||
					manifest.decode(rendered,"1",catalog) != null ||
					manifest.decode(rendered+"|9999,0,0",id,catalog) != null ||
					manifest.decode(rendered+"|scripts/entity/tactical/player",id,catalog) != null)
					throw "MIXED_ENEMY_QA_GUEST_ROSTER";
'@
$w=Replace-One $w $a $b
$w=Replace-One $w 'EnemyScript="scripts/entity/tactical/enemies/bandit_thug" });' 'EnemyScript="scripts/entity/tactical/enemies/bandit_thug", Troops=src.Troops });'
$a='        this.m.QAEnemy = enemy;'
$b=@'
        if (!("Troops" in plan) || plan.Troops == null || plan.Troops.len() != 3)
            throw "MIXED_ENEMY_QA_TACTICAL_PLAN";
        this.m.QAEnemy = enemy;
        this.m.EnemyWitness <- [];
        local first=true, idx=0;
        foreach (row in plan.Troops)
        {
            if (first && row.Script == plan.EnemyScript)
            {
                first=false;
                this.m.EnemyWitness.push({ Actor=enemy, Declared=row });
                continue;
            }
            local x=18+idx, y=16+idx;
            this.Tactical.getTileSquare(x,y).removeObject();
            local unit=this.Tactical.spawnEntity(row.Script,x,y-x/2);
            if (unit == null || !unit.isAlive() || !unit.isPlacedOnMap()) throw "MIXED_ENEMY_QA_TACTICAL_SPAWN";
            unit.setFaction(this.Const.Faction.Bandits);
            unit.getBaseProperties().Initiative=20;
            this.m.EnemyWitness.push({Actor=unit,Declared=row});
            ++idx;
        }
        if (first || this.m.EnemyWitness.len() != 3) throw "MIXED_ENEMY_QA_TACTICAL_COUNT";
'@
if($RuntimePreview -and (Test-Path -LiteralPath (Join-Path $root 'scripts\coop_departure_spawn_map.nut'))){
    $b=$b.Replace('this.Tactical.spawnEntity(row.Script,x,y-x/2)', 'this.Tactical.spawnEntity(this.new("scripts/coop_departure_spawn_map").resolve(row.Script),x,y-x/2)')
}
$c=Replace-One $c $a $b
$a='				state.Noted=true;'
$b=@'
				local witness=this.m.Scenario.m.EnemyWitness;
				local digest="MIX1;opponent="+state.Opponent;
				local tiles={}, types={};
				foreach (row in witness)
				{
					local a=row.Actor, declared=row.Declared;
					if (a.getType() != declared.Type || !a.isAlive() || !a.isPlacedOnMap() ||
						a.getFaction() != this.Const.Faction.Bandits) throw "MIXED_ENEMY_QA_ACTUAL_TYPE";
					local square=a.getTile().SquareCoords;
					local key=square.X+","+square.Y;
					if (key in tiles) throw "MIXED_ENEMY_QA_COLLISION";
					tiles[key] <- true;
					if (!(declared.Type in types)) types[declared.Type] <- true;
					digest+=";"+declared.Type+","+declared.Variant+","+declared.Row+","+key+","+a.getHitpoints();
				}
				if (types.len() != 2 || tiles.len() != 3) throw "MIXED_ENEMY_QA_MISSING_VARIETY";
				this.logInfo("COOP_MIXED_ENEMY_QA_READY role="+state.Role+" "+digest);
				state.Noted=true;
'@
$t=Replace-One $t $a $b
if($RuntimePreview){
    # Frontline prepared encounter: preserve the world composition and match
    # the actual native actors, but keep the preview fight short enough to test.
    $c=Replace-One $c 'local x=18+idx, y=16+idx;' 'local x=12+idx, y=17;'
    $c=Replace-One $c '        this.m.QAEnemy = enemy;' @'
        // The prepared preview tests native Bash and locomotion, not the
        // engine's timing-sensitive choice between multiple weapon skills.
        enemy.getSkills().removeByID("actives.knock_out");
        if (enemy.getSkills().getSkillByID("actives.bash") == null ||
            enemy.getSkills().getSkillByID("actives.knock_out") != null) throw "MIXED_ENEMY_QA_PREVIEW_PRIMARY_SKILLS";
        this.m.QAEnemy = enemy;
'@
    $c=Replace-One $c 'unit.getBaseProperties().Initiative=20;' @'
unit.getItems().clear();
            unit.getItems().equip(this.new("scripts/items/weapons/wooden_stick"));
            unit.getBaseProperties().Initiative=150-idx;
            unit.getBaseProperties().ActionPoints=4;
            unit.getSkills().update();
            unit.getSkills().removeByID("actives.knock_out");
            if (unit.getSkills().getSkillByID("actives.bash") == null ||
                unit.getSkills().getSkillByID("actives.knock_out") != null)
                throw "MIXED_ENEMY_QA_PREVIEW_SKILLS";
            unit.setActionPoints(4);
            unit.setHitpoints(24);
'@
}
[IO.File]::WriteAllText($wf,$w)
[IO.File]::WriteAllText($tf,$t)
[IO.File]::WriteAllText($cf,$c)
