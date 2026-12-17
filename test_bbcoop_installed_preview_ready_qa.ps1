[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$FixtureRoot,[switch]$RunGameActions,[switch]$RunCheckpoint,[switch]$RequireCasualty,[switch]$VerifyReportedMap,[switch]$VerifyFullRoute,[switch]$VerifyStockContract,[switch]$RequireMapClick,[switch]$VerifyTacticalClick,[switch]$VerifyCombatInputs,[switch]$VerifyKitActions,[switch]$VerifyAbort,[switch]$VerifyWait,[switch]$VerifyLocationSafety)
$ErrorActionPreference='Stop'
if($VerifyKitActions){$VerifyCombatInputs=$true}
if($VerifyAbort -or $VerifyWait){$RunGameActions=$true}
if($RequireMapClick){$VerifyStockContract=$true}
if($VerifyStockContract -or $VerifyLocationSafety){$VerifyReportedMap=$true}
if($RequireCasualty -or $VerifyReportedMap){$RunCheckpoint=$true}
if($RunCheckpoint -or $VerifyFullRoute -or $VerifyTacticalClick -or $VerifyCombatInputs){$RunGameActions=$true}
$root=(Resolve-Path -LiteralPath $FixtureRoot).ProviderPath
if((Split-Path -Leaf $root) -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$' -or
   ((Get-Item -LiteralPath $root).Attributes -band [IO.FileAttributes]::ReparsePoint)){
    throw 'Only an isolated installed co-op test copy can be verified.'
}
if(Get-Process BattleBrothers -ErrorAction SilentlyContinue){throw 'Existing game: skip preview verification.'}
$project=Join-Path $root 'local\coop-campaign-1.5.0.15'
$build="$project-build"
if([IO.File]::ReadAllText((Join-Path $project 'scoped-preview-v4.marker')).Trim() -cne 'BB-COOP-SCOPED-PREVIEW-1'){
    throw 'The installed package is not the reviewed preview build.'
}
$source=(Resolve-Path -LiteralPath $PSScriptRoot).ProviderPath
$runner=Join-Path $project 'verify_bbcoop_preview_ready_runner_qa.ps1'
$transfer=Join-Path $project 'start_bootstrap_transfer_qa.ps1'
$rolePath=Join-Path $project 'start_bbcoop_role_qa.ps1'
$actionProbe=Join-Path $project 'test_bbcoop_installed_preview_action_overlay_qa.ps1'
$checkpointProbe=Join-Path $project 'update_campaign_scoped_resume_overlay_qa.ps1'
$nativeCheckpoint=Test-Path -LiteralPath (Join-Path $project 'scoped-preview-resume.marker') -PathType Leaf
$mixed=Test-Path -LiteralPath (Join-Path $project 'scoped-preview-mixed.marker') -PathType Leaf
$checkpointProbeStaged=$false
$roleBackup=$null
if((Test-Path -LiteralPath $runner) -or (Test-Path -LiteralPath $transfer) -or (Test-Path -LiteralPath $actionProbe) -or (!$nativeCheckpoint -and (Test-Path -LiteralPath $checkpointProbe))){
    throw 'Refusing to overwrite an existing installation file.'
}
$old=[IO.File]::ReadAllText((Join-Path $source 'verify_bbcoop_lan_full_cycle_qa.ps1')).Replace([string][char]13,'')
$needle='(?s)            \$return=\[regex\]::Matches.+?        if\(\$witness.Count -eq 2\)\{break\}'
if([regex]::Matches($old,$needle).Count -ne 1){throw 'Preview proof seam missing in the isolated harness.'}
$proof=@'
            $ready=[regex]::Matches($h,"COOP_PREVIEW_INPUT_READY role=party_$s(?=<)")
            $scope=[regex]::Matches($h,"COOP_DYNAMIC_QA_READY role=party_$s localControls=\d+ (DYN1;[^<]+)(?=<)")
            if($h -match 'COOP_PREVIEW_BATTLE_STOPPED|COOP_PREVIEW_VICTORY|COOP_PREVIEW_WORLD_SAVED'){
                throw 'Preview made progress before receiving any player input.'
            }
            if($ready.Count -eq 1 -and $scope.Count -eq 1){
                $witness+=$scope[0].Groups[1].Value
            }
        }
        if($witness.Count -eq 2){
            if($null -eq $bothReady){$bothReady=[DateTime]::UtcNow}
            elseif(([DateTime]::UtcNow-$bothReady).TotalSeconds -ge 2){break}
        }
