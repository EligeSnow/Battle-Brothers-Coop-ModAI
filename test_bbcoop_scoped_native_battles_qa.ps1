[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$FixtureRoot,
      [Parameter(Mandatory=$true)][string]$SourceRun,
      [Parameter(Mandatory=$true)][string]$FixtureBridge,
      [switch]$Reinforcement,
      [switch]$Arena,
      [switch]$Tournament,
      [switch]$WorldGate,
      [switch]$Intent,
      [switch]$Dynamic,
      [switch]$ScopedWin,
      [switch]$Payout,
      [switch]$MixedEnemies,
      [switch]$Step,
      [switch]$Handoff,
      [switch]$MapClick,
      [switch]$HostileMarkers,
      [switch]$Pursuit,
      [switch]$GuestMelee,
      [switch]$UnifiedControls,
      [switch]$ActionChannel,
      [switch]$ScopedAI,
      [switch]$ActionGuestMove,
      [switch]$RuntimeDriver,
      [switch]$MovingPursuit,
      [switch]$RuntimeRanged,
      [switch]$DriverPayout,
      [switch]$FlowPayout,
      [switch]$RuntimeRetreat,
      [switch]$RetreatOutcome,
      [switch]$CompanyWithdraw,
      [switch]$IndependentAfterWithdraw,
      [switch]$ConsecutiveAI,
      [switch]$LiveWorldReinforcement,
      [switch]$LiveWorldReinforceAfterMove,
      [switch]$LiveWorldReinforceGuestAction,
      [switch]$QuietReinforcement,
      [ValidatePattern('^[0-9A-F]{64}$')][string]$ApprovedFixtureBridgeSha256)
