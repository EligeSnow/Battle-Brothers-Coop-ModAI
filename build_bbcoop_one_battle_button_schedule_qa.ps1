[CmdletBinding()]
param([ValidateRange(1,12)][int]$FightersPerRole=8,[switch]$Verify)
$ErrorActionPreference='Stop'
$base=Get-Item -LiteralPath $PSScriptRoot
if($base.Name -cne 'coop-campaign-1.5.0.15' -or ($base.Attributes -band [IO.FileAttributes]::ReparsePoint)){
    throw 'Only the current local QA source may generate a button schedule'
}
$cases=@(& (Join-Path $base.FullName 'get_bbcoop_single_battle_button_plan_qa.ps1') -FightersPerRole $FightersPerRole)
if($cases.Count -ne 166){throw 'Expected the complete stock button inventory for both roles.'}
$keys=@{}
$lines=[Collections.Generic.List[string]]::new()
$lines.Add('// Generated QA catalogue. It does not equip, dispatch, or certify actions.')
$lines.Add('this.coop_qa_one_battle_button_schedule <- {')
$lines.Add(('    ActorsPerRole={0}, PhaseCount={1}, Rows=[' -f $FightersPerRole,($cases.Phase|Measure-Object -Maximum).Maximum))
foreach($c in $cases){
    if($c.Role -cnotmatch '^party_[AB]$' -or $c.ActorSlot -lt 1 -or $c.ActorSlot -gt $FightersPerRole -or
       $c.Phase -lt 1 -or $c.Phase -gt 30 -or $c.Skill -cnotmatch '^actives\.[a-z0-9_]+$' -or
       $c.StockSource -cnotmatch '^scripts/[A-Za-z0-9_/]+\.nut$' -or
       $c.Family -cnotmatch '^(Weapon|Shield|Accessory|Tool|Perk)$'){
        throw "Unexpected stock QA item: $($c.Skill)"
    }
    $key=$c.Role+'/'+$c.Skill
    if($keys.ContainsKey($key)){throw 'Duplicate ownership entry'}
    $keys[$key]=$c
    $lines.Add(('        {{Role="{0}",Phase={1},ActorSlot={2},Skill="{3}",Family="{4}",StockSource="{5}"}},' -f
        $c.Role,$c.Phase,$c.ActorSlot,$c.Skill,$c.Family,$c.StockSource))
}
foreach($a in ($cases | Where-Object Role -CEQ 'party_A')){
    $b=$keys['party_B/'+$a.Skill]
    if(!$b -or $b.ActorSlot -ne $a.ActorSlot -or $b.Phase -ne $a.Phase -or $b.StockSource -cne $a.StockSource){
        throw "The two roles do not carry the same coverage configuration for $($a.Skill)"
    }
}
$lines.Add('    ]')
$lines.Add('};')
$module=Join-Path $base.FullName 'src\scripts\coop_qa_one_battle_button_schedule.nut'
if(Test-Path -LiteralPath $module){
   $existing=Get-Item -LiteralPath $module
   if($existing.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected schedule output'}
}
[IO.File]::WriteAllLines($module,$lines)
if($Verify){
    $sq=Get-Item -LiteralPath (Join-Path $base.Parent.FullName 'tools\bbros-v9\bin\sq.exe')
    if((Get-FileHash -LiteralPath $sq.FullName).Hash -cne '9C56F6D0961BD602FCF2CFAEC045E8AD5BB1FDA4EBA774C8F119BC50AB42FC57'){throw 'Unexpected compiler'}
    $test=Join-Path $base.FullName ('qa-button-schedule-'+[guid]::NewGuid().ToString('N')+'.nut')
    $setup=@"
dofile("src/scripts/coop_encounter_snapshot.nut");
dofile("src/scripts/coop_qa_one_battle_button_queue.nut");
dofile("src/scripts/coop_qa_one_battle_button_schedule.nut");
local q=clone coop_qa_one_battle_button_queue;
q.m=clone q.m;
q.new<-function(path){return coop_encounter_snapshot;};
local s=coop_qa_one_battle_button_schedule;
if(!q.configure("1",s.Rows,s.ActorsPerRole) || q.m.Phases!=s.PhaseCount || q.m.Total!=166)
    throw "ONE_BATTLE_SCHEDULE_REJECTED";
print("BB_COOP_ONE_BATTLE_GENERATED_SCHEDULE=PASS rows=166 phases="+s.PhaseCount+"\n");
"@
    try{
       [IO.File]::WriteAllText($test,$setup)
       $out=& $sq.FullName $test 2>&1 | Out-String
       $out
       if(!$out.Contains('BB_COOP_ONE_BATTLE_GENERATED_SCHEDULE=PASS')){throw 'The generated schedule was rejected by the QA queue'}
    }finally{if(Test-Path -LiteralPath $test -PathType Leaf){Remove-Item -LiteralPath $test}}
}