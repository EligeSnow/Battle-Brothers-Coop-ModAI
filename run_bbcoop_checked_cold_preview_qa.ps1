[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$FixtureRoot,
    [Parameter(Mandatory)][string]$PreviousA,
    [Parameter(Mandatory)][string]$PreviousB,
    [Parameter(Mandatory)][DateTimeOffset]$Deadline,
    [switch]$SoloDisk,[switch]$StockWorldClick,[switch]$TownClick,[switch]$ContractClick,[switch]$MarketTwoWay,[switch]$NpcGuestEntry,
    [string]$PilotBridge,
    [ValidatePattern('^[0-9A-Fa-f]{64}$')][string]$PilotSha256
)
$ErrorActionPreference='Stop'
if([DateTimeOffset]::UtcNow.AddMinutes(5) -ge $Deadline){throw 'Deadline reserve'}
if((Get-PSDrive C).Free -lt 36GB){throw 'Disk reserve'}
if(@(Get-Process -Name 'BattleBrothers' -ErrorAction SilentlyContinue).Count -gt 0){throw 'A Battle Brothers process is running'}
if($SoloDisk -ne [bool]$PilotBridge -or $SoloDisk -ne [bool]$PilotSha256){
    throw 'The exact native pilot is required only for its solo save'
}
function Plain($file){
    for($i=$file;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
        if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'No redirected cold-check paths'}
    }
}
function Hash($f){(Get-FileHash -LiteralPath $f).Hash}
$root=Get-Item -LiteralPath (Resolve-Path -LiteralPath $FixtureRoot).ProviderPath;Plain $root
if(!$root.PSIsContainer -or $root.Parent.FullName -cne 'C:\Games' -or
   $root.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){throw 'Cold check needs an isolated fixture'}
$b=Get-Item -LiteralPath (Join-Path $root.FullName 'local\coop-campaign-1.5.0.15-build');Plain $b
$a=Get-Item -LiteralPath (Resolve-Path -LiteralPath $PreviousA).ProviderPath;Plain $a
$g=Get-Item -LiteralPath (Resolve-Path -LiteralPath $PreviousB).ProviderPath;Plain $g
foreach($spec in @(@($a,'A'),@($g,'B'))){
    $row=$spec[0]
    if(!$row.PSIsContainer -or $row.Parent.Name -cne 'role-qa' -or $row.Parent.Parent.FullName -cne $b.FullName -or
       $row.Name -cnotmatch ('^\d{8}-\d{6}-'+$spec[1]+'-[a-f0-9]{8}$')){throw 'Wrong paired save source role'}
}
$dev=Get-Item -LiteralPath (Join-Path (Split-Path -Parent $PSScriptRoot) 'coop-campaign-1.5.0.15-build');Plain $dev
$manifest=Get-Item -LiteralPath (Join-Path $dev.FullName 'native-playtest-ecaa14a1636c41a294a19c34fb79e15a\native\manifest.json');Plain $manifest
if((Hash $manifest.FullName) -cne 'BEBE19D9E77800DA5419E2C9B7743A5B2FBF3362BEA93013C673CA1D1882582E'){
    throw 'Wrong reviewed QA companion manifest'
}
$native=Get-Content -Raw -LiteralPath $manifest.FullName|ConvertFrom-Json
$probeName='bb-coop-peer-probe-qa.exe'
$probeRec=@($native.files|? file -ceq $probeName)
$bridgeRec=@($native.files|? file -ceq 'bb-coop-bridge.dll')
$src=Get-Item -LiteralPath (Join-Path $manifest.DirectoryName $probeName);Plain $src
$current=Get-Item -LiteralPath (Join-Path $b.FullName 'bb-coop-bridge.dll');Plain $current
$to=Join-Path $b.FullName $probeName
$back=Join-Path $b.FullName 'bb-coop-bridge.pilot-baseline'
if($probeRec.Count -ne 1 -or $bridgeRec.Count -ne 1 -or (Hash $src.FullName) -cne $probeRec[0].sha256 -or
   (Hash $current.FullName) -cne $bridgeRec[0].sha256 -or (Test-Path -LiteralPath $to) -or
   (Test-Path -LiteralPath $back)){throw 'Exact fresh cold-fixture files not available'}
if($SoloDisk){
    $pilot=Get-Item -LiteralPath (Resolve-Path -LiteralPath $PilotBridge).ProviderPath;Plain $pilot
    $sha=$PilotSha256.ToUpperInvariant()
    if($pilot.Name -cne 'bb-coop-bridge.dll' -or $pilot.Directory.Name -cne 'Release' -or
       $pilot.Directory.Parent.Parent.FullName -cne $dev.FullName -or
       $pilot.Directory.Parent.Name -cnotmatch '^solo-(?:witness|and-escape)-pilot-[a-f0-9]{32}$' -or (Hash $pilot.FullName) -cne $sha){
        throw 'Wrong native pilot for the exact solo saves'
    }
    foreach($old in $a,$g){
        $dll=Get-Item -LiteralPath (Join-Path $old.FullName 'bb-coop-bridge.dll');Plain $dll
        if((Hash $dll.FullName) -cne $sha){throw 'The native pilot differs from the warm campaign'}
    }
}
try {
    [IO.File]::Copy($src.FullName,$to,$false)
    if($SoloDisk){
        [IO.File]::Copy($current.FullName,$back,$false)
        if((Hash $back) -cne $bridgeRec[0].sha256){throw 'Cold pilot baseline did not copy exactly'}
        [IO.File]::Copy($pilot.FullName,$current.FullName,$true)
    }
    & (Join-Path $PSScriptRoot 'test_bbcoop_installed_preview_resume_qa.ps1') -FixtureRoot $root.FullName `
        -PreviousA $a.FullName -PreviousB $g.FullName -VerifyInstalledV9Candidate -QuietEconomy -VerifySoloDisk:$SoloDisk -VerifyStockWorldClick:$StockWorldClick -VerifyTownClick:$TownClick -VerifyContractClick:$ContractClick -VerifyMarketTwoWay:$MarketTwoWay -VerifyNpcGuestEntry:$NpcGuestEntry
}
finally{
    if($SoloDisk -and (Test-Path -LiteralPath $back -PathType Leaf)){
        $backup=Get-Item -LiteralPath $back;Plain $backup
        $now=Hash $current.FullName
        if((Hash $backup.FullName) -cne $bridgeRec[0].sha256 -or
            ($now -cne $sha -and $now -cne $bridgeRec[0].sha256)){throw 'Cold pilot files changed; do not overwrite'}
        if($now -ceq $sha){[IO.File]::Copy($backup.FullName,$current.FullName,$true)}
        if((Hash $current.FullName) -cne $bridgeRec[0].sha256){throw 'Baseline bridge not restored'}
        Remove-Item -LiteralPath $backup.FullName -Force
    }
    if(Test-Path -LiteralPath $to -PathType Leaf){
        $temp=Get-Item -LiteralPath $to;Plain $temp
        if((Hash $temp.FullName) -ceq $probeRec[0].sha256){Remove-Item -LiteralPath $temp.FullName -Force}
    }
}