$ErrorActionPreference='Stop'
$ProgressPreference='SilentlyContinue'
if($Tournament){$Arena=$true}
if($Payout){$ScopedWin=$true}
if($MixedEnemies -and $ScopedWin){throw 'Mixed enemy fixture does not use the one-strike outcome.'}
if($IndependentAfterWithdraw){$CompanyWithdraw=$true; $HostileMarkers=$true}
if($CompanyWithdraw -and $RetreatOutcome){throw 'Select one withdrawal fixture.'}
if($CompanyWithdraw){$RuntimeRetreat=$true}
if($RetreatOutcome){$RuntimeRetreat=$true; $Pursuit=$true}
if($RuntimeRetreat){$RuntimeDriver=$true}
if($RuntimeRetreat -and ($FlowPayout -or $DriverPayout -or $RuntimeRanged)){throw 'Select the retreat test independently.'}
if($FlowPayout){$DriverPayout=$true}
if($DriverPayout){$RuntimeRanged=$true; $Pursuit=$true}
if($RuntimeRanged){$RuntimeDriver=$true}
if($RuntimeDriver){$ScopedAI=$true}
if($ConsecutiveAI){
    if($RuntimeDriver -or $RuntimeRetreat -or $RuntimeRanged){throw 'Use the consecutive AI fixture independently.'}
    $ScopedAI=$true
}
if($ScopedAI -and $ActionGuestMove){throw 'Select one action-channel fixture.'}
if($ScopedAI -or $ActionGuestMove){$ActionChannel=$true}
if($ActionChannel){$UnifiedControls=$true}
if($UnifiedControls){$GuestMelee=$true}
if($GuestMelee){$Handoff=$true}
if($Handoff){$Step=$true}
if($MixedEnemies -and $Step){throw 'Select the independent step fixture.'}
if($Step -and $ScopedWin){throw 'The step fixture does not use the one-strike outcome.'}
if($MixedEnemies -or $Step){$Dynamic=$true}
if($ScopedWin){$Dynamic=$true}
if($MovingPursuit){$Pursuit=$true}
if($Pursuit){$HostileMarkers=$true}
if($HostileMarkers){$MapClick=$true}
if($LiveWorldReinforceGuestAction){$LiveWorldReinforceAfterMove=$true}
if($LiveWorldReinforceAfterMove){$LiveWorldReinforcement=$true}
if($LiveWorldReinforcement){
    if($MapClick -or $ScopedWin -or $Step -or $MixedEnemies){throw 'Select the native reinforcement fixture independently.'}
    $Dynamic=$true
}
if($QuietReinforcement){
    if(!$LiveWorldReinforcement -or !$ApprovedFixtureBridgeSha256 -or
       (Get-FileHash -LiteralPath $FixtureBridge).Hash -cne $ApprovedFixtureBridgeSha256 -or
       (Get-PSDrive C).Free -lt 36GB){throw 'Quiet reinforcement requires the pinned test bridge and disk reserve.'}
}
if($MapClick){$Dynamic=$true}
if($Dynamic){$Intent=$true}
if($Intent){$WorldGate=$true}
if(($Reinforcement -and $Arena) -or ($WorldGate -and ($Reinforcement -or $Arena))){
    throw 'Select a single QA scenario.'
}
$root=(Resolve-Path -LiteralPath $FixtureRoot).ProviderPath
if((Split-Path -Leaf $root) -notmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$' -or
   ((Get-Item -LiteralPath $root).Attributes -band [IO.FileAttributes]::ReparsePoint)){
    throw 'Provide a disposable GUI regression installation, not the normal game.'
}
if(Get-Process BattleBrothers -ErrorAction SilentlyContinue){throw 'Existing game: skip local test'}
$source=Join-Path $root 'local\coop-campaign-1.5.0.15'
$build=Join-Path $root 'local\coop-campaign-1.5.0.15-build'
$sourceRunPath=(Resolve-Path -LiteralPath $SourceRun).ProviderPath
if((Split-Path -Parent $sourceRunPath) -cne (Join-Path $build 'qa-runs')){
    throw 'The seed run must be in the isolated QA installation.'
}
foreach($d in @($source,$build)){
    $record=Get-Item -LiteralPath $d
    if(!$record.PSIsContainer -or ($record.Attributes -band [IO.FileAttributes]::ReparsePoint)){
        throw 'An isolated fixture directory was redirected.'
    }
}
$changed=@{}
function Stage([string]$File,[byte[]]$New) {
    if($changed.ContainsKey($File)){throw 'A test file was staged twice'}
    $existing=Get-Item -LiteralPath $File -ErrorAction SilentlyContinue
    if($existing -and ($existing.PSIsContainer -or ($existing.Attributes -band [IO.FileAttributes]::ReparsePoint))){
        throw 'A staged path must be a regular file.'
    }
    $changed[$File]=if($existing){,[IO.File]::ReadAllBytes($File)}else{$null}
    [IO.File]::WriteAllBytes($File,$New)
}
function StageCopy([string]$Relative) {
    Stage (Join-Path $source $Relative) ([IO.File]::ReadAllBytes((Join-Path $PSScriptRoot $Relative)))
}
function StageText([string]$File,[string]$Text) {
    Stage $File ([Text.UTF8Encoding]::new($false).GetBytes($Text))
}
$form=$null
try {
    if($QuietReinforcement){
        StageCopy 'start_bootstrap_transfer_qa.ps1'
        StageCopy 'stage_bbcoop_world_role_hud.ps1'
    }
    $bridge=Join-Path $build 'bb-coop-bridge.dll'
    Stage $bridge ([IO.File]::ReadAllBytes((Resolve-Path -LiteralPath $FixtureBridge).ProviderPath))
    if((Get-FileHash -LiteralPath $bridge).Hash -cne (Get-FileHash -LiteralPath $FixtureBridge).Hash){
        throw 'Fixture bridge staging mismatch'
    }
    foreach($file in @('update_campaign_encounter_cancel_overlay_qa.ps1','update_campaign_tactical_ownership_ui_qa.ps1','update_campaign_retreat_guard_qa.ps1','update_campaign_shared_pause_ui_qa.ps1','update_campaign_harbor_sync_qa.ps1','get_bbcoop_build_fingerprint.ps1','update_campaign_scoped_encounter_overlay_qa.ps1')){
        StageCopy $file
    }
    $scenario='src\scripts\scenarios\tactical\coop_scoped_battle_fixture.nut'
    Stage (Join-Path $source 'coop_scoped_battle_fixture.nut') ([IO.File]::ReadAllBytes((Join-Path $PSScriptRoot $scenario)))
    Stage (Join-Path $source 'coop_encounter_snapshot.nut') ([IO.File]::ReadAllBytes((Join-Path $PSScriptRoot 'src\scripts\coop_encounter_snapshot.nut')))
    if($Reinforcement) {
        StageCopy 'update_campaign_scoped_reinforcement_overlay_qa.ps1'
        $planner='src\scripts\coop_reinforcement_deployment.nut'
        Stage (Join-Path $source 'coop_reinforcement_deployment.nut') ([IO.File]::ReadAllBytes((Join-Path $PSScriptRoot $planner)))
    }
    if($Arena) {
        StageCopy 'update_campaign_scoped_arena_overlay_qa.ps1'
        foreach($leaf in @('coop_arena_native_entry.nut','coop_arena_fixture.nut')){
            Stage (Join-Path $source $leaf) ([IO.File]::ReadAllBytes((Join-Path $PSScriptRoot "src\scripts\$leaf")))
        }
    }
    if($WorldGate){
        StageCopy 'test_bbcoop_world_combat_admission_overlay_qa.ps1'
        if($Intent){StageCopy 'test_bbcoop_world_encounter_intent_overlay_qa.ps1'}
        if($Dynamic){StageCopy 'test_bbcoop_dynamic_world_battle_overlay_qa.ps1'}
        if($LiveWorldReinforcement){
            StageCopy 'test_bbcoop_live_world_reinforcement_overlay_qa.ps1'
            if($LiveWorldReinforceAfterMove){
                StageCopy 'test_bbcoop_live_reinforcement_opening_overlay_qa.ps1'
                $replayModule='coop_scoped_native_step.nut'
                Stage (Join-Path $source $replayModule) ([IO.File]::ReadAllBytes((Join-Path $PSScriptRoot "src\scripts\$replayModule")))
            }
            if($LiveWorldReinforceGuestAction){
                StageCopy 'test_bbcoop_live_reinforcement_guest_action_overlay_qa.ps1'
                foreach($actual in @('coop_scoped_turn_handoff.nut','coop_scoped_melee_order.nut','coop_scoped_player_controls.nut',
                    'coop_scoped_action_channel.nut','coop_scoped_battle_driver.nut','coop_scoped_ai_turn.nut','coop_campaign_enemy_turn_qa.nut')){
                    Stage (Join-Path $source $actual) ([IO.File]::ReadAllBytes((Join-Path $PSScriptRoot "src\scripts\$actual")))
                }
            }
            foreach($leaf in 'coop_reinforcement_deployment.nut','coop_guest_world_attack.nut'){
                Stage (Join-Path $source $leaf) ([IO.File]::ReadAllBytes((Join-Path $PSScriptRoot "src\scripts\$leaf")))
            }
        }
        if($MapClick){
            StageCopy 'test_bbcoop_world_map_click_overlay_qa.ps1'
            Stage (Join-Path $source 'coop_guest_world_attack.nut') ([IO.File]::ReadAllBytes((Join-Path $PSScriptRoot 'src\scripts\coop_guest_world_attack.nut')))
        }
        if($HostileMarkers){
            StageCopy 'test_bbcoop_hostile_world_markers_overlay_qa.ps1'
            foreach($leaf in @('coop_hostile_world_markers.nut','coop_remote_hostile_marker.nut')){
                Stage (Join-Path $source $leaf) ([IO.File]::ReadAllBytes((Join-Path $PSScriptRoot "src\scripts\$leaf")))
            }
        }
        if($Step){
            StageCopy 'test_bbcoop_scoped_native_step_overlay_qa.ps1'
            Stage (Join-Path $source 'coop_scoped_native_step.nut') ([IO.File]::ReadAllBytes((Join-Path $PSScriptRoot 'src\scripts\coop_scoped_native_step.nut')))
        }
        if($Handoff) {
            StageCopy 'test_bbcoop_scoped_handoff_overlay_qa.ps1'
            Stage (Join-Path $source 'coop_scoped_turn_handoff.nut') ([IO.File]::ReadAllBytes((Join-Path $PSScriptRoot 'src\scripts\coop_scoped_turn_handoff.nut')))
        }
        if($GuestMelee){
            StageCopy 'test_bbcoop_scoped_guest_melee_overlay_qa.ps1'
            Stage (Join-Path $source 'coop_scoped_melee_order.nut') ([IO.File]::ReadAllBytes((Join-Path $PSScriptRoot 'src\scripts\coop_scoped_melee_order.nut')))
        }
        if($UnifiedControls){
            StageCopy 'test_bbcoop_scoped_unified_controls_overlay_qa.ps1'
            Stage (Join-Path $source 'coop_scoped_player_controls.nut') ([IO.File]::ReadAllBytes((Join-Path $PSScriptRoot 'src\scripts\coop_scoped_player_controls.nut')))
        }
        if($ActionChannel){
            StageCopy 'test_bbcoop_scoped_action_channel_overlay_qa.ps1'
            Stage (Join-Path $source 'coop_scoped_action_channel.nut') ([IO.File]::ReadAllBytes((Join-Path $PSScriptRoot 'src\scripts\coop_scoped_action_channel.nut')))
        }
        if($ActionGuestMove){ StageCopy 'test_bbcoop_scoped_action_guest_move_overlay_qa.ps1' }
        if($ScopedAI){
            StageCopy 'test_bbcoop_scoped_ai_overlay_qa.ps1'
            foreach($leaf in @('coop_scoped_ai_turn.nut','coop_campaign_enemy_turn_qa.nut')){
                Stage (Join-Path $source $leaf) ([IO.File]::ReadAllBytes((Join-Path $PSScriptRoot "src\scripts\$leaf")))
            }
        }
        if($RuntimeDriver){
            StageCopy 'test_bbcoop_scoped_runtime_driver_overlay_qa.ps1'
            Stage (Join-Path $source 'coop_scoped_battle_driver.nut') ([IO.File]::ReadAllBytes((Join-Path $PSScriptRoot 'src\scripts\coop_scoped_battle_driver.nut')))
        }
        if($RuntimeRanged){StageCopy 'test_bbcoop_scoped_runtime_ranged_overlay_qa.ps1'}
        if($DriverPayout -or $RetreatOutcome){
            StageCopy 'test_bbcoop_scoped_driver_payout_overlay_qa.ps1'
            foreach($leaf in @('coop_scoped_survivor_state.nut','coop_scoped_campaign_payout.nut','coop_tactical_gear_result.nut')){
                Stage (Join-Path $source $leaf) ([IO.File]::ReadAllBytes((Join-Path $PSScriptRoot "src\scripts\$leaf")))
            }
        }
        if($FlowPayout -or $RetreatOutcome){
            StageCopy 'test_bbcoop_scoped_flow_payout_overlay_qa.ps1'
            Stage (Join-Path $source 'coop_scoped_victory_flow.nut') ([IO.File]::ReadAllBytes((Join-Path $PSScriptRoot 'src\scripts\coop_scoped_victory_flow.nut')))
        }
        if($RuntimeRetreat){
            StageCopy 'test_bbcoop_scoped_runtime_retreat_overlay_qa.ps1'
            foreach($leaf in @('coop_scoped_retreat_order.nut','coop_retreat_admission.nut','coop_retreat_exit.nut')){
                Stage (Join-Path $source $leaf) ([IO.File]::ReadAllBytes((Join-Path $PSScriptRoot "src\scripts\$leaf")))
            }
        }
        if($RetreatOutcome){StageCopy 'test_bbcoop_scoped_retreat_outcome_overlay_qa.ps1'}
        if($CompanyWithdraw){
            StageCopy 'test_bbcoop_company_withdrawal_overlay_qa.ps1'
            foreach($leaf in @('coop_scoped_company_withdrawal.nut','coop_retreat_world_settlement.nut')){
                Stage (Join-Path $source $leaf) ([IO.File]::ReadAllBytes((Join-Path $PSScriptRoot "src\scripts\$leaf")))
            }
        }
        if($IndependentAfterWithdraw){ StageCopy 'test_bbcoop_independent_after_withdrawal_overlay_qa.ps1' }
        if($MixedEnemies){
            StageCopy 'test_bbcoop_mixed_enemy_overlay_qa.ps1'
            Stage (Join-Path $source 'coop_hostile_troop_manifest.nut') ([IO.File]::ReadAllBytes((Join-Path $PSScriptRoot 'src\scripts\coop_hostile_troop_manifest.nut')))
        }
        if($ScopedWin){StageCopy 'test_bbcoop_scoped_victory_overlay_qa.ps1'}
        if($Payout){
            StageCopy 'test_bbcoop_scoped_payout_overlay_qa.ps1'
            Stage (Join-Path $source 'coop_scoped_campaign_payout.nut') ([IO.File]::ReadAllBytes((Join-Path $PSScriptRoot 'src\scripts\coop_scoped_campaign_payout.nut')))
        }
        Stage (Join-Path $source 'coop_world_combat_admission.nut') ([IO.File]::ReadAllBytes((Join-Path $PSScriptRoot 'src\scripts\coop_world_combat_admission.nut')))
    }
    if($MovingPursuit){ StageCopy 'test_bbcoop_world_moving_pursuit_overlay_qa.ps1' }
    if($Pursuit){
        StageCopy 'test_bbcoop_world_pursuit_overlay_qa.ps1'
        Stage (Join-Path $source 'coop_world_pursuit.nut') ([IO.File]::ReadAllBytes((Join-Path $PSScriptRoot 'src\scripts\coop_world_pursuit.nut')))
    }
    $start=Join-Path $PSScriptRoot 'start_bbcoop_role_qa.ps1'
    $content=[IO.File]::ReadAllText($start)
    $anchor='    & (Join-Path $PSScriptRoot ''update_campaign_journey_agreement_overlay_qa.ps1'') $world'
    if([regex]::Matches($content,[regex]::Escape($anchor)).Count -ne 1){throw 'Fixture launcher seam missing'}
    $extra='    & (Join-Path $PSScriptRoot ''update_campaign_scoped_encounter_overlay_qa.ps1'') $mod'
    if($Reinforcement) {
        $extra+=[Environment]::NewLine+'    & (Join-Path $PSScriptRoot ''update_campaign_scoped_reinforcement_overlay_qa.ps1'') $mod'
    }
    if($Arena) {
        $extra+=[Environment]::NewLine+'    & (Join-Path $PSScriptRoot ''update_campaign_scoped_arena_overlay_qa.ps1'') $mod'
        if($Tournament){$extra+=' -Tournament'}
    }
    if($WorldGate){
        $extra='    & (Join-Path $PSScriptRoot ''test_bbcoop_world_combat_admission_overlay_qa.ps1'') $mod'
        if($Intent){
            $extra+=[Environment]::NewLine+'    & (Join-Path $PSScriptRoot ''test_bbcoop_world_encounter_intent_overlay_qa.ps1'') $mod'
        }
        if($Dynamic){
            $extra+=[Environment]::NewLine+'    & (Join-Path $PSScriptRoot ''test_bbcoop_dynamic_world_battle_overlay_qa.ps1'') $mod'
        }
        if($LiveWorldReinforcement){
            $extra+=[Environment]::NewLine+'    & (Join-Path $PSScriptRoot ''test_bbcoop_live_world_reinforcement_overlay_qa.ps1'') $mod'
            if($QuietReinforcement){$extra+=' -VisibleNotice'}
            if($LiveWorldReinforceAfterMove){
                $extra+=[Environment]::NewLine+'    & (Join-Path $PSScriptRoot ''test_bbcoop_live_reinforcement_opening_overlay_qa.ps1'') $mod'
            }
            if($LiveWorldReinforceGuestAction){
                $extra+=[Environment]::NewLine+'    & (Join-Path $PSScriptRoot ''test_bbcoop_live_reinforcement_guest_action_overlay_qa.ps1'') $mod'
                if($QuietReinforcement){$extra+=' -AllGuestSteps'}
            }
        }
        if($MapClick){
            $extra+=[Environment]::NewLine+'    & (Join-Path $PSScriptRoot ''test_bbcoop_world_map_click_overlay_qa.ps1'') $mod'
        }
        if($HostileMarkers){
            $extra+=[Environment]::NewLine+'    & (Join-Path $PSScriptRoot ''test_bbcoop_hostile_world_markers_overlay_qa.ps1'') $mod'
        }
        if($Pursuit){
            $extra+=[Environment]::NewLine+'    & (Join-Path $PSScriptRoot ''test_bbcoop_world_pursuit_overlay_qa.ps1'') $mod'
        }
        if($Step){
            $extra+=[Environment]::NewLine+'    & (Join-Path $PSScriptRoot ''test_bbcoop_scoped_native_step_overlay_qa.ps1'') $mod'
        }
        if($Handoff) {
            $extra+=[Environment]::NewLine+'    & (Join-Path $PSScriptRoot ''test_bbcoop_scoped_handoff_overlay_qa.ps1'') $mod'
        }
        if($GuestMelee){
            $extra+=[Environment]::NewLine+'    & (Join-Path $PSScriptRoot ''test_bbcoop_scoped_guest_melee_overlay_qa.ps1'') $mod'
        }
        if($UnifiedControls){
            $extra+=[Environment]::NewLine+'    & (Join-Path $PSScriptRoot ''test_bbcoop_scoped_unified_controls_overlay_qa.ps1'') $mod'
        }
        if($ActionChannel){
            $extra+=[Environment]::NewLine+'    & (Join-Path $PSScriptRoot ''test_bbcoop_scoped_action_channel_overlay_qa.ps1'') $mod'
        }
        if($ActionGuestMove){
            $extra+=[Environment]::NewLine+'    & (Join-Path $PSScriptRoot ''test_bbcoop_scoped_action_guest_move_overlay_qa.ps1'') $mod'
        }
        if($ScopedAI){
            $extra+=[Environment]::NewLine+'    & (Join-Path $PSScriptRoot ''test_bbcoop_scoped_ai_overlay_qa.ps1'') $mod'+$(if($ConsecutiveAI){' -Consecutive'}else{''})
        }
        if($RuntimeDriver){
            $extra+=[Environment]::NewLine+'    & (Join-Path $PSScriptRoot ''test_bbcoop_scoped_runtime_driver_overlay_qa.ps1'') $mod'
        }
        if($RuntimeRanged){
            $extra+=[Environment]::NewLine+'    & (Join-Path $PSScriptRoot ''test_bbcoop_scoped_runtime_ranged_overlay_qa.ps1'') $mod'
        }
        if($DriverPayout){
            $extra+=[Environment]::NewLine+'    & (Join-Path $PSScriptRoot ''test_bbcoop_scoped_driver_payout_overlay_qa.ps1'') $mod'
        }
        if($FlowPayout){
            $extra+=[Environment]::NewLine+'    & (Join-Path $PSScriptRoot ''test_bbcoop_scoped_flow_payout_overlay_qa.ps1'') $mod'
        }
        if($RuntimeRetreat){
            $extra+=[Environment]::NewLine+'    & (Join-Path $PSScriptRoot ''test_bbcoop_scoped_runtime_retreat_overlay_qa.ps1'') $mod'
        }
        if($RetreatOutcome){
            $extra+=[Environment]::NewLine+'    & (Join-Path $PSScriptRoot ''test_bbcoop_scoped_driver_payout_overlay_qa.ps1'') $mod'
            $extra+=[Environment]::NewLine+'    & (Join-Path $PSScriptRoot ''test_bbcoop_scoped_flow_payout_overlay_qa.ps1'') $mod'
            $extra+=[Environment]::NewLine+'    & (Join-Path $PSScriptRoot ''test_bbcoop_scoped_retreat_outcome_overlay_qa.ps1'') $mod'
        }
        if($CompanyWithdraw){
            $extra+=[Environment]::NewLine+'    & (Join-Path $PSScriptRoot ''test_bbcoop_company_withdrawal_overlay_qa.ps1'') $mod'
        }
        if($IndependentAfterWithdraw){
            $extra+=[Environment]::NewLine+'    & (Join-Path $PSScriptRoot ''test_bbcoop_independent_after_withdrawal_overlay_qa.ps1'') $mod'
        }
        if($MixedEnemies){
            $extra+=[Environment]::NewLine+'    & (Join-Path $PSScriptRoot ''test_bbcoop_mixed_enemy_overlay_qa.ps1'') $mod'
        }
        if($ScopedWin){
            $extra+=[Environment]::NewLine+'    & (Join-Path $PSScriptRoot ''test_bbcoop_scoped_victory_overlay_qa.ps1'') $mod'
        }
        if($MovingPursuit){
            $extra+=[Environment]::NewLine+'    & (Join-Path $PSScriptRoot ''test_bbcoop_world_moving_pursuit_overlay_qa.ps1'') $mod'
        }
        if($Payout){
            $extra+=[Environment]::NewLine+'    & (Join-Path $PSScriptRoot ''test_bbcoop_scoped_payout_overlay_qa.ps1'') $mod'
        }
    }
    if($QuietReinforcement){
        if($content -notmatch '--minimized'){throw 'Quiet role launcher seam missing'}
        # The regression image also carries the general preview overlay. Its
        # installer would stage the same encounter twice; route only the quiet
        # disposable journey pair to the separate reinforcement overlay.
        $scope='if ($ReviewedScenario -and (Test-Path -LiteralPath $scopeMarker -PathType Leaf)){'
        $net='if(Test-Path -LiteralPath (Join-Path $PSScriptRoot ''scoped-v9-net-ai-preview.marker'') -PathType Leaf){'
        foreach($seam in @($scope,$net)){
            if([regex]::Matches($content,[regex]::Escape($seam)).Count -ne 1){throw 'Isolated scenario selection seam missing'}
        }
        $testOnly='!($JourneyAgreementDemo -and !$Private -and !$ManualDemo -and !$Visible)'
        $content=$content.Replace($scope,'if ('+$testOnly+' -and $ReviewedScenario -and (Test-Path -LiteralPath $scopeMarker -PathType Leaf)){')
        $content=$content.Replace($net,'if('+$testOnly+' -and (Test-Path -LiteralPath (Join-Path $PSScriptRoot ''scoped-v9-net-ai-preview.marker'') -PathType Leaf)){')
        $extra+=[Environment]::NewLine+@'
    $audio=Join-Path $mod 'scripts\config\coop_qa_autostart.nut'
    $silent=@"
foreach(qaChannel in [-1,0,1,2])
{
    this.Settings.setSoundVolume(qaChannel,0.0);
    if(this.Settings.getSoundVolume(qaChannel)!=0.0) throw "BB_COOP_QA_SOUND_NOT_MUTED";
}
this.logInfo("BB_COOP_QA_SOUND_MUTED isolated profile");
"@
    [IO.File]::WriteAllText($audio,$silent+[char]10+[IO.File]::ReadAllText($audio),[Text.UTF8Encoding]::new($false))
    & (Join-Path $PSScriptRoot 'stage_bbcoop_world_role_hud.ps1') -Mod $mod -Witness -TacticalNotice
'@
    }
    StageText (Join-Path $source 'start_bbcoop_role_qa.ps1') ($content.Replace($anchor,$anchor+[Environment]::NewLine+$extra))

    $code=[IO.File]::ReadAllText((Join-Path $PSScriptRoot 'verify_bbcoop_lan_full_cycle_qa.ps1'))
    $needle='(?s)            \$return=\[regex\]::Matches.*?        if\(\$witness\.Count -eq 2\)\{break\}'
    if([regex]::Matches($code,$needle).Count -ne 1){throw 'Fixture verifier seam missing'}
    $replacement=@'
            if($h -match '\bSCOPED_QA_[A-Z_]+|the index [^<]* does not exist'){
                throw $Matches[0]
            }
            if($h -notmatch "COOP_E1_QA_DECODED role=party_$s encounter=\d+(?=<)"){continue}
            $both="COOP_SCOPED_QA_LIVE role=party_$s "
            if($s -ceq "A" -and $h -match ($both+"encounter=4101 opponent=5101") -and
               $h -match "COOP_SCOPED_QA_NATIVE_VICTORY encounter=4101 opponent=5101" -and
               $h -match "COOP_SCOPED_QA_HOST_WORLD other=4102 opponent=5102"){
                $witness+="separate"
            }
            if($s -ceq "B" -and $h -match ($both+"encounter=4102 opponent=5102") -and
               $h -match "COOP_SCOPED_QA_GUEST_REMAINED encounter=4102 opponent=5102 hp=37"){
                $witness+="separate"
            }
        }
        if($witness.Count -eq 2){break}
