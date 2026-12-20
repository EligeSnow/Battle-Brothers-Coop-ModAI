[CmdletBinding()]
param([ValidateSet('A','B')][string]$InitialRole='A',[switch]$FromGameMenu,[switch]$SelfTest,[switch]$SelfTestAnchor,[ValidateSet(100,125,150,200)][int]$SelfTestScalePercent=100)
$ErrorActionPreference='Stop'
if(($SelfTestAnchor -or $SelfTestScalePercent -ne 100) -and !$SelfTest){throw 'Desktop-anchor test mode requires SelfTest.'}
if(!$IsWindows -or $PSVersionTable.PSVersion.Major -lt 7){throw 'Use PowerShell 7 on Windows.'}
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot 'get_bbcoop_lan_discovery_qa.ps1')

$single=$null;$focus=$null
if(!$SelfTest){
    $first=$false
    $single=[Threading.Mutex]::new($true,'Local\BBCoopSimpleLobby-QA-v1',[ref]$first)
    $focus=[Threading.EventWaitHandle]::new($false,[Threading.EventResetMode]::AutoReset,'Local\BBCoopSimpleLobbyFocus-QA-v1')
    if(!$first){
        $null=$focus.Set()
        $focus.Dispose();$single.Dispose()
        return
    }
}
$form=[Windows.Forms.Form]::new()
$form.Text='Battle Brothers · Локальная игра'
$form.StartPosition='CenterScreen'
$form.ClientSize=[Drawing.Size]::new(480,350)
$form.MinimumSize=[Drawing.Size]::new(470,380)
$form.Font=[Drawing.Font]::new('Segoe UI',11)
$form.AutoScaleDimensions=[Drawing.SizeF]::new(96.0,96.0)
$form.AutoScaleMode='Dpi'
$form.BackColor=[Drawing.Color]::FromArgb(43,32,24)
$form.ForeColor=[Drawing.Color]::FromArgb(239,219,179)
$layout=[Windows.Forms.TableLayoutPanel]::new()
$layout.Dock='Fill';$layout.Padding=[Windows.Forms.Padding]::new(18)
$layout.ColumnCount=1;$layout.RowCount=5
foreach($h in 48,52,60){$null=$layout.RowStyles.Add([Windows.Forms.RowStyle]::new('Absolute',$h))}
$null=$layout.RowStyles.Add([Windows.Forms.RowStyle]::new('Percent',100))
$null=$layout.RowStyles.Add([Windows.Forms.RowStyle]::new('Absolute',50))
$form.Controls.Add($layout)
$title=[Windows.Forms.Label]::new()
$title.Text='Локальная игра';$title.Font=[Drawing.Font]::new('Segoe UI',19,[Drawing.FontStyle]::Bold);$title.Dock='Fill'
$layout.Controls.Add($title,0,0)
$modes=[Windows.Forms.FlowLayoutPanel]::new();$modes.Dock='Fill';$modes.WrapContents=$false;$modes.Margin=[Windows.Forms.Padding]::new(0)
$layout.Controls.Add($modes,0,1)
function NewButton([string]$name,[int]$width){
    $b=[Windows.Forms.Button]::new()
    $b.Text=$name;$b.Width=$width;$b.Height=38;$b.FlatStyle='Flat'
    $b.BackColor=[Drawing.Color]::FromArgb(76,54,33);$b.ForeColor=[Drawing.Color]::FromArgb(250,229,182)
    $b
}
$hostButton=NewButton 'Создать игру' 136
$joinButton=NewButton 'Найти игру' 136
$resumeButton=NewButton 'Продолжить' 136
$resumeButton.Visible=$false
$modes.Controls.Add($hostButton);$modes.Controls.Add($joinButton);$modes.Controls.Add($resumeButton)
$status=[Windows.Forms.Label]::new();$status.Dock='Fill';$status.TextAlign='MiddleLeft'
$status.Text='Подключитесь к одной локальной сети.'
$layout.Controls.Add($status,0,2)
$rooms=[Windows.Forms.ListBox]::new();$rooms.Dock='Fill';$rooms.DisplayMember='Label'
$rooms.BackColor=[Drawing.Color]::FromArgb(54,41,31);$rooms.ForeColor=$form.ForeColor
$layout.Controls.Add($rooms,0,3)
$footer=[Windows.Forms.FlowLayoutPanel]::new();$footer.Dock='Fill';$footer.WrapContents=$false;$footer.Margin=[Windows.Forms.Padding]::new(0)
$layout.Controls.Add($footer,0,4)
$connect=NewButton 'Подключиться' 204
$cancel=NewButton 'Отмена' 204
$connect.Enabled=$false;$cancel.Enabled=$false
$footer.Controls.Add($connect);$footer.Controls.Add($cancel)

