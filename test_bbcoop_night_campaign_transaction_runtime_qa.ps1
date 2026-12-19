[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$FixtureRoot,
    [ValidateSet("Market","Trophy","SharedPayout")][string]$Transaction,
    [ValidateRange(45,1800)][int]$HoldSeconds=600,
    [string]$ReplaySourceWorld,
    [switch]$DryRun,[switch]$QuietAutoResume,[switch]$Mute,[switch]$SecondaryNativeProbe,[switch]$EconomyNoEvents,[switch]$MapNPCProbe,[switch]$RecoverProbe,[switch]$SplitShieldProbe,[switch]$DepartureProbe,[switch]$DepartureMissProbe,[switch]$CrossbowProbe,[switch]$KnifeSwapProbe,[switch]$GuestDefenseProbe,[switch]$NaturalNPCProbe,[switch]$NaturalNPCNear,[switch]$MercenaryMotion,[switch]$GuestCtrlProbe,[switch]$GuestCtrlExchange,[switch]$GuestCtrlPreviewCancel,[ValidateSet("Accept","Decline","Enter","Move","StockMove","ReturnRout","ReturnVictory","ReturnReenter","PlayerEdge","GuestCompanyEdge","GuestCompanyContinue","BothCompaniesWithdraw")][string]$GuestCtrlConsentCase,[switch]$DefenseContactProbe,[switch]$DefenseSoloPilot,[switch]$BandageProbe,[switch]$ExtendedStanceProbe,[switch]$DefenseNaturalProbe,[switch]$DefenseNaturalSoloPilot,[switch]$DefenseExpiryProbe,[switch]$DefenseClickContactProbe,[switch]$DefenseRetreatMoveProbe,[switch]$DefenseReceiptPilot,[switch]$DefenseSavePilot,[switch]$BagLayoutProbe,[switch]$DefenseSoloClockPilot,[switch]$ExpandedBagProbe,[switch]$GuestStanceProbe,[switch]$BothRoleButtonsProbe,[switch]$BothRoleWeaponButtonsProbe,[switch]$BothRoleKitButtonsProbe,[switch]$BothRoleLargeButtonsProbe,[switch]$HostDaggerAuthorityProbe,[ValidateRange(1,8)][int]$HostDaggerAuthorityTurns=2,[switch]$RiposteReactionProbe,[switch]$IndomitableDamageProbe,[switch]$RiposteFatalProbe,[switch]$RiposteFinalProbe,[switch]$RipostePatchedProbe,[switch]$AiRhythmProbe,[switch]$AiRhythmJitter,[ValidateSet('HostSuccess','GuestSuccess','GuestMiss')][string]$BreakFreeCase,[switch]$BowProbe,[switch]$AimedOnlyProbe,[switch]$PackagedBowProbe,[switch]$PackagedBagProbe,[switch]$NeutralSoloPilot,[switch]$NetProbe,[switch]$GuestNetProbe,[switch]$ReinforcedNetProbe,[switch]$TraceNetAi,[switch]$FixNetAi,[switch]$PackagedNetProbe,[switch]$PackagedGuestNetProbe,[switch]$SplitManProbe,[switch]$PackagedSplitManProbe,[ValidateSet('DaggerMasteryGuestStab','DaggerMasteryStab','DaggerMasteryDeathblow','DaggerMasteryPuncture','Puncture','Hammer','CrushArmor','Impale','Strike','Prong','Flail','Lash','PolehammerBatter','DemolishArmor','Crumble','Deathblow','OverheadStrike','Cleave','Decapitate','Pound','KnockOut')][string]$DirectWeaponCase,[ValidatePattern('^[A-F0-9]{64}$')][string]$DirectGuestBridgeSha256,[switch]$DirectApproachSeed,[switch]$LethalDecapitateProbe,[switch]$TwinDaggerProbe,[ValidateSet('main','off')][string]$TwinDaggerFirst,[switch]$TwinCallback,[switch]$TwinCallbackGuest,[switch]$TwinDomCallback,[switch]$TwinRestoreProbe,[switch]$TwinEquipOrderProbe,[switch]$BatchSpawnProbe,[switch]$BatchRunActions,[ValidateSet(1,2)][int]$BatchRollVariant=1,[switch]$BatchShowcase,[switch]$BatchSameTurnDagger,[switch]$BatchMultiActions,[switch]$CalendarProbe,[switch]$CalendarMenuProbe,[switch]$PackagedCalendarMenuProbe,[switch]$AmbientFightProbe,[switch]$NpcBattleHostEntryProbe,[switch]$NpcBattleGuestEntryProbe,[switch]$WaitHotkeyProbe,[switch]$GuestWaitHotkeyProbe,[switch]$EndHotkeysProbe,[switch]$PackagedWaitHotkeyProbe,[switch]$SharedSpeedProbe,[switch]$PackagedSharedSpeedProbe,[switch]$FootworkProbe,[switch]$GuestFootworkProbe,[switch]$CameraWheelProbe,[switch]$WorldClickProbe,[switch]$WorldClickAfterTown,[switch]$WorldClickAfterContract,[switch]$ShieldBashProbe,[switch]$AdrenalineProbe,[switch]$RotationProbe,[ValidateSet('CoatPoison','CoatSpider','CurePoison')][string]$ConsumableCase,[ValidateSet('Split','Swing','RoundSwing','RoundFriendly')][string]$AreaCase,[switch]$MasteryProbe,[switch]$MasteryCostProbe,[switch]$TauntProbe,[switch]$ColossusProbe,[switch]$RallyProbe,[switch]$FullPerkProbe,[switch]$BerserkBench,
    [string]$QaNativeManifest,
    [ValidatePattern('^[A-Fa-f0-9]{64}$')][string]$ApprovedQaNativeManifestSha256,
    [string]$MonitorA,[string]$MonitorB,[string]$MonitorDirectory,[ValidateSet('EndKeys','Crossbow','KnifeSwap','Direct','Adrenaline','Rotation','Consumable','Area','Masteries','Taunt','Colossus','Rally','FullPerks','RiposteFinal')][string]$CombatCompletion
)
$ErrorActionPreference='Stop'
if($HostDaggerAuthorityProbe){$BothRoleLargeButtonsProbe=$true}
if($BothRoleLargeButtonsProbe){$BothRoleKitButtonsProbe=$true}
if($BothRoleKitButtonsProbe){$BothRoleWeaponButtonsProbe=$true}
if($BothRoleWeaponButtonsProbe){$BothRoleButtonsProbe=$true}
function Replace-One([string]$InputText,[string]$Needle,[string]$Replacement){
    if([regex]::Matches($InputText,[regex]::Escape($Needle)).Count -ne 1){
        throw "Expected one reviewed resource harness seam: $Needle"
    }
    $InputText.Replace($Needle,$Replacement)
}
function Quote([string]$Path){"'"+$Path.Replace("'","''")+"'"}
function Parse-PS([string]$Code){
    $errs=$null
    [void][Management.Automation.Language.Parser]::ParseInput($Code,[ref]$null,[ref]$errs)
    if($errs){throw ($errs -join '; ')}
}
function Assert-PlainPath($Item){
    for($i=$Item;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
        if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected isolated test path.'}
    }
}
$fixture=Get-Item -LiteralPath (Resolve-Path -LiteralPath $FixtureRoot).ProviderPath
Assert-PlainPath $fixture
if(!$fixture.PSIsContainer -or $fixture.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only an existing disposable Preview v9 regression installation may be used.'
}
$project=Join-Path $fixture.FullName 'local/coop-campaign-1.5.0.15'
$build="$project-build"
$native=Get-Item -LiteralPath (Join-Path $project 'scoped-v9-live.marker')
Assert-PlainPath $native
if([IO.File]::ReadAllText($native.FullName).Trim() -cne 'BB-COOP-SCOPED-V9-LIVE-MENUS-1'){
    throw 'Wrong v9 candidate marker.'
}
function Get-Role([string]$Path,[string]$Role){
    $r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Path).ProviderPath
    Assert-PlainPath $r
    if(!$r.PSIsContainer -or $r.Parent.FullName -cne (Join-Path $build 'role-qa') -or
       $r.Name -cnotmatch ("^[0-9]{8}-[0-9]{6}-"+$Role+"-[a-f0-9]{8}$")){throw 'Wrong disposable run identity.'}
    $m=Get-Content -Raw -LiteralPath (Join-Path $r.FullName 'manifest.json')|ConvertFrom-Json
    if($m.role -cne $Role -or $m.run -cne $r.FullName -or $m.private -or !$m.journeyAgreementDemo -or
       $m.testExe -cne (Join-Path $fixture.FullName 'win32/BattleBrothers.exe')){
        throw 'Role manifest is not the expected isolated loopback process.'
    }
    $l=Get-Item -LiteralPath (Join-Path $r.FullName 'profile/Documents/Battle Brothers/log.html')
    Assert-PlainPath $l
    return @{Role=$Role;Run=$r.FullName;Manifest=$m;Log=$l.FullName}
}
function Read-ResourceTrace($record){
    $log=Get-Content -Raw -LiteralPath $record.Log -ErrorAction SilentlyContinue
    if(!$log){return @()}
    $checkpoint='COOP_PREVIEW_CHECKPOINT_SAVED role=party_'+$record.Role+' '
    $i=$log.LastIndexOf($checkpoint,[StringComparison]::Ordinal)
    if($i -lt 0){return @()}
    return @([regex]::Matches($log.Substring($i),'COOP_RESOURCE_QA_(?:FRAME|NATIVE_UPDATE|UPDATE_GATED) role=party_'+$record.Role+' [^<]+')|
        ForEach-Object {$_.Value.Trim()})
}
function Fields([string]$Line){
    $f=@{}
    foreach($m in [regex]::Matches($Line,'([A-Za-z]+)=([^ ]+)')){$f[$m.Groups[1].Value]=$m.Groups[2].Value}
    return $f
}
function Number([string]$s){
    $n=0.0
    if(![double]::TryParse($s,[Globalization.NumberStyles]::Float,[Globalization.CultureInfo]::InvariantCulture,[ref]$n)){
        return [double]::NaN
    }
    return $n
}
function Summarize($rows){
    $food=@{};$wages=@{};$frames=0;$gated=0;$firstHour=$null;$lastHour=$null
    foreach($line in $rows){
        $v=Fields $line
        if($line.StartsWith('COOP_RESOURCE_QA_FRAME ')){$frames++;continue}
        if($line.StartsWith('COOP_RESOURCE_QA_UPDATE_GATED ')){$gated++;continue}
        if($v.shared -cne 'RUNNING' -or $v.paused -cne 'false' -or $v.consume -cne 'true'){continue}
        $key=$v.day+':'+$v.hour
        if($v.hourDue -ceq 'true' -and $v.hourlyTick -ceq 'true'){
            $hour=([double]$v.day*24)+[double]$v.hour
            $moment=Number $v.real
            if(![double]::IsNaN($moment)){
                if($null -eq $firstHour){$firstHour=@($hour,$moment)}
                $lastHour=@($hour,$moment)
            }
            if($v.provisions -ceq 'true' -and (Number $v.meal) -gt 0 -and
               (Number $v.foodClockDelta) -gt 0 -and (Number $v.foodRawConsumed) -gt 0){$food[$key]=$true}
        }
        if($v.wageDue -ceq 'true' -and $v.dailyTick -ceq 'true' -and (Number $v.wage) -gt 0 -and
           (Number $v.moneyDelta) -eq (Number $v.expectedStockWageDelta)){
            if(!$wages.ContainsKey($v.day)){$wages[$v.day]=0}
            ++$wages[$v.day]
        }
    }
    $sec=$null
    if($null -ne $firstHour -and $lastHour[0] -gt $firstHour[0]){
        $sec=($lastHour[1]-$firstHour[1])/($lastHour[0]-$firstHour[0])
    }
    return [ordered]@{FrameSamples=$frames;GatedUpdates=$gated;FoodDueHoursWithRawDrop=@($food.Keys|Sort-Object);
        StockWageEventCountByDay=$wages;EstimatedRealSecondsPerObservedHour=$sec}
}
if($MonitorA -or $MonitorB -or $MonitorDirectory){
    if($DryRun -or !$MonitorA -or !$MonitorB -or !$MonitorDirectory){throw 'Incomplete monitor invocation.'}
    $a=Get-Role $MonitorA A;$b=Get-Role $MonitorB B
    if($a.Manifest.sessionTag -cne $b.Manifest.sessionTag -or $a.Manifest.sessionBuild -cne $b.Manifest.sessionBuild){
        throw 'Roles are not the same paired checkpoint run.'
    }
    $dir=Get-Item -LiteralPath $MonitorDirectory
    Assert-PlainPath $dir
    if(!$dir.PSIsContainer -or $dir.Parent.FullName -cne $build -or $dir.Name -cnotmatch '^resource-observation-[a-f0-9]{32}$'){
        throw 'Wrong resource evidence folder.'
    }
    $stop=Join-Path $dir.FullName 'stop.txt'
    $result=Join-Path $dir.FullName 'resource-evidence.json'
    if(Test-Path -LiteralPath $result){throw 'Refusing to overwrite an existing resource report.'}
    $roleInfo=[ordered]@{}
    foreach($record in $a,$b){
        $r=$record.Role
        "BB_COOP_RESOURCE_ROLE_$r="+$record.Run
        "BB_COOP_RESOURCE_LOG_$r="+$record.Log
        "BB_COOP_RESOURCE_PID_$r="+$record.Manifest.pid
        $roleInfo[$r]=@{Path=$record.Run;Log=$record.Log;Pid=$record.Manifest.pid}
    }
    "BB_COOP_RESOURCE_STOP_FILE=$stop"
    "BB_COOP_RESOURCE_REPORT=$result"
    if($QuietAutoResume){'BB_COOP_RESOURCE_MAP_CHECKPOINT_READY=1 isolated quiet host resumes without input'}else{'BB_COOP_RESOURCE_MAP_CHECKPOINT_READY=1 manual input expected on host'}
    $began=[DateTime]::UtcNow
    $end=$began.AddSeconds($HoldSeconds)
    $done='deadline'
    function Pair-Saved {
        if(!$CombatCompletion -or !$QuietAutoResume -or !$Mute){return $false}
        $proof=@{}
        foreach($record in $a,$b){
            $log=Get-Item -LiteralPath $record.Log -ErrorAction SilentlyContinue
            if(!$log -or $log.PSIsContainer -or $log.Length -gt 3MB -or
                ($log.Attributes -band [IO.FileAttributes]::ReparsePoint)){return $false}
            try{
                $stream=[IO.File]::Open($log.FullName,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::ReadWrite)
                try{
                    $reader=[IO.StreamReader]::new($stream)
                    try{$raw=$reader.ReadToEnd()}finally{$reader.Dispose()}
                }finally{$stream.Dispose()}
            }catch{return $false}
            $role=$record.Role
            if($raw -cmatch 'Script Error</div>|COOP_PREVIEW_BATTLE_STOPPED'){return $false}
            $marker=if($CombatCompletion -ceq 'EndKeys'){'BB_COOP_R_GUEST_STILL_ACTS'}elseif($CombatCompletion -ceq 'Crossbow'){'BB_COOP_CROSSBOW_NATIVE_HOTBAR'}elseif($CombatCompletion -ceq 'KnifeSwap'){'BB_COOP_KNIFE_SWAP_STAB'}elseif($CombatCompletion -ceq 'Direct'){'BB_COOP_DIRECT_WEAPON_BENCH_RESULT'}elseif($CombatCompletion -ceq 'Adrenaline'){'BB_COOP_ADRENALINE_STOCK_ROUND'}elseif($CombatCompletion -ceq 'Rotation'){'BB_COOP_ROTATION_STOCK_RESULT'}elseif($CombatCompletion -ceq 'Area'){'BB_COOP_AREA_STOCK_RESULT'}elseif($CombatCompletion -ceq 'Masteries'){'BB_COOP_MASTERY_BENCH_DONE'}elseif($CombatCompletion -ceq 'Taunt'){'BB_COOP_TAUNT_STOCK_RESULT'}elseif($CombatCompletion -ceq 'Colossus'){'BB_COOP_COLOSSUS_CASE_DONE'}elseif($CombatCompletion -ceq 'Rally'){'BB_COOP_RALLY_STOCK_RESULT'}elseif($CombatCompletion -ceq 'FullPerks'){'BB_COOP_FULL_PERK_DONE'}elseif($CombatCompletion -ceq 'RiposteFinal'){'BB_COOP_SCOPED_ENEMY_FALL_COMMITTED'}else{'BB_COOP_CONSUMABLE_STOCK_RESULT'}
            $action=[regex]::Matches($raw,$marker+' role=party_'+$role+' [^<]+(?=<)')
            $saved=[regex]::Matches($raw,'COOP_PREVIEW_CHECKPOINT_VICTORY role=party_'+$role+' (WV1;[^<]+)(?=<)')
            if($saved.Count -ne 1){return $false}
            if($CombatCompletion -ceq 'Crossbow'){
                if($action.Count -lt 2 -or $action[0].Value -cnotmatch 'shot=1 loaded=0 ' -or
                   $action[1].Value -cnotmatch 'shot=0 loaded=1 '){return $false}
                        }elseif($CombatCompletion -ceq 'RiposteFinal'){
                if($action.Count -ne 1 -or $action[0].Value -cnotmatch ' outcome=victory$'){return $false}
            }elseif($action.Count -ne 1){return $false}
            $ownSave=Join-Path $record.Run ('profile\Documents\Battle Brothers\savegames\bbcoop_qa_campaign_result_'+$role+'.sav')
            $save=Get-Item -LiteralPath $ownSave -ErrorAction SilentlyContinue
            $roleStarted=(Get-Item -LiteralPath $record.Run).CreationTimeUtc
            if(!$save -or $save.PSIsContainer -or $save.Length -lt 1MB -or $save.LastWriteTimeUtc -lt $roleStarted -or $save.LastWriteTimeUtc -gt [DateTime]::UtcNow.AddSeconds(-2) -or ($save.Attributes -band [IO.FileAttributes]::ReparsePoint)){
                return $false
            }
            $proof[$role]=$saved[0].Groups[1].Value
        }
        return $proof.A -ceq $proof.B
    }
    do{
        if(Test-Path -LiteralPath $stop -PathType Leaf){$done='manual-stop';break}
        if(!(Get-Process -Id $a.Manifest.pid -ErrorAction SilentlyContinue) -or
           !(Get-Process -Id $b.Manifest.pid -ErrorAction SilentlyContinue)){$done='role-exited';break}
        if(Pair-Saved){$done='paired-victory';break}
        Start-Sleep -Seconds 2
    }while([DateTime]::UtcNow -lt $end)
    $roles=[ordered]@{}
    foreach($record in $a,$b){
        $rows=@(Read-ResourceTrace $record)
        $path=Join-Path $dir.FullName ('role-'+$record.Role+'-resource.txt')
        [IO.File]::WriteAllLines($path,[string[]]$rows)
        $roles[$record.Role]=@{Run=$record.Run;Log=$record.Log;Trace=$path;Summary=(Summarize $rows)}
    }
    [ordered]@{Marker='resource-observation-only';End=$done;Roles=$roles;Note='Review fresh food, repeated pauses and daily wages in both traces; not a feature PASS.'}|
        ConvertTo-Json -Depth 9|Set-Content -LiteralPath $result -Encoding utf8
    "BB_COOP_RESOURCE_OBSERVATION_END=$done"
    return
}
# The shipping campaign-transfer helper deliberately refuses split loopback.
# Its QA companion binds paths to its own EXE directory. Only an explicitly
# reviewed manifest for the identical live bridge can authorize a temporary
# companion in the disposable regression build, never in the install bundle.
if(!$QaNativeManifest -or !$ApprovedQaNativeManifestSha256){
    throw 'Resource QA needs -QaNativeManifest and its externally reviewed -ApprovedQaNativeManifestSha256; shipping Preview intentionally omits the split-loopback tool.'
}
$nativeManifest=Get-Item -LiteralPath (Resolve-Path -LiteralPath $QaNativeManifest).ProviderPath
Assert-PlainPath $nativeManifest
$expectedNativeRoot=Join-Path (Split-Path -Parent $PSScriptRoot) 'coop-campaign-1.5.0.15-build'
if($nativeManifest.PSIsContainer -or $nativeManifest.Name -cne 'manifest.json' -or
   $nativeManifest.Directory.Name -cne 'native' -or
   $nativeManifest.Directory.Parent.Name -cnotmatch '^native-playtest-[a-f0-9]{32}$' -or
   $nativeManifest.Directory.Parent.Parent.FullName -cne $expectedNativeRoot -or $nativeManifest.Length -gt 65536){
    throw 'Only the reviewed native-playtest manifest from this checkout is eligible.'
}
if((Get-FileHash -LiteralPath $nativeManifest.FullName -Algorithm SHA256).Hash -cne $ApprovedQaNativeManifestSha256.ToUpperInvariant()){
    throw 'QA bootstrap manifest does not match the reviewed SHA-256.'
}
$qa=Get-Content -Raw -LiteralPath $nativeManifest.FullName|ConvertFrom-Json
if($qa.format -ne 1 -or $qa.architecture -cne 'x86' -or $qa.configuration -cne 'Release' -or
   $qa.live_application_lane -isnot [bool] -or !$qa.live_application_lane -or
   $qa.debug_application_lane -isnot [bool] -or $qa.debug_application_lane -or
   ($qa.PSObject.Properties.Name -contains "release_helpers" -and
       ($qa.release_helpers -isnot [bool] -or $qa.release_helpers))){
    throw 'Expected an x86 Release native-playtest manifest with live bridge and isolated QA helpers.'
}
$expectedQaFiles=@('bb-coop-bridge.dll','bb-coop-launcher.exe','bb-coop-desktop-check.exe',
    'bb-coop-bootstrap-wire-qa.exe','bb-coop-peer-probe-qa.exe','bb-coop-pair-archive-qa.exe')