'@
    if($Reinforcement) {
        $replacement=@'
            if($h -match '\bREINFORCE_QA_[A-Z_]+|the index [^<]* does not exist'){
                throw $Matches[0]
            }
            $proof=[regex]::Matches($h, "COOP_REINFORCE_QA_DEPLOYED role=party_$s (RF1;[^<]+)(?=<)")
            if($proof.Count -eq 1 -and (($s -ceq "B" -and $h -match "COOP_REINFORCE_QA_WORLD_INTENT role=party_B") -or
                ($s -ceq "A" -and $h -match "COOP_REINFORCE_QA_ACTIVE encounter=4101 nextOwner=party_A" -and
                 $h -match "COOP_REINFORCE_QA_HOST_VERIFIED encounter=4101"))){
                $witness+=$proof[0].Groups[1].Value
            }
        }
        if($witness.Count -eq 2){break}
'@
    }
    if($Arena) {
        $replacement=@'
            if($h -match '\bARENA_QA_[A-Z_]+|the index [^<]* does not exist'){
                throw $Matches[0]
            }
            $proof=[regex]::Matches($h, "COOP_ARENA_QA_ENTERED role=party_$s (AR1;[^<]+)(?=<)")
            if($proof.Count -eq 1 -and $h -match "COOP_ARENA_QA_VICTORY role=party_$s(?=<)" -and
                $h -match "COOP_ARENA_QA_WORLD role=party_$s reward=0(?=<)"){
                $witness+=$proof[0].Groups[1].Value
            }
        }
        if($witness.Count -eq 2){break}