$state=@{ Child=$null;Out=$null;OutDone=$false;Phase='idle';Err=$null;Socket=$null;Games=@{};Build=$null;ResumeAvailable=$false;Scheduled=$false;Expiry=$null }
function FitLobbyRow([Windows.Forms.FlowLayoutPanel]$row,[Windows.Forms.Control[]]$active) {
    if($active.Count -lt 1 -or $row.ClientSize.Width -lt 50){return}
    $unit=[int][Math]::Floor($row.ClientSize.Width/[double]$active.Count)
    if($unit -lt 8){return}
    foreach($b in $active){$b.Width=[Math]::Max(1,$unit-$b.Margin.Horizontal-1)}
}
function FitLobbyRows {
    if($state.ResumeAvailable){FitLobbyRow $modes @($hostButton,$joinButton,$resumeButton)}
    else{FitLobbyRow $modes @($hostButton,$joinButton)}
    FitLobbyRow $footer @($connect,$cancel)
}
$modes.add_SizeChanged({FitLobbyRows})
$footer.add_SizeChanged({FitLobbyRows})
function ResetControls {
    FitLobbyRows
    $hostButton.Enabled=!$state.Child;$joinButton.Enabled=!$state.Child
    $resumeButton.Visible=$state.ResumeAvailable;$resumeButton.Enabled=!$state.Child
    FitLobbyRows
    $connect.Enabled=(!$state.Child -and $null -ne $rooms.SelectedItem -and $rooms.SelectedItem.Compatible)
    $cancel.Enabled=(($null -ne $state.Child) -or ($null -ne $state.Socket))
}
function StopScan {
    if($state.Socket){$state.Socket.Dispose();$state.Socket=$null}
    $state.Games.Clear()
    $rooms.Items.Clear()
    ResetControls
}
function EnsureBuild {
    if(!$state.Build){
        $status.Text='Проверяю сборку игры…'
        $form.Refresh()
        $raw=& (Join-Path $PSScriptRoot 'get_bbcoop_build_fingerprint.ps1') -JourneyAgreementDemo -ManualDemo
        if($raw -cnotmatch '^BB_COMPAT_FINGERPRINT=[A-F0-9]{64}$'){throw 'Не удалось определить совместимость сборки.'}
        $state.Build=$raw.Substring('BB_COMPAT_FINGERPRINT='.Length)
    }
}
function RefreshResumeChoice {
    EnsureBuild
    $find=Join-Path $PSScriptRoot 'find_bbcoop_host_checkpoint_qa.ps1'
    $state.ResumeAvailable=(& $find -Build $state.Build -Available) -eq $true
    ResetControls
}
function StartScan {
    if($state.Child -or $state.Socket){return}
    try {
        EnsureBuild
        $udp=[Net.Sockets.UdpClient]::new([Net.Sockets.AddressFamily]::InterNetwork)
        try{
            # Passive discovery only. Discard broadcasts not received from our private subnet.
            $udp.Client.ExclusiveAddressUse=$true
            $udp.Client.Bind([Net.IPEndPoint]::new([Net.IPAddress]::Any,$script:BBCoopLanDiscoveryPort))
            $state.Socket=$udp
        } catch {$udp.Dispose();throw}
        $status.Text='Ищу игры в локальной сети…'
        ResetControls
    } catch { $status.Text=$_.Exception.Message; ResetControls }
}
function GetRoomLabel($entry,$binding) {
    $network=if($binding.Radmin){'Radmin VPN'}else{'LAN'}
    $room=$entry.Room.Substring(0,6)
    $fit=if($entry.Build -ceq $state.Build){''}else{' · другая сборка'}
    $name=if($entry.Resume){'Продолжение'}else{'Battle Brothers'}
    "$name · $network · $room$fit"
}
function ListRooms {
    if(!$state.Socket){return}
    $now=[datetime]::UtcNow
    for($i=0;$i -lt 24 -and $state.Socket.Available -gt 0;$i++){
        $ep=[Net.IPEndPoint]::new([Net.IPAddress]::Any,0)
        $packet=$state.Socket.Receive([ref]$ep)
        $entry=Read-CoopLanBeacon $packet
        if(!$entry){continue}
        $binding=Find-CoopLanBinding $ep.Address
        if(!$binding){continue}
        $key=$ep.Address.ToString()+':'+$entry.Room
        if($state.Games.ContainsKey($key)){
            $item=$state.Games[$key]
            if($item.Beacon -ceq $entry.Wire){$item.Seen=$now}
        } elseif($state.Games.Count -lt 24) {
            $item=[pscustomobject]@{
                Label=GetRoomLabel $entry $binding
                Peer=$ep.Address.ToString(); Beacon=$entry.Wire; Seen=$now
                Compatible=$entry.Build -ceq $state.Build
            }
            $state.Games[$key]=$item
            $null=$rooms.Items.Add($item)
        }
    }
    foreach($key in @($state.Games.Keys)){
        $item=$state.Games[$key]
        if(($now-$item.Seen).TotalSeconds -gt 4){
            $rooms.Items.Remove($item)
            $state.Games.Remove($key)
        }
    }
    if($rooms.Items.Count -ne 0){
        if($rooms.SelectedIndex -lt 0){
            $preferred=$null
            foreach($item in $rooms.Items){if($item.Compatible){$preferred=$item;break}}
            if($preferred){$rooms.SelectedItem=$preferred}else{$rooms.SelectedIndex=0}
        }
        $status.Text=if($rooms.SelectedItem.Compatible){'Выбери игру и нажми «Подключиться».'}else{'Игра в сети найдена, но сборки различаются. Обновите копии на обоих ПК.'}
    }else{$status.Text='Ищу игры… Оба игрока должны быть в одной сети.'}
    ResetControls
}
function StartRole([string]$mode,$room){
    if($state.Child){return}
    try{
        if($mode -ceq 'ResumeHost' -and !$state.ResumeAvailable){throw 'Нет готового сохранения для продолжения.'}
        if($mode -ceq 'Join'){
            if(!$room -or ([datetime]::UtcNow-$room.Seen).TotalSeconds -gt 4){throw 'Выбранная игра больше не видна.'}
            if(!$room.Compatible){throw 'Эта игра использует другую сборку. Подключение не начато.'}
            $argsForRole=@('-Peer',$room.Peer,'-Beacon',$room.Beacon)
        }else{$argsForRole=@()}
        StopScan
        $scriptPath=Join-Path $PSScriptRoot 'start_bbcoop_lan_rendezvous_qa.ps1'
        $psi=[Diagnostics.ProcessStartInfo]::new()
        $psi.FileName=(Get-Command pwsh -CommandType Application|Select-Object -First 1).Source
        $psi.UseShellExecute=$false;$psi.CreateNoWindow=$true
        $psi.RedirectStandardOutput=$true;$psi.RedirectStandardError=$true
        foreach($a in @('-NoLogo','-NoProfile','-NonInteractive','-File',$scriptPath,'-Mode',$mode,'-AnchorHwnd',[string]$form.Handle.ToInt64())+$argsForRole){
            $psi.ArgumentList.Add($a)
        }
        $null=$psi.Environment.Remove('BBCOOP_BOOTSTRAP_KEY')
        $null=$psi.Environment.Remove('BBCOOP_SESSION_KEY')
        $state.Child=[Diagnostics.Process]::Start($psi)
        $state.Phase='preflight';$state.OutDone=$false
        $state.Out=$state.Child.StandardOutput.ReadLineAsync()
        $state.Err=$state.Child.StandardError.ReadToEndAsync()
        $status.Text=if($mode -ceq 'Host'){'Проверяю сборку и исходный мир…'}elseif($mode -ceq 'ResumeHost'){'Готовлю сохранённую игру…'}else{'Подключаюсь к выбранной игре…'}
        ResetControls
    }catch{ $status.Text=$_.Exception.Message;ResetControls }
}
function StopWaiting {
    StopScan
    if($state.Child -and !$state.Child.HasExited){$state.Child.Kill()}
    if($state.Child){$null=$state.Child.WaitForExit(3000);$state.Child.Dispose()}
    $state.Child=$null;$state.Out=$null;$state.Err=$null
    $status.Text='Ожидание остановлено.'
    ResetControls
}
$hostButton.Add_Click({StartRole 'Host' $null})
$joinButton.Add_Click({StartScan})
$resumeButton.Add_Click({StartRole 'ResumeHost' $null})
$connect.Add_Click({StartRole 'Join' $rooms.SelectedItem})
$rooms.Add_DoubleClick({if($rooms.SelectedItem){StartRole 'Join' $rooms.SelectedItem}})
$rooms.Add_SelectedIndexChanged({ResetControls})
$cancel.Add_Click({StopWaiting})
$timer=[Windows.Forms.Timer]::new();$timer.Interval=230
$timer.Add_Tick({
    if($focus -and $focus.WaitOne(0)){
        if($form.WindowState -eq [Windows.Forms.FormWindowState]::Minimized){$form.WindowState='Normal'}
        $form.Activate()
    }
    if($state.Scheduled){
        if(Get-Process BattleBrothers -ErrorAction SilentlyContinue){
            if((Get-Date) -ge $state.Expiry){
                $state.Scheduled=$false
                $status.Text='Закрой обычное окно игры и повтори запуск.'
            }
        }else{
            $state.Scheduled=$false
            if($InitialRole -ceq 'A'){
                try {
                    RefreshResumeChoice
                    if($state.ResumeAvailable){$status.Text='Есть сохранённая игра. Можно продолжить её или создать новую.'}
                    else{StartRole 'Host' $null}
                } catch {$status.Text=$_.Exception.Message}
            }else{StartScan}
        }
    }
    if($state.Socket){
        try{ListRooms}catch{StopScan;$status.Text='Поиск остановлен. Нажми «Найти игру», чтобы повторить.'}
    }
    if($state.Child -and !$state.OutDone){
        for($i=0;$i -lt 24 -and !$state.OutDone -and $state.Out.IsCompleted;$i++){
            $next=$state.Out.GetAwaiter().GetResult()
            if($null -eq $next){$state.OutDone=$true;break}
            switch -Regex ($next){
                '^BB_LAN_PREPARING_WORLD$' {$state.Phase='preflight';$status.Text='Готовлю исходный мир для первой игры…'}
                '^BB_LAN_HOST_READY$' {$state.Phase='listed';$status.Text='Игра объявлена. Напарник может найти её через Join.'}
                '^BB_LAN_PEER_JOINED$' {$state.Phase='peer';$status.Text='Напарник подключился. Передаю тестовый мир…'}
                '^BB_LAN_GUEST_AUTHORIZED$' {$state.Phase='peer';$status.Text='Хост подтвердил подключение. Получаю тестовый мир…'}
                '^BB_BOOTSTRAP_VERIFIED ' {$state.Phase='world';$status.Text='Мир проверен. Запускаю Battle Brothers…'}
                '^BB_RESUME_ROLE_RUN=' {$state.Phase='world';$status.Text='Загружаю согласованное сохранение…'}
            }
            $state.Out=$state.Child.StandardOutput.ReadLineAsync()
        }
    }
    if($state.Child -and $state.Child.HasExited -and $state.OutDone -and $state.Err.IsCompleted){
        $line=$state.Err.GetAwaiter().GetResult()
        if($state.Child.ExitCode -eq 0){
            $status.Text='Игра запущена. Кампания открывается автоматически.'
        }elseif($line -match 'Сначала закройте|already running|Close your running'){
            $status.Text='Сначала закрой открытое окно Battle Brothers, затем снова нажми «Создать» или «Подключиться».'
        }elseif($line -match 'исходный мир'){
            $status.Text='У этой копии нет подготовленного мира для хоста. Обычные сохранения не затронуты.'
        }elseif($line -match 'слушатель|address already in use'){
            $status.Text='Не удалось начать ожидание на локальном адаптере: адрес недоступен или порт уже занят.'
        }elseif($line -match 'Никто не подключился'){
            $status.Text='Время ожидания истекло: гость не подключился. Проверь общую сеть и одинаковую сборку.'
        }elseif($line -match 'Radmin route not available|Хост не в той же'){
            $status.Text='Нет маршрута к хосту. Проверь, что оба ПК в одной LAN или в одной сети Radmin.'
        }elseif($line -match 'LAN-UDP-UNAVAILABLE|HOST-UDP-10013|HOST-UDP-10048'){
            $status.Text='Не удалось открыть UDP-порт для кооператива. Код: '+$Matches[0]
        }elseif($line -match '\b(WORLD-[A-Z]+)\b'){
            $status.Text='Передача мира не завершилась. Код: '+$Matches[1]
        }elseif($line -match 'несовместим|fingerprint|exact build|match the reviewed'){
            $status.Text='Сборка игры или мода не совпадает. Обновите копии на обоих ПК.'
        }elseif($state.Phase -ceq 'peer'){
            $status.Text='Напарник найден, но передача мира прервалась. Проверьте сеть и повторите.'
        }elseif($state.Phase -ceq 'world'){
            $status.Text='Мир получен, но тестовая копия игры не запустилась.'
        }else{$status.Text='Подключение прервалось. Проверьте, что игра закрыта и оба ПК в одной сети.'}
        $state.Child.Dispose();$state.Child=$null;$state.Out=$null;$state.Err=$null
        ResetControls
    }
})
$form.Add_FormClosing({if($state.Child -or $state.Socket){StopWaiting}})
try{
    if($SelfTest){
        if($layout.Controls.Count -ne 5 -or $hostButton.Text -cne 'Создать игру' -or
           $joinButton.Text -cne 'Найти игру' -or $rooms.DisplayMember -cne 'Label' -or
           $connect.Enabled -or $state.Socket -or $state.Child) {throw 'Unexpected simple LAN form controls.'}
        $state.Build='B'*64
        $candidate=[pscustomobject]@{ Room='ABCDEF'+'0'*26;Build='B'*64 }
        $label=GetRoomLabel $candidate @{Radmin=$true}
        if($label -cne 'Battle Brothers · Radmin VPN · ABCDEF'){throw 'Radmin game row does not show adapter and short game code.'}
        $example=[pscustomobject]@{Label='Different build';Compatible=$false;Seen=[datetime]::UtcNow}
        $null=$rooms.Items.Add($example);$rooms.SelectedIndex=0
        if($connect.Enabled){throw 'Incompatible room could be joined.'}
        $example.Compatible=$true;ResetControls
        if(!$connect.Enabled){throw 'Compatible listed room could not be selected.'}
        if($SelfTestAnchor){
            $form.ShowInTaskbar=$false;$form.Opacity=0
            $form.Show()
            [Windows.Forms.Application]::DoEvents()
            $tool=(Join-Path (& (Join-Path $PSScriptRoot 'get_bbcoop_layout_qa.ps1')).Build 'bb-coop-desktop-check.exe')
            $desktop=@(& $tool ([string]$form.Handle.ToInt64()))
            if($LASTEXITCODE -ne 0 -or ($desktop -join ' ') -notmatch 'REFERENCE_DESKTOP_ACTIVE=YES'){
                throw 'The lobby window cannot provide a verified active desktop.'
            }
            $form.Hide()
            'BB_LOBBY_ANCHOR=PASS active Windows desktop, no ChatGPT window required'
        }
        # Headless layout checks at the standard and a compact client size.
        # Use bounds instead of window focus, keyboard injection, or screenshots.
        $scale=$SelfTestScalePercent/100.0
        if($scale -ne 1.0){$form.Scale([Drawing.SizeF]::new($scale,$scale))}
        foreach($size in @([Drawing.Size]::new([int](480*$scale),[int](350*$scale)),
                           [Drawing.Size]::new([int](450*$scale),[int](350*$scale)))){
            $form.ClientSize=$size
            $form.PerformLayout();$layout.PerformLayout();FitLobbyRows
            foreach($check in @(@($modes,$hostButton,$joinButton),@($footer,$connect,$cancel))){
                $row=$check[0]
                $totalW=0
                for($i=1;$i -lt $check.Count;++$i){
                    $b=$check[$i];$totalW+=$b.Width+$b.Margin.Horizontal
                    if($b.Height+$b.Margin.Vertical -gt $row.ClientSize.Height){throw "Lobby button is clipped vertically: $($b.Text)"}
                }
                if($totalW -gt $row.ClientSize.Width){throw 'Lobby buttons overflow their row'}
            }
            $state.ResumeAvailable=$true
            $resumeButton.Visible=$true
            FitLobbyRows
            $modes.PerformLayout()
            if($hostButton.Width+$joinButton.Width+$resumeButton.Width+
                $hostButton.Margin.Horizontal+$joinButton.Margin.Horizontal+$resumeButton.Margin.Horizontal -gt $modes.ClientSize.Width){
                throw 'Continue button does not fit in the lobby'
            }
            $state.ResumeAvailable=$false;$resumeButton.Visible=$false
        }
        "BB_SIMPLE_LAN_PANEL_LAYOUT=PASS headless buttons fit scale=$SelfTestScalePercent"
        'BB_SIMPLE_LAN_PANEL=PASS role buttons and a server list, no manual fields'
    }else{
        if([Threading.Thread]::CurrentThread.GetApartmentState() -ne 'STA'){throw 'Запустите панель через pwsh -STA -File.'}
        if($FromGameMenu){
            $status.Text='Перехожу из меню Battle Brothers в кооператив…'
            $state.Scheduled=$true
            $state.Expiry=(Get-Date).AddSeconds(30)
        }
        if(!$FromGameMenu){$form.Add_Shown({try{RefreshResumeChoice}catch{$status.Text=$_.Exception.Message}})}
        $timer.Start();$null=$form.ShowDialog()
    }
}finally{
    $timer.Dispose();$form.Dispose()
    if($focus){$focus.Dispose()}
    if($single){$single.ReleaseMutex();$single.Dispose()}
}