$actualQaFiles=@($qa.files|ForEach-Object {$_.file})
if($actualQaFiles.Count -ne $expectedQaFiles.Count -or
   @(Compare-Object $actualQaFiles $expectedQaFiles -CaseSensitive).Count -ne 0){
    throw 'The QA manifest is not the exact isolated companion inventory.'
}
$toolName='bb-coop-bootstrap-wire-qa.exe'
$toolEntry=@($qa.files|Where-Object {$_.file -ceq $toolName})
$bridgeEntry=@($qa.files|Where-Object {$_.file -ceq 'bb-coop-bridge.dll'})
if($toolEntry.Count -ne 1 -or $bridgeEntry.Count -ne 1 -or
   $toolEntry[0].sha256 -cnotmatch '^[A-F0-9]{64}$' -or $bridgeEntry[0].sha256 -cnotmatch '^[A-F0-9]{64}$'){
    throw 'QA bootstrap and bridge need unique exact manifest records.'
}
$fixtureBridge=Get-Item -LiteralPath (Join-Path $build 'bb-coop-bridge.dll')
$sourceTool=Get-Item -LiteralPath (Join-Path $nativeManifest.Directory.FullName $toolName)
Assert-PlainPath $fixtureBridge
Assert-PlainPath $sourceTool
$toolHash=$toolEntry[0].sha256
$toolTarget=Join-Path $build $toolName
if($fixtureBridge.PSIsContainer -or $sourceTool.PSIsContainer -or
   (Get-FileHash -LiteralPath $fixtureBridge.FullName).Hash -cne $bridgeEntry[0].sha256 -or
   (Get-FileHash -LiteralPath $sourceTool.FullName).Hash -cne $toolHash){
    throw 'The verified QA companion and disposable fixture bridge are not from the exact approved native profile.'
}
if(Test-Path -LiteralPath $toolTarget){
    $existingTool=Get-Item -LiteralPath $toolTarget
    Assert-PlainPath $existingTool
    if($existingTool.PSIsContainer -or (Get-FileHash -LiteralPath $existingTool.FullName).Hash -cne $toolHash){
        throw 'Will not overwrite an existing, different QA bootstrap tool.'
    }
}
foreach($entry in @((Join-Path $build 'bb-coop-desktop-check.exe'),
        (Join-Path $fixture.FullName 'win32/BattleBrothers.exe'))){
    $binary=Get-Item -LiteralPath $entry
    Assert-PlainPath $binary
    if($binary.PSIsContainer){throw 'Expected a regular disposable fixture binary.'}
}
$launchPath=Join-Path $project 'start_bbcoop_role_qa.ps1'
$launch=Get-Content -Raw -LiteralPath $launchPath
$stageTarget=if($PackagedBagProbe){
    '                & (Join-Path $PSScriptRoot ''stage_bbcoop_scoped_bag_preview.ps1'') -Mod $mod'
}else{
    '            & (Join-Path $PSScriptRoot ''stage_bbcoop_live_trophies.ps1'') -Mod $mod'
}
if([regex]::Matches($launch,[regex]::Escape($stageTarget)).Count -ne 1){throw 'Installed v9 role stage seam changed.'}
$dir=Join-Path $build ('resource-observation-'+[Guid]::NewGuid().ToString('N'))
$prepared=Join-Path $dir 'prepared-ready.ps1'
$preparedBase=Join-Path $dir 'prepared-cycle.ps1'
$base=Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot 'verify_bbcoop_lan_full_cycle_qa.ps1')
if($QuietAutoResume -and $Mute){
    # Only the temporary runner, with the original exact DLL/EXE checks still
    # in place. Ordinary installations and interactive runs stay graceful-only.
    $closeTail='    if(!$q.WaitForExit(7000)){throw ''Only the verified test client was asked to close.''}'
    $closeScoped=@'
    if(!$q.WaitForExit(7000)){
        $roleManifest=Get-Item -LiteralPath (Join-Path $r 'manifest.json')
        for($n=$roleManifest;$n;$n=if($n -is [IO.FileInfo]){$n.Directory}else{$n.Parent}){
            if($n.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected quiet fixture; leaving process alone'}
        }
        if($root -cnotmatch '^C:\\Games\\Battle Brothers Co-op GUI regression [a-f0-9]{32}$' -or
           $roleManifest.Directory.FullName -cne $r -or $q.Id -ne $m.pid -or
           [math]::Abs(($q.StartTime-$roleManifest.Directory.CreationTime).TotalSeconds) -gt 40 -or
           $q.Path -cne $exe -or @($q.Modules|Where-Object FileName -CEQ $dll).Count -ne 1){
            throw 'Not the exact expired test instance; leaving process alone'
        }
        Stop-Process -InputObject $q -Force -ErrorAction Stop
        if(!$q.WaitForExit(4000)){throw 'The verified expired test client did not exit'}
        Write-Warning 'Closed an unresponsive, verified disposable test client after the grace period.'
    }
'@
    $base=Replace-One $base $closeTail $closeScoped
}
if($RiposteFinalProbe){
    $journey=@"
            if(~D~hidden.Count -eq 1 -and ~D~return.Count -eq 1 -and ~D~hidden[0].Index -lt ~D~return[0].Index -and ~D~patrol.Count -eq 1 -and ~D~stamp.Count -eq 1 -and
               ~D~return[0].Index -lt ~D~stamp[0].Index -and (Test-Path -LiteralPath ~D~saved -PathType Leaf)){
                ~D~witness+=~D~stamp[0].Groups[1].Value
            }
"@.Replace('~D~','$').Replace([string][char]13,'')
    $target=@"
            ~D~fall=[regex]::Matches(~D~h,'BB_COOP_SCOPED_ENEMY_FALL_COMMITTED role=party_'+~D~s+' (epoch=[0-9]+ slot=[0-9]+ outcome=victory)(?=<)')
            ~D~win=[regex]::Matches(~D~h,'COOP_PREVIEW_CHECKPOINT_VICTORY role=party_'+~D~s+' (WV1;[^<]+)(?=<)')
            ~D~own=Get-Item -LiteralPath (Join-Path ~D~folder ('savegames\bbcoop_qa_campaign_result_'+~D~s+'.sav')) -ErrorAction SilentlyContinue
            ~D~roleStart=(Get-Item -LiteralPath ~D~tuple[1]).CreationTimeUtc
            if(~D~fall.Count -eq 1 -and ~D~win.Count -eq 1 -and ~D~stamp.Count -eq 1 -and
               ~D~fall[0].Index -lt ~D~win[0].Index -and ~D~own -and !~D~own.PSIsContainer -and
               (~D~own.Attributes -band [IO.FileAttributes]::ReparsePoint) -eq 0 -and
               ~D~own.Length -ge 1MB -and ~D~own.LastWriteTimeUtc -ge ~D~roleStart){
                ~D~witness+=(~D~fall[0].Groups[1].Value+'|'+~D~win[0].Groups[1].Value+'|'+~D~stamp[0].Groups[1].Value)
            }
"@.Replace('~D~','$').Replace([string][char]13,'')
    $base=Replace-One ($base.Replace([string][char]13,'')) $journey $target
    $logRead='            $h=Get-Content -Raw -LiteralPath $logPath -ErrorAction SilentlyContinue'
    $sharedRead=@"
            try{
                ~D~trace=[IO.File]::Open(~D~logPath,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::ReadWrite)
                try{
                    ~D~reader=[IO.StreamReader]::new(~D~trace)
                    try{~D~h=~D~reader.ReadToEnd()}finally{~D~reader.Dispose()}
                }finally{~D~trace.Dispose()}
            }catch{continue}
"@.Replace('~D~','$').Replace([string][char]13,'')
    $base=Replace-One $base $logRead $sharedRead
}
$holdAt='    "BB_SIMPLE_LAN_ROLE_A=$a"'
$monitor='    & '+(Quote $PSCommandPath)+' -FixtureRoot '+(Quote $fixture.FullName)+
    ' -HoldSeconds '+$HoldSeconds+' -MonitorA $a -MonitorB $b -MonitorDirectory '+(Quote $dir)+$(if($QuietAutoResume){' -QuietAutoResume'}else{''})+$(if($Mute){' -Mute'}else{''})
if($RiposteFinalProbe){$monitor+=' -CombatCompletion RiposteFinal'}
elseif($DirectWeaponCase){$monitor+=' -CombatCompletion Direct'}
elseif($AdrenalineProbe){$monitor+=' -CombatCompletion Adrenaline'}
elseif($RotationProbe){$monitor+=' -CombatCompletion Rotation'}
elseif($ConsumableCase){$monitor+=' -CombatCompletion Consumable'}
elseif($AreaCase){$monitor+=' -CombatCompletion Area'}
elseif($MasteryProbe -or $MasteryCostProbe){$monitor+=' -CombatCompletion Masteries'}
elseif($TauntProbe){$monitor+=' -CombatCompletion Taunt'}
elseif($ColossusProbe){$monitor+=' -CombatCompletion Colossus'}
elseif($RallyProbe){$monitor+=' -CombatCompletion Rally'}
elseif($FullPerkProbe){$monitor+=' -CombatCompletion FullPerks'}
elseif($EndHotkeysProbe){$monitor+=' -CombatCompletion EndKeys'}
elseif($KnifeSwapProbe){$monitor+=' -CombatCompletion KnifeSwap'}elseif($CrossbowProbe){$monitor+=' -CombatCompletion Crossbow'}
if(!$BatchSpawnProbe -and !$BothRoleButtonsProbe){$base=Replace-One $base $holdAt ($monitor+[Environment]::NewLine+$holdAt)}
else{
    $base=Replace-One $base '    $end=(Get-Date).AddSeconds(125)' ('    $end=(Get-Date).AddSeconds('+$HoldSeconds+')')
    $base=Replace-One $base 'Both isolated games did not reach the same agreed post-battle save.' 'Batch timed out or two isolated clients disagreed; no campaign save expected.'
}
if($BatchMultiActions){
    if(!$BatchSpawnProbe -or !$BatchRunActions){throw 'Multi-action evidence requires a live stock batch'}
    $base=$base.Replace([string][char]13,'')
    $batchProof=@'
            if($h -match 'COOP_PREVIEW_BATTLE_STOPPED[^<]*|Script Error'){throw $Matches[0]}
            $done=[regex]::Matches($h,'BB_COOP_BATCH_NATIVE_COMPLETE friendly=16 enemy=16 multiActions=([0-9]+)(?=<)')
            if($done.Count -eq 1){$witness+=$done[0].Groups[1].Value}
        }
        if($witness.Count -eq 2){break}
'@
    $base=Replace-One $base "'BB_SIMPLE_LAN_FULL_CYCLE=PASS secure handoff, world transfer, common battle and separate agreed saves'" (
        '& '+(Quote (Join-Path $PSScriptRoot 'verify_bbcoop_batch_multiaction_evidence_qa.ps1'))+
        ' -HostRun $a -GuestRun $b | Select-Object -Last 1')
}
$wrapper=Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot 'test_bbcoop_installed_preview_ready_qa.ps1')

