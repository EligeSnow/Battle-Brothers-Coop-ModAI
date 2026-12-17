[CmdletBinding()]
param([string]$Squirrel)
$ErrorActionPreference='Stop'
if([string]::IsNullOrWhiteSpace($Squirrel)){
    $Squirrel=(Get-Command sq.exe -CommandType Application -ErrorAction Stop).Source
}
$exe=(Resolve-Path -LiteralPath $Squirrel).ProviderPath
if((Split-Path -Leaf $exe) -ine 'sq.exe'){throw 'Supply the Squirrel CLI, sq.exe.'}
$matrix=@(
    @{Base='src\scripts'; Case='coop_market_resale_test.nut'; Proof='BB_COOP_MARKET_RESALE_POLICY=PASS'},
    @{Base='src\scripts'; Case='coop_market_item_codec_test.nut'; Proof='BB_COOP_MARKET_ITEM_CODEC=PASS'},
    @{Base='src\scripts'; Case='coop_market_sale_observer_test.nut'; Proof='BB_COOP_MARKET_SALE_OBSERVER=PASS'},
    @{Base='src\scripts'; Case='coop_scoped_ai_cycle_test.nut'; Proof='BB_COOP_RAID_AI_CYCLE_POLICY=PASS'},
    @{Base='src\scripts'; Case='coop_item_claim_wire_test.nut'; Proof='BB_COOP_ITEM_CLAIM_WIRE=PASS'},
    @{Base='.'; Case='src/scripts/coop_item_claim_screen_test.nut'; Proof='BB_LOOT_NATIVE_SCREEN_ADAPTER_QA=PASS'},
    @{Base='.'; Case='src/scripts/coop_item_claim_phase_test.nut'; Proof='BB_LOOT_CLAIM_PHASE_QA=PASS'},
    @{Base='.'; Case='src/scripts/coop_item_claim_world_deposit_test.nut'; Proof='BB_COOP_ITEM_CLAIM_WORLD_DEPOSIT=PASS'},
    @{Base='.'; Case='src/scripts/coop_item_claim_projection_wire_test.nut'; Proof='BB_COOP_ITEM_CLAIM_PROJECTION_WIRE=PASS'},
    @{Base='.'; Case='src/scripts/coop_shared_bandit_event_overlay_test.nut'; Proof='BB_COOP_SHARED_BANDIT_EVENT_OVERLAY_DRY_PASS'},
    @{Base='.'; Case='src/scripts/coop_item_claim_native_provider_test.nut'; Proof='BB_LOOT_NATIVE_PROVIDER_QA=PASS'},
    @{Base='.'; Case='src/scripts/coop_item_claim_stock_factory_test.nut'; Proof='BB_LOOT_STOCK_FACTORY_QA=PASS'},
    @{Base='.'; Case='src/scripts/coop_item_claim_cold_witness_test.nut'; Proof='BB_COOP_ITEM_CLAIM_COLD_WITNESS=PASS'},
    @{Base='.'; Case='src/scripts/coop_item_claim_live_bind_test.nut'; Proof='BB_LOOT_LIVE_BIND_QA=PASS'},
    @{Base='.'; Case='src/scripts/coop_shared_bandit_application_provider_test.nut'; Proof='BB_COOP_SHARED_BANDIT_APPLICATION_PROVIDER_PASS'},
    @{Base='.'; Case='src/scripts/coop_market_native_shop_test.nut'; Proof='BB_COOP_MARKET_NATIVE_SHOP_SEAM=PASS'}
)
foreach($entry in $matrix){
    Push-Location (Join-Path $PSScriptRoot $entry.Base)
    try{
        $actual=((& $exe $entry.Case) | Out-String)
        $rc=$LASTEXITCODE
        if($rc -ne 0 -or $actual -match '(AN ERROR HAS OCCURED|CALLSTACK)' -or !$actual.Contains($entry.Proof)){
            throw ("Failed {0}: {1}" -f $entry.Case,$actual.Trim())
        }
        $entry.Proof
    }finally{Pop-Location}
}
'BB_V9_SOURCE_INTEGRATION_CHECKS=PASS'
