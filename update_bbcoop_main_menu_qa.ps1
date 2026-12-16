[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$ModDirectory,
    [Parameter(Mandatory=$true)][string]$GameArchive,
    [Parameter(Mandatory=$true)][string]$OriginalModule
)
$ErrorActionPreference='Stop'
function Replace-Unique([string]$s,[string]$a,[string]$b) {
    $a=$a -replace '\r+\n',[string][char]10
    $b=$b -replace '\r+\n',[string][char]10
    if ([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1) {throw 'Expected exact main-menu seam missing.'}
    $s.Replace($a,$b)
}
$gamePin='1195D363D7A2268C8EB719FEE8CF0976975FEA4054ED8BFFB81B98D3D4B5AE7E'
if ((Get-FileHash -LiteralPath $GameArchive).Hash -cne $gamePin) {throw 'Unexpected base archive for the co-op menu.'}
$modulePin='191D11D0511D816C15D7AC8EC2B5A31D5D2C8E4CF7E5B47B0EDCB47550D413DB'
if ((Get-Item -LiteralPath $OriginalModule).Attributes -band [IO.FileAttributes]::ReparsePoint -or
    (Get-FileHash -LiteralPath $OriginalModule).Hash -cne $modulePin) {throw 'Unexpected extracted main-menu module.'}
$moduleFile=Join-Path $ModDirectory 'scripts\ui\screens\menu\modules\main_menu_module.nut'
$module=[IO.File]::ReadAllText($OriginalModule) -replace '\r+\n',[string][char]10
$menuFile=Join-Path $ModDirectory 'scripts\states\main_menu_state.nut'
$uiPath='ui/screens/menu/modules/main_menu/main_menu_module.js'
$menu=[IO.File]::ReadAllText($menuFile) -replace '\r+\n',[string][char]10
$zip=[IO.Compression.ZipFile]::OpenRead($GameArchive)
try {
    $entry=$zip.GetEntry($uiPath)
    if ($entry.Length -lt 1000 -or $entry.Length -gt 131072) {throw 'Missing or invalid base main-menu JavaScript.'}
    $reader=[IO.StreamReader]::new($entry.Open())
    try {$js=$reader.ReadToEnd() -replace '\r+\n',[string][char]10} finally {$reader.Dispose()}
} finally {$zip.Dispose()}

$menu=Replace-Unique $menu 'if ("CoopQAAutoStart" in root && root.CoopQAAutoStart && !this.m.CoopBotStarted)' @"
if ("CoopQAAutoStart" in root && root.CoopQAAutoStart && !this.m.CoopBotStarted &&
            !("CoopQAMenuStart" in root && root.CoopQAMenuStart))
"@
$menu=Replace-Unique $menu '		local mainMenuModule = this.m.MainMenuScreen.getMainMenuModule();' @"
		local mainMenuModule = this.m.MainMenuScreen.getMainMenuModule();
        mainMenuModule.setOnCoopPreparedPressedListener(this.coopQAMenuStartPrepared.bindenv(this));
"@
$menu=Replace-Unique $menu '	function onHide()' @"
    function coopQAMenuStartPrepared()
    {
        local root = this.getroottable();
        if (!("CoopQAMenuStart" in root && root.CoopQAMenuStart &&
            "CoopQAColdRestart" in root && root.CoopQAColdRestart) || this.m.CoopBotStarted) return;
        local role = root.coopNativeLocalPartyId();
        local net = root.coopNativeSessionState();
        if ((role == "party_A" && (net == "HOST_WAITING" || net == "HOST_JOINED")) ||
            (role == "party_B" && (net == "GUEST_JOINING" || net == "GUEST_JOINED")))
        {
            this.m.CoopBotStarted = true;
            this.m.SelectedScenarioID = 999;
            this.m.SelectedCampaignFileName = role == "party_A" ? "bbcoop_qa_roundtrip_A" : "bbcoop_qa_roundtrip_B";
            this.logInfo("COOP_QA_MENU_START role=" + role + " slot=" + this.m.SelectedCampaignFileName);
            this.logInfo("COOP_QA_COLD_REQUESTED " + this.m.SelectedCampaignFileName);
            this.LoadingScreen.show();
        }
    }

	function onHide()
"@
$module=Replace-Unique $module '		OnResumePressedListener = null,' @"
		OnResumePressedListener = null,
        OnCoopPreparedPressedListener = null,
"@
$module=Replace-Unique $module '	function setOnResumePressedListener( _listener )' @"
    function setOnCoopPreparedPressedListener( _listener )
    {
        this.m.OnCoopPreparedPressedListener = _listener;
    }

    function onCoopPreparedButtonPressed()
    {
        if (this.m.OnCoopPreparedPressedListener != null)
            this.m.OnCoopPreparedPressedListener();
    }

    function onCoopPreparedButtonReady()
    {
        local root = this.getroottable();
        this.logInfo("COOP_QA_MENU_READY");
        if ("CoopQAMenuAutoPress" in root && root.CoopQAMenuAutoPress)
            this.onCoopPreparedButtonPressed();
    }

	function setOnResumePressedListener( _listener )
"@
$module=Replace-Unique $module '		this.m.OnResumePressedListener = null;' @"
		this.m.OnResumePressedListener = null;
        this.m.OnCoopPreparedPressedListener = null;
"@
$js=Replace-Unique $js @"
    button = buttonLayout.createTextButton("Scenarios", function ()
    {
        self.notifyBackendScenariosButtonPressed();
"@ @"
    button = buttonLayout.createTextButton("LAN Co-op (test)", function ()
    {
        SQ.call(self.mSQHandle, 'onCoopPreparedButtonPressed');
"@
$start=$js.IndexOf('MainMenuModule.prototype.createMainMenuButtons = function ()')
$end=$js.IndexOf('MainMenuModule.prototype.createWorldMapMenuButtons = function')
$body=$js.Substring($start,$end-$start)
$close=$body.LastIndexOf('};')
if($close -lt 0){throw 'Expected exact end of main-menu button creation.'}
$js=$js.Insert($start+$close,"    SQ.call(this.mSQHandle, 'onCoopPreparedButtonReady');"+[char]10)
$ui=Join-Path $ModDirectory $uiPath
$null=New-Item -Path (Split-Path -Parent $ui) -ItemType Directory -Force
$null=New-Item -Path (Split-Path -Parent $moduleFile) -ItemType Directory -Force
[IO.File]::WriteAllText($moduleFile,$module)
[IO.File]::WriteAllText($menuFile,$menu)
[IO.File]::WriteAllText($ui,$js)
