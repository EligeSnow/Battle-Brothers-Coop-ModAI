[CmdletBinding()]
param([switch]$ForSetup)
$ErrorActionPreference='Stop'
$marker=Join-Path $PSScriptRoot 'scoped-v9-live.marker'
if(!$ForSetup){
    if(!(Test-Path -LiteralPath $marker)){return}
    if(!(Test-Path -LiteralPath $marker -PathType Leaf) -or
       (Get-Item -LiteralPath $marker).Attributes -band [IO.FileAttributes]::ReparsePoint -or
       [IO.File]::ReadAllText($marker).Trim() -cne 'BB-COOP-SCOPED-V9-LIVE-MENUS-1'){
        throw 'Invalid co-op v9 live-menu marker.'
    }
}
# Only authored code. Original event/shop UI is inherited from the
# installed game and is not copied into a v9 overlay or the Setup payload.
@(
    'get_bbcoop_v9_live_files.ps1',
    'stage_bbcoop_live_ui.ps1',
    'stage_bbcoop_world_role_hud.ps1',
    'stage_bbcoop_live_location_world.ps1',
    'stage_bbcoop_live_location.ps1',
    'stage_bbcoop_live_shared_admission.ps1',
    'stage_bbcoop_live_trophies.ps1',
    'stage_bbcoop_live_trophy_resume.ps1',
    'src\scripts\coop_live_application_mux.nut',
    'src\scripts\coop_contract_live_transport.nut',
    'src\scripts\coop_contract_event_view.nut',
    'src\scripts\coop_shared_bandit_ui_controller.nut',
    'src\scripts\coop_shared_bandit_contract.nut',
    'src\scripts\coop_shared_bandit_contract_wire.nut',
    'src\scripts\coop_shared_bandit_acceptance.nut',
    'src\scripts\coop_shared_bandit_event_overlay.nut',
    'src\scripts\coop_shared_bandit_application_provider.nut',
    'src\scripts\coop_location_encounter_plan.nut',
    'src\scripts\coop_location_admission.nut',
    'src\scripts\coop_location_lobby.nut',
    'src\scripts\coop_location_victory.nut',
    'src\scripts\coop_location_tactical_map.nut',
    'src\scripts\coop_location_loot.nut',
    'src\scripts\scenarios\tactical\coop_location_siege_scene.nut',
    'src\scripts\coop_market_live_runtime.nut',
    'src\scripts\coop_market_live_wire.nut',
    'src\scripts\coop_market_item_codec.nut',
    'src\scripts\coop_market_seller_escrow.nut',
    'src\scripts\coop_market_sale_observer.nut',
    'src\scripts\coop_market_resale.nut',
    'src\scripts\coop_market_live_view.nut',
    'src\scripts\coop_market_live_host.nut',
    'src\scripts\coop_market_live_guest.nut',
    'src\scripts\coop_market_native_purchase.nut',
    'src\scripts\coop_market_ledger_storage.nut',
    'src\scripts\coop_market_escrow_storage.nut',
    'src\scripts\coop_market_campaign_checkpoint.nut',
    'src\scripts\coop_live_contract_event_screen.nut',
    'src\scripts\coop_live_market_shop_screen.nut',
    'src\scripts\coop_live_market_town_screen.nut',
    'src\scripts\coop_item_trophy_lifecycle.nut',
    'src\scripts\coop_item_trophy_receipt.nut',
    'src\scripts\coop_item_trophy_screen_driver.nut',
    'src\scripts\coop_trophy_live_agreement.nut',
    'src\scripts\coop_trophy_live_runtime.nut',
    'src\scripts\coop_trophy_live_campaign.nut',
    'src\scripts\coop_trophy_live_deposit.nut',
    'src\scripts\coop_item_claim_stock_factory.nut',
    'src\scripts\coop_item_claim_production_ledger.nut',
    'src\scripts\coop_item_claim_live_bind.nut',
    'src\scripts\coop_item_claim_phase.nut',
    'src\scripts\coop_item_claim_wire.nut',
    'src\scripts\coop_item_claim_projection_wire.nut',
    'src\scripts\coop_item_trophy_split.nut',
    'src\scripts\coop_item_claim_ledger.nut',
    'src\scripts\coop_item_claim_screen.nut',
    'src\scripts\coop_item_claim_result_screen.nut',
    'src\scripts\coop_item_claim_native_provider.nut'
)
