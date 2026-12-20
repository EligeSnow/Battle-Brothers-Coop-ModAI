[CmdletBinding()]
param([switch]$SelfTest,[string]$SelfTestSourceRun,[string]$SelfTestLocalIPv4,[ValidateSet('A','B')][string]$InitialRole='A',[switch]$FromGameMenu)
if (($SelfTestSourceRun -or $SelfTestLocalIPv4) -and (!$SelfTest -or !$SelfTestSourceRun -or !$SelfTestLocalIPv4)) {
    throw 'The dry-run QA input pair is allowed only with SelfTest.'
}
$ErrorActionPreference='Stop'
if (!$IsWindows -or $PSVersionTable.PSVersion.Major -lt 7) {throw 'Use PowerShell 7 on Windows.'}
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$form=[Windows.Forms.Form]::new()
$form.Text='Battle Brothers: закрытый тест кооператива'
$form.StartPosition='CenterScreen'
$form.ClientSize=[Drawing.Size]::new(720,650)
$form.MinimumSize=[Drawing.Size]::new(700,675)
$form.AutoScaleMode='Font'
$form.Font=[Drawing.Font]::new('Segoe UI',10)
$layout=[Windows.Forms.TableLayoutPanel]::new()
$layout.Dock='Fill'
$layout.Padding=[Windows.Forms.Padding]::new(16)
$layout.ColumnCount=2
$layout.RowCount=14
$layout.AutoScroll=$true
$null=$layout.ColumnStyles.Add([Windows.Forms.ColumnStyle]::new('Absolute',209))
$null=$layout.ColumnStyles.Add([Windows.Forms.ColumnStyle]::new('Percent',100))
for($i=0;$i -lt 13;$i++){
    $height=if($i -eq 0){48}elseif($i -eq 12){47}else{31}
    $null=$layout.RowStyles.Add([Windows.Forms.RowStyle]::new('Absolute',$height))
}
$null=$layout.RowStyles.Add([Windows.Forms.RowStyle]::new('Percent',100))
$form.Controls.Add($layout)

function AddLabel([string]$text,[int]$row) {
    $l=[Windows.Forms.Label]::new();$l.Text=$text;$l.Dock='Fill';$l.TextAlign='MiddleLeft'
    $layout.Controls.Add($l,0,$row)
    $l
}
function AddText([string]$label,[int]$row,[string]$text='',[switch]$Password) {
    $null=AddLabel $label $row
    $t=[Windows.Forms.TextBox]::new()
    $t.Dock='Fill';$t.Text=$text;$t.UseSystemPasswordChar=[bool]$Password
    $layout.Controls.Add($t,1,$row)
    $t
}
function AddSpan($control,[int]$row) {
    $layout.Controls.Add($control,0,$row)
    $layout.SetColumnSpan($control,2)
}
$intro=[Windows.Forms.Label]::new()
$intro.Text='Патруль, бой и совместное сохранение. Только отдельная тестовая копия. Сначала оба игрока нажимают «Проверить без подключения».'
$intro.Dock='Fill';$intro.TextAlign='MiddleLeft'
AddSpan $intro 0
$null=AddLabel 'Роль' 1
$role=[Windows.Forms.ComboBox]::new()
$role.DropDownStyle='DropDownList';$role.Dock='Fill'
$null=$role.Items.Add('Хост');$null=$role.Items.Add('Гость');$role.SelectedIndex=0
$layout.Controls.Add($role,1,1)
$null=AddLabel 'Ваш частный IPv4' 2
$local=[Windows.Forms.ComboBox]::new()
$local.DropDownStyle='DropDown';$local.Dock='Fill'
$layout.Controls.Add($local,1,2)
if (!$SelfTest) {
    $choices=@(& (Join-Path $PSScriptRoot 'get_bbcoop_private_interfaces_qa.ps1'))
    foreach($ip in $choices) {$null=$local.Items.Add($ip)}
    if($choices.Count -eq 1){$local.SelectedIndex=0}
}
$peer=AddText 'Частный IPv4 напарника' 3
$bootstrapPort=AddText 'Порт передачи мира' 4 '54554'
$gamePort=AddText 'Порт игры' 5 '54555'
$fingerprint=AddText 'Общий отпечаток сборки' 6
$worldLabel=AddLabel 'Папка исходного QA-прогона' 7
$world=[Windows.Forms.TextBox]::new();$world.Dock='Fill';$layout.Controls.Add($world,1,7)
$bootstrapKey=AddText 'Временный ключ мира' 8 -Password
$sessionKey=AddText 'Временный ключ игры' 9 -Password
$manual=[Windows.Forms.CheckBox]::new()
$manual.Text='Ручное управление (автоматический сценарий проверен локально)'
$manual.Dock='Fill'
AddSpan $manual 10
$note=[Windows.Forms.Label]::new();$note.Dock='Fill';$note.TextAlign='MiddleLeft'
$note.Text='Проверка не запускает игру. У хоста она также показывает SHA-256 мира.'
AddSpan $note 11
$actions=[Windows.Forms.FlowLayoutPanel]::new();$actions.Dock='Fill';$actions.WrapContents=$false
foreach($def in @(@('Проверить без подключения',190),@('Создать тестовую игру',185),@('Отпечаток этой копии',174))){
    $button=[Windows.Forms.Button]::new();$button.Text=$def[0];$button.Width=$def[1];$button.Height=34
    $actions.Controls.Add($button)
}
$preflight=$actions.Controls[0];$launch=$actions.Controls[1];$localFingerprint=$actions.Controls[2]
AddSpan $actions 12
$log=[Windows.Forms.TextBox]::new();$log.Multiline=$true;$log.ReadOnly=$true
$log.ScrollBars='Both';$log.WordWrap=$false;$log.Dock='Fill'
AddSpan $log 13
$state=@{Process=$null;Out=$null;Err=$null;Redact=@()}

