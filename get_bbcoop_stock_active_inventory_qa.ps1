[CmdletBinding()]
param([Parameter(Mandatory)][string]$StockRoot,[switch]$Summary)
$ErrorActionPreference='Stop'
$root=Get-Item -LiteralPath (Resolve-Path -LiteralPath $StockRoot).ProviderPath
if(!$root.PSIsContainer -or $root.Name -cne 'vanilla-1.5.0.15' -or
   $root.Parent.Name -cne 'local' -or $root.Parent.Parent.Name -cne 'Battle Brothers - COOP TEST'){
    throw 'Use the extracted stock reference in the isolated Battle Brothers QA workspace.'
}
function Assert-Plain($p){
    for($i=$p;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
        if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected stock reference'}
    }
}
Assert-Plain $root
$specs=@(
    @{Family='Weapon';Sub='scripts\items\weapons';Pattern='scripts/skills/actives/'},
    @{Family='Shield';Sub='scripts\items\shields';Pattern='scripts/skills/actives/'},
    @{Family='Accessory';Sub='scripts\items\accessory';Pattern='scripts/skills/actives/'},
    @{Family='Consumable';Sub='scripts\items\tools';Pattern='scripts/skills/actives/'},
    @{Family='Perk';Sub='scripts\skills\perks';Pattern='scripts/skills/actives/'}
)
# These labels describe selected evidence, not universal support of a skill ID.
$known=@{
    'thrust'='Existing tactical baseline; review exact item/owner paths'
    'spearwall'='Two silent local clients: activation and agreed result'
    'shieldwall'='Two silent local clients: activation and agreed result'
    'knock_back'='Two silent local clients: target moved and costs matched'
    'recover_skill'='Two silent local clients: fatigue and AP matched'
    'split_shield'='Two silent local clients: shield damage and costs matched'
    'shoot_bolt'='Two silent local clients: shoot/reload hotbar and result'
    'reload_bolt'='Two silent local clients: reload hotbar and result'
    'riposte'='Two local clients: activation for both owners; counter hit unproved'
    'indomitable'='Two local clients: activation for both owners; mitigation unproved'
    'bandage_ally_skill'='Two local clients: specified slot debit and self treatment; ally case unproved'
    'quick_shot'='Opt-in local pilot: one host shot; guest ability unproved'
    'aimed_shot'='Opt-in two-client host miss: final arrow spent and same save'
    'throw_net'='Opt-in two-client host throw: matching root and host-only debit'
}
foreach($family in (Get-ChildItem -LiteralPath (Join-Path $root.FullName 'scripts\items') -Directory)){
    Assert-Plain $family
    if($family.Name -notin @('weapons','shields','accessory','tools')){
        $specs+=@{Family='Item:'+($family.Name);Sub='scripts\items\'+($family.Name);Pattern='scripts/skills/actives/'}
    }
}
$seen=@{}
foreach($row in $specs){
    $folder=Get-Item -LiteralPath (Join-Path $root.FullName $row.Sub)
    Assert-Plain $folder
    foreach($f in (Get-ChildItem -LiteralPath $folder.FullName -File -Filter '*.nut' -Recurse)){
        Assert-Plain $f
        $source=[IO.File]::ReadAllText($f.FullName)
        foreach($m in [regex]::Matches($source,'"'+[regex]::Escape($row.Pattern)+'([a-z0-9_]+)"')){
            $name=$m.Groups[1].Value
            if(-not $seen.ContainsKey($name)){
                $skill=Get-Item -LiteralPath (Join-Path $root.FullName ("scripts\skills\actives\$name.nut")) -ErrorAction Stop
                Assert-Plain $skill
                $id=[regex]::Match([IO.File]::ReadAllText($skill.FullName),'(?m)\bthis\.m\.ID\s*=\s*"([a-zA-Z0-9_.]+)"')
                $seen[$name]=[ordered]@{Script=$name;Id=if($id.Success){$id.Groups[1].Value}else{''};Origins=@{};Evidence=if($known.ContainsKey($name)){$known[$name]}else{'No exact two-client evidence recorded in this inventory'}}
            }
            $seen[$name].Origins[$row.Family]=$true
        }
    }
}
$result=@(foreach($key in ($seen.Keys|Sort-Object)){
    $row=$seen[$key]
    [pscustomobject]@{Script=$row.Script;Id=$row.Id;Origins=($row.Origins.Keys|Sort-Object) -join ', ';Evidence=$row.Evidence}
})
if($Summary){
    'BB_COOP_STOCK_ACTIVE_REFERENCES='+$result.Count
    'RecordedSelectedEvidence='+@($result | Where-Object {$_.Evidence -notlike 'No exact*'}).Count
    foreach($resultRow in $result|Where-Object {$_.Evidence -notlike 'No exact*'}){ '{0} | {1} | {2}' -f $resultRow.Script,$resultRow.Id,$resultRow.Evidence }
} else { $result }

