# Build fingerprinting, staging and installation use the same explicit files.
'update_campaign_scoped_preview_runtime_qa.ps1'
'get_bbcoop_scoped_preview_files_qa.ps1'
'test_bbcoop_world_combat_admission_overlay_qa.ps1'
'test_bbcoop_world_encounter_intent_overlay_qa.ps1'
'test_bbcoop_dynamic_world_battle_overlay_qa.ps1'
'test_bbcoop_mixed_enemy_overlay_qa.ps1'
'stage_bbcoop_departure_actors.ps1'
'src\scripts\coop_hostile_troop_manifest.nut'
'src\scripts\coop_encounter_snapshot.nut'
'src\scripts\coop_cold_clock_restore.nut'
'src\scripts\coop_world_combat_admission.nut'
'src\scripts\coop_tactical_ownership.nut'
'src\scripts\coop_scoped_native_step.nut'
'src\scripts\coop_scoped_turn_handoff.nut'
'src\scripts\coop_scoped_melee_order.nut'
'src\scripts\coop_ability_origin.nut'
'src\scripts\coop_split_shield_evidence.nut'
'src\scripts\coop_scoped_kit_order.nut'
'src\scripts\coop_scoped_player_controls.nut'
'src\scripts\coop_scoped_action_channel.nut'
'src\scripts\coop_campaign_enemy_turn_qa.nut'
'src\scripts\coop_scoped_ai_turn.nut'
'src\scripts\coop_scoped_enemy_fall_evidence.nut'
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
$bag=Join-Path $PSScriptRoot 'scoped-v9-bag-preview.marker'
if(Test-Path -LiteralPath $bag){
    $item=Get-Item -LiteralPath $bag -Force
    if($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
       [IO.File]::ReadAllText($item.FullName).Trim() -cne 'BB-COOP-SCOPED-V9-BAG-QA-1'){
        throw 'Invalid co-op bag QA marker.'
    }
    'scoped-v9-bag-preview.marker'
    'stage_bbcoop_scoped_bag_preview.ps1'
    'src\scripts\coop_inventory_bag_address.nut'
    'src\scripts\coop_tactical_stock_perks.nut'
    'src\scripts\coop_scoped_bandage_order.nut'
    'src\scripts\coop_bandage_evidence.nut'
}
$calendar=Join-Path $PSScriptRoot 'scoped-v9-calendar-preview.marker'
if(Test-Path -LiteralPath $calendar){
    $item=Get-Item -LiteralPath $calendar -Force
    if($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
       [IO.File]::ReadAllText($item.FullName).Trim() -cne 'BB-COOP-CALENDAR-QA-1' -or
       (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'scoped-v9-player-preview.marker'))){
        throw 'Invalid isolated calendar QA marker.'
    }
    'scoped-v9-calendar-preview.marker'
    'stage_bbcoop_calendar_preview.ps1'
    'src\scripts\coop_world_calendar_channel.nut'
    'src\scripts\coop_world_calendar_sample.nut'
    'src\scripts\coop_world_calendar_reconciler.nut'
}
$sharedSpeed=Join-Path $PSScriptRoot 'scoped-v9-shared-speed.marker'
if(Test-Path -LiteralPath $sharedSpeed){
    $mark=Get-Item -LiteralPath $sharedSpeed -Force
    if($mark.PSIsContainer -or ($mark.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
       [IO.File]::ReadAllText($mark.FullName).Trim() -cne 'BB-COOP-SHARED-SPEED-QA-1' -or
       !(Test-Path -LiteralPath $calendar -PathType Leaf)){
        throw 'Shared speed is limited to the verified installed calendar QA candidate.'
    }
    'scoped-v9-shared-speed.marker'
    'stage_bbcoop_shared_speed_role_qa.ps1'
}
$zoc=Join-Path $PSScriptRoot 'scoped-v9-departure.marker'
if(Test-Path -LiteralPath $zoc){
    $item=Get-Item -LiteralPath $zoc -Force
    if($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
       [IO.File]::ReadAllText($item.FullName).Trim() -cne 'BB-COOP-SCOPED-V9-DEPARTURE-1'){
        throw 'Invalid co-op disengagement preview marker.'
    }
    'scoped-v9-departure.marker'
}

$stock=Join-Path $PSScriptRoot 'scoped-v9-stock-ability-preview.marker'
if(Test-Path -LiteralPath $stock){
    $item=Get-Item -LiteralPath $stock -Force
    if($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
       [IO.File]::ReadAllText($item.FullName).Trim() -cne 'BB-COOP-STOCK-ABILITY-QA-1' -or
       !(Test-Path -LiteralPath $bag) -or
       (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'scoped-v9-player-preview.marker'))){
        throw 'Invalid isolated stock ability QA marker.'
    }
    'scoped-v9-stock-ability-preview.marker'
    'stage_bbcoop_stock_ability_preview.ps1'
    'src\scripts\coop_scoped_throw_net_order.nut'
}

