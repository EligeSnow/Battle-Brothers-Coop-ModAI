[CmdletBinding()]
param([ValidateRange(1,12)][int]$FightersPerRole=8,[switch]$Summary)
$ErrorActionPreference='Stop'
$stock=Get-Item -LiteralPath (Join-Path (Split-Path -Parent $PSScriptRoot) 'vanilla-1.5.0.15')
function Plain($p){for($v=$p;$v;$v=if($v -is [IO.FileInfo]){$v.Directory}else{$v.Parent}){if($v.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected stock path'}}}
Plain $stock
$inventory=@(& (Join-Path $PSScriptRoot 'get_bbcoop_stock_active_inventory_qa.ps1') -StockRoot $stock.FullName)
$act=@{}
$remaining=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
foreach($a in $inventory){$act[$a.Script]=$a.Id;if(!$a.Id -or !$remaining.Add($a.Id)){throw 'Nonunique stock ability identity'}}
$spec=@(@{Dir='items';Family='Equipment'},@{Dir='skills\perks';Family='Perk'})
$sources=[Collections.Generic.List[object]]::new()
foreach($group in $spec){
    $search=Get-Item -LiteralPath (Join-Path $stock.FullName ('scripts\'+$group.Dir))
    foreach($f in (Get-ChildItem -LiteralPath $search.FullName -Recurse -File -Filter '*.nut')){
        Plain $f
        $rel=$f.FullName.Substring((Join-Path $stock.FullName 'scripts\').Length).Replace('\','/')
        $txt=[IO.File]::ReadAllText($f.FullName)
        $ids=@([regex]::Matches($txt,'"scripts/skills/actives/([a-z0-9_]+)"') | ForEach-Object {$act[$_.Groups[1].Value]} | Where-Object {$_} | Sort-Object -Unique)
        if(!$ids.Count){continue}
        $family=if($group.Family -eq 'Perk'){'Perk'}elseif($rel -match '^items/weapons/'){'Weapon'}elseif($rel -match '^items/shields/'){'Shield'}elseif($rel -match '^items/tools/'){'Tool'}else{'Accessory'}
        # Same button set: prefer ordinary player equipment, but keep a
        # special native source if it is the only one with that active.
        $specific=if($rel -match '/named/|/legendary/|/greenskins/|/undead/|/obsolete/|/ancient/|/barbarians/'){3}
                  elseif($rel -match 'reinforced_|/oriental/'){1}else{0}
        $sources.Add([pscustomobject]@{Source='scripts/'+$rel;Family=$family;Skills=$ids;Specificity=$specific})
    }
}
$chosen=[Collections.Generic.List[object]]::new()
# Cover each ID once per role. Prefer the largest stock loadout before
# consuming a new staging slot; top-level weapons win equally wide ties.
while($remaining.Count){
    $best=@(foreach($s in $sources){
        $new=@($s.Skills | Where-Object {$remaining.Contains($_)})
        if($new.Length){[pscustomobject]@{Source=$s.Source;Family=$s.Family;Skills=$new;Uncovered=$new.Length;Specificity=$s.Specificity}}
    }) | Sort-Object @{Expression='Uncovered';Descending=$true},Specificity,Source | Select-Object -First 1
    if(!$best){throw ('No candidate for '+(@($remaining)|Sort-Object|Out-String))}
    $chosen.Add($best)
    foreach($id in $best.Skills){[void]$remaining.Remove($id)}
}
$roles='party_A','party_B'
$rows=@(foreach($role in $roles){
    for($i=0;$i -lt $chosen.Count;$i++){
        $card=$chosen[$i]; $phase=1+[math]::Floor($i/$FightersPerRole);$slot=1+$i%$FightersPerRole
        foreach($id in $card.Skills){
            [pscustomobject]@{Role=$role;Phase=[int]$phase;ActorSlot=$slot;Skill=$id;
                Family=$card.Family;StockSource=$card.Source;
                NeedsWitness='owner input; acknowledged remote receipt; native AP/fatigue; result; target/slot delta'}
        }
    }
})
foreach($role in $roles){$part=@($rows|Where-Object Role -eq $role);if($part.Count -ne 83 -or @($part.Skill|Sort-Object -Unique).Count -ne 83){throw "Incomplete coverage for $role"}}
if($Summary){
    "BB_COOP_ONE_BATTLE_BUTTON_PLAN=PASS actorsPerRole=$FightersPerRole activePerRole=83 dualRoleCases=$($rows.Count) equipmentOrPerkCardsPerRole=$($chosen.Count) phases=$([math]::Ceiling($chosen.Count/$FightersPerRole))"
    $rows|Group-Object Family|Sort-Object Name|ForEach-Object{"BB_BUTTON_PLAN_FAMILY $($_.Name) actionsBoth=$($_.Count)"}
}else{$rows}