'@
    }
    if($Dynamic){
        $replacement=@'
            if($h -match '\bDYNAMIC_QA_[A-Z_]+|the index [^<]* does not exist'){throw $Matches[0]}
            $controller=if($s -ceq "A"){1}else{0}
            $proof=[regex]::Matches($h,"COOP_DYNAMIC_QA_READY role=party_$s localControls=$controller (DYN1;[^<]+)(?=<)")
            if($proof.Count -eq 1 -and ($s -ceq "B" -or
                ($h -match 'COOP_DYNAMIC_QA_HOST_ADMITTED encounter=\d+ opponent=\d+(?=<)'))){
                $witness+=$proof[0].Groups[1].Value
            }
        }
        if($witness.Count -eq 2){break}
'@
    }
    if($MapClick){
        $selection=@'
            if($h -match '\bMAP_CLICK_QA_[A-Z_]+'){throw $Matches[0]}
            if($s -ceq "B" -and $h -notmatch 'COOP_MAP_CLICK_QA_SELECTED role=party_B(?=<)'){continue}
'@
        $at='            $controller=if($s -ceq "A"){1}else{0}'
        $replacement=$replacement.Replace($at,$selection+[Environment]::NewLine+$at)
    }
    if($HostileMarkers){
        $markerProof=@'
            if($h -match '\bHOSTILE_MAP_QA_[A-Z_]+'){throw $Matches[0]}
            if($s -ceq "A" -and ($h -notmatch 'COOP_HOSTILE_MAP_QA_HOST count=2 seq=1(?=<)' -or
               $h -notmatch 'COOP_HOSTILE_MAP_QA_HOST count=2 seq=2(?=<)')){continue}
            if($s -ceq "B" -and $h -notmatch 'COOP_HOSTILE_MAP_QA_GUEST count=2 moved=1 primary=unchanged(?=<)'){continue}
'@
        $at='            $controller=if($s -ceq "A"){1}else{0}'
        if($MovingPursuit){$markerProof=$markerProof.Replace('seq=2','seq=3').Replace('primary=unchanged','primary=updated')}
        $replacement=$replacement.Replace($at,$markerProof+[Environment]::NewLine+$at)
    }
    if($Pursuit){
        $pursuitProof=@'
            if($h -match '\bPURSUIT_QA_[A-Z_]+'){throw $Matches[0]}
            if($s -ceq "A" -and $h -notmatch 'COOP_PURSUIT_QA_HOST_RESUMED(?=<)'){continue}
            if($s -ceq "B" -and ($h -notmatch 'COOP_PURSUIT_QA_GUEST_STILL_PAUSED(?=<)' -or
               $h -notmatch 'COOP_PURSUIT_QA_GUEST_ARRIVED x=-?\d+ y=-?\d+(?=<)')){continue}
'@
        $at='            $controller=if($s -ceq "A"){1}else{0}'
        if($MovingPursuit){
            $pursuitProof+=[Environment]::NewLine+@'
            if($h -match '\bPURSUIT_MOVE_QA_[A-Z_]+'){throw $Matches[0]}
            if($s -ceq "A" -and $h -notmatch 'COOP_PURSUIT_MOVE_QA_HOST_CHANGED x=-?\d+ y=-?\d+(?=<)'){continue}
            if($s -ceq "B" -and $h -notmatch 'COOP_PURSUIT_MOVE_QA_REROUTED from=-?\d+,-?\d+ to=-?\d+,-?\d+(?=<)'){continue}
'@
        }
        $replacement=$replacement.Replace($at,$pursuitProof+[Environment]::NewLine+$at)
    }
    if($ScopedWin){
        $replacement=@'
            if($h -match '\bSCOPED_END_QA_[A-Z_]+|the index [^<]* does not exist'){throw $Matches[0]}
            $won=[regex]::Matches($h,"COOP_SCOPED_END_QA_VICTORY role=party_$s (WV1;[^<]+)(?=<)")
            $returned=[regex]::Matches($h,"COOP_SCOPED_END_QA_WORLD role=party_$s payout=0 (WV1;[^<]+)(?=<)")
            if($won.Count -eq 1 -and $returned.Count -eq 1 -and $returned[0].Index -gt $won[0].Index -and
               $won[0].Groups[1].Value -ceq $returned[0].Groups[1].Value -and ($s -ceq "B" -or
               $h -match 'COOP_SCOPED_END_QA_CONFIRMED scope=\d+(?=<)')){
                $witness+=$won[0].Groups[1].Value
            }
        }
        if($witness.Count -eq 2){break}
