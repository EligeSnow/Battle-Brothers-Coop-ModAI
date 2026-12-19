[CmdletBinding()]
param([Parameter(Mandatory)][string]$HostRun,[Parameter(Mandatory)][string]$GuestRun)
$ErrorActionPreference='Stop'
function Evidence([string]$path,[string]$role){
 $d=Get-Item -LiteralPath (Resolve-Path -LiteralPath $path).ProviderPath
 if(!$d.PSIsContainer -or $d.FullName -cnotmatch ('^C:\\Games\\Battle Brothers Co-op GUI regression [a-f0-9]{32}\\local\\coop-campaign-1\.5\.0\.15-build\\role-qa\\[0-9]{8}-[0-9]{6}-'+$role+'-[a-f0-9]{8}$')){throw 'Wrong disposable role'}
 for($p=$d;$p;$p=$p.Parent){if($p.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected batch role'}}
 $f=Join-Path $d.FullName 'profile\Documents\Battle Brothers\log.html'
 $fd=[IO.File]::Open($f,'Open','Read','ReadWrite')
 try{$sr=[IO.StreamReader]::new($fd);$html=$sr.ReadToEnd()}finally{$fd.Dispose()}
 $native=[regex]::Matches($html,'BB_COOP_BATCH_MULTI_ACTION owner=(party_[AB]|enemy) slot=([0-9]+) step=([1-3]) skill=(actives\.[a-z_0-9]+) verdict=([A-Z_]+) ([^<]+)')
 $rows=[ordered]@{};$complete=[regex]::Match($html,'BB_COOP_BATCH_NATIVE_COMPLETE friendly=16 enemy=16 multiActions=([0-9]+)')
 foreach($m in $native){
    $key=$m.Groups[1].Value+':'+$m.Groups[2].Value+':'+$m.Groups[3].Value
    if($rows.Contains($key)){throw "Duplicate action $key on $role"}
    $rows[$key]=[pscustomobject]@{Owner=$m.Groups[1].Value;Slot=[int]$m.Groups[2].Value;Step=[int]$m.Groups[3].Value;
        Skill=$m.Groups[4].Value;Verdict=$m.Groups[5].Value;Witness=$m.Groups[6].Value}
 }
 return [pscustomobject]@{Rows=$rows;Complete=$complete.Success;Count=if($complete.Success){[int]$complete.Groups[1].Value}else{0}}
}
$a=Evidence $HostRun 'A'
$b=Evidence $GuestRun 'B'
if(!$a.Complete -or !$b.Complete -or $a.Count -ne $a.Rows.Count -or $b.Count -ne $b.Rows.Count){throw "Incomplete multi-action batch: A=$($a.Rows.Count), B=$($b.Rows.Count)"}
$review=@(foreach($key in $a.Rows.Keys){
 $p=$a.Rows[$key]; $q=$b.Rows[$key]
 $equal=$null -ne $q -and $p.Skill -ceq $q.Skill -and $p.Verdict -ceq $q.Verdict -and $p.Witness -ceq $q.Witness
 [pscustomobject]@{Fighter=$p.Owner+':'+$p.Slot;Step=$p.Step;Skill=$p.Skill;Equal=$equal;Verdict=$p.Verdict;Evidence=$p.Witness}
})
if($a.Rows.Count -ne $b.Rows.Count){throw 'Different action row counts'}
$groups=@($review|Group-Object Fighter)
if($groups.Count -ne 32 -or @($groups|?{$_.Count -lt 2 -or $_.Count -gt 3}).Count){throw 'Expected 32 actors and 2–3 actions each'}
$review|ConvertTo-Json -Depth 4
"BB_COOP_BATCH_MULTIACTION_RECONCILED rows=$($review.Count) actors=$($groups.Count) equal=$(@($review|? Equal).Count) errors=$(@($review|? {!$_.Equal -or $_.Verdict -notin @('HIT','MISS','EFFECT','APPLIED')}).Count)"