'@
if($RunGameActions){
    $proof=@'
            $idle=[regex]::Matches($h,"COOP_PREVIEW_IDLE_CONFIRMED role=party_$s(?=<)")
            $actions=[regex]::Matches($h,"COOP_PREVIEW_QA_ACTION role=party_$s kind=(move|melee|turn|enemy) epoch=\d+(?=<)")
            $victory=[regex]::Matches($h,"COOP_PREVIEW_VICTORY role=party_$s (WV1;[^<]+)(?=<)")
            $saved=[regex]::Matches($h,"COOP_PREVIEW_WORLD_SAVED role=party_$s result=(WV1;[^< ]+) hpLoss=\d+ armorLoss=\d+(?=<)")
            $file=Join-Path $folder "savegames\bbcoop_qa_campaign_result_$s.sav"
            if($idle.Count -eq 1 -and $actions.Count -gt 1 -and $victory.Count -eq 1 -and $saved.Count -eq 1 -and
                $victory[0].Groups[1].Value -ceq $saved[0].Groups[1].Value -and (Test-Path -LiteralPath $file -PathType Leaf)){
                $witness+=$victory[0].Groups[1].Value
            }
        }
        if($witness.Count -eq 2){break}
'@
}
if($RunCheckpoint){
    $ready='            $idle=[regex]::Matches'
    $proof=$proof.Replace($ready,@'
            if($h -match 'COOP_PREVIEW_CHECKPOINT_REFUSED[^<]*'){throw $Matches[0]}
            $cp=[regex]::Matches($h,"COOP_PREVIEW_CHECKPOINT_SAVED role=party_$s seq=\d+ local=-?\d+,-?\d+(?=<)")
            if($cp.Count -ne 1){continue}
'@+[Environment]::NewLine+$ready)
}
if($mixed){
    $part=@'
            $mixedProof=[regex]::Matches($h,"COOP_MIXED_ENEMY_QA_READY role=party_$s (MIX1;[^<]+)(?=<)")
            $mixedCount=[regex]::Matches($h,"COOP_PREVIEW_ENEMY_ROSTER role=party_$s count=3(?=<)")
            if($mixedProof.Count -ne 1 -or $mixedCount.Count -ne 1){continue}
'@
    $part=@'
            if($h -match 'COOP_PREVIEW_BATTLE_STOPPED[^<]*|COOP_QA_CAMPAIGN_PEER_LOST[^<]*|\bMIXED_ENEMY_QA_[A-Z_]+'){throw $Matches[0]}
'@+[Environment]::NewLine+$part
    if($RequireCasualty){
        $proof=$proof.Replace('            $idle=[regex]::Matches',@'
            if($h -notmatch "COOP_PREVIEW_QA_DEFERRED_TURN role=party_$s(?=<)"){continue}
            $fallen=[regex]::Matches($h,"COOP_PREVIEW_FALLEN role=party_$s count=(\d+)(?=<)")
            if($fallen.Count -ne 1 -or ($s -ceq "B" -and [int]$fallen[0].Groups[1].Value -lt 1) -or
                ($s -ceq "A" -and [int]$fallen[0].Groups[1].Value -ne 0)){continue}
'@+[Environment]::NewLine+'            $idle=[regex]::Matches')
    }
    $proof=$part+[Environment]::NewLine+$proof
    $proof=$proof.Replace('$witness+=$victory[0].Groups[1].Value','$witness+=($mixedProof[0].Groups[1].Value+"|"+$victory[0].Groups[1].Value)')
    $proof=$proof.Replace('$witness+=$scope[0].Groups[1].Value','$witness+=($mixedProof[0].Groups[1].Value+"|"+$scope[0].Groups[1].Value)')
}
if($VerifyReportedMap){
    $marker='            $idle=[regex]::Matches'
    $proof=$proof.Replace($marker,@'
            if($h -match 'PREVIEW_REPORTED_MAP_QA_[A-Z_]+[^<]*'){throw $Matches[0]}
            if($verifyLocationSafe -and ($h -notmatch "COOP_PREVIEW_LOCATION_AND_MAP_ZOOM_PASS role=party_$s(?=<)" -or
                $h -notmatch "COOP_PREVIEW_REMOTE_SMOOTH_PASS role=party_$s(?=<)")){continue}
            if($h -notmatch "COOP_PREVIEW_REPORTED_MAP_PASS role=party_$s speed=1 movedAfterTown=1 remote=1(?=<)"){continue}
'@+[Environment]::NewLine+$marker)
}
if($VerifyFullRoute){
    $marker='            $idle=[regex]::Matches'
    $proof=$proof.Replace($marker,@'
            if($h -match 'PREVIEW_FULL_ROUTE_NO_AVAILABLE_TARGET'){throw 'Host could not submit a native two-hex route.'}
            $walk=[regex]::Matches($h,"COOP_PREVIEW_FULL_ROUTE_PASS role=party_$s (tile=\d+,\d+ ap=\d+ fat=\d+)(?=<)")
            if($walk.Count -ne 1){continue}
'@+[Environment]::NewLine+$marker)
    $proof=$proof.Replace('$witness+=$victory[0].Groups[1].Value','$witness+=($walk[0].Groups[1].Value+"|"+$victory[0].Groups[1].Value)')
    $proof=$proof.Replace('$witness+=($mixedProof[0].Groups[1].Value+"|"+$victory[0].Groups[1].Value)','$witness+=($walk[0].Groups[1].Value+"|"+$mixedProof[0].Groups[1].Value+"|"+$victory[0].Groups[1].Value)')
}
if($VerifyStockContract){
    $marker='            $idle=[regex]::Matches'
    $proof=$proof.Replace($marker,('            if($h -notmatch "COOP_PREVIEW_STOCK_CONTRACT_ACCEPTED role=party_$s(?=<)"){continue}')+[Environment]::NewLine+$marker)
}
if($RequireMapClick){
    $marker='            $idle=[regex]::Matches'
    $proof=$proof.Replace($marker,('            if($h -notmatch "COOP_PREVIEW_NATIVE_MAP_CLICK_PASS role=party_$s from=\d+ to=\d+(?=<)"){continue}')+[Environment]::NewLine+$marker)
}
if($VerifyTacticalClick){
    $marker='            $idle=[regex]::Matches'
    $proof=$proof.Replace($marker,@'
            if($h -match 'PREVIEW_TACTICAL_MOVE_WITHOUT_MOUSE'){throw $Matches[0]}
            $clickWalk=[regex]::Matches($h,"COOP_PREVIEW_TACTICAL_CLICK_PASS role=party_$s (tile=\d+,\d+ ap=\d+ fat=\d+)(?=<)")
            if($clickWalk.Count -ne 1){continue}
'@+[Environment]::NewLine+$marker)
    $proof=$proof.Replace('$witness+=($mixedProof[0].Groups[1].Value+"|"+$victory[0].Groups[1].Value)','$witness+=($clickWalk[0].Groups[1].Value+"|"+$mixedProof[0].Groups[1].Value+"|"+$victory[0].Groups[1].Value)')
}
if($VerifyCombatInputs -and !$VerifyKitActions){
    $marker='            $idle=[regex]::Matches'
    $proof=$proof.Replace($marker,@'
            if($h -match 'PREVIEW_CROSSBOW_[A-Z_]+(?<!PASS)[^<]*' -and $h -match 'PREVIEW_CROSSBOW_(INPUT_REFUSED|INCOMPLETE)'){throw $Matches[0]}
            if($h -notmatch "COOP_PREVIEW_CROSSBOW_PASS role=party_$s hp=\d+:\d+ ammo=\d+(?=<)"){continue}
            if($h -notmatch "COOP_PREVIEW_KEY_QUEUED role=party_$s key=(16|39)(?=<)"){continue}
'@+[Environment]::NewLine+$marker)
}
if($VerifyKitActions){
    $marker='            $idle=[regex]::Matches'
    $proof=$proof.Replace($marker,@'
            if($h -match 'PREVIEW_(SWAP|RELOAD)_(INPUT_REFUSED|FIXTURE)'){throw $Matches[0]}
            if($h -notmatch "COOP_PREVIEW_QA_KIT role=party_$s kind=swap owner=party_A slot=3 ap=\d+(?=<)"){continue}
            if($h -notmatch "COOP_PREVIEW_QA_STAB role=party_$s hp=-?\d+(?=<)"){continue}
'@+[Environment]::NewLine+$marker)
}
if($VerifyAbort){
    $proof=@'
            if($h -match 'COOP_PREVIEW_VICTORY|COOP_PREVIEW_WORLD_SAVED|COOP_PREVIEW_CHECKPOINT_SAVED'){
                throw 'Aborted battle wrote a result or checkpoint.'
            }
            if($s -ceq "A" -and $h -notmatch 'COOP_PREVIEW_ROUND_KEY_PASS role=party_A(?=<)'){continue}
            if($h -notmatch "COOP_PREVIEW_ROUND_TURN_MATCHED role=party_$s next=(party_[AB]|enemy)(?=<)"){continue}
            if($h -match 'COOP_PREVIEW_BATTLE_STOPPED PREVIEW_ABORT_FIXTURE(?=<)' -and
               $h -match "COOP_PREVIEW_ABORT_CONFIRMED role=party_$s(?=<)" -and
               $h -match 'WorldState::onSiblingSentMessage\(TacticalFromWorldState : (?:QuitToMenu|ExitToMenu)\)'){
                $witness+='ABORT_WITHOUT_SAVE'
            }
        }
        if($witness.Count -eq 2){break}
'@
}
if($VerifyWait){
    $proof=@'
            if($h -match 'COOP_PREVIEW_BATTLE_STOPPED[^<]*|PREVIEW_WAIT_[A-Z_]+'){throw $Matches[0]}
            if($h -match "COOP_PREVIEW_QA_ACTION role=party_$s kind=move epoch=1(?=<)" -and
               $h -match "COOP_PREVIEW_QA_ACTION role=party_$s kind=wait epoch=2(?=<)" -and
               $h -match "COOP_PREVIEW_TACTICAL_ZOOM_PASS role=party_$s(?=<)"){
                $witness+='WAIT_AFTER_MOVE'
            }
        }
        if($witness.Count -eq 2){break}
'@
}
$proof=$proof.Replace('$verifyLocationSafe',$(if($VerifyLocationSafety){'$true'}else{'$false'}))
$code=[regex]::Replace($old,$needle,[Text.RegularExpressions.MatchEvaluator]{param($m) $proof})
if($RequireMapClick -or $VerifyTacticalClick){
    $before=' -JourneyAgreementDemo -SessionTag $room'
    if([regex]::Matches($code,[regex]::Escape($before)).Count -ne 2){throw 'Expected two isolated role launches'}
    $code=$code.Replace($before,' -Visible -JourneyAgreementDemo -SessionTag $room')
}
$code=$code.Replace('    $end=(Get-Date).AddSeconds(125)',$(if($RequireMapClick -or $VerifyTacticalClick){'    $bothReady=$null; $end=(Get-Date).AddSeconds(460)'}elseif($mixed){'    $bothReady=$null; $end=(Get-Date).AddSeconds(245)'}else{'    $bothReady=$null; $end=(Get-Date).AddSeconds(160)'}))
$code=$code.Replace('BB_SIMPLE_LAN_FULL_CYCLE=PASS secure handoff, world transfer, common battle and separate agreed saves',
    $(if($RequireCasualty){'BB_PREVIEW_PAIRED_CASUALTY_CHECKPOINT=PASS'}elseif($RunCheckpoint){'BB_PREVIEW_PAIRED_CHECKPOINT=PASS'}elseif($RunGameActions){'BB_V4_INSTALLED_PREVIEW_BATTLE=PASS'}else{'BB_V4_INSTALLED_PREVIEW_READY=PASS'}))
$form=$null
try{
    [IO.File]::WriteAllText($runner,$code)
    [IO.File]::Copy((Join-Path $source 'start_bootstrap_transfer_qa.ps1'),$transfer,$false)
    if($RunGameActions){
        $roleBackup=[IO.File]::ReadAllBytes($rolePath)
        $launch=[IO.File]::ReadAllText($rolePath).Replace([string][char]13,'')
        $seam='    & (Join-Path $PSScriptRoot ''update_campaign_scoped_preview_runtime_qa.ps1'') $mod'
        if([regex]::Matches($launch,[regex]::Escape($seam)).Count -ne 1){throw 'Could not place the isolated input probe.'}
        [IO.File]::Copy((Join-Path $source 'test_bbcoop_installed_preview_action_overlay_qa.ps1'),$actionProbe,$false)
        $launch=$launch.Replace($seam,$seam+[Environment]::NewLine+
            ('    & (Join-Path $PSScriptRoot ''test_bbcoop_installed_preview_action_overlay_qa.ps1'') $mod'+$(if($RequireCasualty){' -RequireCasualty'}else{''})+$(if($VerifyReportedMap){' -VerifyReportedMap'}else{''})+$(if($VerifyFullRoute){' -VerifyFullRoute'}else{''})+$(if($VerifyStockContract){' -VerifyStockContract'}else{''})+$(if($RequireMapClick){' -RequireMapClick'}else{''})+$(if($VerifyTacticalClick){' -VerifyTacticalClick'}else{''})+$(if($VerifyCombatInputs){' -VerifyCombatInputs'}else{''})+$(if($VerifyKitActions){' -VerifyKitActions'}else{''})+$(if($VerifyAbort){' -VerifyAbort'}else{''})+$(if($VerifyWait){' -VerifyWait'}else{''})+$(if($VerifyLocationSafety){' -VerifyLocationSafety'}else{''})))
        if($RunCheckpoint -and !$nativeCheckpoint){
            [IO.File]::Copy((Join-Path $source 'update_campaign_scoped_resume_overlay_qa.ps1'),$checkpointProbe,$false)
            $checkpointProbeStaged=$true
            $launch=$launch.Replace($seam,$seam+[Environment]::NewLine+
                '    & (Join-Path $PSScriptRoot ''update_campaign_scoped_resume_overlay_qa.ps1'') (Join-Path $mod ''scripts\states\world_state.nut'')')
        }
        [IO.File]::WriteAllText($rolePath,$launch)
    }
    Add-Type -AssemblyName System.Windows.Forms
    $form=[Windows.Forms.Form]::new()
    $form.Text='Battle Brothers preview readiness verification'
    $form.ShowInTaskbar=$false
    $form.Opacity=0
    $form.Show()
    [Windows.Forms.Application]::DoEvents()
    $hwnd=[string]$form.Handle
    & (Join-Path $build 'bb-coop-desktop-check.exe') $hwnd
    if($LASTEXITCODE -ne 0){throw 'The isolated test window did not validate.'}
    $fresh=@(& (Join-Path $project 'prepare_bbcoop_fresh_world_qa.ps1') -AnchorHwnd $hwnd)
    $rows=@($fresh|Where-Object {$_ -is [string] -and $_.StartsWith('BB_FRESH_SOURCE_RUN=',[StringComparison]::Ordinal)})
    if($rows.Count -ne 1){throw 'The exact installed package did not prepare a fresh world.'}
    "BB_V4_TEST_LOCAL_WORLD=$($rows[0].Substring('BB_FRESH_SOURCE_RUN='.Length))"
    & $runner -SourceRun $rows[0].Substring('BB_FRESH_SOURCE_RUN='.Length) -AnchorHwnd $hwnd
}
finally{
    if($form){$form.Close();$form.Dispose()}
    if($null -ne $roleBackup){[IO.File]::WriteAllBytes($rolePath,$roleBackup)}
    $cleanup=@($runner,$transfer,$actionProbe);if($checkpointProbeStaged){$cleanup+=$checkpointProbe}
    foreach($f in $cleanup){if(Test-Path -LiteralPath $f -PathType Leaf){Remove-Item -LiteralPath $f}}
}