'@
    }
    if($Payout){
        $replacement=@'
            if($h -match '\bSCOPED_PAYOUT_QA_[A-Z_]+|\bSCOPED_END_QA_[A-Z_]+|the index [^<]* does not exist'){throw $Matches[0]}
            $share=if($s -ceq "A"){"11,2,2,1"}else{"17,2,1,1"}
            $paidMoney=if($s -ceq "A"){11}else{17}
            $won=[regex]::Matches($h,"COOP_SCOPED_END_QA_VICTORY role=party_$s (WV1;[^<]+)(?=<)")
            $paid=[regex]::Matches($h,"COOP_SCOPED_PAYOUT_QA_WORLD role=party_$s share=$share money=(\d+):(\d+) (WV1;[^<]+)(?=<)")
            $save=Join-Path $folder "savegames\bbcoop_qa_scoped_result_$s.sav"
            if($won.Count -eq 1 -and $paid.Count -eq 1 -and $paid[0].Index -gt $won[0].Index -and
               $won[0].Groups[1].Value -ceq $paid[0].Groups[3].Value -and
               ([int]$paid[0].Groups[2].Value - [int]$paid[0].Groups[1].Value) -eq $paidMoney -and
               (Test-Path -LiteralPath $save -PathType Leaf)){
                $witness+=$won[0].Groups[1].Value
            }
        }
        if($witness.Count -eq 2){break}
'@
    }
    if($MovingPursuit -and $Payout){throw 'Select the moving pursuit test independently.'}
    if($Pursuit -and $Payout){
        $extraProof=@'
            if($s -ceq "A" -and $h -notmatch 'COOP_PURSUIT_QA_HOST_RESUMED(?=<)'){continue}
            if($s -ceq "B" -and ($h -notmatch 'COOP_PURSUIT_QA_GUEST_ARRIVED x=-?\d+ y=-?\d+(?=<)' -or
               $h -notmatch 'COOP_SCOPED_PAYOUT_QA_MARKERS restored=1 retired=1(?=<)')){continue}
'@
        $replacement=$replacement.Replace('            $share=if($s', $extraProof+[Environment]::NewLine+'            $share=if($s')
    }
    if($MixedEnemies){
        $replacement=@'
            if($h -match '\bMIXED_ENEMY_QA_[A-Z_]+|the index [^<]* does not exist'){throw $Matches[0]}
            $mix=[regex]::Matches($h,"COOP_MIXED_ENEMY_QA_READY role=party_$s (MIX1;[^<]+)(?=<)")
            if($mix.Count -eq 1){$witness+=$mix[0].Groups[1].Value}
        }
        if($witness.Count -eq 2){break}
'@
    }
    if($Step){
        $replacement=@'
            if($h -match '\bSCOPED_STEP_QA_[A-Z_]+|scoped-step-travel|scoped-step-arrival|the index [^<]* does not exist'){throw $Matches[0]}
            $move=[regex]::Matches($h,"COOP_SCOPED_STEP_QA_APPLIED role=party_$s (STEP1;[^<]+)(?=<)")
            if($move.Count -eq 1){$witness+=$move[0].Groups[1].Value}
        }
        if($witness.Count -eq 2){break}
