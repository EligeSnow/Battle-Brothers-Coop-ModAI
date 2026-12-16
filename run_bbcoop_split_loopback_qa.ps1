[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$SourceRun,[switch]$ReviewedScenario,[switch]$SharedPatrolDemo)
$ErrorActionPreference='Stop'
if ($SharedPatrolDemo) { $ReviewedScenario=$true }
$root='C:\Games\Battle Brothers - COOP TEST'
$build=Join-Path $root 'local\coop-campaign-1.5.0.15-build'
$testExe=Join-Path $root 'win32\BattleBrothers.exe'
$roleRoot=Join-Path $build 'role-qa'
$launcher=Join-Path $PSScriptRoot 'start_bbcoop_role_qa.ps1'
$resolved=(Resolve-Path -LiteralPath $SourceRun).ProviderPath
if ((Split-Path -Parent $resolved) -cne (Join-Path $build 'qa-runs')) { throw 'Expected an isolated source run.' }

function Split-RoleResult($output,[string]$wanted) {
    $line=@($output | Where-Object { $_ -is [string] -and $_.StartsWith('BB_ROLE_RUN=',[StringComparison]::Ordinal) })
    if ($line.Count -ne 1) { throw 'Expected one isolated role path.' }
    $run=(Resolve-Path -LiteralPath $line[0].Substring('BB_ROLE_RUN='.Length)).ProviderPath
    if ((Split-Path -Parent $run) -cne $roleRoot) { throw 'Unexpected role result path.' }
    $m=Get-Content -LiteralPath (Join-Path $run 'manifest.json') -Raw | ConvertFrom-Json
    if ($m.role -cne $wanted -or $m.run -cne $run -or $m.private -or $m.testExe -cne $testExe) {
        throw 'Role manifest does not describe this loopback test.'
    }
    return $m
}

function Stop-Split-QA($m) {
    if ($null -eq $m) { return }
    $p=Get-Process -Id $m.pid -ErrorAction SilentlyContinue
    $created=(Get-Item -LiteralPath (Join-Path $m.run 'manifest.json')).CreationTime
    if ($null -ne $p) {
        if ($p.Path -cne $testExe -or [Math]::Abs(($created - $p.StartTime).TotalSeconds) -gt 15) {
            throw 'Refusing to close a process that does not match the test role.'
        }
        $null=$p.CloseMainWindow()
        if (!$p.WaitForExit(6000)) { throw 'Isolated window did not close normally.' }
    }
}

