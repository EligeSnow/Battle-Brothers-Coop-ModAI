param([Parameter(Mandatory = $true)][string]$RunDirectory)
$ErrorActionPreference = 'Stop'
$stats = @{}
foreach ($role in 'A','B') {
    $base = Join-Path $RunDirectory "$role\profile\Documents\Battle Brothers"
    $text = Get-Content -LiteralPath (Join-Path $base 'log.html') -Raw
    if ($text -match 'COOP_QA_SAVE_FAILED|Script Error') { throw "$role save fixture had a script error" }
    $pattern = "role=party_$role money=(\d+) roster=(\d+) x=(-?\d+) y=(-?\d+) company=Coop QA $role"
    $before = [regex]::Matches($text, "COOP_QA_SAVE_BEFORE ($pattern)")
    $after = [regex]::Matches($text, "COOP_QA_SAVE_RESTORED ($pattern)")
    $mutated = [regex]::Matches($text, "COOP_QA_SAVE_MUTATED role=party_$role money=(\d+)")
    $bridge = Get-Content -LiteralPath (Join-Path $RunDirectory "$role\bb-coop-bridge.log") -Raw
    if ($bridge -notmatch 'Isolated Documents path installed' -or
        $before.Count -ne 1 -or $after.Count -ne 1 -or $mutated.Count -ne 1 -or
        $before[0].Groups[1].Value -cne $after[0].Groups[1].Value -or
        [int]$before[0].Groups[3].Value -ne 3 -or
        [int]$mutated[0].Groups[1].Value -ne ([int]$before[0].Groups[2].Value+101)) {
        throw "$role did not restore its distinct in-game witness"
    }
    $dir = Join-Path $base 'savegames'
    $files = @(Get-ChildItem -LiteralPath $dir -File)
    if ($files.Count -ne 1 -or $files[0].Name -notmatch "^bbcoop_qa_roundtrip_$role(?:\.sav)?$" -or
        $files[0].Length -le 0) { throw "$role did not produce exactly one named isolated QA save" }
    $hash = (Get-FileHash -LiteralPath $files[0].FullName).Hash
    $stats[$role] = @{ Money=[int]$before[0].Groups[2].Value; Bytes=$files[0].Length; Hash=$hash }
}
if ($stats.A.Hash -eq $stats.B.Hash -or $stats.A.Money -eq $stats.B.Money) {
    throw 'Test profiles were not distinguishable'
}
"Campaign save/load QA passed: A=$($stats.A.Money) coins / $($stats.A.Bytes) bytes; B=$($stats.B.Money) coins / $($stats.B.Bytes) bytes"
