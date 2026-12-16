[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$FixtureRoot,
      [Parameter(Mandatory=$true)][string]$PreviousA,
      [Parameter(Mandatory=$true)][string]$PreviousB,
      [Parameter(Mandatory=$true)][string]$ColdOverlayRoot,
      [Parameter(Mandatory=$true)][string]$Bridge,
      [switch]$VerifySurvivors)
$ErrorActionPreference='Stop'
$ProgressPreference='SilentlyContinue'
$root=(Resolve-Path -LiteralPath $FixtureRoot).ProviderPath
$build=Join-Path $root 'local\coop-campaign-1.5.0.15-build'
$overlay=(Resolve-Path -LiteralPath $ColdOverlayRoot).ProviderPath
function VerifyDirectory([string]$Path) {
    $r=Get-Item -LiteralPath $Path
    if(!$r.PSIsContainer -or ($r.Attributes -band [IO.FileAttributes]::ReparsePoint)){
        throw 'QA directories may not be redirected.'
    }
}
if((Split-Path -Leaf $root) -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$' -or
   (Split-Path -Leaf $overlay) -cne 'campaign-cold-restart-mod'){
    throw 'Cold verification is limited to the known disposable game and overlay.'
}
foreach($dir in @($root,(Join-Path $root 'local'),$build,(Join-Path $build 'role-qa'),(Join-Path $build 'qa-runs'),$overlay)){
    VerifyDirectory $dir
}
if(Get-Process BattleBrothers -ErrorAction SilentlyContinue){throw 'Existing game: skip the isolated cold test'}
$exe=Join-Path $root 'win32\BattleBrothers.exe'
if((Get-FileHash -LiteralPath $exe).Hash -cne '9BE89DBE2D4F893A8E2A82FF9B96B9F6A40377A3C3FAD3AE9021746EAD8BBC53'){
    throw 'Only the pinned isolated GOG game executable may launch'
}

