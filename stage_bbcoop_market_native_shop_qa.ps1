[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod,[Parameter(Mandatory=$true)][string]$StockTownSource)
$ErrorActionPreference='Stop'
function Checked([string]$Path) {
    $file=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Path).ProviderPath
    for($i=$file;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
        if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected market QA path.'}
    }
    $file
}
$r=Checked $Mod
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only an isolated generated BB role can stage the native market observer.'
}
$src=Checked $StockTownSource
if($src.PSIsContainer -or $src.Name -cne 'world_town_screen.nut' -or $src.Length -gt 100KB){
    throw 'Supply the local stock town source from the pinned game reference, not a packaged copy.'
}
$dst=Join-Path $r.FullName 'scripts\ui\screens\world\world_town_screen.nut'
$leaf=Join-Path $r.FullName 'scripts\coop_market_native_shop.nut'
foreach($p in @($dst,$leaf)){if(Test-Path -LiteralPath $p){throw 'Existing QA file; staging will not overwrite it.'}}
$stock=[IO.File]::ReadAllText($src.FullName)
$a='this.m.ShopDialogModule = this.new("scripts/ui/screens/world/modules/world_town_screen/town_shop_dialog_module");'
$b='this.m.ShopDialogModule = this.new("scripts/coop_market_native_shop");'
if([regex]::Matches($stock,[regex]::Escape($a)).Count -ne 1 -or $stock.Contains($b)){
    throw 'Unexpected pinned stock native shop constructor.'
}
$dir=Split-Path -Parent $dst
if(!(Test-Path -LiteralPath $dir)){New-Item -ItemType Directory -Path $dir -Force|Out-Null}
if((Checked $dir).FullName -cne $dir){throw 'Market staging folder mismatch.'}
$module=Checked (Join-Path $PSScriptRoot 'src\scripts\coop_market_native_shop.nut')
[IO.File]::WriteAllText($dst,$stock.Replace($a,$b))
[IO.File]::Copy($module.FullName,$leaf,$false)
'BB_MARKET_NATIVE_SHOP_STAGE=PASS exact_constructor_only'
