[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$GameArchive,
    [switch]$VerifyOnly,[switch]$AutoReturn
)
$ErrorActionPreference='Stop'
$pin='1195D363D7A2268C8EB719FEE8CF0976975FEA4054ED8BFFB81B98D3D4B5AE7E'
$raw=Get-Item -LiteralPath $GameArchive
if ($raw.Name -cne 'data_001.dat' -or ($raw.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
    (Get-FileHash -LiteralPath $raw.FullName).Hash -cne $pin) {throw 'Expected the reviewed GOG 1.5.0.15 data archive.'}
$uiPath='ui/screens/menu/modules/main_menu/main_menu_module.js'
$base=[IO.Compression.ZipFile]::OpenRead($raw.FullName)
try {
    $entry=$base.GetEntry($uiPath)
    if (!$entry -or $entry.Length -lt 1000 -or $entry.Length -gt 131072) {throw 'Invalid reviewed menu resource.'}
    $reader=[IO.StreamReader]::new($entry.Open())
    try {$js=$reader.ReadToEnd() -replace '\r+\n',[string][char]10} finally {$reader.Dispose()}
} finally {$base.Dispose()}

$source=Join-Path $PSScriptRoot 'src\ui\coop_normal_menu.js'
$addon=[IO.File]::ReadAllText($source)
if($AutoReturn){
    $status=& (Join-Path $PSScriptRoot 'register_bbcoop_menu_route_qa.ps1') -Action Status
    if($status -cne 'BB_COOP_MENU_PROTOCOL=INSTALLED'){throw 'Install the optional co-op menu route before generating an automatic game handoff.'}
    $addon=$addon.Replace('var bbcoopNormalAutoReturn = false;','var bbcoopNormalAutoReturn = true;')
}
$old=@'
    var button = buttonLayout.createTextButton("New Campaign", function ()
'@
$new=@'
    var coOpButton = buttonLayout.createTextButton("Co-op", function ()
    {
        bbcoopNormalMenuShow(self);
    }, '', 4);
    bbcoopStyleNormalMenuButton(coOpButton);
    row = $('<div class="row"></div>');
    this.mButtonContainer.append(row);
    buttonLayout = $('<div class="l-center"></div>');
    row.append(buttonLayout);
    var button = buttonLayout.createTextButton("New Campaign", function ()
'@
$old=$old -replace '\r+\n',[string][char]10
$new=$new -replace '\r+\n',[string][char]10
if ([regex]::Matches($js,[regex]::Escape($old)).Count -ne 1 -or $js.Contains('bbcoopNormalMenuShow')) {
    throw 'The reviewed normal-menu seam is missing or already modified.'
}
$js=$addon+[char]10+$js.Replace($old,$new)
if ($VerifyOnly) {
    'BB_NORMAL_MENU_SOURCE=PASS approved archive and exact menu seam; no game or network'
    return
}

# The generated ZIP contains part of the player's own game and stays local.
# Do not put it in GitHub or overwrite an installed mod from this builder.
$root='C:\Games\Battle Brothers - COOP TEST\local\coop-campaign-1.5.0.15-build'
$existing=Get-Item -LiteralPath $root
if (($existing.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {throw 'Redirected build directory.'}
$output=Join-Path $root ('normal-menu-'+[guid]::NewGuid().ToString('N'))
$null=New-Item -Path $output -ItemType Directory
$zipPath=Join-Path $output 'zzz_bbcoop_menu_local.zip'
$zip=[IO.Compression.ZipFile]::Open($zipPath,[IO.Compression.ZipArchiveMode]::Create)
try {
    $entry=$zip.CreateEntry($uiPath,[IO.Compression.CompressionLevel]::Optimal)
    $writer=[IO.StreamWriter]::new($entry.Open(),[Text.UTF8Encoding]::new($false))
    try {$writer.Write($js)} finally {$writer.Dispose()}
} finally {$zip.Dispose()}
"BB_NORMAL_MENU_ASSET_ZIP=$zipPath"
