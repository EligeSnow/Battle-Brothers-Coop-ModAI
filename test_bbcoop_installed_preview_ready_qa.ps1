[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$FixtureRoot,[switch]$RunGameActions,[switch]$RunCheckpoint,[switch]$RequireCasualty,[switch]$VerifyReportedMap,[switch]$VerifyFullRoute,[switch]$VerifyStockContract,[switch]$RequireMapClick,[switch]$VerifyTacticalClick,[switch]$VerifyCombatInputs,[switch]$VerifyKitActions,[switch]$VerifyAbort,[switch]$VerifyWait,[switch]$VerifyLocationSafety,[switch]$VerifyLocationPlan,[switch]$VerifyLocationMap,[switch]$VerifyLocationAdmission,[switch]$VerifyLocationCombat,[switch]$VerifyLocationWanderers,[switch]$VerifyLocationWorldEntry,[switch]$VerifyLocationStockContract,[ValidateSet('Hit','ShieldMiss')][string]$DepartureVariant,[switch]$VerifyWanderersFromPackage,[string]$ReplaySourceWorld,[switch]$VerifyMarketListing,[switch]$VerifyMarketHandoff,[switch]$FocusNativeTurnIn,[switch]$VerifyMarketApplicationLane,[switch]$VerifyMarketReverse,[switch]$VerifyMarketLiveFacade,[switch]$VerifyMarketShadow,[string]$MarketStockTownSource,[switch]$VerifyLocationTrophyQA,[switch]$VerifyLiveTrophyDriver,[switch]$VerifySharedBanditBootstrap,[switch]$VerifySharedBanditSiege,[switch]$VerifyAuthoredOnlyUi,[switch]$VerifyInstalledV9Candidate,[switch]$VerifyLongClock,[string]$LiveMarketMenuStock,[switch]$ExerciseLiveMarketMenu,[switch]$ExerciseLiveMarketLedger,[string]$LiveContractMenuStock,[switch]$ExerciseLiveContractMenu,[switch]$ExerciseLiveContractSiege,[ValidateSet('Spear','Surcoat','Bolts')][string]$MarketFixtureItem='Spear')
$ErrorActionPreference='Stop'
$combinedV9=$VerifyAuthoredOnlyUi -and $ExerciseLiveContractSiege -and $VerifyLiveTrophyDriver
if($VerifyLongClock -and !$VerifyInstalledV9Candidate){throw 'Long clock proof requires one isolated Preview install.'}
if($VerifyInstalledV9Candidate){
    if($VerifyAuthoredOnlyUi -or $VerifyLiveTrophyDriver -or $ExerciseLiveContractSiege -or $ExerciseLiveMarketMenu){
        throw 'Test the installed candidate with a fresh world and only the shipping feature stages.'
    }
    $RunCheckpoint=$true
}
if($VerifyAuthoredOnlyUi){
    if($LiveMarketMenuStock -or $LiveContractMenuStock -or ($VerifyLiveTrophyDriver -and !$combinedV9) -or
       $VerifySharedBanditBootstrap -or $VerifyMarketHandoff){
        throw 'Run the authored-only menu smoke without other adapters.'
    }
    $RunCheckpoint=$true
}
if($ExerciseLiveMarketLedger){$ExerciseLiveMarketMenu=$true}
if($ExerciseLiveMarketMenu -and !$LiveMarketMenuStock -and !$VerifyAuthoredOnlyUi){throw 'Need the authored native market or the isolated legacy UI fixture.'}
if($VerifyAuthoredOnlyUi -and ($ExerciseLiveMarketLedger -or $LiveMarketMenuStock)){throw 'The authored-market exercise does not permit the legacy market fixture.'}
if($LiveMarketMenuStock){
    if($VerifyMarketListing -or $VerifyMarketHandoff -or $VerifyMarketLiveFacade -or $VerifyMarketShadow -or
       $VerifyLocationStockContract -or $VerifyLocationTrophyQA -or $LiveContractMenuStock){
        throw 'Run ordinary market UI independently.'
    }
    $RunCheckpoint=$true
}
if($ExerciseLiveContractSiege){$ExerciseLiveContractMenu=$true;$VerifySharedBanditSiege=$true}
if($ExerciseLiveContractMenu -and !$LiveContractMenuStock -and !$VerifyAuthoredOnlyUi){throw 'Need the authored event class or the isolated legacy UI fixture.'}
if($VerifyAuthoredOnlyUi -and $LiveContractMenuStock){throw 'The authored event exercise does not permit the legacy fixture.'}
if($VerifyAuthoredOnlyUi -and $ExerciseLiveContractMenu){$RunCheckpoint=$true}
if($LiveContractMenuStock){
    if(!$ExerciseLiveContractSiege -and ($VerifySharedBanditBootstrap -or $VerifySharedBanditSiege) -or $VerifyMarketHandoff -or
       $VerifyMarketShadow -or $VerifyMarketLiveFacade -or $VerifyLocationStockContract -or $VerifyLocationTrophyQA){
        throw 'Run the live contract-menu smoke independently.'
    }
    $RunCheckpoint=$true
}
if($VerifySharedBanditSiege){$VerifySharedBanditBootstrap=$true;$VerifyLocationWorldEntry=$true}
if($VerifySharedBanditBootstrap){
    if($VerifyLocationStockContract -or ($VerifyLocationTrophyQA -and !$combinedV9) -or $VerifyMarketHandoff -or $MarketStockTownSource){
        throw 'Run shared-stock admission separately from other optional witnesses.'
    }
    $RunCheckpoint=$true
}
if($VerifyLiveTrophyDriver){$VerifyLocationTrophyQA=$true}
if($VerifyLocationTrophyQA -and !$combinedV9){$VerifyLocationStockContract=$true;$FocusNativeTurnIn=$true}
if($FocusNativeTurnIn -and !$VerifyLocationStockContract){throw 'Focused payout requires the stock raid QA path.'}
if($VerifyMarketReverse -or $VerifyMarketShadow -or $VerifyMarketLiveFacade -or $MarketStockTownSource){$VerifyMarketApplicationLane=$true}
if($VerifyMarketApplicationLane){$VerifyMarketHandoff=$true}
if($VerifyMarketHandoff){$VerifyMarketListing=$true}
if($VerifyMarketListing){
    if($DepartureVariant -or $VerifyWanderersFromPackage -or $VerifyLocationPlan -or $VerifyLocationMap -or $VerifyLocationAdmission -or
       $VerifyLocationCombat -or $VerifyLocationWanderers -or $VerifyLocationWorldEntry -or $VerifyLocationStockContract){
        throw 'Run the installed stock-market witness independently.'
    }
    $RunCheckpoint=$true
}
if($DepartureVariant){
    if($RunCheckpoint -or $VerifyLocationPlan -or $VerifyLocationMap -or $VerifyLocationAdmission -or
       $VerifyLocationCombat -or $VerifyLocationWanderers -or $VerifyWanderersFromPackage -or $VerifyLocationWorldEntry -or $VerifyLocationStockContract -or
       $RequireCasualty -or $VerifyReportedMap -or $VerifyFullRoute -or $VerifyStockContract -or $VerifyLocationSafety -or
       $RequireMapClick -or $VerifyCombatInputs -or $VerifyKitActions -or $VerifyAbort -or $VerifyWait){
        throw 'The departure mouse check must run alone.'
    }
    $VerifyTacticalClick=$true
}
if($VerifyKitActions){$VerifyCombatInputs=$true}
if($VerifyAbort -or $VerifyWait){$RunGameActions=$true}
if($RequireMapClick){$VerifyStockContract=$true}
if($VerifyStockContract -or $VerifyLocationSafety){$VerifyReportedMap=$true}
if($RequireCasualty -or $VerifyReportedMap){$RunCheckpoint=$true}
if($VerifyLocationWanderers){$VerifyLocationCombat=$true}
if($VerifyWanderersFromPackage){
    if($VerifyLocationPlan -or $VerifyLocationMap -or $VerifyLocationAdmission -or $VerifyLocationCombat -or
       $VerifyLocationWorldEntry -or $VerifyLocationStockContract){
        throw 'Use the installed map observation proof separately from siege tests.'
    }
    $RunCheckpoint=$true
}
if($VerifyLocationCombat){$VerifyLocationAdmission=$true}
if($VerifyLocationAdmission){$VerifyLocationMap=$true}
if($VerifyLocationMap){$VerifyLocationPlan=$true}
if($VerifyLocationStockContract){$VerifyLocationWorldEntry=$true; if($VerifyStockContract){throw "Do not give the host the separate courier fixture first."}}
if($VerifyLocationPlan -or $VerifyLocationWorldEntry){$RunCheckpoint=$true}
if($RunCheckpoint -or $VerifyFullRoute -or $VerifyTacticalClick -or $VerifyCombatInputs){$RunGameActions=$true}
$root=(Resolve-Path -LiteralPath $FixtureRoot).ProviderPath
if((Split-Path -Leaf $root) -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$' -or
   ((Get-Item -LiteralPath $root).Attributes -band [IO.FileAttributes]::ReparsePoint)){
    throw 'Only an isolated installed co-op test copy can be verified.'
}
if(Get-Process BattleBrothers -ErrorAction SilentlyContinue){throw 'Existing game: skip preview verification.'}
$project=Join-Path $root 'local\coop-campaign-1.5.0.15'
$build="$project-build"
$installedLive=Join-Path $project 'scoped-v9-live.marker'
if($VerifyInstalledV9Candidate -ne (Test-Path -LiteralPath $installedLive -PathType Leaf)){
    throw 'The verified candidate test must match the installed v9 marker.'
}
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
$extraProbes=@()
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
if($VerifyLocationPlan){
    $marker='            $idle=[regex]::Matches'
    $proof=$proof.Replace($marker,@"
            if(`$h -match 'LOCATION_PLAN_QA_[A-Z_]+[^<]*'){throw `$Matches[0]}
            `$location=[regex]::Matches(`$h,"COOP_LOCATION_PLAN_PASS role=party_`$s ([^<]+)(?=<)")
            if(`$location.Count -ne 1){continue}
"@+[Environment]::NewLine+$marker)
    $proof=$proof.Replace('$witness+=($mixedProof[0].Groups[1].Value+"|"+$victory[0].Groups[1].Value)','$witness+=($location[0].Groups[1].Value+"|"+$mixedProof[0].Groups[1].Value+"|"+$victory[0].Groups[1].Value)')
}
if($VerifyLocationMap){
    $marker='            $idle=[regex]::Matches'
    $proof=$proof.Replace($marker,@'
            if($h -match 'LOCATION_MAP_QA_[A-Z_]+[^<]*'){throw $Matches[0]}
            $layout=[regex]::Matches($h,"COOP_LOCATION_MAP_PASS role=party_$s ([^<]+)(?=<)")
            if($layout.Count -ne 1){continue}
'@+[Environment]::NewLine+$marker)
    $proof=$proof.Replace('$witness+=($location[0].Groups[1].Value+', '$witness+=($layout[0].Groups[1].Value+"|"+$location[0].Groups[1].Value+')
}
if($VerifyLocationAdmission){
    $marker='            $idle=[regex]::Matches'
    $proof=$proof.Replace($marker,@'
            if($h -match 'LOCATION_ADMISSION_QA_[A-Z_]+[^<]*'){throw $Matches[0]}
            $scopeRaid=[regex]::Matches($h,"COOP_LOCATION_ADMISSION_PASS role=party_$s (encounter=\d+ opponent=\d+)(?=<)")
            if($scopeRaid.Count -ne 1){continue}
'@+[Environment]::NewLine+$marker)
    $proof=$proof.Replace('$witness+=($layout[0].Groups[1].Value+', '$witness+=($scopeRaid[0].Groups[1].Value+"|"+$layout[0].Groups[1].Value+')
}
if($VerifyLocationCombat){
    $proof=$proof.Replace('COOP_LOCATION_MAP_PASS','COOP_LOCATION_SIEGE_SPAWN_PASS')
    $marker='            $idle=[regex]::Matches'
    $proof=$proof.Replace($marker,@"
            if(`$h -match 'LOCATION_SIEGE_(?!SPAWN_PASS\b|COMBAT_PASS\b)[A-Z_]+[^<]*'){throw `$Matches[0]}
            `$combat=[regex]::Matches(`$h,"COOP_LOCATION_SIEGE_COMBAT_PASS role=party_`$s ([^<]+)(?=<)")
            if(`$combat.Count -ne 1){continue}
"@+[Environment]::NewLine+$marker)
    $proof=$proof.Replace('$witness+=($scopeRaid[0].Groups[1].Value+', '$witness+=($combat[0].Groups[1].Value+"|"+$scopeRaid[0].Groups[1].Value+')
}
if($VerifyLocationWanderers -or $VerifyWanderersFromPackage){
    $marker='            $idle=[regex]::Matches'
    $proof=$proof.Replace($marker,@'
            if($h -match 'COOP_WANDERING_NPC_QA_(?:TIMEOUT|SOURCE|SPAWN|MARKER_HAS_AUTHORITY)[^<]*'){throw $Matches[0]}
            if(($s -ceq "A" -and $h -notmatch 'COOP_WANDERING_NPC_QA_HOST_MOVED(?=<)') -or
                ($s -ceq "B" -and $h -notmatch 'COOP_WANDERING_NPC_QA_GUEST_RENDERED allFamilies=1 movedSameMarker=1 inert=1(?=<)')){continue}
'@+[Environment]::NewLine+$marker)
}

if($VerifyLocationWorldEntry){
    $marker='            $idle=[regex]::Matches'
    $proof=$proof.Replace($marker,@"
            if(`$h -match 'LOCATION_ENTRY_QA_[A-Z_]+[^<]*|LOCATION_PILOT_(?:WORLD|SCENE)_NOT_READY'){throw `$Matches[0]}
            `$garrison=[regex]::Matches(`$h,"COOP_LOCATION_SIEGE_SPAWN_PASS role=party_`$s ([^<]+)(?=<)")
            if(`$h -notmatch "COOP_LOCATION_ENTRY_CONFIRMED role=party_`$s(?=<)" -or `$garrison.Count -ne 1){continue}
"@+[Environment]::NewLine+$marker)
    # A full world-entry run can emit another input-ready, idle and mixed
    # roster line for the raid. Those do not invalidate the first encounter.
    $proof=$proof.Replace('$mixedProof.Count -ne 1','$mixedProof.Count -lt 1').
        Replace('$mixedCount.Count -ne 1','$mixedCount.Count -lt 1').
        Replace('$idle.Count -eq 1','$idle.Count -ge 1')
    $proof=$proof.Replace('$witness+=($mixedProof[0].Groups[1].Value+', '$witness+=($garrison[0].Groups[1].Value+"|"+$mixedProof[0].Groups[1].Value+')
}
if($VerifyLocationStockContract -or $combinedV9){
    $marker='            $idle=[regex]::Matches'
    if($VerifyLocationTrophyQA){
        $sheet=@'
            if($h -match 'COOP_TROPHY_RETURN_QA_FROZEN[^<]*|COOP_TROPHY_WORLD_QA_(?:PRECONDITION|SAVE_PRECONDITION|WRITE)(?=<)'){throw $Matches[0]}
            if($h -notmatch "COOP_TROPHY_WORLD_QA_SHADOW_WRITTEN role=party_$s seq=\d+(?=<)"){continue}
            $shadow=Join-Path $folder ("savegames\bbcoop_qa_campaign_journey_"+$s+"_trophy_qa.sav")
            if(!(Test-Path -LiteralPath $shadow -PathType Leaf)){continue}
'@
        if($VerifyLiveTrophyDriver){
            $sheet+=[Environment]::NewLine+'            if([regex]::Matches($h,"COOP_TROPHY_LIVE_NATIVE_HANDOFF role=party_$s(?=<)").Count -ne 1){continue}'
        }
        $proof=$proof.Replace($marker,$sheet+[Environment]::NewLine+$marker)
    }
    else{
    $proof=$proof.Replace($marker,@'
            if($h -match 'STOCK_BANDIT_QA_(?:COULD_NOT|WRONG|PREMATURE|GUEST_CONTRACT|DUPLICATE|STALE|CONTRACT_LOST|NOT_AT|NO_PAYMENT)[^<]*'){throw $Matches[0]}
            if(($s -ceq "A" -and $h -notmatch 'COOP_STOCK_BANDIT_QA_PAID_ONCE contract=\d+ crowns=\d+(?=<)') -or
                ($s -ceq "B" -and $h -notmatch 'COOP_STOCK_BANDIT_QA_GUEST_UNCHANGED contract=\d+ destination=\d+ sharedLootOnly=1(?=<)')){continue}
'@+[Environment]::NewLine+$marker)
    }
    if($VerifyLocationTrophyQA){
        $cpGate='            if($cp.Count -ne 1){continue}'
        $reject='            if($h -match "COOP_TROPHY_(?:LOCATION_QA_(?:EXCEPTION|INIT_FAILED|PROVIDER_FAILED)|RETURN_QA_FROZEN)[^<]*"){throw $Matches[0]}'
        $proof=$proof.Replace($cpGate,$reject+[Environment]::NewLine+$cpGate)
    }
    $proof=$proof.Replace('$cp.Count -ne 1','$cp.Count -lt 2').
        Replace('$victory.Count -eq 1','$victory.Count -eq 2').Replace('$saved.Count -eq 1','$saved.Count -eq 2').
        Replace('$victory[0].Groups[1].Value','$victory[1].Groups[1].Value').Replace('$saved[0].Groups[1].Value','$saved[1].Groups[1].Value')
}
if($DepartureVariant){
    $proof=@"
            if(`$h -match 'COOP_PREVIEW_BATTLE_STOPPED[^<]*|ZOC_FIXTURE_[A-Z_]+'){throw `$Matches[0]}
            `$departure=[regex]::Matches(`$h,"COOP_ZOC_QA_PAIRED_PASS role=party_`$s (variant=$DepartureVariant tile=\d+,\d+ ap=7 fat=\d+ state=[^<]+)(?=<)")
            if(`$departure.Count -eq 1){`$witness+=`$departure[0].Groups[1].Value}
        }
        if(`$witness.Count -eq 2){break}
"@
}
if($VerifyMarketListing){
    $marker='            $idle=[regex]::Matches'
    $proof=$proof.Replace($marker,@'
            if($h -match '\bMARKET_VISIBILITY_QA_[A-Z_]+[^<]*'){throw $Matches[0]}
            if($s -ceq "__MARKET_SELLER__" -and $h -notmatch "COOP_MARKET_VISIBILITY_QA_SOLD role=party_$s nativeStock=1 wallet=1(?=<)"){continue}
            if($s -cne "__MARKET_SELLER__" -and $h -notmatch "COOP_MARKET_VISIBILITY_QA_PEER role=party_$s sameTown=1 listing=[01](?=<)"){continue}
'@+[Environment]::NewLine+$marker)
}
if($VerifyMarketHandoff){
    $marker='            $idle=[regex]::Matches'
    $proof=$proof.Replace($marker,@'
            if($s -ceq "__MARKET_SELLER__" -and $h -notmatch "COOP_MARKET_QA_TRANSFER_CONFIRMED role=party_$s nativeStock=0 sellerPaidOnce=1(?=<)"){continue}
            if($s -cne "__MARKET_SELLER__" -and $h -notmatch "COOP_MARKET_QA_TRANSFER_CONFIRMED role=party_$s sameTown=1 listingBefore=1 listingAfter=0 bought=1(?=<)"){continue}
'@+[Environment]::NewLine+$marker)
}
if($VerifyMarketApplicationLane){
    $marker='            $idle=[regex]::Matches'
    $proof=$proof.Replace($marker,@'
            if($h -notmatch "COOP_MARKET_QA_APPLICATION_ARMED role=party_$s(?=<)"){continue}
'@+ [Environment]::NewLine + $marker)
}
if($MarketStockTownSource){
    $marker='            $idle=[regex]::Matches'
    $snip='            if($s -ceq "__MARKET_SELLER__" -and $h -notmatch "COOP_MARKET_QA_NATIVE_SHOP role=party_$s(?=<)"){continue}'
    $proof=$proof.Replace($marker,$snip+[Environment]::NewLine+$marker)
}
if($VerifyMarketShadow){
    $marker='            $idle=[regex]::Matches'
    $marketProof=[string]::Join([Environment]::NewLine,@(
        '            $matched=[regex]::Matches($h,"COOP_MARKET_QA_SHADOW_WRITTEN role=party_$s (MCS1;[^<]+)(?=<)")',
        '            if($matched.Count -ne 1 -or !(Test-Path -LiteralPath (Join-Path $folder ("savegames\bbcoop_qa_campaign_journey_"+$s+"_market_qa.sav")) -PathType Leaf)){continue}'
    ))
    $proof=$proof.Replace($marker,$marketProof+[Environment]::NewLine+$marker)
}
$proof=$proof.Replace('__MARKET_SELLER__',$(if($VerifyMarketReverse){'B'}else{'A'}))
if($VerifySharedBanditBootstrap){
    $marker='            $idle=[regex]::Matches'
    $snip=@'
            if($h -match 'COOP_SHARED_STOCK_(?:RENDEZVOUS_(?:NOT_AVAILABLE|REFUSED)|BOOTSTRAP_REFUSED)[^<]*'){throw $Matches[0]}
            $shared=[regex]::Matches($h,"COOP_SHARED_STOCK_BOOTSTRAP_READY role=party_$s objective=([^<]+)(?=<)")
            if($shared.Count -ne 1 -or $h -notmatch ("COOP_SHARED_STOCK_BOOTSTRAP_RUNNING role=party_"+$s+" objective="+[regex]::Escape($shared[0].Groups[1].Value)+"(?=<)")){continue}
'@
    if($ExerciseLiveContractSiege){
        $snip='            $shared=[regex]::Matches($h,"COOP_LIVE_CONTRACT_MENU_QA_ACTIVE role=party_$s objective=([^<]+)(?=<)")'+
            [Environment]::NewLine+'            if($shared.Count -ne 1){continue}'
    }
    $proof=$proof.Replace($marker,$snip+[Environment]::NewLine+$marker)
    if($VerifySharedBanditSiege){
        $extra=@"
            `$payout=[regex]::Matches(`$h,"COOP_SHARED_SIEGE_QA_PAID role=party_`$s crowns=[1-9]\d* objective=([^< ]+) encounter=([1-9]\d*)(?=<)")
            if(`$payout.Count -ne 1 -or `$payout[0].Groups[1].Value -cne `$shared[0].Groups[1].Value){continue}
"@
        $proof=$proof.Replace($marker,$extra+[Environment]::NewLine+$marker)
        $proof=$proof.Replace('$cp.Count -ne 1','$cp.Count -lt 2').
            Replace('$victory.Count -eq 1','$victory.Count -eq 2').Replace('$saved.Count -eq 1','$saved.Count -eq 2').
            Replace('$victory[0].Groups[1].Value','$victory[1].Groups[1].Value').Replace('$saved[0].Groups[1].Value','$saved[1].Groups[1].Value')
        $proof=$proof.Replace('$witness+=($garrison[0].Groups[1].Value+', '$witness+=($payout[0].Groups[1].Value+":"+ $payout[0].Groups[2].Value+"|"+$garrison[0].Groups[1].Value+')
    }else{
        $proof=$proof.Replace('$witness+=($mixedProof[0].Groups[1].Value+', '$witness+=($shared[0].Groups[1].Value+"|"+$mixedProof[0].Groups[1].Value+')
    }
}
if($LiveContractMenuStock){
    $marker='            $idle=[regex]::Matches'
    $snip='            if([regex]::Matches($h,"COOP_LIVE_CONTRACT_MENU_READY role=party_$s(?=<)").Count -ne 1){continue}'
    $proof=$proof.Replace($marker,$snip+[Environment]::NewLine+$marker)
    if($ExerciseLiveContractMenu){
        $snip='            if([regex]::Matches($h,"COOP_LIVE_CONTRACT_MENU_QA_ACTIVE role=party_$s objective=contract\.drive_away_bandits,66,100,R,73,85(?=<)").Count -ne 1){continue}'
        $proof=$proof.Replace($marker,$snip+[Environment]::NewLine+$marker)
    }
}
if($LiveMarketMenuStock){
    $marker='            $idle=[regex]::Matches'
    $snip='            if([regex]::Matches($h,"COOP_LIVE_MARKET_MENU_READY role=party_$s(?=<)").Count -ne 1){continue}'
    if($ExerciseLiveMarketMenu){
        $snip+='; if([regex]::Matches($h,"COOP_LIVE_MARKET_MENU_QA_TRADE role=party_$s bothDirections=1 exactStock=1 wallet=1(?=<)").Count -ne 1){continue}'
    }
    if($ExerciseLiveMarketLedger){
        $snip+='; if([regex]::Matches($h,"COOP_MARKET_LEDGER_QA_WRITTEN role=party_$s town=-?\d+,-?\d+(?=<)").Count -ne 1 -or !(Test-Path -LiteralPath (Join-Path $folder ("savegames\bbcoop_qa_campaign_journey_"+$s+"_market_qa.sav")) -PathType Leaf)){continue}'
    }
    $proof=$proof.Replace($marker,$snip+[Environment]::NewLine+$marker)
}
if($VerifyAuthoredOnlyUi){
    $marker='            $idle=[regex]::Matches'
    $snip='            if($h -notmatch "COOP_AUTHORED_CONTRACT_CLASS_READY role=party_$s(?=<)" -or $h -notmatch "COOP_AUTHORED_MARKET_CLASS_READY role=party_$s(?=<)"){continue}'
    if($ExerciseLiveMarketMenu){
        $snip+='; if($h -notmatch "COOP_LIVE_MARKET_MENU_QA_TRADE role=party_$s bothDirections=1 exactStock=1 wallet=1(?=<)"){continue}'
    }
    $proof=$proof.Replace($marker,$snip+[Environment]::NewLine+$marker)
}
if($VerifyInstalledV9Candidate){
    $marker='            $idle=[regex]::Matches'
    $snip=@'
            if($h -notmatch "COOP_AUTHORED_CONTRACT_CLASS_READY role=party_$s(?=<)" -or
                $h -notmatch "COOP_AUTHORED_MARKET_CLASS_READY role=party_$s(?=<)"){continue}
            $seq=[regex]::Match($cp[0].Value,' seq=(\d+) ').Groups[1].Value
            if(!$seq -or !(Test-Path -LiteralPath (Join-Path $folder ("savegames\bbcoop_qa_campaign_journey_"+$s+"_v9_"+$seq+".sav")) -PathType Leaf)){continue}
'@
    if($VerifyLongClock){
        $snip+='; if($h -notmatch "COOP_LONG_CLOCK_FIXTURE_READY role=party_$s tick=73(?=<)"){continue}'
    }
    $proof=$proof.Replace($marker,$snip+[Environment]::NewLine+$marker)
}
$proof=$proof.Replace('$verifyLocationSafe',$(if($VerifyLocationSafety){'$true'}else{'$false'}))
$code=[regex]::Replace($old,$needle,[Text.RegularExpressions.MatchEvaluator]{param($m) $proof})
if($VerifySharedBanditSiege){
    $poll='        $witness=@()'
    if([regex]::Matches($code,[regex]::Escape($poll)).Count -ne 1){throw 'Missing shared-siege lifecycle monitor seam.'}
    $guard=[string]::Join([Environment]::NewLine,@(
        '        foreach($isolated in @($a,$b)){',
        '            $stamp=Get-Content -Raw -LiteralPath (Join-Path $isolated ''manifest.json'')|ConvertFrom-Json',
        '            $game=Get-Process -Id $stamp.pid -ErrorAction SilentlyContinue',
        '            if(!$game -or $game.HasExited){throw "Shared-siege role $($stamp.role) exited before proof."}',
        '        }'
    ))
    $code=$code.Replace($poll,$guard+[Environment]::NewLine+$poll)
}
if($RequireMapClick -or $VerifyTacticalClick){
    $before=' -JourneyAgreementDemo -SessionTag $room'
    if([regex]::Matches($code,[regex]::Escape($before)).Count -ne 2){throw 'Expected two isolated role launches'}
    $code=$code.Replace($before,' -Visible -JourneyAgreementDemo -SessionTag $room')
}
$code=$code.Replace('    $end=(Get-Date).AddSeconds(125)',$(if($RequireMapClick -or $VerifyTacticalClick){'    $bothReady=$null; $end=(Get-Date).AddSeconds(460)'}elseif($VerifyLocationStockContract -or $VerifySharedBanditSiege){'    $bothReady=$null; $end=(Get-Date).AddSeconds(700)'}elseif($mixed){'    $bothReady=$null; $end=(Get-Date).AddSeconds(245)'}else{'    $bothReady=$null; $end=(Get-Date).AddSeconds(160)'}))
$code=$code.Replace('BB_SIMPLE_LAN_FULL_CYCLE=PASS secure handoff, world transfer, common battle and separate agreed saves',
    $(if($RequireCasualty){'BB_PREVIEW_PAIRED_CASUALTY_CHECKPOINT=PASS'}elseif($combinedV9 -and $ExerciseLiveMarketMenu){'BB_COOP_AUTHORED_MARKET_CONTRACT_TROPHY=PASS'}elseif($combinedV9){'BB_COOP_AUTHORED_CONTRACT_TROPHY=PASS'}elseif($ExerciseLiveContractSiege){'BB_COOP_LIVE_CONTRACT_MENU_PAYOUT=PASS'}elseif($VerifySharedBanditSiege){'BB_COOP_PREVIEW_SHARED_STOCK_PAYOUT=PASS'}elseif($VerifySharedBanditBootstrap){'BB_COOP_PREVIEW_SHARED_STOCK_ACTIVATION=PASS'}elseif($ExerciseLiveContractMenu){'BB_COOP_LIVE_CONTRACT_MENU_ACTIVATION=PASS'}elseif($LiveContractMenuStock){'BB_COOP_LIVE_CONTRACT_MENU_SMOKE=PASS'}elseif($VerifyAuthoredOnlyUi -and $ExerciseLiveMarketMenu){'BB_COOP_AUTHORED_STOCK_MARKET_TRADE=PASS'}elseif($VerifyAuthoredOnlyUi){'BB_COOP_AUTHORED_ONLY_UI_SMOKE=PASS'}elseif($ExerciseLiveMarketLedger){'BB_COOP_LIVE_MARKET_LEDGER_SHADOW=PASS'}elseif($ExerciseLiveMarketMenu){'BB_COOP_LIVE_MARKET_MENU_TRADE=PASS'}elseif($LiveMarketMenuStock){'BB_COOP_LIVE_MARKET_MENU_SMOKE=PASS'}elseif($VerifyLiveTrophyDriver){'BB_COOP_LIVE_TROPHY_NATIVE_SHADOW=PASS'}elseif($VerifyLocationTrophyQA){'BB_PREVIEW_LOCATION_TROPHY_SHADOW=PASS'}elseif($MarketStockTownSource){'BB_PREVIEW_MARKET_NATIVE_SHOP=PASS'}elseif($VerifyMarketLiveFacade){'BB_PREVIEW_MARKET_LIVE_TRANSPORT=PASS'}elseif($VerifyMarketShadow){'BB_PREVIEW_MARKET_SHADOW_WRITTEN=PASS'}elseif($VerifyMarketReverse){'BB_PREVIEW_MARKET_REVERSE=PASS'}elseif($VerifyMarketApplicationLane){'BB_PREVIEW_MARKET_APPLICATION_LANE=PASS'}elseif($VerifyLongClock){'BB_COOP_LONG_CLOCK_CHECKPOINT=PASS'}elseif($VerifyInstalledV9Candidate){'BB_COOP_V9_INSTALLED_FRESH_ROLES=PASS'}elseif($RunCheckpoint){'BB_PREVIEW_PAIRED_CHECKPOINT=PASS'}elseif($RunGameActions){'BB_V4_INSTALLED_PREVIEW_BATTLE=PASS'}else{'BB_V4_INSTALLED_PREVIEW_READY=PASS'}))
$form=$null
try{
    [IO.File]::WriteAllText($runner,$code)
    [IO.File]::Copy((Join-Path $source 'start_bootstrap_transfer_qa.ps1'),$transfer,$false)
    if($RunGameActions){
        $roleBackup=[IO.File]::ReadAllBytes($rolePath)
        $launch=[IO.File]::ReadAllText($rolePath).Replace([string][char]13,'')
        if($VerifyInstalledV9Candidate){
            # Only modify this quarantined role-script copy and restore it in
            # finally. The actual installer continues to reject loopback.
            $guard='if(!$Private -or !$ManualDemo){throw ''Live v9 only starts the verified manual LAN path.''}'
            if([regex]::Matches($launch,[regex]::Escape($guard)).Count -ne 1){
                throw 'Missing release-only route in the isolated copy.'
            }
            $launch=$launch.Replace($guard,'if($Private){throw ''This harness may only use split loopback.''}')
        }
        $seam='    & (Join-Path $PSScriptRoot ''update_campaign_scoped_preview_runtime_qa.ps1'') $mod'
        if([regex]::Matches($launch,[regex]::Escape($seam)).Count -ne 1){throw 'Could not place the isolated input probe.'}
        [IO.File]::Copy((Join-Path $source 'test_bbcoop_installed_preview_action_overlay_qa.ps1'),$actionProbe,$false)
        $launch=$launch.Replace($seam,$seam+[Environment]::NewLine+
            ('    & (Join-Path $PSScriptRoot ''test_bbcoop_installed_preview_action_overlay_qa.ps1'') $mod'+$(if($RequireCasualty){' -RequireCasualty'}else{''})+$(if($VerifyReportedMap){' -VerifyReportedMap'}else{''})+$(if($VerifyFullRoute){' -VerifyFullRoute'}else{''})+$(if($VerifyStockContract){' -VerifyStockContract'}else{''})+$(if($RequireMapClick){' -RequireMapClick'}else{''})+$(if($VerifyTacticalClick){' -VerifyTacticalClick'}else{''})+$(if($VerifyCombatInputs){' -VerifyCombatInputs'}else{''})+$(if($VerifyKitActions){' -VerifyKitActions'}else{''})+$(if($VerifyAbort){' -VerifyAbort'}else{''})+$(if($VerifyWait){' -VerifyWait'}else{''})+$(if($VerifyLocationSafety){' -VerifyLocationSafety'}else{''})+$(if($VerifyLocationStockContract -or $VerifySharedBanditSiege){' -VerifyRaidContract'}else{''})+$(if($FocusNativeTurnIn -or $VerifySharedBanditSiege){' -FocusNativeTurnIn'}else{''})))
        if($VerifyMarketListing){
            $marketProbe=Join-Path $project 'test_bbcoop_market_stock_visibility_overlay_qa.ps1'
            $marketSource=Join-Path $project 'src\scripts\coop_market_stock_probe.nut'
            [IO.File]::Copy((Join-Path $source 'test_bbcoop_market_stock_visibility_overlay_qa.ps1'),$marketProbe,$false)
            $extraProbes+=@($marketProbe)
            [IO.File]::Copy((Join-Path $source 'src\scripts\coop_market_stock_probe.nut'),$marketSource,$false)
            foreach($name in @('coop_market_item_codec.nut','coop_market_sale_observer.nut','coop_market_native_purchase.nut')){
                $file=Join-Path $project "src\scripts\$name"
                [IO.File]::Copy((Join-Path $source "src\scripts\$name"),$file,$false)
                $extraProbes+= $file
            }
            $extraProbes+=@($marketSource)
            if($MarketStockTownSource){
                $stock=(Resolve-Path -LiteralPath $MarketStockTownSource).ProviderPath
                $module="src\scripts\coop_market_native_shop.nut"
                foreach($name in @('stage_bbcoop_market_native_shop_qa.ps1',$module)){
                    $file=Join-Path $project $name
                    [IO.File]::Copy((Join-Path $source $name),$file,$false)
                    $extraProbes+= $file
                }
                $stockArg=' -StockTownSource '''+$stock.Replace("'","''")+''''
            }else{$stockArg=''}
            $saveProbe=''
            if($VerifyMarketShadow){
                foreach($name in @('stage_bbcoop_market_shadow_qa.ps1','src\scripts\coop_market_checkpoint_receipt.nut')){
                    $file=Join-Path $project $name
                    [IO.File]::Copy((Join-Path $source $name),$file,$false)
                    $extraProbes+=$file
                }
                $saveProbe=[Environment]::NewLine+'    & (Join-Path $PSScriptRoot ''stage_bbcoop_market_shadow_qa.ps1'') -Mod $mod'
            }
            $launch=$launch.Replace($seam,$seam+[Environment]::NewLine+
              ('    & (Join-Path $PSScriptRoot ''test_bbcoop_market_stock_visibility_overlay_qa.ps1'') -Mod $mod'+
                $(if($VerifyMarketHandoff){' -ShareSale'}else{''})+$(if($VerifyMarketApplicationLane){' -ApplicationLane'}else{''})+$(if($VerifyMarketReverse){' -ReverseTrade'}else{''})+$(if($VerifyMarketLiveFacade){' -LiveFacade'}else{''})+$stockArg+' -FixtureItem '+$MarketFixtureItem+$saveProbe))
        }
        if($DepartureVariant){
            if(!(Test-Path -LiteralPath (Join-Path $project 'scoped-v9-departure.marker') -PathType Leaf)){
                throw 'Install the v9 departure candidate into the isolated fixture first.'
            }
            $probe=Join-Path $project 'test_bbcoop_disengage_overlay_qa.ps1'
            [IO.File]::Copy((Join-Path $source 'test_bbcoop_disengage_overlay_qa.ps1'),$probe,$false)
            $extraProbes+=@($probe)
            $rows=@($launch -split "\r?\n" | Where-Object { $_ -like '*PSScriptRoot*test_bbcoop_installed_preview_action_overlay_qa.ps1*' })
            if($rows.Count -ne 1){throw 'Missing unique installed tactical test injection.'}
            $call='    & (Join-Path $PSScriptRoot ''test_bbcoop_disengage_overlay_qa.ps1'') -Mod $mod -Variant '+$DepartureVariant
            $launch=$launch.Replace($rows[0],$rows[0]+[Environment]::NewLine+$call)
        }
        if($VerifyLocationCombat){
            $launch=$launch.Replace($seam,$seam+[Environment]::NewLine+
              ('    & (Join-Path $PSScriptRoot ''test_bbcoop_location_combat_overlay_qa.ps1'') $mod'+$(if($VerifyLocationWanderers){' -VerifyWanderers'}else{''})))
        }
        if($VerifyLocationWorldEntry){
            $launch=$launch.Replace($seam,$seam+[Environment]::NewLine+
              ('    & (Join-Path $PSScriptRoot ''test_bbcoop_location_map_entry_qa.ps1'') $mod'+$(if($VerifyLocationStockContract){[Environment]::NewLine+'    & (Join-Path $PSScriptRoot ''test_bbcoop_location_stock_contract_qa.ps1'') $mod'+$(if($VerifyLocationTrophyQA){' -TrophyFixture'}else{''})}else{''})))
        }
        if($VerifySharedBanditBootstrap -and !$ExerciseLiveContractSiege){
            $mods=@('coop_shared_bandit_rendezvous_qa.nut','coop_shared_bandit_bootstrap_qa.nut',
                'coop_shared_bandit_contract.nut','coop_shared_bandit_contract_wire.nut',
                'coop_shared_bandit_acceptance.nut','coop_shared_bandit_event_overlay.nut',
                'coop_shared_bandit_application_provider.nut','coop_location_encounter_plan.nut')
            foreach($name in @('stage_bbcoop_shared_bandit_rendezvous_qa.ps1')+@($mods|ForEach-Object{"src\scripts\$_"})){
                $from=Join-Path $source $name
                $to=Join-Path $project $name
                if(!(Test-Path -LiteralPath $to)){
                    [IO.File]::Copy($from,$to,$false)
                    $extraProbes+= $to
                }elseif((Get-FileHash -LiteralPath $from).Hash -cne (Get-FileHash -LiteralPath $to).Hash){
                    throw 'An existing contract fixture script differs from the tested source.'
                }
            }
            $resume='        & (Join-Path $PSScriptRoot ''update_campaign_scoped_resume_overlay_qa.ps1'') (Join-Path $mod ''scripts\states\world_state.nut'')'
            if([regex]::Matches($launch,[regex]::Escape($resume)).Count -ne 1){throw 'Missing isolated resume patch for the contract trial.'}
            $finish=''
            if($VerifySharedBanditSiege){
                $stage='stage_bbcoop_shared_bandit_siege_qa.ps1'
                $stageTo=Join-Path $project $stage
                [IO.File]::Copy((Join-Path $source $stage),$stageTo,$false)
                $extraProbes+=$stageTo
                $finish=[Environment]::NewLine+'        & (Join-Path $PSScriptRoot ''stage_bbcoop_shared_bandit_siege_qa.ps1'') -Mod $mod'
            }
            $launch=$launch.Replace($resume,$resume+[Environment]::NewLine+
                '        & (Join-Path $PSScriptRoot ''stage_bbcoop_shared_bandit_rendezvous_qa.ps1'') -Mod $mod'+$finish)
        }
        if($VerifyAuthoredOnlyUi){
            $inputs=@('stage_bbcoop_authored_only_ui_qa.ps1')+@(@(
                'coop_live_contract_event_screen.nut','coop_live_market_shop_screen.nut','coop_live_market_town_screen.nut',
                'coop_live_application_mux.nut','coop_contract_event_view.nut','coop_contract_live_transport.nut',
                'coop_shared_bandit_ui_controller.nut','coop_shared_bandit_contract.nut','coop_shared_bandit_contract_wire.nut',
                'coop_shared_bandit_acceptance.nut','coop_shared_bandit_event_overlay.nut',
                'coop_shared_bandit_application_provider.nut','coop_location_encounter_plan.nut',
                'coop_market_live_runtime.nut','coop_market_live_wire.nut','coop_market_item_codec.nut',
                'coop_market_seller_escrow.nut','coop_market_sale_observer.nut','coop_market_resale.nut',
                'coop_market_live_view.nut','coop_market_live_host.nut','coop_market_live_guest.nut',
                'coop_market_native_purchase.nut','coop_market_ledger_storage.nut','coop_market_escrow_storage.nut'
            )|ForEach-Object{"src\scripts\$_"})
            foreach($name in $inputs){
                $from=Join-Path $source $name
                $to=Join-Path $project $name
                if(!(Test-Path -LiteralPath $to)){
                    [IO.File]::Copy($from,$to,$false)
                    $extraProbes+=$to
                }elseif((Get-FileHash -LiteralPath $from).Hash -cne (Get-FileHash -LiteralPath $to).Hash){
                    throw 'An existing authored UI script differs from the tested source.'
                }
            }
            $resume='        & (Join-Path $PSScriptRoot ''update_campaign_scoped_resume_overlay_qa.ps1'') (Join-Path $mod ''scripts\states\world_state.nut'')'
            if([regex]::Matches($launch,[regex]::Escape($resume)).Count -ne 1){throw 'Missing isolated authored UI seam.'}
            $call='        & (Join-Path $PSScriptRoot ''stage_bbcoop_authored_only_ui_qa.ps1'') -Mod $mod'
            if($ExerciseLiveMarketMenu){
                $probe='src\scripts\coop_market_menu_live_probe.nut'
                $to=Join-Path $project $probe
                if(Test-Path -LiteralPath $to){throw 'An unrelated market probe already exists.'}
                [IO.File]::Copy((Join-Path $source $probe),$to,$false)
                $extraProbes+=$to
                $call+=' -ExerciseMarket'
            }
            if($ExerciseLiveContractMenu){
                $names=@('src\scripts\coop_contract_menu_live_probe.nut','src\scripts\coop_shared_bandit_bootstrap_qa.nut')
                if($ExerciseLiveContractSiege){$names+='stage_bbcoop_shared_bandit_siege_qa.ps1'}
                foreach($probe in $names){
                    $to=Join-Path $project $probe
                    if(!(Test-Path -LiteralPath $to)){
                        [IO.File]::Copy((Join-Path $source $probe),$to,$false)
                        $extraProbes+=$to
                    }elseif((Get-FileHash -LiteralPath (Join-Path $source $probe)).Hash -cne (Get-FileHash -LiteralPath $to).Hash){
                        throw 'An existing contract fixture differs.'
                    }
                }
                $call+=' -ExerciseContract'
                if($ExerciseLiveContractSiege){
                    $call+=[Environment]::NewLine+'        & (Join-Path $PSScriptRoot ''stage_bbcoop_shared_bandit_siege_qa.ps1'') -Mod $mod -UseLiveMenu'
                }
            }
            $launch=$launch.Replace($resume,$resume+[Environment]::NewLine+$call)
        }
        if($LiveMarketMenuStock){
            $shop=(Resolve-Path -LiteralPath $LiveMarketMenuStock).ProviderPath
            $inputs=@('stage_bbcoop_live_market_menu_qa.ps1','src\ui\coop_market_partner_goods.js',
                'src\ui\coop_market_shop_integration.js','src\ui\coop_market_partner_goods.css')+@(@(
                'coop_live_application_mux.nut','coop_market_live_runtime.nut','coop_market_live_wire.nut',
                'coop_market_item_codec.nut','coop_market_seller_escrow.nut','coop_market_sale_observer.nut',
                'coop_market_resale.nut','coop_market_live_view.nut','coop_market_live_host.nut','coop_market_live_guest.nut',
                'coop_market_native_purchase.nut','coop_market_ledger_storage.nut','coop_market_escrow_storage.nut'
            )|ForEach-Object{"src\scripts\$_"})
            if($ExerciseLiveMarketMenu){$inputs+='src\scripts\coop_market_menu_live_probe.nut'}
            if($ExerciseLiveMarketLedger){$inputs+='src\scripts\coop_market_checkpoint_receipt.nut'}
            foreach($name in $inputs){
                $from=Join-Path $source $name
                $to=Join-Path $project $name
                if(!(Test-Path -LiteralPath $to)){
                    $parent=Split-Path -Parent $to
                    if(!(Test-Path -LiteralPath $parent)){[IO.Directory]::CreateDirectory($parent)|Out-Null}
                    [IO.File]::Copy($from,$to,$false)
                    $extraProbes+=$to
                }elseif((Get-FileHash -LiteralPath $from).Hash -cne (Get-FileHash -LiteralPath $to).Hash){
                    throw 'An existing live market-menu script differs from the tested source.'
                }
            }
            $resume='        & (Join-Path $PSScriptRoot ''update_campaign_scoped_resume_overlay_qa.ps1'') (Join-Path $mod ''scripts\states\world_state.nut'')'
            if([regex]::Matches($launch,[regex]::Escape($resume)).Count -ne 1){throw 'Missing isolated market menu smoke seam.'}
            $call='        & (Join-Path $PSScriptRoot ''stage_bbcoop_live_market_menu_qa.ps1'') -Mod $mod -StockShop '''+$shop.Replace("'","''")+''''
            if($ExerciseLiveMarketMenu){$call+=' -Exercise'}
            if($ExerciseLiveMarketLedger){$call+=' -LedgerShadow'}
            $launch=$launch.Replace($resume,$resume+[Environment]::NewLine+$call)
        }
        if($LiveContractMenuStock){
            $event=(Resolve-Path -LiteralPath $LiveContractMenuStock).ProviderPath
            $inputs=@('stage_bbcoop_live_contract_menu_qa.ps1')+@(@(
                'coop_live_application_mux.nut','coop_contract_live_transport.nut','coop_contract_event_view.nut',
                'coop_shared_bandit_ui_controller.nut','coop_shared_bandit_contract.nut','coop_shared_bandit_contract_wire.nut',
                'coop_shared_bandit_acceptance.nut','coop_shared_bandit_event_overlay.nut',
                'coop_shared_bandit_application_provider.nut','coop_location_encounter_plan.nut'
            )|ForEach-Object{"src\scripts\$_"})
            if($ExerciseLiveContractMenu){$inputs+=@('src\scripts\coop_contract_menu_live_probe.nut','src\scripts\coop_shared_bandit_bootstrap_qa.nut')}
            if($ExerciseLiveContractSiege){$inputs+='stage_bbcoop_shared_bandit_siege_qa.ps1'}
            foreach($name in $inputs){
                $from=Join-Path $source $name
                $to=Join-Path $project $name
                if(!(Test-Path -LiteralPath $to)){
                    [IO.File]::Copy($from,$to,$false)
                    $extraProbes+=$to
                }elseif((Get-FileHash -LiteralPath $from).Hash -cne (Get-FileHash -LiteralPath $to).Hash){
                    throw 'An existing live contract-menu script differs from the tested source.'
                }
            }
            $resume='        & (Join-Path $PSScriptRoot ''update_campaign_scoped_resume_overlay_qa.ps1'') (Join-Path $mod ''scripts\states\world_state.nut'')'
            if([regex]::Matches($launch,[regex]::Escape($resume)).Count -ne 1){throw 'Missing isolated menu smoke seam.'}
            $call='        & (Join-Path $PSScriptRoot ''stage_bbcoop_live_contract_menu_qa.ps1'') -Mod $mod -StockEvent '''+$event.Replace("'","''")+''''
            if($ExerciseLiveContractMenu){$call+=' -Exercise'}
            if($ExerciseLiveContractSiege){
                $call+=[Environment]::NewLine+'        & (Join-Path $PSScriptRoot ''stage_bbcoop_shared_bandit_siege_qa.ps1'') -Mod $mod -UseLiveMenu'
            }
            $launch=$launch.Replace($resume,$resume+[Environment]::NewLine+$call)
        }
        if($VerifyLocationTrophyQA){
            $init=@('stage_bbcoop_item_claim_location_qa.ps1','stage_bbcoop_item_claim_phase_qa.ps1',
                'stage_bbcoop_item_claim_screen_qa.ps1','stage_bbcoop_item_claim_world_handoff_qa.ps1')
            $modules=@('coop_item_claim_location_qa.nut','coop_item_claim_stock_factory.nut',
                'coop_item_claim_native_provider.nut','coop_item_claim_live_bind.nut',
                'coop_item_claim_projection_wire.nut','coop_item_claim_world_deposit.nut',
                'coop_item_claim_phase.nut','coop_item_claim_wire.nut','coop_item_trophy_split.nut',
                'coop_item_claim_ledger.nut','coop_item_claim_screen.nut','coop_item_claim_result_screen.nut')
            if($VerifyLiveTrophyDriver){
                $modules+=@('coop_trophy_live_exercise_qa.nut','coop_trophy_live_runtime.nut','coop_trophy_live_deposit.nut',
                    'coop_item_trophy_screen_driver.nut','coop_item_claim_production_ledger.nut',
                    'coop_item_trophy_lifecycle.nut','coop_item_trophy_receipt.nut','coop_trophy_live_agreement.nut',
                    'coop_live_application_mux.nut')
            }
            foreach($name in $init+@($modules|ForEach-Object{"src\scripts\$_"})){
                $from=Join-Path $source $name
                $to=Join-Path $project $name
                if(!(Test-Path -LiteralPath $to)){
                    [IO.File]::Copy($from,$to,$false)
                    $extraProbes+= $to
                }elseif((Get-FileHash -LiteralPath $from).Hash -cne (Get-FileHash -LiteralPath $to).Hash){
                    throw 'An existing trophy fixture script differs from the tested source.'
                }
            }
            $resume='        & (Join-Path $PSScriptRoot ''update_campaign_scoped_resume_overlay_qa.ps1'') (Join-Path $mod ''scripts\states\world_state.nut'')'
            if([regex]::Matches($launch,[regex]::Escape($resume)).Count -ne 1){throw 'Missing isolated resume patch for the trophy trial.'}
            $call='        & (Join-Path $PSScriptRoot ''stage_bbcoop_item_claim_location_qa.ps1'') -Mod $mod -FixtureItems'
            if($VerifyLiveTrophyDriver){$call+=' -UseLiveDriver'}
            $launch=$launch.Replace($resume,$resume+[Environment]::NewLine+$call)
        }
        if($VerifyLocationPlan){
            $launch=$launch.Replace($seam,$seam+[Environment]::NewLine+
              ('    & (Join-Path $PSScriptRoot ''test_bbcoop_location_plan_overlay_qa.ps1'') $mod'+$(if($VerifyLocationMap){' -VerifyMap'}else{''})+$(if($VerifyLocationAdmission){' -VerifyAdmission'}else{''})))
        }
        if($VerifyLocationWanderers -or $VerifyWanderersFromPackage){
            if($VerifyWanderersFromPackage){
                if(!(Test-Path -LiteralPath (Join-Path $project 'scoped-v9-wanderers.marker') -PathType Leaf)){
                    throw 'Install the v9 map observation candidate into the isolated fixture first.'
                }
                $witnessProbe=Join-Path $project 'test_bbcoop_live_wanderers_observation_overlay_qa.ps1'
                [IO.File]::Copy((Join-Path $source 'test_bbcoop_live_wanderers_observation_overlay_qa.ps1'),$witnessProbe,$false)
                $extraProbes+=@($witnessProbe)
            }
            $checkWanderer='    & (Join-Path $PSScriptRoot ''test_bbcoop_live_wanderers_observation_overlay_qa.ps1'') $mod'
            if(Test-Path -LiteralPath (Join-Path $project 'scoped-v9-wanderers.marker')){
                $stockWanderer='        & (Join-Path $PSScriptRoot ''update_campaign_live_wanderers_overlay_qa.ps1'') $mod'
                if([regex]::Matches($launch,[regex]::Escape($stockWanderer)).Count -ne 1){
                    throw 'Map observation must be staged by the candidate role script.'
                }
                $launch=$launch.Replace($stockWanderer,$stockWanderer+[Environment]::NewLine+$checkWanderer)
            }else{
                $launch=$launch.Replace($seam,$seam+[Environment]::NewLine+
                  '    & (Join-Path $PSScriptRoot ''update_campaign_live_wanderers_overlay_qa.ps1'') $mod'+[Environment]::NewLine+
                  $checkWanderer)
            }
        }
        if($RunCheckpoint -and !$nativeCheckpoint){
            [IO.File]::Copy((Join-Path $source 'update_campaign_scoped_resume_overlay_qa.ps1'),$checkpointProbe,$false)
            $checkpointProbeStaged=$true
            $launch=$launch.Replace($seam,$seam+[Environment]::NewLine+
                '    & (Join-Path $PSScriptRoot ''update_campaign_scoped_resume_overlay_qa.ps1'') (Join-Path $mod ''scripts\states\world_state.nut'')')
        }
        if($VerifyLongClock){
            $leaf='test_bbcoop_long_clock_checkpoint_overlay_qa.ps1'
            $dst=Join-Path $project $leaf
            [IO.File]::Copy((Join-Path $source $leaf),$dst,$false)
            $extraProbes+=$dst
            $seam='            & (Join-Path $PSScriptRoot ''stage_bbcoop_live_trophies.ps1'') -Mod $mod'
            if([regex]::Matches($launch,[regex]::Escape($seam)).Count -ne 1){throw 'No checkpoint stage for long clock.'}
            $call='            & (Join-Path $PSScriptRoot '''+$leaf+''') -Mod $mod'
            $launch=$launch.Replace($seam,$seam+[Environment]::NewLine+$call)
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
    if($ReplaySourceWorld){
        if(!$VerifyLocationStockContract -and !$VerifySharedBanditBootstrap -and !$VerifyMarketApplicationLane -and !$LiveContractMenuStock -and !$LiveMarketMenuStock -and !$VerifyAuthoredOnlyUi -and !$VerifyInstalledV9Candidate){throw 'Replay is only supported for stock siege, shared contracts, or the isolated application-lane market regression.'}
        $run=Get-Item -LiteralPath (Resolve-Path -LiteralPath $ReplaySourceWorld).ProviderPath
        $expected=Join-Path $build 'qa-runs'
        if(!$run.PSIsContainer -or $run.Parent.FullName -cne $expected -or
           $run.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[0-9]{4}$' -or
           ($run.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
           ($run.Parent.Attributes -band [IO.FileAttributes]::ReparsePoint)){
            throw 'Replay only an exact generated source world from this isolated QA install.'
        }
        $testWorld=$run.FullName
    }else{
        $fresh=@(& (Join-Path $project 'prepare_bbcoop_fresh_world_qa.ps1') -AnchorHwnd $hwnd)
        $rows=@($fresh|Where-Object {$_ -is [string] -and $_.StartsWith('BB_FRESH_SOURCE_RUN=',[StringComparison]::Ordinal)})
        if($rows.Count -ne 1){throw 'The exact installed package did not prepare a fresh world.'}
        $testWorld=$rows[0].Substring('BB_FRESH_SOURCE_RUN='.Length)
    }
    "BB_V4_TEST_LOCAL_WORLD=$testWorld"
    & $runner -SourceRun $testWorld -AnchorHwnd $hwnd
}
finally{
    if($form){$form.Close();$form.Dispose()}
    if($null -ne $roleBackup){[IO.File]::WriteAllBytes($rolePath,$roleBackup)}
    $cleanup=@($runner,$transfer,$actionProbe)+$extraProbes;if($checkpointProbeStaged){$cleanup+=$checkpointProbe}
    foreach($f in $cleanup){if(Test-Path -LiteralPath $f -PathType Leaf){Remove-Item -LiteralPath $f}}
}
