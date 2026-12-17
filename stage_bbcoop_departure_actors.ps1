[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if (!$r.PSIsContainer -or $r.Name -cne 'mod' -or $r.Parent.Parent.Name -cne 'role-qa' -or
    $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$') {
    throw 'Only an isolated co-op role can receive tactical departure subclasses.'
}
function Assert-PlainPath($item) {
    for($i=$item;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}) {
        if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected departure script path.'}
    }
}
Assert-PlainPath $r
$source=Get-Item -LiteralPath (Join-Path $PSScriptRoot 'src\scripts\coop_scoped_departure_thug.nut')
Assert-PlainPath $source
$author=[IO.File]::ReadAllText($source.FullName)
if (!$author.Contains('this.inherit("scripts/entity/tactical/enemies/bandit_thug"') -or
    !$author.Contains('this.bandit_thug.onAttackOfOpportunity(')){throw 'Invalid authored departure subclass template.'}
$all=@{
    enemies=@('bandit_thug','bandit_poacher','bandit_raider','bandit_raider_low','bandit_raider_wolf','bandit_marksman','bandit_marksman_low','bandit_leader')
    humans=@('nomad_cutthroat','nomad_archer','nomad_slinger','nomad_outlaw','nomad_leader','desert_devil','executioner','desert_stalker')
}
$scriptRoot=Join-Path $r.FullName 'scripts'
$output=@('// Authored local aliases; identities on the wire remain the stock scripts.','this.coop_departure_spawn_map <- {','    Aliases={')
foreach($group in ($all.Keys | Sort-Object -CaseSensitive)){
    $dirPath=$scriptRoot
    foreach($part in @('entity','tactical',$group)){
        $dirPath=Join-Path $dirPath $part
        if(!(Test-Path -LiteralPath $dirPath)){ $null=New-Item -Path $dirPath -ItemType Directory }
        $d=Get-Item -LiteralPath $dirPath
        Assert-PlainPath $d
        if(!$d.PSIsContainer){throw 'Unexpected actor folder.'}
    }
    foreach($name in $all[$group]){
        $class='coop_departure_'+$name
        $stock='scripts/entity/tactical/'+$group+'/'+$name
        $alias='scripts/entity/tactical/'+$group+'/'+$class
        $dest=Join-Path $dirPath ($class+'.nut')
        if(Test-Path -LiteralPath $dest){Assert-PlainPath (Get-Item -LiteralPath $dest)}
        $body=$author.Replace('coop_scoped_departure_thug',$class).Replace('scripts/entity/tactical/enemies/bandit_thug',$stock).Replace('this.bandit_thug.','this.'+$name+'.')
        [IO.File]::WriteAllText($dest,$body,[Text.UTF8Encoding]::new($false))
        $output+=('        ["'+$stock+'"]="'+$alias+'",')
    }
}
$output+=@('    },','    function resolve(script) { return script in this.Aliases ? this.Aliases[script] : script; }','};')
$map=Join-Path $scriptRoot 'coop_departure_spawn_map.nut'
if(Test-Path -LiteralPath $map){Assert-PlainPath (Get-Item -LiteralPath $map)}
[IO.File]::WriteAllLines($map,$output,[Text.UTF8Encoding]::new($false))