'@
    }
    if($Handoff){
        $replacement=@'
            if($h -match '\bSCOPED_HANDOFF_QA_[A-Z_]+|\bSCOPED_STEP_QA_[A-Z_]+|scoped-step-travel|scoped-step-arrival|the index [^<]* does not exist'){throw $Matches[0]}
            $next=[regex]::Matches($h,"COOP_SCOPED_HANDOFF_QA_OWNER role=party_$s next=party_B:1 epoch=2(?=<)")
            $move=[regex]::Matches($h,"COOP_SCOPED_HANDOFF_QA_GUEST_STEP role=party_$s (HAND1;[^<]+)(?=<)")
            if($next.Count -eq 1 -and $move.Count -eq 1 -and $next[0].Index -lt $move[0].Index){
                $witness+=$move[0].Groups[1].Value
            }
        }
        if($witness.Count -eq 2){break}
'@
    }
    if($GuestMelee){
        $replacement=@'
            if($h -match '\bSCOPED_MELEE_QA_[A-Z_]+|\bSCOPED_HANDOFF_QA_[A-Z_]+|the index [^<]* does not exist'){throw $Matches[0]}
            $next=[regex]::Matches($h,"COOP_SCOPED_HANDOFF_QA_OWNER role=party_$s next=party_B:1 epoch=2(?=<)")
            $hit=[regex]::Matches($h,"COOP_SCOPED_MELEE_QA_HIT role=party_$s (MELEE1;[^<]+)(?=<)")
            if($next.Count -eq 1 -and $hit.Count -eq 1 -and $next[0].Index -lt $hit[0].Index){
                $witness+=$hit[0].Groups[1].Value
            }
        }
        if($witness.Count -eq 2){break}
'@
    }
    if($ActionChannel){
        $replacement=@'
            if($h -match '\bSCOPED_ACTION_QA_[A-Z_]+|\bscoped-action-[\w-]+|the index [^<]* does not exist'){throw $Matches[0]}
            $actions=[regex]::Matches($h,"COOP_SCOPED_ACTION_QA_RESULT role=party_$s phase=([012]) ([^<]+)(?=<)")
            if($actions.Count -eq 3 -and (($actions|ForEach-Object {$_.Groups[1].Value}) -join ',') -ceq '0,1,2'){
                $witness+=($actions|ForEach-Object {$_.Groups[2].Value}) -join '|'
            }
        }
        if($witness.Count -eq 2){break}
'@
    }
    if($ScopedAI){
        $replacement=@'
            if($h -match '\bSCOPED_(?:ACTION|AI)_QA_[A-Z_]+|\bscoped-(?:action|ai)-[\w-]+|the index [^<]* does not exist'){throw $Matches[0]}
            $actions=[regex]::Matches($h,"COOP_SCOPED_ACTION_QA_RESULT role=party_$s phase=([0123]) ([^<]+)(?=<)")
            $ai=[regex]::Matches($h,"COOP_SCOPED_AI_QA_FINISHED role=party_$s ([^<]+)(?=<)")
            if($actions.Count -eq 4 -and $ai.Count -eq 1 -and (($actions|ForEach-Object {$_.Groups[1].Value}) -join ',') -ceq '0,1,2,3'){
                $witness+=($actions|ForEach-Object {$_.Groups[2].Value}) -join '|'
                $witness[-1]+='|'+$ai[0].Groups[1].Value
            }
        }
        if($witness.Count -eq 2){break}
'@
    }
    if($RuntimeRanged){
        $rangedWitness=@'
            if($h -match '\bSCOPED_RANGED_QA_[A-Z_]+'){throw $Matches[0]}
            $bolt=[regex]::Matches($h,"COOP_SCOPED_RANGED_QA_FINISHED role=party_$s ([^<]+)(?=<)")
            if($bolt.Count -ne 1){continue}
'@
        $at='            if($actions.Count -eq 4'
        $replacement=$replacement.Replace($at,$rangedWitness+[Environment]::NewLine+$at)
        $replacement=$replacement.Replace("$"+"witness[-1]+='|'+$"+"ai[0].Groups[1].Value","$"+"witness[-1]+='|'+$"+"ai[0].Groups[1].Value+'|'+$"+"bolt[0].Groups[1].Value")
    }
    if($DriverPayout){
        $replacement=@'
            if($h -match '\b(?:DRIVER_PAYOUT|SCOPED_RANGED)_QA_[A-Z_]+|the index [^<]* does not exist'){throw $Matches[0]}
            $want=if($s -ceq "A"){3}else{4}
            $share=if($s -ceq "A"){"11,2,2,1"}else{"17,2,1,1"}
            $hit=[regex]::Matches($h,"COOP_SCOPED_RANGED_QA_FINISHED role=party_$s ([^<]+)(?=<)")
            $wins=[regex]::Matches($h,"COOP_SCOPED_END_QA_VICTORY role=party_$s (WV1;[^<]+)(?=<)")
            $v=[regex]::Matches($h,"COOP_DRIVER_PAYOUT_QA_SURVIVORS role=party_$s hpLoss=(\d+) armorLoss=(\d+) roster=$want(?=<)")
            $saved=[regex]::Matches($h,"COOP_SCOPED_PAYOUT_QA_WORLD role=party_$s share=$share money=\d+:\d+ (WV1;[^<]+)(?=<)")
            $fn=Join-Path $folder "savegames\bbcoop_qa_scoped_result_$s.sav"
            if($hit.Count -eq 1 -and $wins.Count -eq 1 -and $v.Count -eq 1 -and $saved.Count -eq 1 -and
               $hit[0].Index -lt $wins[0].Index -and $wins[0].Index -lt $saved[0].Index -and
               $wins[0].Groups[1].Value -ceq $saved[0].Groups[1].Value -and (Test-Path -LiteralPath $fn -PathType Leaf)){
                $witness+=$wins[0].Groups[1].Value
            }
        }
        if($witness.Count -eq 2){break}
'@
    }
    if($RuntimeRetreat){
        $replacement=@'
            if($h -match '\bSCOPED_(?:ACTION|RETREAT|DRIVER)_QA_[A-Z_]+|\bscoped-retreat-[\w-]+|the index [^<]* does not exist'){throw $Matches[0]}
            $actions=[regex]::Matches($h,"COOP_SCOPED_ACTION_QA_RESULT role=party_$s phase=([0123]) ([^<]+)(?=<)")
            $proof=[regex]::Matches($h,"COOP_SCOPED_RETREAT_QA_STILL_ACTIVE role=party_$s survivor=1 next=party_A:2(?=<)")
            if($actions.Count -eq 4 -and $proof.Count -eq 1 -and
               (($actions|ForEach-Object {$_.Groups[1].Value}) -join ',') -ceq '0,1,2,3'){
                $witness+=($actions|ForEach-Object {$_.Groups[2].Value}) -join '|'
            }
        }
        if($witness.Count -eq 2){break}
'@
    }
    if($RetreatOutcome){
        $replacement=@'
            if($h -match '\b(?:SCOPED_RETREAT_RESULT|DRIVER_PAYOUT)_QA_[A-Z_]+|the index [^<]* does not exist'){throw $Matches[0]}
            $winner=[regex]::Matches($h,"COOP_SCOPED_END_QA_VICTORY role=party_$s (WV1;[^<]+)(?=<)")
            $done=[regex]::Matches($h,"COOP_SCOPED_PAYOUT_QA_WORLD role=party_$s share=[0-9,]+ money=[0-9:]+ (WV1;[^<]+)(?=<)")
            $retreat=[regex]::Matches($h,"COOP_SCOPED_RETREAT_RESULT_QA_FINISHED role=party_$s withdrawn=party_B:1 hp=\d+(?=<)")
            $save=Join-Path $folder "savegames\bbcoop_qa_scoped_result_$s.sav"
            if($winner.Count -eq 1 -and $done.Count -eq 1 -and $retreat.Count -eq 1 -and
               $retreat[0].Index -lt $winner[0].Index -and $winner[0].Groups[1].Value -ceq $done[0].Groups[1].Value -and
                (Test-Path -LiteralPath $save -PathType Leaf)){
                $witness+=$winner[0].Groups[1].Value
            }
        }
        if($witness.Count -eq 2){break}