$wrapper=Replace-One $wrapper '$source=(Resolve-Path -LiteralPath $PSScriptRoot).ProviderPath' ('$source='+(Quote $PSScriptRoot))
$baseAt="(Join-Path "+'$source'+" 'verify_bbcoop_lan_full_cycle_qa.ps1')"
$wrapper=Replace-One $wrapper $baseAt (Quote $preparedBase)
if($BothRoleButtonsProbe){
    $proof=@"
            if(~D~h -match 'COOP_PREVIEW_BATTLE_STOPPED[^<]*|Script Error'){throw ~D~Matches[0]}
            ~D~done=[regex]::Matches(~D~h,"BB_COOP_ROLE_BUTTONS_COMPLETE role=party_~D~s actions=__BUTTON_COUNT__(?=<)")
            if(~D~done.Count -eq 1){~D~witness+="paired-buttons"}
        }
        if(~D~witness.Count -eq 2){break}
"@
    $proof=$proof.Replace('~D~','$').Replace('__BUTTON_COUNT__',$(if($BothRoleLargeButtonsProbe){'26'}elseif($BothRoleKitButtonsProbe){'18'}elseif($BothRoleWeaponButtonsProbe){'14'}else{'10'}))
    if($HostDaggerAuthorityProbe){
        $proof=@'
            if($h -match 'COOP_PREVIEW_BATTLE_STOPPED[^<]*|Script Error'){throw $Matches[0]}
            $done=[regex]::Matches($h,"BB_COOP_HOST_AI_DAGGER_TURN_CONFIRMED role=party_$s epoch=([0-9]+) steps=([1-8])(?=<)")
            if($done.Count -ge __DAGGER_TURNS__){
                $epochs=@(foreach($row in @($done | Select-Object -First __DAGGER_TURNS__)){
                    $epoch=$row.Groups[1].Value
                    $handoff=[regex]::Matches($h,"BB_COOP_HOST_AI_DAGGER_HANDOFF role=party_$s from=$epoch epoch=([0-9]+) owner=(party_[AB]|enemy) slot=([0-9]+)(?=<)")
                    if($handoff.Count -eq 1){$epoch+'|'+$handoff[0].Groups[1].Value+'|'+$handoff[0].Groups[2].Value+'|'+$handoff[0].Groups[3].Value}
                })
                if($epochs.Count -eq __DAGGER_TURNS__){$witness+=($epochs -join ';')}
            }
        }
        if($witness.Count -eq 2){break}
'@
        $proof=$proof.Replace('__DAGGER_TURNS__',$HostDaggerAuthorityTurns.ToString())
    }
    $codeTarget='$code=[regex]::Replace($old,$needle,[Text.RegularExpressions.MatchEvaluator]{param($m) $proof})'
    $wrapper=Replace-One $wrapper $codeTarget (('$proof='+(Quote $proof))+[Environment]::NewLine+$codeTarget)
    $finish=if($HostDaggerAuthorityProbe){
        '& '+(Quote (Join-Path $PSScriptRoot 'verify_bbcoop_host_ai_dagger_receipts_qa.ps1'))+' -HostRun $a -GuestRun $b -Turns '+$HostDaggerAuthorityTurns
    }else{
        '& '+(Quote (Join-Path $PSScriptRoot 'verify_bbcoop_both_role_button_receipts_qa.ps1'))+
        ' -HostRun $a -GuestRun $b -DedicatedGuestShield -WithBandages'+$(if($BothRoleWeaponButtonsProbe){' -WithWeapons'}else{''})+$(if($BothRoleKitButtonsProbe){' -WithKit'}else{''})+$(if($BothRoleLargeButtonsProbe){' -LargeTeam'}else{''})
    }
    $base=Replace-One ($base.Replace([string][char]13,'')) "'BB_SIMPLE_LAN_FULL_CYCLE=PASS secure handoff, world transfer, common battle and separate agreed saves'" $finish
}
if($BatchSpawnProbe){
    if(!$Mute -or !$QuietAutoResume -or !$ReplaySourceWorld -or $DirectWeaponCase -or $SecondaryNativeProbe -or $BowProbe){
        throw 'Use a separate quiet batch scene'
    }
    $spawnWitness=@'
$proof=@"
            ~D~spawn=[regex]::Matches(~D~h,"BB_COOP_BATCH_SPAWN_READY role=party_~D~s friendly=16 enemy=16(?=<)")
            ~D~mix=[regex]::Matches(~D~h,"COOP_MIXED_ENEMY_QA_READY role=party_~D~s (MIX1;[^<]+)(?=<)")
            if(~D~spawn.Count -eq 1 -and ~D~mix.Count -eq 1){~D~witness+=~D~mix[0].Groups[1].Value}
        }
        if($witness.Count -eq 2){
            if($witness[0] -ceq $witness[1]){"BB_COOP_BATCH_SPAWN_TWO_ROLE=PASS players=16 enemies=16"}
            break
        }
