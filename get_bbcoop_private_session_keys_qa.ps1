# Derive purpose-separated temporary keys bound to one exact bundle.
# Values are returned only to the caller, which must not print or persist them.
[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][ValidatePattern('^[0-9A-Fa-f]{64}$')][string]$Fingerprint,
    [Parameter(Mandatory=$true)][ValidatePattern('^[0-9A-Fa-f]{64}$')][string]$BootstrapKey,
    [Parameter(Mandatory=$true)][ValidatePattern('^[0-9A-Fa-f]{64}$')][string]$SessionKey
)

if ($BootstrapKey -ieq $SessionKey) { throw 'Private bootstrap and game keys must differ.' }
function Derive([string]$key,[string]$purpose) {
    $material=[Convert]::FromHexString($key)
    try {
        $message=[Text.Encoding]::ASCII.GetBytes("bbcoop/private-playtest/v1/$purpose/"+$Fingerprint.ToUpperInvariant())
        [Convert]::ToHexString([Security.Cryptography.HMACSHA256]::HashData($material,$message))
    } finally {
        [Array]::Clear($material,0,$material.Length)
    }
}
@{Bootstrap=(Derive $BootstrapKey 'bootstrap');Session=(Derive $SessionKey 'game')}
