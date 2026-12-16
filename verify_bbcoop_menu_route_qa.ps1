$ErrorActionPreference='Stop'
$f=Join-Path $PSScriptRoot 'open_bbcoop_menu_route_qa.ps1'
if ((& $f 'bbcoop-test://host' -ValidateOnly) -cne 'BB_MENU_ROUTE_VALID role=A' -or
    (& $f 'bbcoop-test://join/' -ValidateOnly) -cne 'BB_MENU_ROUTE_VALID role=B'){throw 'Verified routes changed.'}
foreach($bad in @(
    'bbcoop-test://install','bbcoop-test://host/settings','bbcoop-test://join?port=1234',
    'bbcoop-test://host#again','bbcoop-test://join@invalid','bbcoop-test://host/%2e%2e/',
    'bbcoop-test://host%22','file:///c:/anything',("bbcoop-test://host"+[char]10+"other")
)){
    $rejected=$false
    try {$null=& $f $bad -ValidateOnly} catch {$rejected=$_.Exception.Message -ceq 'Unsupported co-op menu action.'}
    if(!$rejected){throw 'An unrecognized menu action could reach the launcher.'}
}
'BB_NORMAL_MENU_ROUTE=PASS only fixed host and guest actions accepted'