'@
    }
    if($CompanyWithdraw){
        $replacement=@'
            if($h -match '\bCOMPANY_WITHDRAW_QA_[A-Z_]+|\bscoped-withdrawal-[\w-]+|the index [^<]* does not exist'){throw $Matches[0]}
            if($s -ceq "A"){
                $probe=[regex]::Matches($h,'COOP_COMPANY_WITHDRAW_QA_HOST_SAW_GUEST tile=(-?\d+,-?\d+)(?=<)')
                if($probe.Count -eq 1 -and $h -match 'COOP_COMPANY_WITHDRAW_QA_HOST_ADVANCED battle=\d+(?=<)'){
                    $witness+=$probe[0].Groups[1].Value
                }
            }else{
                $probe=[regex]::Matches($h,'COOP_COMPANY_WITHDRAW_QA_GUEST_MOVED tile=(-?\d+,-?\d+)(?=<)')
                if($probe.Count -eq 1 -and $h -match 'COOP_COMPANY_WITHDRAW_QA_GUEST_RETURN role=party_B survivors=4 loot=0(?=<)'){
                    $witness+=$probe[0].Groups[1].Value
                }
            }
        }
        if($witness.Count -eq 2){break}
'@
    }
    if($IndependentAfterWithdraw){
        $replacement=@'
            if($h -match '\bSEPARATE_BATTLE_QA_[A-Z_]+|the index [^<]* does not exist'){throw $Matches[0]}
            $scope=[regex]::Matches($h,"COOP_SEPARATE_BATTLE_QA_(?:HOST|GUEST) A=(\d+) B=(\d+)")
            if($scope.Count -eq 1 -and $scope[0].Groups[1].Value -cne $scope[0].Groups[2].Value){
                $witness+=$scope[0].Value.Split(" ",2)[1]
            }
        }
        if($witness.Count -eq 2){break}
'@
    }
    if($LiveWorldReinforcement){
        $replacement=@'
            if($h -match '\bLIVE_REINFORCE_QA_[A-Z_]+|the index [^<]* does not exist'){throw $Matches[0]}
            $phase=if($s -ceq "A"){'HOST_ACTIVE'}else{'FROM_MAP'}
            $ready=[regex]::Matches($h,"COOP_LIVE_REINFORCE_QA_$phase opponent=(\d+)(?=<)")
            $arrival=[regex]::Matches($h,"COOP_LIVE_REINFORCE_QA_DEPLOYED role=party_$s opponent=(\d+) (RF1;[^<]+)(?=<)")
            $notice=[regex]::Matches($h,'COOP_LIVE_REINFORCE_QA_NOTICE role=party_A encounter=(\d+)(?=<)')
            if($s -ceq "A" -and ($notice.Count -ne 1 -or $arrival.Count -ne 1)){continue}
            if($s -ceq "B" -and $notice.Count -ne 0){throw 'Reinforcement notice appeared on the joining client'}
            if($s -ceq "A" -and ($notice[0].Index -ge $arrival[0].Index -or
                $arrival[0].Groups[2].Value -notmatch ('^RF1;battle='+$notice[0].Groups[1].Value+';'))){
                throw 'Reinforcement notice was not bound to the verified deployment'
            }
            if($ready.Count -eq 1 -and $arrival.Count -eq 1 -and $ready[0].Groups[1].Value -ceq $arrival[0].Groups[1].Value){
                $witness+=$arrival[0].Groups[1].Value+'|'+$arrival[0].Groups[2].Value
            }
        }
        if($witness.Count -eq 2){break}
