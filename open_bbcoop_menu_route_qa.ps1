[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Uri,[switch]$ValidateOnly)
$ErrorActionPreference='Stop'
# Fixed navigation only. No path, endpoint, credential or command is allowed in a URL.
$role=switch -Regex -CaseSensitive ($Uri) {
    '^bbcoop-test://host/?\z' {'A';break}
    '^bbcoop-test://join/?\z' {'B';break}
    default {throw 'Unsupported co-op menu action.'}
}
if ($ValidateOnly) {"BB_MENU_ROUTE_VALID role=$role";return}
$panel=Join-Path $PSScriptRoot 'start_bbcoop_simple_lan_panel_qa.ps1'
& $panel -InitialRole $role -FromGameMenu