$records=@{}
foreach($role in @('A','B')){
    $sourceDir=(Resolve-Path -LiteralPath $(if($role -ceq 'A'){$PreviousA}else{$PreviousB})).ProviderPath
    VerifyDirectory $sourceDir
    if((Split-Path -Parent $sourceDir) -cne (Join-Path $build 'role-qa')){throw 'Source was not a disposable role run'}
    $m=Get-Content -Raw -LiteralPath (Join-Path $sourceDir 'manifest.json')|ConvertFrom-Json
    if($m.private -or $m.role -cne $role -or $m.testExe -cne $exe -or
        $m.run -cne $sourceDir -or $m.sessionTag -cnotmatch '^[A-F0-9]{32}$'){throw 'Source role manifest did not match'}
    $data=Join-Path $sourceDir 'profile\Documents\Battle Brothers'
    $log=Get-Content -Raw -LiteralPath (Join-Path $data 'log.html')
    $proof=[regex]::Matches($log,"COOP_SCOPED_PAYOUT_QA_WORLD role=party_$role share=([0-9]+,[0-9]+,[0-9]+,[0-9]+) money=(\d+):(\d+) (WV1;seed=(\d+);id=(\d+);opponent=(\d+);epoch=(\d+);digest=(\d+);nonce=(\d+))(?=<)")
    if($proof.Count -ne 1){throw 'Expected one verified payout before cold restart'}
    $owned=$null
    if($VerifySurvivors){
        $result=[regex]::Matches($log,"COOP_DRIVER_PAYOUT_QA_STATE role=party_$role (STATE1[0-9,:;|\-]{1,2042})(?=<)")
        if($result.Count -ne 1){throw 'Missing exact state of the local survivors'}
        $owned=$result[0].Groups[1].Value
    }
    $save=Join-Path $data "savegames\bbcoop_qa_scoped_result_$role.sav"
    $g=$proof[0].Groups
    $records[$role]=@{
        Save=$save; Hash=(Get-FileHash -LiteralPath $save).Hash; Room=$m.sessionTag;
        Share=$g[1].Value; Funds=$g[3].Value; Wire=$g[4].Value; Owned=$owned;
        Seed=$g[5].Value; Encounter=$g[6].Value; Opponent=$g[7].Value;
    }
}
if($records.A.Room -cne $records.B.Room -or $records.A.Wire -cne $records.B.Wire -or $records.A.Hash -ceq $records.B.Hash){
    throw 'Sources are not two private saves of the same result'
}
[int[]]$total=@(0,0,0,0)
foreach($role in @('A','B')){
    $items=$records[$role].Share.Split(',')
    for($i=0;$i -lt 4;++$i){$total[$i]+=[int]$items[$i]}
}
$oldSecret=$env:BBCOOP_SESSION_KEY
$form=$null
$active=@{}
try{
    $socket=[Net.Sockets.UdpClient]::new([Net.IPEndPoint]::new([Net.IPAddress]::Parse('127.0.0.2'),0))
    $port=$socket.Client.LocalEndPoint.Port
    $socket.Dispose()
    $env:BBCOOP_SESSION_KEY=[Convert]::ToHexString([Security.Cryptography.RandomNumberGenerator]::GetBytes(32))
    $run=Join-Path $build ('qa-runs\scoped-cold-'+[guid]::NewGuid().ToString('N'))
    $bridgeHash=(Get-FileHash -LiteralPath $Bridge).Hash
    $entries=@(Get-ChildItem -LiteralPath $overlay -Recurse -Force)
    if(@($entries|Where-Object {$_.Attributes -band [IO.FileAttributes]::ReparsePoint}).Count){throw 'Cold overlay was redirected'}
    Add-Type -AssemblyName System.Windows.Forms
    $form=[Windows.Forms.Form]::new()
    $form.Text='Battle Brothers isolated cold test'
    $form.ShowInTaskbar=$false
    $form.Opacity=0
    $form.Show()
    [Windows.Forms.Application]::DoEvents()
    $hwnd=[string]$form.Handle
    & (Join-Path $build 'bb-coop-desktop-check.exe') $hwnd
    if($LASTEXITCODE -ne 0){throw 'The isolated test window did not validate'}
    foreach($role in @('A','B')){
        $record=$records[$role]
        $dir=Join-Path $run $role
        $saveDir=Join-Path $dir 'profile\Documents\Battle Brothers\savegames'
        New-Item -ItemType Directory -Path $saveDir -Force | Out-Null
        $copy=Join-Path $saveDir "bbcoop_qa_roundtrip_$role.sav"
        Copy-Item -LiteralPath $record.Save -Destination $copy
        if((Get-FileHash -LiteralPath $copy).Hash -cne $record.Hash){throw 'Cold save copy changed'}
        $dll=Join-Path $dir 'bb-coop-bridge.dll'
        Copy-Item -LiteralPath $Bridge -Destination $dll
        if((Get-FileHash -LiteralPath $dll).Hash -cne $bridgeHash){throw 'Cold bridge copy changed'}
        $mod=Join-Path $dir 'mod'
        foreach($e in $entries){
            if($e.PSIsContainer -or $e.Extension -cne '.nut'){continue}
            $relative=$e.FullName.Substring($overlay.Length+1)
            $to=Join-Path $mod $relative
            New-Item -ItemType Directory -Path (Split-Path -Parent $to) -Force | Out-Null
            Copy-Item -LiteralPath $e.FullName -Destination $to
        }
        foreach($leaf in @('coop_encounter_snapshot.nut','coop_scoped_campaign_payout.nut','coop_campaign_loot_qa.nut')){
            Copy-Item -LiteralPath (Join-Path $PSScriptRoot "src\scripts\$leaf") -Destination (Join-Path $mod "scripts\$leaf")
        }
        if($VerifySurvivors){
            foreach($leaf in @('coop_scoped_survivor_state.nut','coop_tactical_gear_result.nut','coop_tactical_kit_state.nut')){
                Copy-Item -LiteralPath (Join-Path $PSScriptRoot "src\scripts\$leaf") -Destination (Join-Path $mod "scripts\$leaf") -Force
            }
        }
        $world=Join-Path $mod 'scripts\states\world_state.nut'
        $text=[IO.File]::ReadAllText($world).Replace("`r`n","`n")
        $oldCompany='		if (company != (role == "party_A" ? "Coop QA A" : "Coop QA B")) return;'
        if([regex]::Matches($text,[regex]::Escape($oldCompany)).Count -ne 1){throw 'Cold company seam missing'}
        $text=$text.Replace($oldCompany,'		if (company == null || company.len() == 0) throw "SCOPED_COLD_QA_COMPANY_MISSING";')
        $anchor='		root.CoopQAColdLogged <- true;'
        if([regex]::Matches($text,[regex]::Escape($anchor)).Count -ne 1){throw 'Cold world witness seam missing'}
        $patch=@'
		local paid=this.new("scripts/coop_scoped_campaign_payout");
		local q={ Role=role, Seed="__SEED__", Encounter="__ID__", Opponent="__OPPONENT__",
			Receipt="__RECEIPT__", Total=[__TOTAL__] };
		local key=paid.key(q), flags=this.World.Statistics.getFlags();
		if (role != "party___ROLE__" || this.World.Assets.getMoney() != __FUNDS__ ||
			this.World.getPlayerRoster().getSize() != (role == "party_A" ? 3 : 4) || key == null ||
			flags.getAsInt(key) != 1 || paid.prepare(q,this.World.Assets,flags) != null)
			throw "SCOPED_COLD_QA_UNSAVED_PAYOUT";
		this.logInfo("COOP_SCOPED_COLD_QA_PAID role="+role+" money="+this.World.Assets.getMoney()+" repeat=blocked");
'@
        if($VerifySurvivors){
            $statePatch=@'
		local snapshot=this.new("scripts/coop_scoped_survivor_state").witnessOwn(this.World.getPlayerRoster());
		if (snapshot == null || snapshot != "__OWNED__") throw "SCOPED_COLD_QA_SURVIVOR_STATE";
		this.logInfo("COOP_SCOPED_COLD_QA_SURVIVORS role="+role+" healthAndGear=match");
'@
            $patch+=[Environment]::NewLine+$statePatch.Replace('__OWNED__',$record.Owned)
        }
        $patch=$patch.Replace('__SEED__',$record.Seed).Replace('__ID__',$record.Encounter).
            Replace('__OPPONENT__',$record.Opponent).Replace('__RECEIPT__',$record.Wire).
            Replace('__TOTAL__',($total -join ',')).Replace('__ROLE__',$role).Replace('__FUNDS__',$record.Funds)
        [IO.File]::WriteAllText($world,$text.Replace($anchor,$patch+[Environment]::NewLine+$anchor))
        $cfg=if($role -ceq 'A'){
            @('mode=host',"seed=$($record.Seed)","port=$port",'bind_ipv4=127.0.0.2','peer_ipv4=127.0.0.1','allow_lan=false','secret_env=BBCOOP_SESSION_KEY')
        }else{
            @('mode=join',"seed=$($record.Seed)","port=$port",'local_port=0','bind_ipv4=127.0.0.1','host=127.0.0.2','secret_env=BBCOOP_SESSION_KEY')
        }
        $cfg | Set-Content -LiteralPath (Join-Path $dir 'coop-session.cfg') -Encoding ascii
        & (Join-Path $build 'bb-coop-launcher.exe') $root $dll '--launch' '--anchor-hwnd' $hwnd '--minimized'
        if($LASTEXITCODE -ne 0){throw "Cold launcher failed for $role"}
        for($i=0;$i -lt 60 -and !$active.ContainsKey($role);++$i){
            $games=@(Get-Process BattleBrothers -ErrorAction SilentlyContinue | Where-Object {
                $_.Path -ceq $exe -and @($_.Modules|Where-Object FileName -CEq $dll).Count -eq 1
            })
            if($games.Count -eq 1){$active[$role]=@{Process=$games[0];Bridge=$dll}}
            else{Start-Sleep -Milliseconds 200}
        }
        if(!$active.ContainsKey($role)){throw "No isolated cold client for $role"}
    }
    $end=(Get-Date).AddSeconds(110)
    do{
        $done=0
        foreach($role in 'A','B'){
            $log=Join-Path $run "$role\profile\Documents\Battle Brothers\log.html"
            if(!(Test-Path -LiteralPath $log)){continue}
            $h=Get-Content -Raw -LiteralPath $log -ErrorAction SilentlyContinue
            if($h -match '\bSCOPED_COLD_QA_[A-Z_]+|Script Error'){throw $Matches[0]}
            if($VerifySurvivors -and $h -notmatch "COOP_SCOPED_COLD_QA_SURVIVORS role=party_$role healthAndGear=match(?=<)"){continue}
            if($h -match "COOP_SCOPED_COLD_QA_PAID role=party_$role money=$($records[$role].Funds) repeat=blocked(?=<)") {++$done}
        }
        if($done -eq 2){break}
        Start-Sleep -Milliseconds 500
    }while((Get-Date) -lt $end)
    if($done -ne 2){throw 'Cold scoped payout was not proven in both clients'}
    "BB_SCOPED_PAYOUT_COLD_RUN=$run"
    if($VerifySurvivors){'BB_SCOPED_SURVIVOR_COLD=PASS'}else{'BB_SCOPED_PAYOUT_COLD=PASS'}
}finally{
    foreach($role in 'B','A'){
        if(!$active.ContainsKey($role)){continue}
        $entry=$active[$role]
        $q=Get-Process -Id $entry.Process.Id -ErrorAction SilentlyContinue
        if($q -and $q.Path -ceq $exe -and @($q.Modules|Where-Object FileName -CEq $entry.Bridge).Count -eq 1){
            $null=$q.CloseMainWindow()
            if(!$q.WaitForExit(7000)){Write-Warning 'The exact isolated cold client did not close automatically.'}
        }
    }
    if($null -eq $oldSecret){Remove-Item Env:\BBCOOP_SESSION_KEY -ErrorAction SilentlyContinue}else{$env:BBCOOP_SESSION_KEY=$oldSecret}
    if($form){$form.Close();$form.Dispose()}
}

