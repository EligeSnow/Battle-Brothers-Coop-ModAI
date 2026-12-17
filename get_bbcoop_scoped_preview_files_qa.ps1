# Build fingerprinting, staging and installation use the same explicit files.
'update_campaign_scoped_preview_runtime_qa.ps1'
'get_bbcoop_scoped_preview_files_qa.ps1'
'test_bbcoop_world_combat_admission_overlay_qa.ps1'
'test_bbcoop_world_encounter_intent_overlay_qa.ps1'
'test_bbcoop_dynamic_world_battle_overlay_qa.ps1'
'test_bbcoop_mixed_enemy_overlay_qa.ps1'
'src\scripts\coop_hostile_troop_manifest.nut'
'src\scripts\coop_encounter_snapshot.nut'
'src\scripts\coop_world_combat_admission.nut'
'src\scripts\coop_tactical_ownership.nut'
'src\scripts\coop_scoped_native_step.nut'
'src\scripts\coop_scoped_turn_handoff.nut'
'src\scripts\coop_scoped_melee_order.nut'
'src\scripts\coop_scoped_kit_order.nut'
'src\scripts\coop_scoped_player_controls.nut'
'src\scripts\coop_scoped_action_channel.nut'
'src\scripts\coop_campaign_enemy_turn_qa.nut'
'src\scripts\coop_scoped_ai_turn.nut'
'src\scripts\coop_scoped_retreat_order.nut'
'src\scripts\coop_retreat_admission.nut'
'src\scripts\coop_retreat_exit.nut'
'src\scripts\coop_scoped_battle_driver.nut'
'src\scripts\coop_scoped_survivor_state.nut'
'src\scripts\coop_scoped_campaign_payout.nut'
'src\scripts\coop_scoped_victory_flow.nut'
'src\scripts\coop_tactical_roster_manifest.nut'
'src\scripts\coop_tactical_gear_result.nut'
'src\scripts\coop_tactical_kit_state.nut'
'src\scripts\coop_scoped_departure_thug.nut'
$zoc=Join-Path $PSScriptRoot 'scoped-v9-departure.marker'
if(Test-Path -LiteralPath $zoc){
    $item=Get-Item -LiteralPath $zoc -Force
    if($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
       [IO.File]::ReadAllText($item.FullName).Trim() -cne 'BB-COOP-SCOPED-V9-DEPARTURE-1'){
        throw 'Invalid co-op disengagement preview marker.'
    }
    'scoped-v9-departure.marker'
}