$previous=$env:BBCOOP_SESSION_KEY
$hostRun=$null; $guestRun=$null
try {
    if (Get-Process BattleBrothers -ErrorAction SilentlyContinue) { throw 'Battle Brothers already has a running process.' }
    $transfer=@(& (Join-Path $PSScriptRoot 'start_bootstrap_transfer_qa.ps1') -SourceRun $resolved -SplitLoopback)
    $transfer | Write-Output
    $line=@($transfer | Where-Object { $_ -is [string] -and $_.StartsWith('BB_BOOTSTRAP_RECEIVED=',[StringComparison]::Ordinal) })
    if ($line.Count -ne 1) { throw 'No unique authenticated world image received.' }
    $guestImage=$line[0].Substring('BB_BOOTSTRAP_RECEIVED='.Length)
    $hostImage=Join-Path $resolved 'A\profile\Documents\Battle Brothers\savegames\bbcoop_qa_roundtrip_A.sav'
    $hash=(Get-FileHash -LiteralPath $hostImage).Hash
    $key=[Convert]::ToHexString([System.Security.Cryptography.RandomNumberGenerator]::GetBytes(32))
    $env:BBCOOP_SESSION_KEY=$key
    $probe=[Net.Sockets.UdpClient]::new([Net.IPEndPoint]::new([Net.IPAddress]::Parse('127.0.0.2'),0))
    try { $port=$probe.Client.LocalEndPoint.Port } finally { $probe.Dispose() }
    $hostOut=@(& $launcher -Role A -WorldImage $hostImage -WorldSha256 $hash -LocalIPv4 '127.0.0.2' -PeerIPv4 '127.0.0.1' -Port $port -ReviewedScenario:$ReviewedScenario -SharedPatrolDemo:$SharedPatrolDemo)
    $hostOut | Write-Output
    $hostRun=Split-RoleResult $hostOut 'A'
    $guestOut=@(& $launcher -Role B -WorldImage $guestImage -WorldSha256 $hash -LocalIPv4 '127.0.0.1' -PeerIPv4 '127.0.0.2' -Port $port -ReviewedScenario:$ReviewedScenario -SharedPatrolDemo:$SharedPatrolDemo -LocalPartnerRun $hostRun.run)
    $guestOut | Write-Output
    $guestRun=Split-RoleResult $guestOut 'B'
    $env:BBCOOP_SESSION_KEY=$previous

    $limit=(Get-Date).AddSeconds(120)
    do {
        $done=0
        foreach ($m in @($hostRun,$guestRun)) {
            $logPath=Join-Path $m.run 'profile\Documents\Battle Brothers\log.html'
            if (!(Test-Path -LiteralPath $logPath)) { continue }
            $log=Get-Content -LiteralPath $logPath -Raw -ErrorAction SilentlyContinue
            if ($log -match 'COOP_QA_CAMPAIGN_TACTICAL_FAILED|COOP_QA_BOOTSTRAP_FAILED|Script Error') {
                $ex=[regex]::Matches($log,'COOP_QA_(?:CAMPAIGN_TACTICAL_FAILED|BOOTSTRAP_FAILED)[^<]+|Script Error') |
                    Select-Object -Last 3 -ExpandProperty Value
                throw "Role $($m.role) stopped: $($ex -join '; ')"
            }
            if ($log -match "COOP_QA_CAMPAIGN_RETURN role=party_$($m.role)") { $done++ }
        }
        if ($done -eq 2) { break }
        Start-Sleep -Seconds 2
    } while ((Get-Date) -lt $limit)
    if ($done -ne 2) { throw 'The separate clients did not both return from battle.' }
    $positions=@{}; $saves=@{}; $patrols=@{}
    foreach ($m in @($hostRun,$guestRun)) {
        $role=$m.role
        $log=Get-Content -LiteralPath (Join-Path $m.run 'profile\Documents\Battle Brothers\log.html') -Raw
        $bridge=Get-Content -LiteralPath (Join-Path $m.run 'bb-coop-bridge.log') -Raw
        $config=Get-Content -LiteralPath (Join-Path $m.run 'coop-session.cfg') -Raw
        $actual=[regex]::Matches($log,"COOP_QA_CAMPAIGN_WORLD_MOVE_WITNESS role=party_$role remote=\d+,-4 snapshot=(W1;[^<]+)")
        if ($actual.Count -ne 1 -or $bridge -notmatch 'network session initialized' -or
            $config.Contains($key) -or $config -match '(?m)^secret=' -or
            $log -notmatch "COOP_QA_CAMPAIGN_RANGED_AMMO role=party_$role before=8 after=8 unloaded=true" -or
            $log -notmatch "COOP_QA_CAMPAIGN_GEAR_APPLIED role=party_$role" -or
            $log -notmatch "COOP_QA_CAMPAIGN_NATIVE_LOOT_APPLIED role=party_$role" -or
            $log -notmatch "COOP_QA_CAMPAIGN_WORLD_OPPONENT_COMMITTED role=party_$role" -or
            $log -notmatch 'COOP_QA_CAMPAIGN_TACTICAL_RESULT_CONFIRMED') {
            throw "Role $role did not finish the exact split-loopback scenario or persisted a secret."
        }
        if ($ReviewedScenario -and (!$m.reviewedScenario -or $m.manualDemo -or
            $log -notmatch "COOP_QA_CAMPAIGN_OFFER_DECISION role=party_$role accept=true" -or
            $log -notmatch "COOP_QA_CAMPAIGN_SETTLEMENT_PREFLIGHT role=party_$role status=READY" -or
            $log -notmatch "COOP_QA_CAMPAIGN_TACTICAL_VICTORY role=party_$role survivors=7")) {
            throw "Role $role did not complete the reviewed offer and checked settlement."
        }
        $mod=Join-Path $m.run 'mod'
        $runtime=@(Get-ChildItem -LiteralPath $mod -Recurse -File -Force)
        $expected=if($SharedPatrolDemo){44}elseif($ReviewedScenario){43}else{41}
        if ($runtime.Count -ne $expected -or ($runtime | Where-Object Extension -cne '.nut')) {
            throw "Role $role staged non-runtime artifacts or an incomplete script set."
        }
        "BB_ROLE_CLEAN_TREE role=$role scripts=$($runtime.Count)"
        if ($SharedPatrolDemo) {
            $patrol=[regex]::Matches($log,"COOP_QA_CAMPAIGN_PATROL_COMPLETE role=party_$role proof=(PATROL1;\d+;\d+;COMPLETED) extraReward=0")
            if (!$m.sharedPatrolDemo -or $patrol.Count -ne 1) {throw "Role $role did not settle the shared patrol."}
            $patrols[$role]=$patrol[0].Groups[1].Value
        }
        $positions[$role]=$actual[0].Groups[1].Value
        $save=Join-Path $m.run "profile\Documents\Battle Brothers\savegames\bbcoop_qa_campaign_result_$role.sav"
        $saves[$role]=(Get-FileHash -LiteralPath $save).Hash
    }
    if ($positions.A -cne $positions.B -or $saves.A -ceq $saves.B) {
        throw 'Independent role clients did not agree on the world and preserve distinct saves.'
    }
    if ($SharedPatrolDemo) {
        if ($patrols.A -cne $patrols.B) {throw 'Standalone roles hold different patrol results.'}
        'BB_SPLIT_LOOPBACK_SHARED_PATROL=PASS'
    }
    'BB_SPLIT_LOOPBACK_ROLE_REGRESSION=PASS'
} finally {
    $env:BBCOOP_SESSION_KEY=$previous
    if ($guestRun) { Stop-Split-QA $guestRun }
    if ($hostRun) { Stop-Split-QA $hostRun }
}