"@.Replace('~D~','$')
'@
    if($BatchRunActions){
        $spawnWitness=@'
$proof=@"
            ~D~spawn=[regex]::Matches(~D~h,"BB_COOP_BATCH_SPAWN_READY role=party_~D~s friendly=16 enemy=16(?=<)")
            ~D~done=[regex]::Matches(~D~h,"BB_COOP_BATCH_NATIVE_COMPLETE friendly=16 enemy=16(?=<)")
            ~D~rows=@([regex]::Matches(~D~h,"BB_COOP_BATCH_NATIVE_ACTION ([^<]+)(?=<)") | ForEach-Object {~D~_.Groups[1].Value})
            ~D~error=[regex]::Matches(~D~h,"COOP_PREVIEW_BATTLE_STOPPED ([^<]+)(?=<)")
            if(~D~error.Count){throw ("BATCH_RUNTIME: "+~D~error[0].Groups[1].Value)}
            if(~D~spawn.Count -eq 1 -and ~D~done.Count -eq 1 -and ~D~rows.Count -eq 32){~D~witness+=(~D~rows -join [Environment]::NewLine)}
        }
        if(~D~witness.Count -eq 2){
            if(~D~witness[0] -cne ~D~witness[1]){throw "BATCH_NATIVE_DIVERGED"}
            ~D~hits=[regex]::Matches(~D~witness[0]," verdict=HIT ").Count
            ~D~misses=[regex]::Matches(~D~witness[0]," verdict=MISS ").Count
            ~D~skills=@([regex]::Matches(~D~witness[0]," skill=([^ ]+) ") | ForEach-Object {~D~_.Groups[1].Value} | Sort-Object -Unique)
            "BB_COOP_BATCH_NATIVE_TWO_ROLE=AGREED rows=32 distinct="+~D~skills.Count+" hit="+~D~hits+" miss="+~D~misses+" other="+(32-~D~hits-~D~misses)
            ~D~witness[0]
            break
        }
"@.Replace('~D~','$')
'@
    }
    if($BatchSameTurnDagger){
        $receipt='            if(~D~spawn.Count -eq 1 -and ~D~done.Count -eq 1 -and ~D~rows.Count -eq 32){~D~witness+=(~D~rows -join [Environment]::NewLine)}'
        $extra=@'
            ~D~chain=[regex]::Matches(~D~h,"BB_COOP_BATCH_SAME_TURN_DAGGER ([^<]+)(?=<)")
            if(~D~spawn.Count -eq 1 -and ~D~done.Count -eq 1 -and ~D~rows.Count -eq 32 -and ~D~chain.Count -eq 1){
                ~D~witness+=((~D~rows+@("BB_COOP_BATCH_SAME_TURN_DAGGER "+~D~chain[0].Groups[1].Value)) -join [Environment]::NewLine)
            }
'@
        $spawnWitness=Replace-One $spawnWitness $receipt $extra
    }
    $spawnWitness=$spawnWitness.Replace('if($witness.Count','if(~D~witness.Count').Replace('if($witness[0] -ceq $witness[1])','if(~D~witness[0] -ceq ~D~witness[1])')
    $codeTarget='$code=[regex]::Replace($old,$needle,[Text.RegularExpressions.MatchEvaluator]{param($m) $proof})'
    if($BatchMultiActions){$spawnWitness='$proof='+(Quote $batchProof)}
    $wrapper=Replace-One $wrapper $codeTarget ($spawnWitness+[Environment]::NewLine+$codeTarget)
}
$writeAt='        [IO.File]::WriteAllText($rolePath,$launch)'
$stageCall='            & '+(Quote (Join-Path $PSScriptRoot 'test_bbcoop_world_resource_observation_overlay_qa.ps1'))+' -Mod $mod'+$(if($QuietAutoResume){' -QuietAutoResume'}else{''})+$(if($Mute){' -Mute'}else{''})
if($EconomyNoEvents){
    if(!$Mute -or !$QuietAutoResume -or $SecondaryNativeProbe){
        throw 'The controlled economy window must run separately on muted clients.'
    }
    $stageCall+=' -EconomyNoEvents'
}
if($NaturalNPCProbe){
    if(!$Mute -or !$QuietAutoResume -or $MapNPCProbe -or $CrossbowProbe){
        throw 'Natural NPC observations may not mix with authored combat loads or spawned witnesses.'
    }
    $stageCall+=' -NaturalNPCProbe'
    if($NaturalNPCNear){$stageCall+=' -NaturalNPCNear'}
    if($MercenaryMotion){if(!$NaturalNPCNear){throw 'Mercenary motion needs natural-near.'};$stageCall+=' -MercenaryMotion'}
}
$insert='        $resourceTarget='+(Quote $stageTarget)+[Environment]::NewLine+
    '        $resourceCall='+(Quote $stageCall)+[Environment]::NewLine+
    '        if([regex]::Matches($launch,[regex]::Escape($resourceTarget)).Count -ne 1){throw "Missing resource stage."}'+[Environment]::NewLine+
    '        $launch=$launch.Replace($resourceTarget,$resourceTarget+[Environment]::NewLine+$resourceCall)'
if($GuestCtrlProbe){
    if(!$NaturalNPCProbe -or !$NaturalNPCNear -or $MercenaryMotion -or !$Mute -or !$QuietAutoResume){throw 'Guest Ctrl needs its own muted visibility fixture.'}
    $call='            & '+(Quote (Join-Path $PSScriptRoot 'stage_bbcoop_guest_ctrl_targets_qa.ps1'))+' -Mod $mod'
    $insert+=[Environment]::NewLine+'        $guestCtrlCall='+(Quote $call)+[Environment]::NewLine+
        '        $launch=$launch.Replace($resourceCall,$resourceCall+[Environment]::NewLine+$guestCtrlCall)'
}
if($GuestCtrlExchange){
    if(!$GuestCtrlProbe){throw 'Exchange QA requires the paired guest Ctrl fixture.'}
    $call='            & '+(Quote (Join-Path $PSScriptRoot 'stage_bbcoop_guest_neutral_exchange_qa.ps1'))+' -Mod $mod'
    if($GuestCtrlPreviewCancel){$call+=' -PreviewCancel'}
    if($GuestCtrlConsentCase){
        if($GuestCtrlPreviewCancel -or !$Mute -or !$QuietAutoResume){throw 'Consent case requires quiet paired clients without the cancellation probe'}
        $call+=' -ConsentCase '+$GuestCtrlConsentCase
    }
    $insert+=[Environment]::NewLine+'        $guestExchangeCall='+(Quote $call)+[Environment]::NewLine+
        '        $launch=$launch.Replace($guestCtrlCall,$guestCtrlCall+[Environment]::NewLine+$guestExchangeCall)'
}
if($GuestCtrlConsentCase -eq 'BothCompaniesWithdraw'){
    if(!$GuestCtrlExchange -or !$Mute -or !$QuietAutoResume){throw 'The withdrawal banner needs the quiet paired test'}
    $hud='            & '+(Quote (Join-Path $PSScriptRoot 'stage_bbcoop_world_role_hud.ps1'))+
        ' -Mod $mod -Witness -TacticalNotice -FixtureRoot '+(Quote $fixture.FullName)
    $insert+=[Environment]::NewLine+'        $withdrawHudCall='+(Quote $hud)+[Environment]::NewLine+
        '        $launch=$launch.Replace($guestExchangeCall,$guestExchangeCall+[Environment]::NewLine+$withdrawHudCall)'
}
if($DepartureMissProbe){$DepartureProbe=$true}
if($SecondaryNativeProbe -or $DepartureProbe){
    if(!$Mute -or !$QuietAutoResume -or !$ReplaySourceWorld){
        throw 'Secondary tactical QA must use the existing replay with muted non-activating clients.'
    }
    $probe='            & '+(Quote (Join-Path $PSScriptRoot 'test_bbcoop_secondary_native_role_overlay_qa.ps1'))+' -Mod $mod -AdjacentFirst'
    if($DepartureProbe){$probe+=' -DepartureFeedback'}
    if($DepartureMissProbe){$probe+=' -MissFirst'}
    $insert+=[Environment]::NewLine+'        $nativeProbeCall='+(Quote $probe)+[Environment]::NewLine+
        '        $launch=$launch.Replace($resourceCall,$resourceCall+[Environment]::NewLine+$nativeProbeCall)'
}
if($MapNPCProbe){
    if(!$Mute -or !$QuietAutoResume -or !$ReplaySourceWorld -or $SecondaryNativeProbe){
        throw 'Map observation must run separately on muted disposable clients.'
    }
    $probe='            & '+(Quote (Join-Path $PSScriptRoot 'test_bbcoop_live_wanderers_observation_overlay_qa.ps1'))+' -Mod $mod -ExpandedFamilies'
    $insert+=[Environment]::NewLine+'        $nativeProbeCall='+(Quote $probe)+[Environment]::NewLine+
        '        $launch=$launch.Replace($resourceCall,$resourceCall+[Environment]::NewLine+$nativeProbeCall)'
}
if($RecoverProbe -or $SplitShieldProbe){
    if(!$Mute -or !$QuietAutoResume -or !$ReplaySourceWorld -or $SecondaryNativeProbe -or $MapNPCProbe){
        throw 'Recover needs a separate muted disposable battle.'
    }
    if($RecoverProbe -and $SplitShieldProbe){throw 'Choose exactly one tactical bench'}
    $variant=if($SplitShieldProbe){'-SplitShieldFirst'}else{'-RecoverFirst'}
    $case=if($SplitShieldProbe){'splitshield'}else{'recover'}
    $probe='            & '+(Quote (Join-Path $PSScriptRoot 'test_bbcoop_secondary_native_role_overlay_qa.ps1'))+' -Mod $mod '+$variant
    $bench='            & '+(Quote (Join-Path $PSScriptRoot 'test_bbcoop_weapon_bench_overlay_qa.ps1'))+' -Mod $mod -Case '+$case
    $insert+=[Environment]::NewLine+'        $nativeProbeCall='+(Quote $probe)+[Environment]::NewLine+
        '        $nativeBenchCall='+(Quote $bench)+[Environment]::NewLine+
        '        $launch=$launch.Replace($resourceCall,$resourceCall+[Environment]::NewLine+$nativeProbeCall+[Environment]::NewLine+$nativeBenchCall)'
}
if($KnifeSwapProbe -and !$CrossbowProbe){throw 'Knife swap needs a separate crossbow fixture'}
if($CrossbowProbe){
    if(!$Mute -or !$QuietAutoResume -or !$ReplaySourceWorld -or $DepartureProbe -or $SecondaryNativeProbe -or $MapNPCProbe -or $RecoverProbe -or $SplitShieldProbe){
        throw 'Crossbow needs a separate muted disposable battle.'
    }
    $scriptName=if($KnifeSwapProbe){'test_bbcoop_knife_after_swap_role_qa.ps1'}else{'test_bbcoop_crossbow_first_role_qa.ps1'}
    $probe='            & '+(Quote (Join-Path $PSScriptRoot $scriptName))+' -Mod $mod'
    $insert+=[Environment]::NewLine+'        $nativeProbeCall='+(Quote $probe)+[Environment]::NewLine+
        '        $launch=$launch.Replace($resourceCall,$resourceCall+[Environment]::NewLine+$nativeProbeCall)'
}
if($DefenseSavePilot){$DefenseReceiptPilot=$true}
if($DefenseReceiptPilot){$DefenseRetreatMoveProbe=$true;$DefenseSoloClockPilot=$true}
if($DefenseExpiryProbe -and ($DefenseRetreatMoveProbe -or $DefenseContactProbe -or $DefenseReceiptPilot)){
    throw 'Expiry is a separate natural defensive contact case'
}
if($DefenseClickContactProbe){
    if($DefenseExpiryProbe -or $DefenseContactProbe -or $DefenseNaturalProbe -or $DefenseReceiptPilot){throw 'Conflicting scripted contact fixture'}
    $DefenseRetreatMoveProbe=$true;$DefenseSoloPilot=$true
}
if($DefenseRetreatMoveProbe -and !$DefenseClickContactProbe){$DefenseNaturalSoloPilot=$true}
# Expiry isolates the confirmation state machine, not whether roaming AI
# naturally chooses combat. NaturalDefense remains the independent AI test.
if($DefenseExpiryProbe){$DefenseSoloPilot=$true}
if($DefenseNaturalSoloPilot){$DefenseNaturalProbe=$true;$DefenseSoloPilot=$true}
if($DefenseSoloClockPilot){$DefenseSoloPilot=$true}
if($ExpandedBagProbe -or $PackagedBagProbe){$BagLayoutProbe=$true}
if($BagLayoutProbe){$BandageProbe=$true}
if($RipostePatchedProbe){
    if($RiposteFinalProbe -or $RiposteFatalProbe -or $IndomitableDamageProbe -or $RiposteReactionProbe){throw 'Choose the ordinary patched Riposte scenario separately'}
    $RiposteReactionProbe=$true
}
if($RiposteFinalProbe){
    if($RiposteFatalProbe){throw 'Choose only one fatal reaction fixture'}
    $RiposteFatalProbe=$true
}
if($RiposteFatalProbe){
    if($IndomitableDamageProbe -or $RiposteReactionProbe -or $GuestStanceProbe){throw 'Use the separate fatal reaction fixture'}
    $RiposteReactionProbe=$true
}
if($IndomitableDamageProbe){
    if($RiposteReactionProbe -or $GuestStanceProbe){throw 'Use the separate host mitigation case'}
    $RiposteReactionProbe=$true
}