function ShowResult([string]$value) {$log.Lines=($value -split '\r?\n')}
function SetBusy([bool]$busy) {
    $launch.Enabled=!$busy;$preflight.Enabled=!$busy;$localFingerprint.Enabled=!$busy;$role.Enabled=!$busy
}
$role.Add_SelectedIndexChanged({
    if ($role.SelectedIndex -eq 0) {
        $worldLabel.Text='Папка исходного QA-прогона'
        $launch.Text='Создать тестовую игру'
    } else {
        $worldLabel.Text='SHA-256 мира от хоста'
        $launch.Text='Подключиться к тесту'
    }
    $world.Clear()
})

function RunLauncher([bool]$check) {
    if ($state.Process) {return}
    try {
        $helper=Join-Path $PSScriptRoot 'get_bbcoop_playtest_launch_args_qa.ps1'
        $r=if($role.SelectedIndex -eq 0){'A'}else{'B'}
        $settings=@{
            Role=$r; LocalIPv4=$local.Text.Trim(); PeerIPv4=$peer.Text.Trim()
            BootstrapPort=[int]$bootstrapPort.Text; GamePort=[int]$gamePort.Text
            Fingerprint=$fingerprint.Text.Trim(); WorldSource=$world.Text.Trim()
            ManualDemo=$manual.Checked; ValidateOnly=$check
        }
        $childArgs=@(& $helper @settings)
        $start=[Diagnostics.ProcessStartInfo]::new()
        $start.FileName=(Get-Command pwsh -CommandType Application | Select-Object -First 1).Source
        $start.UseShellExecute=$false;$start.CreateNoWindow=$true
        $start.RedirectStandardOutput=$true;$start.RedirectStandardError=$true
        $start.StandardOutputEncoding=[Text.Encoding]::UTF8;$start.StandardErrorEncoding=[Text.Encoding]::UTF8
        foreach($argument in $childArgs){$start.ArgumentList.Add($argument)}
        $state.Redact=@()
        if ($check) {
            $null=$start.Environment.Remove('BBCOOP_BOOTSTRAP_KEY')
            $null=$start.Environment.Remove('BBCOOP_SESSION_KEY')
        } else {
            if ($bootstrapKey.Text -cnotmatch '^[A-Fa-f0-9]{64}$' -or
                $sessionKey.Text -cnotmatch '^[A-Fa-f0-9]{64}$' -or $bootstrapKey.Text -ieq $sessionKey.Text) {
                throw 'Нужны два разных временных ключа по 64 шестнадцатеричных символа.'
            }
            $start.Environment['BBCOOP_BOOTSTRAP_KEY']=$bootstrapKey.Text
            $start.Environment['BBCOOP_SESSION_KEY']=$sessionKey.Text
            $state.Redact=@($bootstrapKey.Text,$sessionKey.Text)
        }
        $state.Process=[Diagnostics.Process]::Start($start)
        $null=$start.Environment.Remove('BBCOOP_BOOTSTRAP_KEY')
        $null=$start.Environment.Remove('BBCOOP_SESSION_KEY')
        if (!$check) {$bootstrapKey.Clear();$sessionKey.Clear()}
        $state.Out=$state.Process.StandardOutput.ReadToEndAsync()
        $state.Err=$state.Process.StandardError.ReadToEndAsync()
        ShowResult $(if($check){'Проверяю параметры без подключения.'}else{'Ожидаю напарника и передачу мира. После проверки в игре выберите LAN Co-op (test).'})
        SetBusy $true
    } catch {
        if (!$state.Process) {$state.Redact=@();SetBusy $false}
        ShowResult $_.Exception.Message
    }
}
$preflight.Add_Click({RunLauncher $true})
$launch.Add_Click({RunLauncher $false})
$localFingerprint.Add_Click({
    try {
        $build=Join-Path $PSScriptRoot 'get_bbcoop_build_fingerprint.ps1'
        $value=& $build -JourneyAgreementDemo -CoopMenuDemo -ManualDemo:$manual.Checked
        if ($value -cnotmatch '^BB_COMPAT_FINGERPRINT=[A-F0-9]{64}$') {throw 'Не удалось получить отпечаток.'}
        $fingerprint.Text=$value.Substring('BB_COMPAT_FINGERPRINT='.Length)
        ShowResult "Сравните этот отпечаток с отпечатком напарника: $($fingerprint.Text)"
    } catch {ShowResult $_.Exception.Message}
})
$timer=[Windows.Forms.Timer]::new()
$timer.Interval=180
$timer.Add_Tick({
    if (!$state.Process -or !$state.Process.HasExited -or !$state.Out.IsCompleted -or !$state.Err.IsCompleted) {return}
    try {
        $text=$state.Out.GetAwaiter().GetResult()+[Environment]::NewLine+$state.Err.GetAwaiter().GetResult()
        foreach($key in $state.Redact){$text=$text.Replace($key,'[key]',[StringComparison]::OrdinalIgnoreCase)}
        if ($state.Process.ExitCode -ne 0) {$text="Запуск не завершился успешно."+[Environment]::NewLine+$text}
        ShowResult $text.Trim()
    } finally {
        $state.Process.Dispose();$state.Process=$null;$state.Out=$null;$state.Err=$null;$state.Redact=@()
        SetBusy $false
    }
})
if ($InitialRole -ceq 'B') { $role.SelectedIndex=1 }
if ($FromGameMenu) {
    $intro.Text='Панель открыта из меню Co-op. Сначала закройте обычную игру, затем запускайте тестовую сессию.'
}
$form.Add_FormClosing({
    param($source,$eventArgs)
    if ($state.Process) {
        $eventArgs.Cancel=$true
        ShowResult 'Дождитесь окончания передачи или сетевого тайм-аута. Панель не закрывает запущенную игру.'
    }
})
try {
    if ($SelfTest) {
        if (!$bootstrapKey.UseSystemPasswordChar -or !$sessionKey.UseSystemPasswordChar -or
            $launch.Text -cne $(if($InitialRole -ceq 'A'){'Создать тестовую игру'}else{'Подключиться к тесту'}) -or
            $role.SelectedIndex -ne $(if($InitialRole -ceq 'A'){0}else{1}) -or
            $state.Process -or $preflight.Text -cne 'Проверить без подключения') {throw 'Unexpected host controls.'}
        $role.SelectedIndex=0;$world.Text='synthetic';$role.SelectedIndex=1
        if ($launch.Text -cne 'Подключиться к тесту' -or $world.Text -ne '' -or
            $worldLabel.Text -cne 'SHA-256 мира от хоста' -or $state.Process) {throw 'Unexpected guest controls.'}
        if ($SelfTestSourceRun) {
            $timer.Start()
            $local.Text=$SelfTestLocalIPv4;$peer.Text='192.168.248.201'
            if ($peer.Text -ceq $local.Text) {$peer.Text='192.168.248.202'}
            $localFingerprint.PerformClick()
            # PerformClick may skip an invisible form; call the same read-only report if so.
            if (!$fingerprint.Text) {
                $value=& (Join-Path $PSScriptRoot 'get_bbcoop_build_fingerprint.ps1') -JourneyAgreementDemo -CoopMenuDemo
                $fingerprint.Text=$value.Substring('BB_COMPAT_FINGERPRINT='.Length)
            }
            $hostSave=Join-Path $SelfTestSourceRun 'A\profile\Documents\Battle Brothers\savegames\bbcoop_qa_roundtrip_A.sav'
            $hash=(Get-FileHash -LiteralPath $hostSave).Hash
            foreach($test in @(@(0,$SelfTestSourceRun,'A'),@(1,$hash,'B'))) {
                $role.SelectedIndex=$test[0];$world.Text=$test[1]
                RunLauncher $true
                if (!$state.Process) {throw 'Dry-run child did not start.'}
                $end=(Get-Date).AddSeconds(30)
                while($state.Process -and (Get-Date) -lt $end){
                    [Windows.Forms.Application]::DoEvents()
                    Start-Sleep -Milliseconds 80
                }
                if ($state.Process -or $log.Text -notmatch "BB_PRIVATE_PLAN_VALID_NO_NETWORK role=$($test[2])") {
                    throw 'Dry-run child did not complete successfully.'
                }
            }
            $timer.Stop()
            'BB_PLAYTEST_PANEL_PREFLIGHT=PASS both roles through fresh child processes'
        }
        'BB_PLAYTEST_PANEL=PASS constructed both roles; no networking or game'
    } else {
        if ([Threading.Thread]::CurrentThread.GetApartmentState() -ne 'STA') {throw 'Запустите панель через pwsh -STA -File.'}
        $timer.Start();$null=$form.ShowDialog()
    }
} finally {$timer.Dispose();$form.Dispose()}
