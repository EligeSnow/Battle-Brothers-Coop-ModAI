[CmdletBinding()]
param([Parameter(Mandatory)][string]$HostRun,[Parameter(Mandatory)][string]$GuestRun,[ValidateRange(1,8)][int]$Turns=1)
$ErrorActionPreference='Stop'
function ReadPilot($path,$role){
    $d=Get-Item -LiteralPath (Resolve-Path -LiteralPath $path).ProviderPath
    if(!$d.PSIsContainer -or $d.FullName -cnotmatch ('^C:\\Games\\Battle Brothers Co-op GUI regression [a-f0-9]{32}\\local\\coop-campaign-1\.5\.0\.15-build\\role-qa\\[0-9]{8}-[0-9]{6}-'+$role+'-[a-f0-9]{8}$')){throw 'Wrong disposable dagger role'}
    for($p=$d;$p;$p=$p.Parent){if($p.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected dagger role'}}
    $file=Join-Path $d.FullName 'profile\Documents\Battle Brothers\log.html'
    $f=[IO.File]::Open($file,'Open','Read','ReadWrite')
    try{$sr=[IO.StreamReader]::new($f);$h=$sr.ReadToEnd()}finally{$f.Dispose()}
    $foundTurns=@([regex]::Matches($h,"BB_COOP_HOST_AI_DAGGER_TURN_CONFIRMED role=party_$role epoch=([0-9]+) steps=([1-8])(?=<)") | Select-Object -First $Turns)
    if($foundTurns.Count -ne $Turns){throw "Expected $Turns confirmed dagger turns on $role; recorded $($foundTurns.Count)"}
    foreach($turn in $foundTurns){
    $epoch=$turn.Groups[1].Value
    $steps=[int]$turn.Groups[2].Value
    $kind=if($role -ceq 'A'){'CAPTURE'}else{'REPLAY'}
    $tail=if($role -ceq 'B'){' guestThink=0'}else{''}
    $list=@([regex]::Matches($h,"BB_COOP_HOST_AI_DAGGER_$kind epoch=$epoch (step=([1-8]) skill=actives\.[a-z_0-9]+ hit=(?:true|false) before=[^ <>]+ after=[^ <>]+(?: kind=riposte)?)$tail(?=<)") | ForEach-Object {$_.Groups[1].Value})
    if($list.Count -ne $steps -or !($list -match 'skill=actives\.(stab|puncture) ')){throw "Incomplete dagger records: $role"}
    $handoff=[regex]::Match($h,"BB_COOP_HOST_AI_DAGGER_HANDOFF role=party_$role from=$epoch (epoch=([0-9]+) owner=(party_[AB]|enemy) slot=([0-9]+))(?=<)")
    if(!$handoff.Success -or [int]$handoff.Groups[2].Value -ne [int]$epoch+1){throw "Missing native next actor: $role"}
    [pscustomobject]@{Epoch=$epoch; Count=$steps; Record=$list -join '|'; Counters=@($list -match 'kind=riposte').Count; Handoff=$handoff.Groups[1].Value}
    }
}
$a=@(ReadPilot $HostRun 'A')
$b=@(ReadPilot $GuestRun 'B')
for($i=0;$i -lt $Turns;++$i){
    $j=$a[$i]; $k=$b[$i]
    if($j.Epoch -cne $k.Epoch -or $j.Count -ne $k.Count -or $j.Record -cne $k.Record -or $j.Handoff -cne $k.Handoff){throw 'Host and guest dagger evidence differs'}
    "BB_COOP_HOST_AI_DAGGER_REAL_TURN=PASS epoch=$($j.Epoch) steps=$($j.Count) ripostes=$($j.Counters) handoff=$($j.Handoff)"
}
"BB_COOP_HOST_AI_DAGGER_REAL_SEQUENCE=PASS turns=$Turns"
