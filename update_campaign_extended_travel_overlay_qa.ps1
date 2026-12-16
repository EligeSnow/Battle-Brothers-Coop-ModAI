param([Parameter(Mandatory=$true)][string]$World)
$ErrorActionPreference='Stop'
$s=[IO.File]::ReadAllText($World)
function Replace-Unique([string]$old,[string]$new) {
    if ([regex]::Matches($script:s,[regex]::Escape($old)).Count -ne 1) {throw "Travel target/boundary was not unique: $old"}
    $script:s=$script:s.Replace($old,$new)
}
Replace-Unique 'local x = _s.Role == "party_A" ? 124 : 122;' 'local x = _s.Role == "party_A" ? 125 : 121;'
Replace-Unique 'snapshot.find(";A=124,-4;B=122,-4;")' 'snapshot.find(";A=125,-4;B=121,-4;")'
Replace-Unique 'local remoteX = _s.Role == "party_A" ? 122 : 124;' 'local remoteX = _s.Role == "party_A" ? 121 : 125;'
[IO.File]::WriteAllText($World,$s)