$netAi=Join-Path $PSScriptRoot 'scoped-v9-net-ai-preview.marker'
if(Test-Path -LiteralPath $netAi){
    $item=Get-Item -LiteralPath $netAi -Force
    if($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
       [IO.File]::ReadAllText($item.FullName).Trim() -cne 'BB-COOP-SCOPED-V9-NET-AI-QA-1' -or
       !(Test-Path -LiteralPath $stock -PathType Leaf) -or
       (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'scoped-v9-player-preview.marker'))){
        throw 'Invalid isolated Net AI QA marker.'
    }
    'scoped-v9-net-ai-preview.marker'
    'stage_bbcoop_stock_net_rng_preview.ps1'
}
$directAi=Join-Path $PSScriptRoot 'scoped-v9-direct-ai-preview.marker'
if(Test-Path -LiteralPath $directAi){
    $item=Get-Item -LiteralPath $directAi -Force
    if($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
       [IO.File]::ReadAllText($item.FullName).Trim() -cne 'BB-COOP-SCOPED-V9-DIRECT-AI-QA-1' -or
       !(Test-Path -LiteralPath $netAi -PathType Leaf) -or
       (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'scoped-v9-player-preview.marker'))){
        throw 'Invalid isolated direct AI preview marker'
    }
    'scoped-v9-direct-ai-preview.marker'
    'src\scripts\coop_scoped_ai_rhythm.nut'
}
$directGear=Join-Path $PSScriptRoot 'scoped-v9-direct-gear-preview.marker'
if(Test-Path -LiteralPath $directGear){
    $item=Get-Item -LiteralPath $directGear -Force
    if($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
       [IO.File]::ReadAllText($item.FullName).Trim() -cne 'BB-COOP-DIRECT-GEAR-QA-1' -or
       !(Test-Path -LiteralPath $directAi -PathType Leaf) -or
       !(Test-Path -LiteralPath $sharedSpeed -PathType Leaf) -or
       (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'scoped-v9-player-preview.marker'))){
        throw 'Invalid isolated direct gear QA marker'
    }
    'scoped-v9-direct-gear-preview.marker'
    'src\scripts\coop_scoped_direct_weapon_proof.nut'
}

$authorityMarker=Join-Path $PSScriptRoot 'scoped-v9-host-journal.marker'
if(Test-Path -LiteralPath $authorityMarker){
    $f=Get-Item -LiteralPath $authorityMarker
    if($f.PSIsContainer -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
       [IO.File]::ReadAllText($f.FullName).Trim() -cne 'BB-COOP-HOST-JOURNAL-1' -or
       !(Test-Path -LiteralPath (Join-Path $PSScriptRoot 'scoped-v9-live.marker') -PathType Leaf) -or
       !(Test-Path -LiteralPath (Join-Path $PSScriptRoot 'scoped-preview-mixed.marker') -PathType Leaf)){
        throw 'Invalid installed host journal candidate marker'
    }
    'scoped-v9-host-journal.marker'
    'src\scripts\coop_scoped_ai_authority.nut'
    'src\scripts\coop_scoped_ai_authority_channel.nut'
    'src\scripts\coop_scoped_ai_dagger_replay.nut'
    'src\scripts\coop_scoped_ai_dagger_pilot.nut'
    'src\scripts\coop_scoped_ai_move.nut'
    'src\scripts\coop_scoped_ai_route.nut'
    'src\scripts\coop_native_spearwall_entry_lease.nut'
}