'@
    }
    if($LiveWorldReinforceAfterMove){
        $probe='            $phase=if($s -ceq "A")'
        $opening=@'
            if($h -match '\bLIVE_RF_OPENING_QA_[A-Z_]+|\bscoped-step-[a-z-]+'){throw $Matches[0]}
            $open=[regex]::Matches($h,"COOP_LIVE_RF_OPENING_QA role=party_$s (\d+,\d+,\d+,\d+)(?=<)")
            if($open.Count -ne 1){continue}
'@
        $replacement=$replacement.Replace($probe,$opening+[Environment]::NewLine+$probe)
        $replacement=$replacement.Replace("$"+'arrival[0].Groups[2].Value',"$"+'arrival[0].Groups[2].Value+'+"'|'+$"+'open[0].Groups[1].Value')
    }
    if($LiveWorldReinforceGuestAction){
        $probe='            $phase=if($s -ceq "A")'
        $arrived=@'
            if($h -match '\bLIVE_RF_GUEST_ACTION_QA_[A-Z_]+|\bscoped-[a-z-]+timeout'){throw $Matches[0]}
            $stepProof=[regex]::Matches($h,"COOP_LIVE_RF_GUEST_ACTION_QA role=party_$s (B\d+;epoch=\d+;end=\d+,\d+;ap=\d+;fat=\d+)(?=<)")
            if($stepProof.Count -ne 1){continue}
'@
        $replacement=$replacement.Replace($probe,$arrived+[Environment]::NewLine+$probe)
        if($QuietReinforcement){
            $oldStep='            if($stepProof.Count -ne 1){continue}'
            $allStep=@"
            `$passProof=[regex]::Matches(`$h,"COOP_LIVE_RF_GUEST_PASS_QA role=party_`$s B(\d+);epoch=(\d+)(?=<)")
            if(`$stepProof.Count -ne 4 -or `$passProof.Count -ne 4){continue}
            `$stepIds=@(`$stepProof | % {`$_.Groups[1].Value.Split(';')[0]} | Sort-Object -Unique)
            `$passIds=@(`$passProof | % {'B'+`$_.Groups[1].Value} | Sort-Object -Unique)
            if((`$stepIds -join ',') -cne 'B1,B2,B3,B4' -or (`$passIds -join ',') -cne 'B1,B2,B3,B4'){throw 'Not four distinct guest turns'}
"@
            $replacement=$replacement.Replace($oldStep,$allStep)
            $replacement=$replacement.Replace("$"+'open[0].Groups[1].Value',"$"+'open[0].Groups[1].Value+'+"'|'+(("+ '$stepProof | % {$_.Groups[1].Value}) -join '+"',')+'|'+(("+ '$passProof | % {$_.Groups[1].Value+":"+$_.Groups[2].Value}) -join '+[char]39+','+[char]39+')')
        }else{
            $replacement=$replacement.Replace("$"+'open[0].Groups[1].Value',"$"+'open[0].Groups[1].Value+'+"'|'+$"+'stepProof[0].Groups[1].Value')
        }
    }
    if($WorldGate -and !$Dynamic){
        $probe='            $return=[regex]::Matches($h,"COOP_QA_CAMPAIGN_RETURN role=party_$s ")'
        $before=@'
            if($s -ceq "A" -and $h -notmatch 'COOP_WORLD_GATE_QA_PASS nativeHostile=true nearbyConsent=true(?=<)'){continue}
'@
        if([regex]::Matches($code,[regex]::Escape($probe)).Count -ne 1){throw 'World gate verification seam missing'}
        if($Intent){
            $before+=[Environment]::NewLine+@'
            if($s -ceq "A" -and $h -notmatch 'COOP_WORLD_INTENT_QA_CONSUMED host=party_A phase=WORLD(?=<)'){continue}
            if($s -ceq "B" -and $h -notmatch 'COOP_WORLD_INTENT_QA_SENT role=party_B(?=<)'){continue}
'@
        }
        $code=$code.Replace($probe,$before+[Environment]::NewLine+$probe)
    } else {
        $code=[regex]::Replace($code,$needle,[System.Text.RegularExpressions.MatchEvaluator]{param($m) $replacement})
    }
    $code=$code.Replace('Both isolated games did not reach the same agreed post-battle save.','Independent native battle witnesses were not observed.')
    $code=$code.Replace('BB_SIMPLE_LAN_FULL_CYCLE=PASS secure handoff, world transfer, common battle and separate agreed saves','BB_SCOPED_NATIVE_BATTLES=PASS')
    if($Reinforcement) {
        $code=$code.Replace('BB_SCOPED_NATIVE_BATTLES=PASS','BB_REINFORCEMENT_NATIVE_EDGE=PASS')
    }
    if($Arena) {
        $marker=if($Tournament){'BB_TOURNAMENT_LINEUP_NATIVE=PASS'}else{'BB_STANDARD_ARENA_NATIVE=PASS'}
        $code=$code.Replace('BB_SCOPED_NATIVE_BATTLES=PASS',$marker)
        if($Tournament) {
            $code=$code.Replace('(AR1;[^<]+)(?=<)','(AR1;format=tournament;slots=party_A:1,party_A:2,party_A:3,party_B:1,party_B:2)(?=<)')
        }
    }
    if($WorldGate){
        $marker=if($LiveWorldReinforceGuestAction){'BB_LIVE_WORLD_REINFORCEMENT_GUEST_ACTION=PASS'}elseif($LiveWorldReinforceAfterMove){'BB_LIVE_WORLD_REINFORCEMENT_AFTER_MOVE=PASS'}elseif($LiveWorldReinforcement){'BB_LIVE_WORLD_REINFORCEMENT=PASS'}elseif($IndependentAfterWithdraw){'BB_SCOPED_INDEPENDENT_AFTER_WITHDRAWAL=PASS'}elseif($CompanyWithdraw){'BB_SCOPED_COMPANY_WITHDRAWAL=PASS'}elseif($RetreatOutcome){'BB_SCOPED_RETREAT_AND_PAYOUT=PASS'}elseif($RuntimeRetreat){'BB_SCOPED_RETREAT_BUTTON=PASS'}elseif($FlowPayout){'BB_SCOPED_FLOW_PAYOUT=PASS'}elseif($DriverPayout){'BB_SCOPED_DRIVER_PAYOUT=PASS'}elseif($RuntimeRanged){'BB_SCOPED_NATIVE_CROSSBOW=PASS'}elseif($RuntimeDriver){'BB_SCOPED_RUNTIME_DRIVER=PASS'}elseif($ActionGuestMove){'BB_SCOPED_ACTION_GUEST_MOVE=PASS'}elseif($ConsecutiveAI){'BB_SCOPED_CONSECUTIVE_NATIVE_AI=PASS'}elseif($ScopedAI){'BB_SCOPED_NATIVE_AI_TURN=PASS'}elseif($ActionChannel){'BB_SCOPED_ACTION_CHANNEL=PASS'}elseif($UnifiedControls){'BB_SCOPED_UNIFIED_CONTROLS=PASS'}elseif($GuestMelee){'BB_SCOPED_GUEST_MELEE=PASS'}elseif($MovingPursuit){'BB_MOVING_HOSTILE_PURSUIT=PASS'}elseif($Pursuit -and $Payout){'BB_SCOPED_PURSUIT_AND_PAYOUT=PASS'}elseif($Pursuit){'BB_GUEST_NATIVE_WORLD_PURSUIT=PASS'}elseif($HostileMarkers){'BB_NATIVE_HOSTILE_MARKERS=PASS'}elseif($MapClick){'BB_DYNAMIC_WORLD_MAP_SELECTION=PASS'}elseif($Handoff){'BB_SCOPED_GUEST_TURN_AND_MOVE=PASS'}elseif($Step){'BB_DYNAMIC_OWNED_TACTICAL_STEP=PASS'}elseif($MixedEnemies){'BB_MIXED_NATIVE_ENEMIES=PASS'}elseif($Payout){'BB_SCOPED_PAYOUT_AND_SAVES=PASS'}elseif($ScopedWin){'BB_DYNAMIC_SCOPED_VICTORY=PASS'}elseif($Dynamic){'BB_DYNAMIC_NATIVE_CAMPAIGN_ENTRY=PASS'}elseif($Intent){'BB_NATIVE_WORLD_INTENT=PASS full shared battle preserved'}else{'BB_NATIVE_WORLD_ADMISSION=PASS full shared battle preserved'}
        $code=$code.Replace('BB_SCOPED_NATIVE_BATTLES=PASS',$marker)
    }
    if($QuietReinforcement){
        if($code -match '(?m)^\s*\$[ab]=ReadRoleRun .* -Visible\b'){throw 'Visible role arguments forbidden'}
        $verifyAnchor='            $phase=if($s -ceq "A")'
        $guard=@'
            if($h -notmatch "BB_COOP_QA_SOUND_MUTED isolated profile"){continue}
            $badge=if($s -ceq "A"){"Host"}else{"Guest"}
            $other=if($s -ceq "A"){"Guest"}else{"Host"}
            if($h -match ("COOP_WORLD_ROLE_HUD_DRAWN "+$other+"(?=<)")){throw 'Wrong co-op map badge on this role'}
            if($h -notmatch ("COOP_WORLD_ROLE_HUD_DRAWN "+$badge+"(?=<)")){continue}
            if($s -ceq "A" -and $h -notmatch 'COOP_BATTLE_NOTICE_DRAWN reinforce(?=<)'){continue}
            if($s -ceq "B" -and $h -match 'COOP_BATTLE_NOTICE_DRAWN reinforce(?=<)'){throw 'Notice was sent to guest'}
'@
        if([regex]::Matches($code,[regex]::Escape($verifyAnchor)).Count -ne 1){throw 'Quiet witness seam missing'}
        $code=$code.Replace($verifyAnchor,$guard+[char]10+$verifyAnchor)
        $after='"BB_SIMPLE_LAN_ROLE_B=$b"'
        if([regex]::Matches($code,[regex]::Escape($after)).Count -ne 1){throw 'Showcase hold seam missing'}
        $code=$code.Replace($after,$after+[char]10+'    Start-Sleep -Seconds 15')
    }
    StageText (Join-Path $source 'verify_bbcoop_lan_full_cycle_qa.ps1') $code
    if($QuietReinforcement){
        & (Join-Path $source 'verify_bbcoop_lan_full_cycle_qa.ps1') -SourceRun $sourceRunPath
        return
    }
    Add-Type -AssemblyName System.Windows.Forms
    $form=[Windows.Forms.Form]::new()
    $form.Text='Battle Brothers isolated test'
    $form.ShowInTaskbar=$false
    $form.Opacity=0
    $form.Show()
    [Windows.Forms.Application]::DoEvents()
    $hwnd=[string]$form.Handle
    & (Join-Path $build 'bb-coop-desktop-check.exe') $hwnd
    if($LASTEXITCODE -ne 0){throw 'The isolated test window did not validate'}
    & (Join-Path $source 'verify_bbcoop_lan_full_cycle_qa.ps1') -SourceRun $sourceRunPath -AnchorHwnd $hwnd
} finally {
    if($form){$form.Close();$form.Dispose()}
    foreach($file in $changed.Keys) {
        if($null -eq $changed[$file]){Remove-Item -LiteralPath $file -ErrorAction SilentlyContinue}
        else{[IO.File]::WriteAllBytes($file,[byte[]]$changed[$file])}
    }
}
