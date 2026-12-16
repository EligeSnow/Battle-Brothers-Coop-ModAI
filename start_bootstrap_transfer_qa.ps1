param([Parameter(Mandatory = $true)][string]$SourceRun,[switch]$SplitLoopback,[switch]$GuestResult,[switch]$JourneyGuestResult,[switch]$UseExistingBootstrapKey)
$ErrorActionPreference='Stop'
$root=(& (Join-Path $PSScriptRoot 'get_bbcoop_layout_qa.ps1')).Root
$build=Join-Path $root 'local\coop-campaign-1.5.0.15-build'
$qaRoot=(Join-Path $build 'qa-runs')+'\'
$source=(Resolve-Path -LiteralPath $SourceRun).ProviderPath
if (!$source.StartsWith($qaRoot,[StringComparison]::OrdinalIgnoreCase)) { throw 'Source is not a disposable BB QA run' }
if ($JourneyGuestResult -and !$GuestResult) {throw 'JourneyGuestResult requires GuestResult.'}
if ($GuestResult) {
    if ($SplitLoopback) {throw 'Guest checkpoint QA currently uses loopback only.'}
    $m=Get-Content -LiteralPath (Join-Path $source 'manifest.json') -Raw | ConvertFrom-Json
    if ($m.run -cne $source -or $m.testExe -cne (Join-Path $root 'win32\BattleBrothers.exe') -or
        (Split-Path -Parent $source) -cne $qaRoot.TrimEnd('\')) {throw 'Guest result QA source did not match its isolated manifest.'}
    if ($JourneyGuestResult -and !$m.journeyCheckpoint) {throw 'Expected an isolated completed journey checkpoint.'}
    $stem=if($JourneyGuestResult){'bbcoop_qa_campaign_journey'}elseif($m.twoBattles){'bbcoop_qa_campaign_result2'}else{'bbcoop_qa_campaign_result'}
    $inputFile=Join-Path $source "B\profile\Documents\Battle Brothers\savegames\$($stem)_B.sav"
    if (!(Test-Path -LiteralPath $inputFile -PathType Leaf)) {throw 'No completed private guest result in this QA run.'}
    $entry=$inputFile
    while ($entry -and $entry -cne $qaRoot.TrimEnd('\')) {
        $node=Get-Item -LiteralPath $entry -Force
        if (($node.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
            throw 'Guest result fixture and its QA parents may not be redirected.'
        }
        $entry=Split-Path -Parent $entry
    }
    if ($entry -cne $qaRoot.TrimEnd('\')) {throw 'Isolated guest result ancestry did not match.'}
} else {
    & (Join-Path $PSScriptRoot 'verify_campaign_save_roundtrip_qa.ps1') $source
    $inputFile=Join-Path $source 'A\profile\Documents\Battle Brothers\savegames\bbcoop_qa_roundtrip_A.sav'
}
$stage=Join-Path $build ('bootstrap-transfer-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $stage | Out-Null
$out=Join-Path $stage 'received-host.sav'
$tool=Join-Path $build 'bb-coop-bootstrap-wire-qa.exe'
$envBefore=$env:BBCOOP_BOOTSTRAP_KEY
if ($UseExistingBootstrapKey) {
    if (!$SplitLoopback -or $GuestResult -or $JourneyGuestResult -or
        $env:BBCOOP_BOOTSTRAP_KEY -cnotmatch '^[A-Fa-f0-9]{64}$') {
        throw 'A caller-supplied key is supported only in the first split-loopback bootstrap regression.'
    }
} else {
    $env:BBCOOP_BOOTSTRAP_KEY=[Convert]::ToHexString([System.Security.Cryptography.RandomNumberGenerator]::GetBytes(32))
}
$sender=$null; $receiver=$null
try {
    $hostlog=Join-Path $stage 'sender.log'
    $guestlog=Join-Path $stage 'receiver.log'
    $hostArgs=if($SplitLoopback){@('--host-split-loopback-qa','127.0.0.2','127.0.0.1',('"' + $source + '"'))}else{@('--host',('"' + $inputFile + '"'))}
    $sender=Start-Process -FilePath $tool -ArgumentList $hostArgs -WindowStyle Hidden -PassThru -RedirectStandardOutput $hostlog -RedirectStandardError (Join-Path $stage 'sender.err')
    $port=$null
    for($i=0;$i -lt 80;$i++) {
        $sender.Refresh()
        if ($sender.HasExited) { throw 'Bootstrap sender exited before opening loopback' }
        $line=Get-Content -LiteralPath $hostlog -Raw -ErrorAction SilentlyContinue
        if ($line -match 'BOOTSTRAP_READY port=(\d+)') { $port=$Matches[1]; break }
        Start-Sleep -Milliseconds 100
    }
    if ($null -eq $port) { throw 'Isolated bootstrap sender did not report a port' }
    $guestArgs=if($SplitLoopback){@('--guest-split-loopback-qa','127.0.0.1','127.0.0.2',$port,('"' + $stage + '"'))}else{@('--guest',$port,('"' + $out + '"'))}
    $receiver=Start-Process -FilePath $tool -ArgumentList $guestArgs -WindowStyle Hidden -PassThru -RedirectStandardOutput $guestlog -RedirectStandardError (Join-Path $stage 'receiver.err')
    if (!$receiver.WaitForExit(65000) -or !$sender.WaitForExit(65000)) {
        throw 'Bootstrap subprocess timed out'
    }
    if ($sender.ExitCode -ne 0 -or $receiver.ExitCode -ne 0) {
        Get-Content -LiteralPath (Join-Path $stage 'sender.err'),(Join-Path $stage 'receiver.err')
        throw 'Bootstrap subprocess failed'
    }
    $hash=(Get-FileHash -LiteralPath $inputFile).Hash
    if ((Get-FileHash -LiteralPath $out).Hash -ne $hash -or
        (Get-Content -LiteralPath $hostlog -Raw) -notmatch "BOOTSTRAP_DELIVERED[^\r\n]+SHA256=$hash" -or
        (Get-Content -LiteralPath $guestlog -Raw) -notmatch "BOOTSTRAP_VERIFIED[^\r\n]+SHA256=$hash") {
        throw 'Final isolated save does not match the reviewed sender and receiver bytes'
    }
    if ($GuestResult) {
        "BB_GUEST_RESULT_RECEIVED=$out"
        "BB_GUEST_RESULT_SHA256=$hash"
    } else {
        "BB_BOOTSTRAP_RECEIVED=$out"
        "BB_BOOTSTRAP_SHA256=$hash"
    }
} finally {
    $env:BBCOOP_BOOTSTRAP_KEY=$envBefore
    foreach($p in @($sender,$receiver)) {
        if ($null -ne $p) {
            $p.Refresh()
            if (!$p.HasExited -and $p.Path -eq $tool) { Stop-Process -Id $p.Id }
        }
    }
}
