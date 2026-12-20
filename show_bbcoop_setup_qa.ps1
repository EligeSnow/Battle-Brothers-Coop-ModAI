[CmdletBinding()]
param([string]$GameDirectory,[string]$NativeDirectory,[string]$Recipe,[string]$ToolDirectory,[switch]$DetectOnly,[switch]$SelfTestInstall)
$ErrorActionPreference='Stop'
function Locate-Game {
    $id='1590012242'; $p=@()
    foreach($key in @("HKLM:\SOFTWARE\WOW6432Node\GOG.com\Games\$id","HKLM:\SOFTWARE\GOG.com\Games\$id","HKCU:\SOFTWARE\GOG.com\Games\$id")){
        $v=Get-ItemProperty -LiteralPath $key -ErrorAction SilentlyContinue
        if($v){$p+=@($v.path,$v.installPath)}
    }
    $p+=@((Join-Path $env:ProgramFiles 'GOG Galaxy\Games\Battle Brothers'),(Join-Path $env:ProgramFiles 'GOG Games\Battle Brothers'))
    foreach($candidate in ($p|Where-Object {$_}|Select-Object -Unique)){
        if((Test-Path -LiteralPath (Join-Path $candidate 'win32\BattleBrothers.exe') -PathType Leaf) -and
           (Test-Path -LiteralPath (Join-Path $candidate 'data\data_001.dat') -PathType Leaf)){return $candidate}
    }
}
if(!$GameDirectory){$GameDirectory=Locate-Game}
if($DetectOnly){
    if($GameDirectory){'BB_SETUP_DETECT=FOUND'}else{'BB_SETUP_DETECT=NOT_FOUND'}
    return
}
if(!$NativeDirectory -or !$Recipe){throw 'Start Setup from its reviewed mod staging package.'}
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
if([Threading.Thread]::CurrentThread.GetApartmentState() -ne 'STA'){throw 'Use PowerShell with -STA for setup.'}
$window=[Windows.Forms.Form]::new()
$window.Text='Battle Brothers · Установка кооператива'
$window.StartPosition='CenterScreen'
$window.ClientSize=[Drawing.Size]::new(560,226)
$window.FormBorderStyle='FixedDialog';$window.MaximizeBox=$false;$window.MinimizeBox=$false
$window.Font=[Drawing.Font]::new('Segoe UI',10)
$title=[Windows.Forms.Label]::new();$title.SetBounds(18,16,524,30)
$title.Text='Установить Battle Brothers Co-op'
$title.Font=[Drawing.Font]::new('Segoe UI',16,[Drawing.FontStyle]::Bold)
$label=[Windows.Forms.Label]::new();$label.SetBounds(18,58,524,22)
$label.Text='Твоя папка Battle Brothers (GOG 1.5.0.15)'
$path=[Windows.Forms.TextBox]::new();$path.SetBounds(18,86,396,28);$path.Text=$GameDirectory
$browse=[Windows.Forms.Button]::new();$browse.SetBounds(428,84,114,30);$browse.Text='Выбрать…'
$start=[Windows.Forms.Button]::new();$start.SetBounds(428,171,114,32);$start.Text='Установить'
$status=[Windows.Forms.Label]::new();$status.SetBounds(18,123,524,44)
$status.Text='Создаст отдельную папку. Оригинальная игра и сохранения останутся как есть.'
$window.Controls.AddRange(@($title,$label,$path,$browse,$start,$status))
$browse.Add_Click({
    $dlg=[Windows.Forms.FolderBrowserDialog]::new()
    try{
        $dlg.Description='Выбери папку установленной Battle Brothers'
        if([IO.Directory]::Exists($path.Text)){$dlg.SelectedPath=$path.Text}
        if($dlg.ShowDialog($window) -eq 'OK'){$path.Text=$dlg.SelectedPath}
    }finally{$dlg.Dispose()}
})
$install=[pscustomobject]@{Process=$null;Stdout=$null;Stderr=$null}
$timer=[Windows.Forms.Timer]::new()
$timer.Interval=500
$scopeMarker=Join-Path $PSScriptRoot 'scoped-preview-v4.marker'
$installName=if((Test-Path -LiteralPath $scopeMarker -PathType Leaf) -and
    [IO.File]::ReadAllText($scopeMarker).Trim() -ceq 'BB-COOP-SCOPED-PREVIEW-1'){
    'Battle Brothers Co-op v4'
}else{'Battle Brothers Co-op v3'}
$resumeMarker=Join-Path $PSScriptRoot 'scoped-preview-resume.marker'
if($installName -ceq 'Battle Brothers Co-op v4' -and (Test-Path -LiteralPath $resumeMarker -PathType Leaf) -and
    [IO.File]::ReadAllText($resumeMarker).Trim() -ceq 'BB-COOP-SCOPED-RESUME-1'){
    $installName='Battle Brothers Co-op v5'
}
$mixedMarker=Join-Path $PSScriptRoot 'scoped-preview-mixed.marker'
if($installName -ceq 'Battle Brothers Co-op v5' -and (Test-Path -LiteralPath $mixedMarker -PathType Leaf) -and
    [IO.File]::ReadAllText($mixedMarker).Trim() -ceq 'BB-COOP-SCOPED-MIXED-1'){
    $kitModule=Join-Path $PSScriptRoot 'src\scripts\coop_scoped_kit_order.nut'
    $installName=if(Test-Path -LiteralPath $kitModule -PathType Leaf){
        'Battle Brothers Co-op v7'
    }else{'Battle Brothers Co-op v6'}
}
$waitModule=Join-Path $PSScriptRoot 'src\scripts\coop_scoped_turn_handoff.nut'
if($installName -ceq 'Battle Brothers Co-op v7' -and (Test-Path -LiteralPath $waitModule -PathType Leaf) -and
    [IO.File]::ReadAllText($waitModule).Contains('"wait-turn"')){
    $installName='Battle Brothers Co-op v8'
}
$liveMarker=Join-Path $PSScriptRoot 'scoped-v9-live.marker'
if(Test-Path -LiteralPath $liveMarker -PathType Leaf){
    $liveFile=Get-Item -LiteralPath $liveMarker
    if($installName -cne 'Battle Brothers Co-op v8' -or
       ($liveFile.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
       [IO.File]::ReadAllText($liveFile.FullName).Trim() -cne 'BB-COOP-SCOPED-V9-LIVE-MENUS-1'){
        throw 'Invalid Battle Brothers Co-op v9 package marker.'
    }
    $installName='Battle Brothers Co-op v9'
    $preview=Join-Path $PSScriptRoot 'scoped-v9-player-preview.marker'
    if(Test-Path -LiteralPath $preview -PathType Leaf){
        if((Get-Item -LiteralPath $preview).Attributes -band [IO.FileAttributes]::ReparsePoint){
            throw 'Invalid v9 player preview marker.'
        }
        $variant=[IO.File]::ReadAllText($preview).Trim()
        $installName=switch -CaseSensitive ($variant){
            'BB-COOP-SCOPED-V9-PLAYER-PREVIEW-1' {'Battle Brothers Co-op v9 Preview'}
            'BB-COOP-V9.1-COMBAT-SYNC-PREVIEW-1' {'Battle Brothers Co-op v9.1 Combat Sync Preview'}
            default {throw 'Unknown v9 player preview marker.'}
        }
        $window.Text=$installName
    }
}
$defaultDestination=Join-Path $env:LOCALAPPDATA $installName
if($SelfTestInstall){
    $before=Get-Item -LiteralPath $GameDirectory
    if($before.Name -cne 'Battle Brothers - COOP TEST') {throw 'Use only the dedicated local game for the setup self-test.'}
    $defaultDestination=Join-Path $before.Parent.FullName ('Battle Brothers Co-op GUI regression '+[guid]::NewGuid().ToString('N'))
    $window.ShowInTaskbar=$false;$window.Opacity=0
}
$timer.Add_Tick({
    if(!$install.Process -or !$install.Process.HasExited){return}
    $timer.Stop()
    $code=$install.Process.ExitCode
    $standard=$install.Stdout.GetAwaiter().GetResult()
    $errorText=$install.Stderr.GetAwaiter().GetResult()
    $install.Process.Dispose();$install.Process=$null
    if($code -eq 0 -and $standard -match '(?m)^BB_SETUP_COOP_STAGED='){
        $status.Text='Готово. Ярлык «Battle Brothers - Co-op» находится в новой папке.'
        $start.Enabled=$true;$start.Text='Открыть папку'
    }else{
        $status.Text='Установка остановилась. Проверь версию игры или выбери другую папку.'
        if($errorText -match 'reviewed Battle Brothers|pinned dependency'){
            $status.Text='Нужна проверенная версия GOG 1.5.0.15; обычная игра не менялась.'
        }
        $browse.Enabled=$true;$path.Enabled=$true;$start.Enabled=$true
    }
})
$start.Add_Click({
    if($start.Text -ceq 'Открыть папку'){
        Invoke-Item -LiteralPath $defaultDestination
        return
    }
    try{
        if(![IO.Directory]::Exists($path.Text)){throw 'Выбери папку установленной игры.'}
        if(Test-Path -LiteralPath $defaultDestination){throw 'Папка кооператива уже существует. Setup её не перезапишет.'}
        $psi=[Diagnostics.ProcessStartInfo]::new([Environment]::ProcessPath)
        $psi.UseShellExecute=$false;$psi.CreateNoWindow=$true
        $psi.RedirectStandardOutput=$true;$psi.RedirectStandardError=$true
        foreach($argument in @('-NoLogo','-NoProfile','-File',(Join-Path $PSScriptRoot 'run_bbcoop_setup_qa.ps1'),
                 '-GameDirectory',$path.Text,'-OutputDirectory',$defaultDestination,
                 '-NativeDirectory',$NativeDirectory,'-Recipe',$Recipe)){
            $psi.ArgumentList.Add($argument)
        }
        if($ToolDirectory){$psi.ArgumentList.Add('-ToolDirectory');$psi.ArgumentList.Add($ToolDirectory)}
        if($SelfTestInstall -and $installName -in @('Battle Brothers Co-op v9','Battle Brothers Co-op v9 Preview','Battle Brothers Co-op v9.1 Combat Sync Preview')){
            $psi.ArgumentList.Add('-VerifyLiveCandidate')
        }
        $install.Process=[Diagnostics.Process]::Start($psi)
        $install.Stdout=$install.Process.StandardOutput.ReadToEndAsync()
        $install.Stderr=$install.Process.StandardError.ReadToEndAsync()
        $status.Text='Проверяю версию, копирую игру и подключаю кооператив…'
        $browse.Enabled=$false;$path.Enabled=$false;$start.Enabled=$false
        $timer.Start()
    }catch{$status.Text=$_.Exception.Message}
})
$window.Add_FormClosing({
    param($sender,$eventArgs)
    if($install.Process -and !$install.Process.HasExited){$eventArgs.Cancel=$true}
})
try{
    if($SelfTestInstall){
        $window.Show();[Windows.Forms.Application]::DoEvents();$start.PerformClick()
        $deadline=[DateTime]::UtcNow.AddMinutes(4)
        do{[Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 100}
        while($install.Process -and [DateTime]::UtcNow -lt $deadline)
        if($start.Text -cne 'Открыть папку' -or !(Test-Path -LiteralPath (Join-Path $defaultDestination 'Battle Brothers - Co-op.lnk') -PathType Leaf)){
            throw ('Setup UI self-test did not complete: '+$status.Text)
        }
        'BB_SETUP_GUI_CLICK=PASS'
    }else{$null=$window.ShowDialog()}
}finally{$timer.Dispose();$window.Dispose()}
