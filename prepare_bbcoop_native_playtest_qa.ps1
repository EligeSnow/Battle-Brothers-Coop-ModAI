[CmdletBinding()]
param([switch]$LiveV9,[switch]$ReleaseHelpers,[switch]$GuestStockAbilityQA,[switch]$GuestFootworkQA,[string]$ReuseStage)
$ErrorActionPreference='Stop'
if($GuestFootworkQA -and (!$GuestStockAbilityQA -or !$LiveV9 -or $ReleaseHelpers)){throw 'Guest Footwork only belongs in an isolated stock-ability test'}
if($GuestStockAbilityQA -and (!$LiveV9 -or $ReleaseHelpers)){throw 'The expanded guest stock bridge requires the live application facade and isolated QA helpers, never Release helpers.'}
if (!$IsWindows -or $PSVersionTable.PSVersion.Major -lt 7) {throw 'Use PowerShell 7 on Windows.'}
$compiler=Get-Command cmake -CommandType Application
$ctest=Get-Command ctest -CommandType Application
$source=(Resolve-Path -LiteralPath $PSScriptRoot).ProviderPath
$work=Join-Path (Split-Path -Parent $source) ((Split-Path -Leaf $source)+'-build')
if (!(Test-Path -LiteralPath $work)){New-Item -Path $work -ItemType Directory | Out-Null}
if ((Get-Item -LiteralPath $work).Attributes -band [IO.FileAttributes]::ReparsePoint) {throw 'Redirected build directory.'}
$stage=Join-Path $work ('native-playtest-'+[Guid]::NewGuid().ToString('N'))
if($ReuseStage){
    if(!$GuestStockAbilityQA -or !$LiveV9 -or $ReleaseHelpers){throw 'Only an unsealed disposable GuestStock QA build can be reused'}
    $item=Get-Item -LiteralPath (Resolve-Path -LiteralPath $ReuseStage).ProviderPath
    if(!$item.PSIsContainer -or $item.Name -cnotmatch '^native-playtest-[a-f0-9]{32}$' -or
       ![string]::Equals($item.Parent.FullName,$work,[StringComparison]::OrdinalIgnoreCase) -or
       ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){
        throw 'Wrong isolated native retry folder'
    }
    foreach($part in 'compile','native'){
        $piece=Get-Item -LiteralPath (Join-Path $item.FullName $part)
        if(!$piece.PSIsContainer -or ($piece.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Invalid native retry contents'}
    }
    if(Test-Path -LiteralPath (Join-Path $item.FullName 'native\manifest.json')){throw 'Do not overwrite a sealed native QA recipe'}
    $stage=$item.FullName
}
$build=Join-Path $stage 'compile'
$out=Join-Path $stage 'native'
$null=New-Item -Path $out -ItemType Directory -Force
$runtime=@('bb-coop-bridge.dll','bb-coop-launcher.exe','bb-coop-desktop-check.exe',
    'bb-coop-bootstrap-wire-qa.exe','bb-coop-peer-probe-qa.exe','bb-coop-pair-archive-qa.exe')
if($ReleaseHelpers){
    if(!$LiveV9){throw 'Release helpers are scoped to the live v9 build.'}
    $runtime=@('bb-coop-bridge.dll','bb-coop-launcher.exe','bb-coop-desktop-check.exe',
        'bb-coop-campaign-transfer.exe','bb-coop-lan-route.exe')
}
$tests=@('bb-coop-protocol-test','bb-coop-transport-test','bb-coop-host-test','bb-coop-network-test','bb-coop-recovery-test','bb-coop-battle-assignments-test','bb-coop-arena-lineup-test')
$targets=@($runtime | ForEach-Object {[IO.Path]::GetFileNameWithoutExtension($_)})+$tests
$mode=if($LiveV9){'ON'}else{'OFF'}
$guestStockMode=if($GuestStockAbilityQA){'ON'}else{'OFF'}
$guestFootworkMode=if($GuestFootworkQA){'ON'}else{'OFF'}
& $compiler.Source -S $source -B $build -G 'Visual Studio 17 2022' -A Win32 "-DBBCOOP_APPLICATION_LANE=$mode" -DBBCOOP_APPLICATION_LANE_QA=OFF -DBBCOOP_SCOPED_LOOPBACK_QA=OFF "-DBBCOOP_GUEST_STOCK_ABILITY_PILOT=$guestStockMode" "-DBBCOOP_GUEST_FOOTWORK_PILOT=$guestFootworkMode"
if ($LASTEXITCODE -ne 0) {throw 'Install the Visual Studio 2022 x86 build tools and CMake before preparing the native build.'}
& $compiler.Source --build $build --config Release --target @targets --parallel 2
if ($LASTEXITCODE -ne 0) {throw 'Release native build failed.'}
& $ctest.Source --test-dir $build -C Release -j 5 --output-on-failure
if ($LASTEXITCODE -ne 0) {throw 'The native build did not pass all tests; nothing was staged.'}
$files=@(foreach($name in $runtime){
    $from=Join-Path $build "Release\$name"
    $to=Join-Path $out $name
    if (!(Test-Path -LiteralPath $from -PathType Leaf)){throw "Missing expected native asset $name."}
    Copy-Item -LiteralPath $from -Destination $to
    $sum=(Get-FileHash -LiteralPath $to).Hash
    if($sum -cne (Get-FileHash -LiteralPath $from).Hash){throw "Staged native asset differs: $name."}
    @{file=$name;sha256=$sum}
})
@{format=1;architecture='x86';configuration='Release';live_application_lane=[bool]$LiveV9;debug_application_lane=$false;release_helpers=[bool]$ReleaseHelpers;guest_stock_ability_qa=[bool]$GuestStockAbilityQA;guest_footwork_qa=[bool]$GuestFootworkQA;files=$files} |
    ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $out 'manifest.json') -Encoding utf8
"BB_NATIVE_PLAYTEST_STAGED=$out"
'The generated folder contains mod binaries only. It is not a game installer and does not change the active build.'
