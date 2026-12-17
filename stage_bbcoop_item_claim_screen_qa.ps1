[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
# This only installs the screen subclass in an isolated generated role.
# It does not activate a board or modify any battle exit or victory hooks.
$ErrorActionPreference='Stop'
function Checked([string]$Path) {
    $file=Get-Item -LiteralPath $Path
    for($i=$file;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
        if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected shared-loot QA path.'}
    }
    $file
}
$r=Checked $Mod
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only an isolated generated GUI QA role can stage the shared-loot screen.'
}
$f=Checked (Join-Path $r.FullName 'scripts\states\tactical_state.nut')
if($f.PSIsContainer -or $f.Length -gt 1MB){throw 'Unexpected tactical state.'}
$s=[IO.File]::ReadAllText($f.FullName)
$a='this.m.TacticalCombatResultScreen <- this.new("scripts/ui/screens/tactical/tactical_combat_result_screen");'
$b='this.m.TacticalCombatResultScreen <- this.new("scripts/coop_item_claim_result_screen");'
if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1 -or $s.Contains($b)){throw 'Unexpected native results seam.'}
$copies=@()
foreach($name in @('coop_item_claim_screen.nut','coop_item_claim_result_screen.nut')){
    $src=Checked (Join-Path $PSScriptRoot ('src\scripts\'+$name))
    $dst=Join-Path $r.FullName ('scripts\'+$name)
    if($src.PSIsContainer -or $src.Length -gt 16KB -or (Test-Path -LiteralPath $dst)){throw 'Unexpected native shared-loot adapter path.'}
    $copies+=@{Src=$src.FullName;Dst=$dst}
}
foreach($copy in $copies){[IO.File]::Copy($copy.Src,$copy.Dst,$false)}
[IO.File]::WriteAllText($f.FullName,$s.Replace($a,$b))
'BB_LOOT_NATIVE_SCREEN_STAGE=PASS unbound_vanilla_fallback'
