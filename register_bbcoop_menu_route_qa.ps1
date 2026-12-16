[CmdletBinding()]
param([ValidateSet('ValidateOnly','Install','Remove','Status')][string]$Action='ValidateOnly')
$ErrorActionPreference='Stop'
if (!$IsWindows -or $PSVersionTable.PSVersion.Major -lt 7) {throw 'Use PowerShell 7 on Windows.'}
$scheme='bbcoop-test'
$ownerTag='EligeSnow.BattleBrothers.QA.Menu.v1'
$registryPath='Software\Classes\'+$scheme
$handler=Join-Path $PSScriptRoot 'open_bbcoop_menu_route_qa.ps1'
$panel=Join-Path $PSScriptRoot 'start_bbcoop_playtest_panel_qa.ps1'
$pwsh=(Get-Command pwsh -CommandType Application | Select-Object -First 1).Source
foreach($file in @($handler,$panel,$pwsh)){
    $i=Get-Item -LiteralPath $file
    if($i.PSIsContainer -or ($i.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $i.FullName.Contains('"')){
        throw 'Invalid or redirected co-op handler file.'
    }
}
$command='"'+$pwsh+'" -NoLogo -NoProfile -STA -File "'+$handler+'" -Uri "%1"'
if ((& $handler 'bbcoop-test://host' -ValidateOnly) -cne 'BB_MENU_ROUTE_VALID role=A' -or
    (& $handler 'bbcoop-test://join' -ValidateOnly) -cne 'BB_MENU_ROUTE_VALID role=B'){
    throw 'The verified application routes are not available.'
}
if ($Action -eq 'ValidateOnly') {
    'BB_COOP_MENU_PROTOCOL_PREFLIGHT=PASS; no registry changes'
    return
}
$cu=[Microsoft.Win32.Registry]::CurrentUser
$key=$cu.OpenSubKey($registryPath)
if ($Action -eq 'Status') {
    if (!$key) {'BB_COOP_MENU_PROTOCOL=NOT_INSTALLED';return}
    try {
        $route=$key.OpenSubKey('shell\open\command')
        try {
            if ($key.GetValue('BBCoopOwner') -cne $ownerTag -or !$route -or $route.GetValue('') -cne $command) {
                'BB_COOP_MENU_PROTOCOL=DIFFERENT_HANDLER'
            } else {'BB_COOP_MENU_PROTOCOL=INSTALLED'}
        } finally {if($route){$route.Dispose()}}
    } finally {$key.Dispose()}
    return
}

if ($key) {
    $shell=$null;$open=$null;$route=$null
    try {
        if ($key.GetValue('BBCoopOwner') -cne $ownerTag -or
            ($key.GetSubKeyNames() -join ',') -cne 'shell' -or
            ($key.GetValueNames() | Where-Object {$_ -cnotin @('','URL Protocol','BBCoopOwner')})) {
            throw 'The URL scheme has a different owner or unexpected changes. It was not altered.'
        }
        $shell=$key.OpenSubKey('shell')
        $open=$shell.OpenSubKey('open')
        $route=$open.OpenSubKey('command')
        if (!$route -or ($shell.GetSubKeyNames() -join ',') -cne 'open' -or
            ($open.GetSubKeyNames() -join ',') -cne 'command' -or
            $shell.ValueCount -ne 0 -or $open.ValueCount -ne 0 -or
            $route.SubKeyCount -ne 0 -or $route.ValueCount -ne 1 -or $route.GetValue('') -cne $command) {
            throw 'Another command owns the co-op URL; no settings changed.'
        }
    } finally {
        foreach($k in @($route,$open,$shell,$key)){if($k){$k.Dispose()}}
    }
    if ($Action -eq 'Install') {'BB_COOP_MENU_PROTOCOL=ALREADY_INSTALLED';return}
}
if ($Action -eq 'Remove') {
    if (!$key) {'BB_COOP_MENU_PROTOCOL=NOT_INSTALLED';return}
    # Remove only the reviewed, individually verified leaves, never a recursive registry subtree.
    foreach($suffix in @('\shell\open\command','\shell\open','\shell','')){
        $cu.DeleteSubKey($registryPath+$suffix,$true)
    }
    'BB_COOP_MENU_PROTOCOL=REMOVED'
    return
}
$own=$cu.CreateSubKey($registryPath)
try {
    $own.SetValue('', 'URL: Battle Brothers Co-op test menu')
    $own.SetValue('URL Protocol', '')
    $own.SetValue('BBCoopOwner', $ownerTag)
    $route=$own.CreateSubKey('shell\open\command')
    try {$route.SetValue('', $command)}finally{$route.Dispose()}
} finally {$own.Dispose()}
'BB_COOP_MENU_PROTOCOL=INSTALLED'
