param([Parameter(Mandatory = $true)][string]$RunDirectory)
$ErrorActionPreference = 'Stop'
$root='C:\Games\Battle Brothers - COOP TEST\local\coop-campaign-1.5.0.15-build\qa-runs\'
$run=(Resolve-Path -LiteralPath $RunDirectory).ProviderPath
if (!$run.StartsWith($root,[StringComparison]::OrdinalIgnoreCase)) { throw 'Result rejoin run must be isolated' }
$m=Get-Content -LiteralPath (Join-Path $run 'manifest.json') -Raw | ConvertFrom-Json
$old=(Resolve-Path -LiteralPath $m.sourceRun).ProviderPath
if (!$old.StartsWith($root,[StringComparison]::OrdinalIgnoreCase) -or $m.run -ne $run -or
    $old -eq $run) { throw 'Result rejoin QA manifest mismatch' }
$from=Get-Content -LiteralPath (Join-Path $old 'manifest.json') -Raw | ConvertFrom-Json
if ([string]$m.sessionTag -cne [string]$from.sessionTag -or [string]$m.sessionBuild -cne [string]$from.sessionBuild) {
    throw 'Cold restart targets a different co-op session or build.'
}
if ($from.protectBattleSettlement) {
    & (Join-Path $PSScriptRoot 'verify_campaign_settlement_preflight_qa.ps1') $old
    if ($from.trackPeerTravel) { & (Join-Path $PSScriptRoot 'verify_campaign_live_travel_qa.ps1') $old }
} elseif ($from.guestHire) {
    & (Join-Path $PSScriptRoot 'verify_campaign_guest_hire_qa.ps1') $old
} elseif ($from.trackPeerTravel) {
    & (Join-Path $PSScriptRoot 'verify_campaign_live_travel_qa.ps1') $old
} elseif ($from.contractCatalog) {
    & (Join-Path $PSScriptRoot 'verify_campaign_contract_catalog_qa.ps1') $old
} elseif ($from.variableRoster) {
    & (Join-Path $PSScriptRoot 'verify_campaign_variable_roster_qa.ps1') $old
} elseif ($from.twoBattles) {
    & (Join-Path $PSScriptRoot 'verify_campaign_two_battles_qa.ps1') $old
} else {
    & (Join-Path $PSScriptRoot 'verify_campaign_result_receipt_qa.ps1') $old
}
$stem=if($from.twoBattles){'bbcoop_qa_campaign_result2'}else{'bbcoop_qa_campaign_result'}
if ($m.journeyCheckpoint -and !$from.journeyCheckpoint) {throw 'Unexpected journey checkpoint on the isolated role manifest.'}
if ($m.journeyCheckpoint) { $stem='bbcoop_qa_campaign_journey' }
$pair=Join-Path $old $(if($m.journeyCheckpoint){'offline-checkpoint\checkpoint-2'}else{'offline-checkpoint\checkpoint-1'})
if ($m.offlinePair -ne $pair) { throw 'Restart did not use the verified isolated pair archive' }
if ($m.latestCheckpoint) {
    $selected=& (Join-Path $PSScriptRoot 'get_bbcoop_latest_checkpoint_qa.ps1') -SourceRun $old
    if ($selected.pair -cne $pair -or [bool]$selected.journeyCheckpoint -ne [bool]$m.journeyCheckpoint) {
        throw 'Cold restart did not select the newest intact checkpoint.'
    }
    "BB_QA_LATEST_CHECKPOINT_RESTORED generation=$($selected.generation)"
}
if ($m.guestWireFile -or $m.guestWireHash) {
    $binRoot=Split-Path -Parent $root.TrimEnd('\')
    $wirePath=(Resolve-Path -LiteralPath $m.guestWireFile).ProviderPath
    $wireFolder=Split-Path -Parent $wirePath
    if ((Split-Path -Parent $wireFolder) -ne $binRoot -or
        (Split-Path -Leaf $wireFolder) -cnotmatch '^bootstrap-transfer-[0-9a-f]{32}$' -or
        (Split-Path -Leaf $wirePath) -cne 'received-host.sav' -or
        $m.guestWireHash -cnotmatch '^[0-9A-F]{64}$' -or
        (Get-FileHash -LiteralPath $wirePath).Hash -cne $m.guestWireHash -or
        (Get-FileHash -LiteralPath (Join-Path $pair 'guest.sav')).Hash -cne $m.guestWireHash -or
        (Get-Content -LiteralPath (Join-Path $wireFolder 'receiver.log') -Raw) -notmatch "BOOTSTRAP_VERIFIED[^\r\n]+SHA256=$($m.guestWireHash)") {
        throw 'Cold archive does not match the reviewed authenticated guest save.'
    }
    'BB_QA_COLD_GUEST_NETWORK_BYTES_VERIFIED'
}
$logicalClock = if($from.twoBattles){2}elseif($from.worldPhase){1}else{0}
if ($logicalClock -gt 0 -and $m.logicalClock -ne $logicalClock) { throw 'Cold run did not request the archived logical clock' }
& (Join-Path (Split-Path -Parent $root.TrimEnd('\')) 'bb-coop-pair-archive-qa.exe') $(if($m.journeyCheckpoint){'verify-journey'}else{'verify'}) $old "$logicalClock"
if ($LASTEXITCODE -ne 0) { throw 'Offline pair failed re-verification' }

foreach ($role in 'A','B') {
    $relative = "$role\profile\Documents\Battle Brothers"
    $before=Get-Content -LiteralPath (Join-Path $old "$relative\log.html") -Raw
    $after=Get-Content -LiteralPath (Join-Path $run "$relative\log.html") -Raw
    $first=[regex]::Matches($before,"COOP_QA_CAMPAIGN_RETURN role=party_$role roster=([A-F0-9,]+) moneyBefore=\d+ reward=\d+ moneyAfter=(\d+)" + $(if($from.twoBattles){" battle=309003"}else{""}))
    $cold=[regex]::Matches($after,"COOP_QA_CAMPAIGN_REJOIN role=party_$role money=(\d+) roster=([A-F0-9,]+) x=(-?\d+) y=(-?\d+)")
    $bridge=Get-Content -LiteralPath (Join-Path $run "$role\bb-coop-bridge.log") -Raw
    if ($after -match 'COOP_QA_CAMPAIGN_REQUESTED|COOP_QA_SAVE_FAILED|Script Error' -or
        $after -notmatch "COOP_QA_COLD_REQUESTED $($stem)_$role" -or
        $bridge -notmatch 'Isolated Documents path installed' -or
        $first.Count -ne 1 -or $cold.Count -ne 1 -or
        $first[0].Groups[1].Value -cne $cold[0].Groups[2].Value -or
        $first[0].Groups[2].Value -ne $cold[0].Groups[1].Value) {
        throw "$role did not rejoin from its own freshly staged battle result"
    }
    $save="$relative\savegames\$($stem)_$role.sav"
    if ((Get-FileHash -LiteralPath (Join-Path $old $save)).Hash -ne
        (Get-FileHash -LiteralPath (Join-Path $run $save)).Hash) { throw "$role result save bytes changed" }
    $label=if($role -eq 'A'){'host'}else{'guest'}
    if ((Get-FileHash -LiteralPath (Join-Path $pair "$label.sav")).Hash -cne
        (Get-FileHash -LiteralPath (Join-Path $run $save)).Hash) { throw "$role did not receive its role archive bytes" }
    if ($from.worldTravel -or $from.twoBattles) {
        $x=if($from.extendedTravel -or $m.journeyCheckpoint){if($role -eq 'A'){125}else{121}}else{if($role -eq 'A'){124}else{122}}
        if ([int]$cold[0].Groups[3].Value -ne $x -or
            [int]$cold[0].Groups[4].Value -ne -4) { throw "$role did not restore its distinct map position" }
        "$role restored map position $x,-4"
    }
    $settled=[regex]::Matches($before,"COOP_QA_CAMPAIGN_HEALTH_APPLIED role=party_$role beforeAfter=(\d+:\d+(?:,\d+:\d+){2,3})")
    if ($from.twoBattles -and $settled.Count -eq 2) { $settled=@($settled[1]) }
    if ($settled.Count -ne 0) {
        $restored=[regex]::Matches($after,"COOP_QA_CAMPAIGN_REJOIN_HEALTH role=party_$role hp=(\d+(?:,\d+){2,3})")
        $expected=($settled[0].Groups[1].Value -split ',' | ForEach-Object { ($_ -split ':')[1] }) -join ','
        if ($settled.Count -ne 1 -or $restored.Count -ne 1 -or $restored[0].Groups[1].Value -cne $expected) {
            throw "$role failed to restore committed health after process restart"
        }
        "$role restored committed HP=$expected"
    }
    if ($logicalClock -gt 0) {
        $clock=[regex]::Matches($after,"COOP_QA_CAMPAIGN_REJOIN_LOGICAL_CLOCK role=party_$role tick=$logicalClock phase=WORLD")
        if ($clock.Count -ne 1 -or $clock[0].Index -gt $cold[0].Index) { throw "$role did not see the restored logical time before rejoining" }
        "$role restored authoritative logical hour=$logicalClock"
    }
    if ($from.gearResult -or $from.twoBattles) {
        $prior=[regex]::Matches($before,"COOP_QA_CAMPAIGN_GEAR_APPLIED role=party_$role armorLoss100=\d+ kit=([0-9,:|+-]+)")
        $actual=[regex]::Matches($after,"COOP_QA_CAMPAIGN_REJOIN_GEAR role=party_$role kit=([0-9,:|+-]+)")
        if ($from.twoBattles -and $prior.Count -eq 2) { $prior=@($prior[1]) }
        if ($prior.Count -ne 1 -or $actual.Count -ne 1 -or
            $prior[0].Groups[1].Value -cne $actual[0].Groups[1].Value -or $actual[0].Index -gt $cold[0].Index) {
            throw "$role did not restore its post-battle armor and ammunition"
        }
        "$role restored its committed equipment state"
    }
    if (($from.worldOpponent -or $from.twoBattles) -and
        [regex]::Matches($after,"COOP_QA_CAMPAIGN_REJOIN_WORLD_OPPONENT_ABSENT role=party_$role").Count -ne 1) {
        throw "$role resurrected or did not check the defeated native world party"
    }
    if ($from.nativeLoot -or $from.twoBattles) {
        $prior=[regex]::Matches($before,"COOP_QA_CAMPAIGN_NATIVE_LOOT_APPLIED role=party_$role share=\d+(?:,\d+){3} before=\d+(?:,\d+){3} after=(\d+(?:,\d+){3})")
        $actual=[regex]::Matches($after,"COOP_QA_CAMPAIGN_REJOIN_NATIVE_LOOT role=party_$role assets=(\d+(?:,\d+){3})")
        if ($from.twoBattles -and $prior.Count -eq 2) { $prior=@($prior[1]) }
        if ($prior.Count -ne 1 -or $actual.Count -ne 1 -or
            $prior[0].Groups[1].Value -cne $actual[0].Groups[1].Value -or $actual[0].Index -gt $cold[0].Index) {
            throw "$role did not restore its own money and supplies."
        }
        "$role restored private resources $($actual[0].Groups[1].Value)"
    }
    if ($from.postPatrolTravel -and !$m.journeyCheckpoint) {
        $afterBattle=if($role -eq 'A'){125}else{121}
        $unsaved=[regex]::Matches($before,"COOP_QA_CAMPAIGN_POST_PATROL_ARRIVED role=party_$role local=$afterBattle,-4")
        $expectedUnsaved=1
        if ($from.rejectJourneyAgreement) {
            $expectedUnsaved=0
            $rejected=[regex]::Matches($before,"COOP_QA_CAMPAIGN_JOURNEY_AGREEMENT_REJECT role=party_$role seq=\d+(?=<)")
            if ($rejected.Count -ne 1) {throw "$role did not explicitly reject the mismatched journey checkpoint."}
        }
        if ($unsaved.Count -ne $expectedUnsaved -or [int]$cold[0].Groups[3].Value -eq $afterBattle) {
            throw "$role replaced the previous agreed checkpoint with unsaved travel."
        }
        "$role returned to the agreed checkpoint, not the later unsaved tile"
    }
    if ($m.journeyCheckpoint) {
        $expectedX=if($role -eq 'A'){125}else{121}
        $saveWitness=[regex]::Matches($before,"COOP_QA_CAMPAIGN_JOURNEY_SAVED role=party_$role stem=bbcoop_qa_campaign_journey_$role local=$expectedX,-4")
        if ($saveWitness.Count -ne 1 -or [int]$cold[0].Groups[3].Value -ne $expectedX) {
            throw "$role did not restore its distinct new journey checkpoint."
        }
        "$role verified its separately archived journey checkpoint"
    }
    if ($from.sharedPatrol) {
        $completed=[regex]::Matches($before,"COOP_QA_CAMPAIGN_PATROL_COMPLETE role=party_$role proof=(PATROL1;\d+;\d+;COMPLETED) extraReward=0")
        $replay=[regex]::Matches($after,"COOP_QA_CAMPAIGN_REJOIN_PATROL role=party_$role proof=(PATROL1;\d+;\d+;COMPLETED)")
        if ($completed.Count -ne 1 -or $replay.Count -ne 1 -or
            $completed[0].Groups[1].Value -cne $replay[0].Groups[1].Value -or
            $replay[0].Index -ge $cold[0].Index) {
            throw "$role did not restore the accepted and completed patrol."
        }
        "$role restored completed co-op patrol without a second payout"
    }
    if ($from.guestMarket) {
        $guestSource=Get-Content -LiteralPath (Join-Path $old 'B\profile\Documents\Battle Brothers\log.html') -Raw
        $sale=[regex]::Matches($guestSource,'COOP_QA_CAMPAIGN_MARKET_PURCHASE role=party_B town=\d+ item=([a-z0-9_.]+) before=\d+ price=\d+ after=\d+ stash=\d+:(\d+)')
        if ($sale.Count -ne 1) {throw 'Expected one verified guest market purchase.'}
        $expectedItem=[regex]::Escape($sale[0].Groups[1].Value)
        $expectedCount=if($role -eq 'A'){0}else{[int]$sale[0].Groups[2].Value}
        $inv=[regex]::Matches($after,"COOP_QA_CAMPAIGN_REJOIN_MARKET role=party_$role item=$expectedItem count=$expectedCount(?=<)")
        if ($inv.Count -ne 1 -or $inv[0].Index -gt $cold[0].Index) {
            throw "$role did not restore its distinct stock of the bought commodity."
        }
        "$role verified its inventory of the guest-purchased commodity: $expectedCount"
    }
    if ($from.variableRoster) {
        $size=if($role -eq 'B' -or $from.expandHostRoster){4}else{3}
        if (($cold[0].Groups[2].Value -split ',').Count -ne $size) { throw "$role restored the wrong company size" }
        "$role restored its private roster of $size brothers"
    }
    "$role rejoined with money=$($cold[0].Groups[1].Value) and the original private roster"
}
'Campaign battle-result rejoin QA passed: both new clients rejoined and restored their own post-battle save'
