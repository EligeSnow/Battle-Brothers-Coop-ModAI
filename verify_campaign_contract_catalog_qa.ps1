[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$RunDirectory)

$ErrorActionPreference='Stop'
$m=Get-Content -LiteralPath (Join-Path $RunDirectory 'manifest.json') -Raw | ConvertFrom-Json
if (!$m.contractCatalog) {throw 'Expected authenticated read-only contract catalog test.'}
& (Join-Path $PSScriptRoot 'verify_campaign_variable_roster_qa.ps1') $RunDirectory
$facts=@{}; $refresh=@{}; $preview=@{}
foreach ($role in @('A','B')) {
    $base=Join-Path $RunDirectory "$role\profile\Documents\Battle Brothers"
    $text=Get-Content -LiteralPath (Join-Path $base 'log.html') -Raw
    $row=[regex]::Matches($text,"COOP_QA_CAMPAIGN_CONTRACT_CATALOG role=party_$role rev=1 count=(\d+) bytes=(\d+) digest=(\d+) nativeUnchanged=true")
    $travel=[regex]::Matches($text,"COOP_QA_CAMPAIGN_WORLD_MOVE_STARTED role=party_$role")
    if ($row.Count -ne 1 -or $travel.Count -ne 1 -or $row[0].Index -ge $travel[0].Index -or
        [int]$row[0].Groups[1].Value -le 0 -or [int]$row[0].Groups[2].Value -gt 16000) {
        throw "$role did not see a bounded, nonempty catalog before campaign travel."
    }
    $expectedShown=[int]$row[0].Groups[1].Value
    if ($m.contractRefresh) { $expectedShown-- }
    if ($m.contractCatalogUI) {
        $shown=[regex]::Matches($text,"COOP_QA_CAMPAIGN_CONTRACT_SCREEN_SHOWN role=party_$role count=(\d+) groups=(\d+)")
        $closed=[regex]::Matches($text,"COOP_QA_CAMPAIGN_CONTRACT_SCREEN_CLOSED role=party_$role")
        if ($role -eq 'A') {
            if ($shown.Count -gt 0 -or $closed.Count -gt 0) {throw 'The host should not open the guest catalog UI.'}
        } elseif ($shown.Count -ne 1 -or $closed.Count -ne 1 -or
                  [int]$shown[0].Groups[1].Value -ne $expectedShown -or
                  [int]$shown[0].Groups[2].Value -le 0 -or
                  $shown[0].Index -le $row[0].Index -or $closed[0].Index -le $shown[0].Index -or
                  $travel[0].Index -le $closed[0].Index) {
            throw 'The guest did not open and close its read-only catalog before travelling.'
        }
    }
    if ($m.contractRefresh) {
        $tail=if ($role -eq 'A') {'ack=true'} else {'stale=REJECTED nativeUnchanged=true'}
        $changed=[regex]::Matches($text,"COOP_QA_CAMPAIGN_CONTRACT_REFRESH role=party_$role rev=2 count=(\d+) removed=(\d+) digest=(\d+) $tail")
        if ($changed.Count -ne 1 -or $changed[0].Index -le $row[0].Index -or
            $changed[0].Index -ge $travel[0].Index -or
            [int]$changed[0].Groups[1].Value -ne ([int]$row[0].Groups[1].Value-1)) {
            throw "$role did not settle the second catalog before travelling."
        }
        if ($m.contractCatalogUI -and $role -eq 'B' -and $shown[0].Index -le $changed[0].Index) {
            throw 'The guest opened the catalog before applying the current revision.'
        }
        $refresh[$role]=($changed[0].Groups.Value | Select-Object -Skip 1) -join ','
    }
    if ($m.contractPreview) {
        $oldQuery=[regex]::Matches($text,"COOP_QA_CAMPAIGN_CONTRACT_PREVIEW role=party_$role nonce=41 offer=(\d+) status=STALE")
        $newQuery=[regex]::Matches($text,"COOP_QA_CAMPAIGN_CONTRACT_PREVIEW role=party_$role nonce=42 offer=(\d+) status=OK")
        if ($oldQuery.Count -ne 1 -or $newQuery.Count -ne 1 -or
            $oldQuery[0].Groups[1].Value -cne $newQuery[0].Groups[1].Value -or
            $oldQuery[0].Index -ge $newQuery[0].Index -or $newQuery[0].Index -ge $travel[0].Index) {
            throw "$role did not see stale and successful preview requests for the same offer."
        }
        if ($m.contractPreviewUI -and $role -eq 'B') {
            $selected=[regex]::Matches($text,'COOP_QA_CAMPAIGN_CONTRACT_PREVIEW_SELECTED role=party_B offer=(\d+)')
            if ($selected.Count -ne 1 -or $selected[0].Groups[1].Value -cne $newQuery[0].Groups[1].Value -or
                $selected[0].Index -le $shown[0].Index -or $selected[0].Index -ge $oldQuery[0].Index) {
                throw 'The verified contract preview must match the guest UI selection.'
            }
        }
        if ($m.contractPreviewDetails -and $role -eq 'B') {
            $detail=[regex]::Matches($text,'COOP_QA_CAMPAIGN_CONTRACT_DETAIL_SHOWN role=party_B offer=(\d+) faction=(\d+) nameLength=(\d+)')
            $dismissed=[regex]::Matches($text,'COOP_QA_CAMPAIGN_CONTRACT_DETAIL_CLOSED role=party_B')
            if ($detail.Count -ne 1 -or $dismissed.Count -ne 1 -or
                $detail[0].Groups[1].Value -cne $newQuery[0].Groups[1].Value -or
                [int]$detail[0].Groups[3].Value -lt 1 -or [int]$detail[0].Groups[3].Value -gt 90 -or
                $detail[0].Index -le $newQuery[0].Index -or $dismissed[0].Index -le $detail[0].Index -or
                $dismissed[0].Index -ge $travel[0].Index) {
                throw 'The verified guest detail screen must follow the matching host response.'
            }
        }
        $preview[$role]=$newQuery[0].Groups[1].Value
    }
    $facts[$role]=($row[0].Groups.Value | Select-Object -Skip 1) -join ','
}
if ($facts.A -cne $facts.B) {throw 'The two clients did not see the same offer set.'}
"BB_CONTRACT_CATALOG=PASS offers,bytes,digest=$($facts.A)"; if ($m.contractCatalogUI) { "BB_CONTRACT_CATALOG_UI=PASS" }

if ($m.contractRefresh) {
    if ($refresh.A -cne $refresh.B) {throw 'The two clients did not agree on the second catalog.'}
    "BB_CONTRACT_CATALOG_REFRESH=PASS offers,removed,digest=$($refresh.A)"
}
if ($m.contractPreview) {
    if ($preview.A -cne $preview.B) {throw 'The two clients did not agree on the previewed offer.'}
    "BB_CONTRACT_PREVIEW=PASS offer=$($preview.A) stale=REJECTED current=VERIFIED"
}
if ($m.contractPreviewUI) { "BB_CONTRACT_PREVIEW_UI=PASS offer=$($preview.B)" }

if ($m.contractPreviewDetails) { "BB_CONTRACT_PREVIEW_DETAILS=PASS offer=$($preview.B)" }