if($GuestStanceProbe -or $BothRoleButtonsProbe -or $RiposteReactionProbe){$ExtendedStanceProbe=$true}
if($ExtendedStanceProbe){
    if(!$Mute -or !$QuietAutoResume -or !$ReplaySourceWorld -or
       $DepartureProbe -or $SecondaryNativeProbe -or $MapNPCProbe -or $RecoverProbe -or
       $SplitShieldProbe -or $CrossbowProbe -or $NaturalNPCProbe -or $DefenseContactProbe -or $DefenseSoloPilot -or $BandageProbe){
        throw 'Extended stances require their own separate minimized disposable role pair.'
    }
    $probe='            & '+(Quote (Join-Path $PSScriptRoot 'test_bbcoop_extended_stances_role_overlay_qa.ps1'))+' -Mod $mod'
    if($GuestStanceProbe){$probe+=' -GuestAuthor'}
    if($BothRoleButtonsProbe){
        if($GuestStanceProbe -or $RiposteReactionProbe){throw 'One paired button test per run'}
        $probe='            & '+(Quote (Join-Path $PSScriptRoot 'stage_bbcoop_both_role_buttons_qa.ps1'))+' -Mod $mod'
        if($BothRoleWeaponButtonsProbe){$probe+=' -WeaponButtons'}
        if($BothRoleKitButtonsProbe){$probe+=' -KitButtons'}
        if($BothRoleLargeButtonsProbe){
            $probe='    & '+(Quote (Join-Path $PSScriptRoot 'stage_bbcoop_weapon_batch_roles_qa.ps1'))+
                ' -Mod $mod -KeepNetworkInput'+[Environment]::NewLine+$probe+' -LargeTeam'
            if($HostDaggerAuthorityProbe){$probe+=' -HostDaggerAuthority'}
        }
    }
    if($BothRoleButtonsProbe){
        $late='    & (Join-Path $PSScriptRoot ''stage_bbcoop_stock_net_rng_preview.ps1'') -Mod $mod'
        $insert+=[Environment]::NewLine+'        $latePilotTarget='+(Quote $late)+[Environment]::NewLine+
            '        $nativeProbeCall='+(Quote $probe)+[Environment]::NewLine+
            '        if([regex]::Matches($launch,[regex]::Escape($latePilotTarget)).Count -ne 1){throw "Missing exact late paired buttons stage."}'+[Environment]::NewLine+
            '        $launch=$launch.Replace($latePilotTarget,$latePilotTarget+[Environment]::NewLine+$nativeProbeCall)'
    }elseif($RiposteReactionProbe){
        $probe+=' -ReactionWitness -FromPacked'
        if($IndomitableDamageProbe){$probe+=' -MitigationWitness'}
        if($RiposteFatalProbe){$probe+=' -FatalReactionWitness'}
        if($RiposteFinalProbe){$probe+=' -FinalReactionWitness'}
        if($RipostePatchedProbe){$probe+=' -RecoveryWitness'}
        $late='    & (Join-Path $PSScriptRoot ''stage_bbcoop_stock_net_rng_preview.ps1'') -Mod $mod'
        $insert+=[Environment]::NewLine+'        $latePilotTarget='+(Quote $late)+[Environment]::NewLine+
            '        $nativeProbeCall='+(Quote $probe)+[Environment]::NewLine+
            '        if([regex]::Matches($launch,[regex]::Escape($latePilotTarget)).Count -ne 1){throw "Missing exact late Riposte stage."}'+[Environment]::NewLine+
            '        $launch=$launch.Replace($latePilotTarget,$latePilotTarget+[Environment]::NewLine+$nativeProbeCall)'
    }else{
        $insert+=[Environment]::NewLine+'        $nativeProbeCall='+(Quote $probe)+[Environment]::NewLine+
            '        $launch=$launch.Replace($resourceCall,$resourceCall+[Environment]::NewLine+$nativeProbeCall)'
    }
}
if($BreakFreeCase){
    if(!$Mute -or !$QuietAutoResume -or !$ReplaySourceWorld -or $insert -match 'nativeProbeCall' -or
        $PackagedGuestNetProbe -or $GuestNetProbe -or $NetProbe -or $PackagedNetProbe -or $ReinforcedNetProbe -or
        $CalendarProbe -or $CalendarMenuProbe -or $PackagedCalendarMenuProbe -or $AmbientFightProbe -or
        $WaitHotkeyProbe -or $GuestWaitHotkeyProbe -or $EndHotkeysProbe -or $PackagedWaitHotkeyProbe -or
        $BandageProbe -or $BowProbe -or $NeutralSoloPilot -or $SplitManProbe -or $PackagedSplitManProbe -or
        $DefenseContactProbe -or $DefenseSoloPilot){
        throw 'Player Break Free needs its own isolated quiet paired battle'
    }
    $probe='            & '+(Quote (Join-Path $PSScriptRoot 'test_bbcoop_break_free_role_overlay_qa.ps1'))+' -Mod $mod -Case '+$BreakFreeCase
    $late='    & (Join-Path $PSScriptRoot ''stage_bbcoop_stock_net_rng_preview.ps1'') -Mod $mod'
    $insert+=[Environment]::NewLine+'        $latePilotTarget='+(Quote $late)+[Environment]::NewLine+
        '        $nativeProbeCall='+(Quote $probe)+[Environment]::NewLine+
        '        if([regex]::Matches($launch,[regex]::Escape($latePilotTarget)).Count -ne 1){throw "Missing exact late stock pilot stage."}'+[Environment]::NewLine+
        '        $launch=$launch.Replace($latePilotTarget,$latePilotTarget+[Environment]::NewLine+$nativeProbeCall)'
}
if($PackagedGuestNetProbe){$GuestNetProbe=$true;$PackagedNetProbe=$true}
if($GuestNetProbe -or $PackagedNetProbe -or $ReinforcedNetProbe){$NetProbe=$true}
if(($TraceNetAi -or $FixNetAi) -and !$NetProbe){throw 'Net AI bench requires the real stock net case'}
if($NetProbe){
    if(!$Mute -or !$QuietAutoResume -or !$ReplaySourceWorld -or
       $DepartureProbe -or $SecondaryNativeProbe -or $MapNPCProbe -or $RecoverProbe -or
       $SplitShieldProbe -or $CrossbowProbe -or $NaturalNPCProbe -or $DefenseContactProbe -or
       $DefenseSoloPilot -or $DefenseNaturalProbe -or $BandageProbe -or $ExtendedStanceProbe -or $BowProbe -or $NeutralSoloPilot){
        throw 'Net proof requires its own minimized disposable role pair.'
    }
    $probe='            & '+(Quote (Join-Path $PSScriptRoot 'test_bbcoop_net_role_overlay_qa.ps1'))+' -Mod $mod'
    if($GuestNetProbe){$probe+=' -GuestAuthor'}
    if($ReinforcedNetProbe){$probe+=' -Reinforced'}
    if($PackagedNetProbe){$probe+=' -FromWorldGear'}
    if($TraceNetAi -or $FixNetAi){
        $probe+=[Environment]::NewLine+'            & '+(Quote (Join-Path $PSScriptRoot 'test_bbcoop_net_ai_native_overlay_qa.ps1'))+' -Mod $mod'
        if($FixNetAi){$probe+=' -ApplyFix'}
    }
    $insert+=[Environment]::NewLine+'        $nativeProbeCall='+(Quote $probe)+[Environment]::NewLine+
        '        $launch=$launch.Replace($resourceCall,$resourceCall+[Environment]::NewLine+$nativeProbeCall)'
}
if($GuestWaitHotkeyProbe -or $EndHotkeysProbe -or $PackagedWaitHotkeyProbe){$WaitHotkeyProbe=$true}
if($WaitHotkeyProbe){
    if(!$Mute -or !$QuietAutoResume -or !$ReplaySourceWorld -or
        $CalendarProbe -or $CalendarMenuProbe -or $PackagedCalendarMenuProbe -or $AmbientFightProbe -or
        $NetProbe -or $GuestNetProbe -or $ReinforcedNetProbe -or $PackagedNetProbe -or
        $BowProbe -or $AimedOnlyProbe -or $PackagedBowProbe -or $NeutralSoloPilot -or
        $SplitManProbe -or $PackagedSplitManProbe -or $DepartureProbe -or $SecondaryNativeProbe -or
        $MapNPCProbe -or $RecoverProbe -or $SplitShieldProbe -or $CrossbowProbe -or
        $NaturalNPCProbe -or $DefenseContactProbe -or $DefenseSoloPilot -or $DefenseNaturalProbe -or
        $BandageProbe -or $ExtendedStanceProbe){
        throw 'Hotkey probe requires its own muted role pair.'
    }
    $probe='            & '+(Quote (Join-Path $PSScriptRoot 'test_bbcoop_wait_hotkey_role_overlay_qa.ps1'))+' -Mod $mod'
    if($GuestWaitHotkeyProbe){$probe+=' -GuestAuthor'}
    if($EndHotkeysProbe){$probe+=' -EndKeys'}
    if($PackagedWaitHotkeyProbe){$probe+=' -KeepInstalled'}
    $insert+=[Environment]::NewLine+'        $nativeProbeCall='+(Quote $probe)+[Environment]::NewLine+
        '        $launch=$launch.Replace($resourceCall,$resourceCall+[Environment]::NewLine+$nativeProbeCall)'
}
if($NpcBattleHostEntryProbe -or $NpcBattleGuestEntryProbe){$AmbientFightProbe=$true}
if($NpcBattleHostEntryProbe -and $NpcBattleGuestEntryProbe){throw 'Run one intervention role at a time'}
if($AmbientFightProbe){
    if(!$Mute -or !$QuietAutoResume -or !$ReplaySourceWorld -or
        $CalendarProbe -or $CalendarMenuProbe -or $NetProbe -or $GuestNetProbe -or
        $ReinforcedNetProbe -or $PackagedNetProbe -or $BowProbe -or $AimedOnlyProbe -or
        $PackagedBowProbe -or $NeutralSoloPilot -or $SplitManProbe -or $PackagedSplitManProbe -or
        $DepartureProbe -or $SecondaryNativeProbe -or $MapNPCProbe -or $RecoverProbe -or
        $SplitShieldProbe -or $CrossbowProbe -or $NaturalNPCProbe -or $DefenseContactProbe -or
        $DefenseSoloPilot -or $DefenseNaturalProbe -or $BandageProbe -or $ExtendedStanceProbe){
        throw 'Ambient faction fight requires its own quiet role pair.'
    }
    $probe='            & '+(Quote (Join-Path $PSScriptRoot 'test_bbcoop_ambient_world_fight_qa.ps1'))+' -Mod $mod'
    if($NpcBattleHostEntryProbe){$probe+=' -NpcBattleHostEntryProbe'}
    if($NpcBattleGuestEntryProbe){
        $probe+=[Environment]::NewLine+'            & '+(Quote (Join-Path $PSScriptRoot 'stage_bbcoop_npc_intervention_live_qa.ps1'))+' -Mod $mod'
    }
    $insert+=[Environment]::NewLine+'        $nativeProbeCall='+(Quote $probe)+[Environment]::NewLine+
        '        $launch=$launch.Replace($resourceCall,$resourceCall+[Environment]::NewLine+$nativeProbeCall)'
}
if($AiRhythmJitter){$AiRhythmProbe=$true}
if($AiRhythmProbe){
    if(!$Mute -or !$QuietAutoResume -or !$ReplaySourceWorld -or
        $DefenseSoloPilot -or $DefenseContactProbe -or $AmbientFightProbe -or $NeutralSoloPilot -or
        $TraceNetAi -or $FixNetAi -or $BreakFreeCase -or $RiposteReactionProbe){
        throw 'AI skill timing needs a separate quiet synchronized combat pair'
    }
    $probe='            & '+(Quote (Join-Path $PSScriptRoot 'test_bbcoop_stock_ai_rhythm_role_overlay_qa.ps1'))+' -Mod $mod'
    if($AiRhythmJitter){$probe+=' -BreakSeedOnGuest'}
    $late='    & (Join-Path $PSScriptRoot ''stage_bbcoop_stock_net_rng_preview.ps1'') -Mod $mod'
    $insert+=[Environment]::NewLine+'        $lateAiRhythmTarget='+(Quote $late)+[Environment]::NewLine+
        '        $nativeProbeCall='+(Quote $probe)+[Environment]::NewLine+
        '        if([regex]::Matches($launch,[regex]::Escape($lateAiRhythmTarget)).Count -ne 1){throw "Missing exact late AI rhythm stage."}'+[Environment]::NewLine+
        '        $launch=$launch.Replace($lateAiRhythmTarget,$lateAiRhythmTarget+[Environment]::NewLine+$nativeProbeCall)'
}
if($PackagedCalendarMenuProbe){$CalendarMenuProbe=$true}
if($CalendarMenuProbe){$CalendarProbe=$true}
if($CalendarProbe){
    if(!$Mute -or !$QuietAutoResume -or !$ReplaySourceWorld -or
       $NetProbe -or $GuestNetProbe -or $PackagedNetProbe -or $BowProbe -or $PackagedBowProbe -or
       $AimedOnlyProbe -or $NeutralSoloPilot -or $SplitManProbe -or $DepartureProbe -or
       $SecondaryNativeProbe -or $MapNPCProbe -or $RecoverProbe -or $SplitShieldProbe -or
       $CrossbowProbe -or $NaturalNPCProbe -or $DefenseContactProbe -or $DefenseSoloPilot -or
       $DefenseNaturalProbe -or $BandageProbe -or $ExtendedStanceProbe){
        throw 'Calendar proof requires its own muted role pair.'
    }
    $probe='            & '+(Quote (Join-Path $PSScriptRoot 'test_bbcoop_calendar_role_overlay_qa.ps1'))+' -Mod $mod'
    if($CalendarMenuProbe){$probe+=' -NativeMenu'}
    if($PackagedCalendarMenuProbe){$probe+=' -InstalledClock'}
    $insert+=[Environment]::NewLine+'        $nativeProbeCall='+(Quote $probe)+[Environment]::NewLine+
        '        $launch=$launch.Replace($resourceCall,$resourceCall+[Environment]::NewLine+$nativeProbeCall)'
}
if($NeutralSoloPilot){
    if(!$Mute -or !$QuietAutoResume -or !$ReplaySourceWorld -or
       $DepartureProbe -or $SecondaryNativeProbe -or $MapNPCProbe -or $RecoverProbe -or
       $SplitShieldProbe -or $CrossbowProbe -or $NaturalNPCProbe -or $DefenseContactProbe -or
       $DefenseSoloPilot -or $DefenseNaturalProbe -or $BandageProbe -or $ExtendedStanceProbe -or $BowProbe){
        throw 'Neutral stock battle requires its own minimized disposable role pair.'
    }
    $probe='            & '+(Quote (Join-Path $PSScriptRoot 'test_bbcoop_neutral_solo_field_overlay_qa.ps1'))+' -Mod $mod'
    $insert+=[Environment]::NewLine+'        $nativeProbeCall='+(Quote $probe)+[Environment]::NewLine+
        '        $launch=$launch.Replace($resourceCall,$resourceCall+[Environment]::NewLine+$nativeProbeCall)'
}
if($PackagedBowProbe){$AimedOnlyProbe=$true}
if($AimedOnlyProbe){$BowProbe=$true}
if($DirectGuestBridgeSha256 -and !$DirectWeaponCase){throw 'Guest direct scope requires an exact weapon case'}
if($DirectWeaponCase){
    if(!$Mute -or !$QuietAutoResume -or !$ReplaySourceWorld -or $insert -match 'nativeProbeCall' -or
        $PackagedSplitManProbe -or $SplitManProbe -or $CalendarProbe -or $CalendarMenuProbe -or
        $PackagedCalendarMenuProbe -or $AmbientFightProbe -or $NeutralSoloPilot -or $BandageProbe -or
        $BowProbe -or $PackagedBowProbe -or $DefenseContactProbe -or $DefenseSoloPilot -or $DefenseNaturalProbe){
        throw 'Normal dagger/hammer needs one separate real local pair'
    }
    $probe='            & '+(Quote (Join-Path $PSScriptRoot 'test_bbcoop_direct_weapon_role_overlay_qa.ps1'))+' -Mod $mod -Case '+$DirectWeaponCase
    if($DirectGuestBridgeSha256){$probe+=' -GuestBridgeSha256 '+$DirectGuestBridgeSha256}
    if($DirectApproachSeed -and $DirectWeaponCase -cne 'Lash'){throw 'Only the reviewed Lash case may test approach seeding'}
    if($DirectApproachSeed){$probe+=' -ApproachSeed'}
    if($TwinDaggerProbe -or $TwinDaggerFirst){
        if($DirectWeaponCase -cne 'DaggerMasteryStab'){throw 'Twin dagger fixture requires native Stab'}
        $probe+=' -TwinDaggerWitness'
        if($TwinDaggerFirst){$probe+=' -TwinFirst '+$TwinDaggerFirst}
        if($TwinCallback){$probe+=' -TwinCallback'}
        if($TwinCallbackGuest){$probe+=' -TwinCallbackGuest'}
        if($TwinDomCallback){$probe+=' -TwinDomCallback'}
        if($TwinRestoreProbe){$probe+=' -TwinRestoreProbe'}
        if($TwinEquipOrderProbe){$probe+=' -TwinEquipOrderProbe'}
    }
    if($LethalDecapitateProbe){
        if($DirectWeaponCase -cne 'Decapitate'){throw 'Lethal fixture requires Decapitate'}
        $probe+=' -LethalWitness'
    }
    $late='    & (Join-Path $PSScriptRoot ''stage_bbcoop_stock_net_rng_preview.ps1'') -Mod $mod'
    $insert+=[Environment]::NewLine+'        $latePilotTarget='+(Quote $late)+[Environment]::NewLine+
        '        $nativeProbeCall='+(Quote $probe)+[Environment]::NewLine+
        '        if([regex]::Matches($launch,[regex]::Escape($latePilotTarget)).Count -ne 1){throw "Missing exact late stock pilot stage."}'+[Environment]::NewLine+
        '        $launch=$launch.Replace($latePilotTarget,$latePilotTarget+[Environment]::NewLine+$nativeProbeCall)'
}
if($AdrenalineProbe -and $RotationProbe){throw 'Choose one perk per paired scenario'}
if($AdrenalineProbe -or $RotationProbe){
    if(!$Mute -or !$QuietAutoResume -or !$ReplaySourceWorld -or $insert -match 'nativeProbeCall' -or
       $DirectWeaponCase -or $PackagedSplitManProbe -or $SplitManProbe -or $CalendarProbe -or $CalendarMenuProbe -or
       $PackagedCalendarMenuProbe -or $AmbientFightProbe -or $NeutralSoloPilot -or $BandageProbe -or
       $BowProbe -or $PackagedBowProbe -or $DefenseContactProbe -or $DefenseSoloPilot -or $DefenseNaturalProbe){
        throw 'Adrenaline needs one separate muted pair'
    }
    $perkOverlay=if($RotationProbe){'test_bbcoop_rotation_role_overlay_qa.ps1'}else{'test_bbcoop_adrenaline_role_overlay_qa.ps1'}
    $probe='            & '+(Quote (Join-Path $PSScriptRoot $perkOverlay))+' -Mod $mod'
    $late='    & (Join-Path $PSScriptRoot ''stage_bbcoop_stock_net_rng_preview.ps1'') -Mod $mod'
    $insert+=[Environment]::NewLine+'        $latePilotTarget='+(Quote $late)+[Environment]::NewLine+
        '        $nativeProbeCall='+(Quote $probe)+[Environment]::NewLine+
        '        if([regex]::Matches($launch,[regex]::Escape($latePilotTarget)).Count -ne 1){throw "Missing stock ability pilot stage."}'+[Environment]::NewLine+
        '        $launch=$launch.Replace($latePilotTarget,$latePilotTarget+[Environment]::NewLine+$nativeProbeCall)'
}
if($ConsumableCase){
    if(!$Mute -or !$QuietAutoResume -or !$ReplaySourceWorld -or $insert -match 'nativeProbeCall' -or
       $DirectWeaponCase -or $PackagedSplitManProbe -or $SplitManProbe -or $CalendarProbe -or $CalendarMenuProbe -or
       $PackagedCalendarMenuProbe -or $AmbientFightProbe -or $NeutralSoloPilot -or $BandageProbe -or
       $BowProbe -or $PackagedBowProbe -or $DefenseContactProbe -or $DefenseSoloPilot -or $DefenseNaturalProbe){
        throw 'Consumable use needs one separate muted pair'
    }
    $probe='            & '+(Quote (Join-Path $PSScriptRoot 'test_bbcoop_consumable_role_overlay_qa.ps1'))+' -Mod $mod -Case '+$ConsumableCase
    $late='    & (Join-Path $PSScriptRoot ''stage_bbcoop_stock_net_rng_preview.ps1'') -Mod $mod'
    $insert+=[Environment]::NewLine+'        $latePilotTarget='+(Quote $late)+[Environment]::NewLine+
        '        $nativeProbeCall='+(Quote $probe)+[Environment]::NewLine+
        '        if([regex]::Matches($launch,[regex]::Escape($latePilotTarget)).Count -ne 1){throw "Missing stock item pilot stage."}'+[Environment]::NewLine+
        '        $launch=$launch.Replace($latePilotTarget,$latePilotTarget+[Environment]::NewLine+$nativeProbeCall)'
}
if($AreaCase){
    if(!$Mute -or !$QuietAutoResume -or !$ReplaySourceWorld -or $insert -match 'nativeProbeCall' -or
       $ConsumableCase -or $DirectWeaponCase -or $PackagedSplitManProbe -or $SplitManProbe -or $CalendarProbe -or $CalendarMenuProbe -or
       $PackagedCalendarMenuProbe -or $AmbientFightProbe -or $NeutralSoloPilot -or $BandageProbe -or
       $BowProbe -or $PackagedBowProbe -or $DefenseContactProbe -or $DefenseSoloPilot -or $DefenseNaturalProbe){
        throw 'Area use needs one separate muted pair'
    }
    $probe='            & '+(Quote (Join-Path $PSScriptRoot 'test_bbcoop_area_role_overlay_qa.ps1'))+' -Mod $mod -Case '+$AreaCase
    $late='    & (Join-Path $PSScriptRoot ''stage_bbcoop_stock_net_rng_preview.ps1'') -Mod $mod'
    $insert+=[Environment]::NewLine+'        $latePilotTarget='+(Quote $late)+[Environment]::NewLine+
        '        $nativeProbeCall='+(Quote $probe)+[Environment]::NewLine+
        '        if([regex]::Matches($launch,[regex]::Escape($latePilotTarget)).Count -ne 1){throw "Missing stock area pilot stage."}'+[Environment]::NewLine+
        '        $launch=$launch.Replace($latePilotTarget,$latePilotTarget+[Environment]::NewLine+$nativeProbeCall)'
}
if($MasteryCostProbe){$MasteryProbe=$true}
if($MasteryProbe){
    if(!$Mute -or !$QuietAutoResume -or !$ReplaySourceWorld -or $insert -match 'nativeProbeCall' -or
       $AreaCase -or $ConsumableCase -or $DirectWeaponCase -or $PackagedSplitManProbe -or $SplitManProbe -or $CalendarProbe -or $CalendarMenuProbe -or
       $PackagedCalendarMenuProbe -or $AmbientFightProbe -or $NeutralSoloPilot -or $BandageProbe -or
       $BowProbe -or $PackagedBowProbe -or $DefenseContactProbe -or $DefenseSoloPilot -or $DefenseNaturalProbe){
        throw 'Mastery bench needs one separate muted pair'
    }
    $probe='            & '+(Quote (Join-Path $PSScriptRoot 'test_bbcoop_passive_perk_role_overlay_qa.ps1'))+' -Mod $mod'+$(if($MasteryCostProbe){' -CheckCosts'}else{''})
    $late='    & (Join-Path $PSScriptRoot ''stage_bbcoop_stock_net_rng_preview.ps1'') -Mod $mod'
    $insert+=[Environment]::NewLine+'        $latePilotTarget='+(Quote $late)+[Environment]::NewLine+
        '        $nativeProbeCall='+(Quote $probe)+[Environment]::NewLine+
        '        if([regex]::Matches($launch,[regex]::Escape($latePilotTarget)).Count -ne 1){throw "Missing stock area pilot stage."}'+[Environment]::NewLine+
        '        $launch=$launch.Replace($latePilotTarget,$latePilotTarget+[Environment]::NewLine+$nativeProbeCall)'
}
if($TauntProbe){
    if(!$Mute -or !$QuietAutoResume -or !$ReplaySourceWorld -or $insert -match 'nativeProbeCall' -or
       $MasteryProbe -or $AreaCase -or $ConsumableCase -or $DirectWeaponCase -or $PackagedSplitManProbe -or $SplitManProbe -or $CalendarProbe -or $CalendarMenuProbe -or
       $PackagedCalendarMenuProbe -or $AmbientFightProbe -or $NeutralSoloPilot -or $BandageProbe -or
       $BowProbe -or $PackagedBowProbe -or $DefenseContactProbe -or $DefenseSoloPilot -or $DefenseNaturalProbe){
        throw 'Taunt bench needs one separate muted pair'
    }
    $probe='            & '+(Quote (Join-Path $PSScriptRoot 'test_bbcoop_taunt_role_overlay_qa.ps1'))+' -Mod $mod'
    $late='    & (Join-Path $PSScriptRoot ''stage_bbcoop_stock_net_rng_preview.ps1'') -Mod $mod'
    $insert+=[Environment]::NewLine+'        $latePilotTarget='+(Quote $late)+[Environment]::NewLine+
        '        $nativeProbeCall='+(Quote $probe)+[Environment]::NewLine+
        '        if([regex]::Matches($launch,[regex]::Escape($latePilotTarget)).Count -ne 1){throw "Missing stock area pilot stage."}'+[Environment]::NewLine+
        '        $launch=$launch.Replace($latePilotTarget,$latePilotTarget+[Environment]::NewLine+$nativeProbeCall)'
}
if($ColossusProbe){
    if(!$Mute -or !$QuietAutoResume -or !$ReplaySourceWorld -or $insert -match 'nativeProbeCall' -or
       $TauntProbe -or $MasteryProbe -or $AreaCase -or $ConsumableCase -or $DirectWeaponCase -or $PackagedSplitManProbe -or $SplitManProbe -or $CalendarProbe -or $CalendarMenuProbe -or
       $PackagedCalendarMenuProbe -or $AmbientFightProbe -or $NeutralSoloPilot -or $BandageProbe -or
       $BowProbe -or $PackagedBowProbe -or $DefenseContactProbe -or $DefenseSoloPilot -or $DefenseNaturalProbe){
        throw 'Colossus bench needs one separate muted pair'
    }
    $probe='            & '+(Quote (Join-Path $PSScriptRoot 'test_bbcoop_colossus_role_overlay_qa.ps1'))+' -Mod $mod'
    $late='    & (Join-Path $PSScriptRoot ''stage_bbcoop_stock_net_rng_preview.ps1'') -Mod $mod'
    $insert+=[Environment]::NewLine+'        $latePilotTarget='+(Quote $late)+[Environment]::NewLine+
        '        $nativeProbeCall='+(Quote $probe)+[Environment]::NewLine+
        '        if([regex]::Matches($launch,[regex]::Escape($latePilotTarget)).Count -ne 1){throw "Missing stock area pilot stage."}'+[Environment]::NewLine+
        '        $launch=$launch.Replace($latePilotTarget,$latePilotTarget+[Environment]::NewLine+$nativeProbeCall)'
}
if($RallyProbe){
    if(!$Mute -or !$QuietAutoResume -or !$ReplaySourceWorld -or $insert -match 'nativeProbeCall' -or
       $ColossusProbe -or $TauntProbe -or $MasteryProbe -or $AreaCase -or $ConsumableCase -or $DirectWeaponCase -or $PackagedSplitManProbe -or $SplitManProbe -or $CalendarProbe -or $CalendarMenuProbe -or
       $PackagedCalendarMenuProbe -or $AmbientFightProbe -or $NeutralSoloPilot -or $BandageProbe -or
       $BowProbe -or $PackagedBowProbe -or $DefenseContactProbe -or $DefenseSoloPilot -or $DefenseNaturalProbe){
        throw 'Rally bench needs one separate muted pair'
    }
    $probe='            & '+(Quote (Join-Path $PSScriptRoot 'test_bbcoop_rally_role_overlay_qa.ps1'))+' -Mod $mod'
    $late='    & (Join-Path $PSScriptRoot ''stage_bbcoop_stock_net_rng_preview.ps1'') -Mod $mod'
    $insert+=[Environment]::NewLine+'        $latePilotTarget='+(Quote $late)+[Environment]::NewLine+
        '        $nativeProbeCall='+(Quote $probe)+[Environment]::NewLine+
        '        if([regex]::Matches($launch,[regex]::Escape($latePilotTarget)).Count -ne 1){throw "Missing stock area pilot stage."}'+[Environment]::NewLine+
        '        $launch=$launch.Replace($latePilotTarget,$latePilotTarget+[Environment]::NewLine+$nativeProbeCall)'
}
if($BerserkBench -and !$FullPerkProbe){throw 'Berserk bench requires the full perk pilot'}
if($FullPerkProbe){
    if(!$Mute -or !$QuietAutoResume -or !$ReplaySourceWorld -or $insert -match 'nativeProbeCall' -or
       $RallyProbe -or $ColossusProbe -or $TauntProbe -or $MasteryProbe -or $AreaCase -or $ConsumableCase -or $DirectWeaponCase -or $PackagedSplitManProbe -or $SplitManProbe -or $CalendarProbe -or $CalendarMenuProbe -or
       $PackagedCalendarMenuProbe -or $AmbientFightProbe -or $NeutralSoloPilot -or $BandageProbe -or
       $BowProbe -or $PackagedBowProbe -or $DefenseContactProbe -or $DefenseSoloPilot -or $DefenseNaturalProbe){
        throw 'Full perk bench needs one separate muted pair'
    }
    $probe='            & '+(Quote (Join-Path $PSScriptRoot 'test_bbcoop_full_perk_role_overlay_qa.ps1'))+' -Mod $mod'
    if($BerserkBench){$probe+=' -BerserkBench'}
    $late='    & (Join-Path $PSScriptRoot ''stage_bbcoop_stock_net_rng_preview.ps1'') -Mod $mod'
    $insert+=[Environment]::NewLine+'        $latePilotTarget='+(Quote $late)+[Environment]::NewLine+
        '        $nativeProbeCall='+(Quote $probe)+[Environment]::NewLine+
        '        if([regex]::Matches($launch,[regex]::Escape($latePilotTarget)).Count -ne 1){throw "Missing stock area pilot stage."}'+[Environment]::NewLine+
        '        $launch=$launch.Replace($latePilotTarget,$latePilotTarget+[Environment]::NewLine+$nativeProbeCall)'
}
if($PackagedSplitManProbe){$SplitManProbe=$true}
if($SplitManProbe){
    if(!$Mute -or !$QuietAutoResume -or !$ReplaySourceWorld -or
       $NetProbe -or $GuestNetProbe -or $BowProbe -or $NeutralSoloPilot -or
       $DepartureProbe -or $SecondaryNativeProbe -or $MapNPCProbe -or $RecoverProbe -or
       $SplitShieldProbe -or $CrossbowProbe -or $NaturalNPCProbe -or $DefenseContactProbe -or
       $DefenseSoloPilot -or $DefenseNaturalProbe -or $BandageProbe -or $ExtendedStanceProbe){
        throw 'Split Man requires a separate muted disposable role pair.'
    }
    $probe='            & '+(Quote (Join-Path $PSScriptRoot 'test_bbcoop_split_man_role_overlay_qa.ps1'))+' -Mod $mod'
    if($PackagedSplitManProbe){$probe+=' -FromWorldGear'}
    $insert+=[Environment]::NewLine+'        $nativeProbeCall='+(Quote $probe)+[Environment]::NewLine+
        '        $launch=$launch.Replace($resourceCall,$resourceCall+[Environment]::NewLine+$nativeProbeCall)'
}
if($BowProbe){
    if(!$Mute -or !$QuietAutoResume -or !$ReplaySourceWorld -or
       $DepartureProbe -or $SecondaryNativeProbe -or $MapNPCProbe -or $RecoverProbe -or
       $SplitShieldProbe -or $CrossbowProbe -or $NaturalNPCProbe -or $DefenseContactProbe -or
       $DefenseSoloPilot -or $DefenseNaturalProbe -or $BandageProbe -or $ExtendedStanceProbe){
        throw 'Bow proof requires its own minimized disposable role pair.'
    }
    $probe='            & '+(Quote (Join-Path $PSScriptRoot 'test_bbcoop_bow_role_overlay_qa.ps1'))+' -Mod $mod'
    if($AimedOnlyProbe){$probe+=' -AimedOnly'}
    if($PackagedBowProbe){$probe+=' -FromWorldGear'}
    $insert+=[Environment]::NewLine+'        $nativeProbeCall='+(Quote $probe)+[Environment]::NewLine+
        '        $launch=$launch.Replace($resourceCall,$resourceCall+[Environment]::NewLine+$nativeProbeCall)'
}
if($BandageProbe){
    if(!$Mute -or !$QuietAutoResume -or !$ReplaySourceWorld -or
       $DepartureProbe -or $SecondaryNativeProbe -or $MapNPCProbe -or $RecoverProbe -or
       $SplitShieldProbe -or $CrossbowProbe -or $NaturalNPCProbe -or $DefenseContactProbe -or $DefenseSoloPilot){
        throw 'Bandage requires its own separate minimized disposable role pair.'
    }
    $probe='            & '+(Quote (Join-Path $PSScriptRoot 'test_bbcoop_bandage_role_overlay_qa.ps1'))+' -Mod $mod'
    if($PackagedBagProbe){$probe+=' -PackagedLogic'}
    if($BagLayoutProbe){
        $probe+=[Environment]::NewLine+'            & '+(Quote (Join-Path $PSScriptRoot 'test_bbcoop_native_bag_layout_overlay_qa.ps1'))+' -Mod $mod'
        if($ExpandedBagProbe){$probe+=' -ExpandedBag'}
        if($PackagedBagProbe){$probe+=' -InputsOnly'}
    }
    $insert+=[Environment]::NewLine+'        $nativeProbeCall='+(Quote $probe)+[Environment]::NewLine+
        '        $launch=$launch.Replace($resourceCall,$resourceCall+[Environment]::NewLine+$nativeProbeCall)'
}
if($DefenseContactProbe -or $DefenseSoloPilot -or $DefenseNaturalProbe){
    if(!$Mute -or !$QuietAutoResume -or !$ReplaySourceWorld -or $DepartureProbe -or $SecondaryNativeProbe -or
       $MapNPCProbe -or $RecoverProbe -or $SplitShieldProbe -or $CrossbowProbe -or $NaturalNPCProbe){
        throw 'Host defensive-contact proof needs a separate muted disposable world.'
    }
    if($DefenseNaturalProbe -and ($DefenseContactProbe -or ($DefenseSoloPilot -and !$DefenseNaturalSoloPilot))){throw 'Choose exactly one defensive contact scenario'}
    $stock=Join-Path (Split-Path -Parent $PSScriptRoot) 'vanilla-1.5.0.15'
    $probe='            & '+(Quote (Join-Path $PSScriptRoot 'test_bbcoop_host_defense_actual_contact_overlay_qa.ps1'))+
        ' -Mod $mod -StockRoot '+(Quote $stock)
    if($DefenseNaturalProbe){$probe+=' -NaturalTarget'}
    if($DefenseSoloPilot){
        $probe+=[Environment]::NewLine+'            & '+(Quote (Join-Path $PSScriptRoot 'test_bbcoop_host_solo_defense_overlay_qa.ps1'))+' -Mod $mod'
        if($DefenseSoloClockPilot){$probe+=' -ClockPilot'}
        if($DefenseRetreatMoveProbe){$probe+=' -RetreatMovement'}
        if($DefenseExpiryProbe){$probe+=' -ExpireOnly'}
        if($DefenseReceiptPilot){$probe+=' -ReceiptPilot'}
        if($DefenseSavePilot){
            $probe+=[Environment]::NewLine+'            & '+(Quote (Join-Path $PSScriptRoot 'test_bbcoop_solo_native_save_overlay_qa.ps1'))+' -Mod $mod'
        }
    }
    $insert+=[Environment]::NewLine+'        $nativeProbeCall='+(Quote $probe)+[Environment]::NewLine+
        '        $launch=$launch.Replace($resourceCall,$resourceCall+[Environment]::NewLine+$nativeProbeCall)'
    if($DefenseSoloClockPilot){
        $oldSpeed='(Join-Path $PSScriptRoot ''stage_bbcoop_shared_speed_role_qa.ps1'')'
        $checkedSpeed=Quote (Join-Path $PSScriptRoot 'stage_bbcoop_shared_speed_role_qa.ps1')
        $insert+=[Environment]::NewLine+'        $oldSpeedStage='+(Quote $oldSpeed)+[Environment]::NewLine+
            '        if([regex]::Matches($launch,[regex]::Escape($oldSpeedStage)).Count -ne 1){throw "Missing exact quiet speed stage"}'+[Environment]::NewLine+
            '        $launch=$launch.Replace($oldSpeedStage,'+(Quote $checkedSpeed)+')'
    }
}
if($PackagedSharedSpeedProbe){$SharedSpeedProbe=$true}
if($GuestFootworkProbe){$FootworkProbe=$true}
if($SharedSpeedProbe -or $FootworkProbe -or $CameraWheelProbe -or $WorldClickProbe -or $ShieldBashProbe){
    if(!$Mute -or !$QuietAutoResume -or !$ReplaySourceWorld -or $insert -match 'nativeProbeCall' -or
                @($SharedSpeedProbe,$FootworkProbe,$CameraWheelProbe,$WorldClickProbe,$ShieldBashProbe).Where({$_}).Count -ne 1){
        throw 'Use a separate quiet pair for each speed, perk, or wheel test'
    }
    if($WorldClickAfterTown -and $WorldClickAfterContract){throw 'Use distinct town and contract scenarios'}
    if(($WorldClickAfterTown -or $WorldClickAfterContract) -and !$WorldClickProbe){throw 'Use the native world click probe'}
    $leaf=if($SharedSpeedProbe){'test_bbcoop_shared_speed_role_overlay_qa.ps1'}elseif($FootworkProbe){'test_bbcoop_footwork_role_overlay_qa.ps1'}elseif($CameraWheelProbe){'test_bbcoop_camera_wheel_role_overlay_qa.ps1'}elseif($WorldClickProbe){'test_bbcoop_world_click_role_overlay_qa.ps1'}else{'test_bbcoop_shield_bash_role_overlay_qa.ps1'}
    $probe='            & '+(Quote (Join-Path $PSScriptRoot $leaf))+' -Mod $mod'
    if($PackagedSharedSpeedProbe){$probe+=' -InstalledClock'}
    if($GuestFootworkProbe){$probe+=' -GuestActor'}
    if($WorldClickAfterTown){$probe+=' -AfterTown'}
    if($WorldClickAfterContract){$probe+=' -AfterContract'}
    $late='    & (Join-Path $PSScriptRoot ''stage_bbcoop_stock_net_rng_preview.ps1'') -Mod $mod'
    $insert+=[Environment]::NewLine+'        $latePilotTarget='+(Quote $late)+[Environment]::NewLine+
        '        $nativeProbeCall='+(Quote $probe)+[Environment]::NewLine+
        '        if([regex]::Matches($launch,[regex]::Escape($latePilotTarget)).Count -ne 1){throw "Missing exact late stock pilot stage."}'+[Environment]::NewLine+
        '        $launch=$launch.Replace($latePilotTarget,$latePilotTarget+[Environment]::NewLine+$nativeProbeCall)'
}
if($BatchSpawnProbe){
    if($insert -match 'nativeProbeCall'){throw 'Batch must be the only tactical pilot'}
    $late='    & (Join-Path $PSScriptRoot ''stage_bbcoop_stock_net_rng_preview.ps1'') -Mod $mod'
    $probe='    & '+(Quote (Join-Path $PSScriptRoot 'stage_bbcoop_weapon_batch_roles_qa.ps1'))+' -Mod $mod'
    if($BatchRunActions){$probe+=' -RunActions -RollVariant '+$BatchRollVariant;if($BatchShowcase){$probe+=' -Showcase'};if($BatchSameTurnDagger){$probe+=' -SameTurnDagger'};if($BatchMultiActions){$probe+=' -MultiActions'}}
    $insert+=[Environment]::NewLine+'        $latePilotTarget='+(Quote $late)+[Environment]::NewLine+
        '        $nativeProbeCall='+(Quote $probe)+[Environment]::NewLine+
        '        if([regex]::Matches($launch,[regex]::Escape($latePilotTarget)).Count -ne 1){throw "Missing exact late stock pilot stage."}'+[Environment]::NewLine+
        '        $launch=$launch.Replace($latePilotTarget,$latePilotTarget+[Environment]::NewLine+$nativeProbeCall)'
}
if($Transaction){
    if(!$Mute -or !$QuietAutoResume -or !$ReplaySourceWorld -or $insert -match 'nativeProbeCall'){
        throw 'Campaign transaction must run on its own muted replay'
    }
    $late='    & (Join-Path $PSScriptRoot ''stage_bbcoop_stock_net_rng_preview.ps1'') -Mod $mod'
    if($Transaction -eq 'Market'){
        $probe='    & '+(Quote (Join-Path $PSScriptRoot 'test_bbcoop_market_two_way_cold_role_overlay_qa.ps1'))+' -Mod $mod'
    }elseif($Transaction -eq 'SharedPayout'){
        $probe='    & '+(Quote (Join-Path $PSScriptRoot 'stage_bbcoop_shared_payout_observer_qa.ps1'))+' -Mod $mod'
    }else{
        $probe='    & '+(Quote (Join-Path $PSScriptRoot 'test_bbcoop_location_map_entry_qa.ps1'))+' -Mod $mod'+[Environment]::NewLine+
            '    & '+(Quote (Join-Path $PSScriptRoot 'test_bbcoop_location_stock_contract_qa.ps1'))+' -Mod $mod -TrophyFixture'
    }
    $insert+=[Environment]::NewLine+'        $latePilotTarget='+(Quote $late)+[Environment]::NewLine+
        '        $nativeProbeCall='+(Quote $probe)+[Environment]::NewLine+
        '        if([regex]::Matches($launch,[regex]::Escape($latePilotTarget)).Count -ne 1){throw "Missing exact late transaction pilot stage."}'+[Environment]::NewLine+
        '        $launch=$launch.Replace($latePilotTarget,$latePilotTarget+[Environment]::NewLine+$nativeProbeCall)'
}
if($GuestDefenseProbe){
    if(!$Mute -or !$QuietAutoResume -or !$ReplaySourceWorld -or $GuestCtrlProbe -or $Transaction -or
       $insert -match 'nativeProbeCall'){throw 'Guest defense needs its own muted replay'}
    $late='    & (Join-Path $PSScriptRoot ''stage_bbcoop_stock_net_rng_preview.ps1'') -Mod $mod'
    $bridge=Join-Path (Split-Path -Parent $PSScriptRoot) 'coop-campaign-1.5.0.15-build\host-withdrawal-continuation-network-qa\Debug\bb-coop-bridge.dll'
    $probe='    & '+(Quote (Join-Path $PSScriptRoot 'stage_bbcoop_guest_defense_live_qa.ps1'))+
        ' -Mod $mod -Bridge '+(Quote $bridge)+' -BridgeSha256 5D85E0E99EAEEA71C597DC6FE3040C5630D6135F5A949E774E4EF6090E3006CC'
    $insert+=[Environment]::NewLine+'        $latePilotTarget='+(Quote $late)+[Environment]::NewLine+
        '        $nativeProbeCall='+(Quote $probe)+[Environment]::NewLine+
        '        if([regex]::Matches($launch,[regex]::Escape($latePilotTarget)).Count -ne 1){throw "Missing exact guest defense stage."}'+[Environment]::NewLine+
        '        $launch=$launch.Replace($latePilotTarget,$latePilotTarget+[Environment]::NewLine+$nativeProbeCall)'
}
$wrapper=Replace-One $wrapper $writeAt ($insert+[Environment]::NewLine+$writeAt)
Parse-PS $base
if($QuietAutoResume){
    # Map the invisible anchor without activating it so the desktop verifier
    # can bind minimized processes without taking the foreground.
    $quietAnchor=Quote (Join-Path $PSScriptRoot 'show_bbcoop_quiet_anchor_qa.ps1')
    $wrapper=Replace-One $wrapper '    $form.Show()' ('    & '+$quietAnchor+' -Form $form')
}
Parse-PS $wrapper
if($Mute -and (!$QuietAutoResume -or !$ReplaySourceWorld)){
    throw 'Silent testing requires quiet flags and a prior isolated world; do not launch the fresh-world prep.'
}
if($Mute){
    $replay=Get-Item -LiteralPath (Resolve-Path -LiteralPath $ReplaySourceWorld).ProviderPath
    Assert-PlainPath $replay
    if(!$replay.PSIsContainer -or $replay.Parent.FullName -cne (Join-Path $build 'qa-runs') -or
       $replay.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[0-9]{4}$'){throw 'Not a verified existing isolated world.'}
    $ReplaySourceWorld=$replay.FullName
}
if($DryRun){
    "BB_COOP_RESOURCE_QA_COMPANION_VERIFIED sha256=$toolHash"
    'BB_COOP_RESOURCE_RUNTIME_HARNESS_DRY=PASS no_write_no_process'
    return
}
if(Get-Process BattleBrothers -ErrorAction SilentlyContinue){throw 'Desktop already owns a game; do not launch concurrently.'}
if([IO.DriveInfo]::new($fixture.PSDrive.Name).AvailableFreeSpace -lt 34GB){throw 'Insufficient free space to retain the 30 GB reserve.'}
if($QuietAutoResume -and ($base -match '(?m)^\s*\$[ab]=ReadRoleRun .* -Visible\b' -or
   $launch -notmatch '--minimized')){throw 'The quiet test needs non-activating minimized role launches.'}
$null=New-Item -ItemType Directory -Path $dir
[IO.File]::WriteAllText($preparedBase,$base)
[IO.File]::WriteAllText($prepared,$wrapper)
"BB_COOP_RESOURCE_RUN_DIRECTORY=$dir"
$argsForRunner=@{FixtureRoot=$fixture.FullName;VerifyInstalledV9Candidate=$true}
if($ReplaySourceWorld){$argsForRunner.ReplaySourceWorld=$ReplaySourceWorld}
$copiedTool=$false
try {
    if(!(Test-Path -LiteralPath $toolTarget)){
        [IO.File]::Copy($sourceTool.FullName,$toolTarget,$false)
        $copiedTool=$true
    }
    $now=Get-Item -LiteralPath $toolTarget
    Assert-PlainPath $now
    if((Get-FileHash -LiteralPath $now.FullName).Hash -cne $toolHash){throw 'Temporary QA companion changed before launch.'}
    & $prepared @argsForRunner
}
finally {
    if($copiedTool -and (Test-Path -LiteralPath $toolTarget -PathType Leaf)){
        $now=Get-Item -LiteralPath $toolTarget
        if(!($now.Attributes -band [IO.FileAttributes]::ReparsePoint) -and
           (Get-FileHash -LiteralPath $now.FullName).Hash -ceq $toolHash){Remove-Item -LiteralPath $toolTarget}
        else {Write-Warning 'Temporary QA companion changed; leave it for manual review.'}
    }
    foreach($file in $prepared,$preparedBase){
        if(Test-Path -LiteralPath $file -PathType Leaf){Remove-Item -LiteralPath $file}
    }
}


