[CmdletBinding()]
param([switch]$ReviewedScenario,[switch]$ManualDemo)

$ErrorActionPreference='Stop'
$root='C:\Games\Battle Brothers - COOP TEST'
$b=Join-Path $root 'local\coop-campaign-1.5.0.15-build'
$exe=Join-Path $root 'win32\BattleBrothers.exe'
$data=Join-Path $root 'data\data_001.dat'
$mod=Join-Path $b $(if($ReviewedScenario){'campaign-variable-roster-mod'}else{'campaign-peer-watch-mod'})
$bridge=Join-Path $b 'bb-coop-bridge.dll'
$exePin='9BE89DBE2D4F893A8E2A82FF9B96B9F6A40377A3C3FAD3AE9021746EAD8BBC53'
$dataPin='1195D363D7A2268C8EB719FEE8CF0976975FEA4054ED8BFFB81B98D3D4B5AE7E'
$exeHash=(Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash
$dataHash=(Get-FileHash -LiteralPath $data -Algorithm SHA256).Hash
if ($exeHash -cne $exePin -or $dataHash -cne $dataPin) {
    throw 'The test executable or original data archive does not match the reviewed GOG build.'
}
$rows=[System.Collections.Generic.List[string]]::new()
$rows.Add('game.exe:'+ $exeHash)
$rows.Add('game.data001:'+ $dataHash)
$rows.Add('co-op.bridge:'+ (Get-FileHash -LiteralPath $bridge -Algorithm SHA256).Hash)
if ($ManualDemo -and !$ReviewedScenario) {throw 'Manual demo needs the reviewed offer scenario.'}
if ($ReviewedScenario) {
    $rows.Add('scenario.control:' + $(if($ManualDemo){'manual'}else{'automatic'}))
    foreach ($name in @('update_campaign_encounter_cancel_overlay_qa.ps1',
                        'update_campaign_safe_startup_peer_overlay_qa.ps1',
                        'update_campaign_settlement_preflight_overlay_qa.ps1')) {
        $scriptPath=Join-Path $PSScriptRoot $name
        if ((Get-Item -LiteralPath $scriptPath).Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw 'The verified scenario updates may not refer outside the project.'
        }
        $rows.Add($name+':'+(Get-FileHash -LiteralPath $scriptPath -Algorithm SHA256).Hash)
    }
}
$prefix=$mod+'\'
$files=@(Get-ChildItem -LiteralPath $mod -Recurse -Force)
if ($files.Count -eq 0) { throw 'The isolated encounter overlay is empty.' }
foreach ($f in $files) {
    if ($f.Attributes -band [IO.FileAttributes]::ReparsePoint -or
        !$f.FullName.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase)) {
        throw 'The co-op release tree cannot include links or paths outside its own folder.'
    }
    if ($f.PSIsContainer) { continue }
    $name=$f.FullName.Substring($prefix.Length).Replace('\','/')
    $hash=(Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256).Hash
    $rows.Add($name+':'+$hash)
}
$rows.Sort([StringComparer]::Ordinal)
$combined=[Text.Encoding]::UTF8.GetBytes([string]::Join([char]10,$rows))
$bundle=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($combined))
"BB_COMPAT_FINGERPRINT=$bundle"
