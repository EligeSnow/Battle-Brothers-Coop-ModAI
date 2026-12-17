[CmdletBinding()]
param([string]$Sq=(Join-Path $PSScriptRoot '..\tools\bbros-v9\bin\sq.exe'))
$ErrorActionPreference='Stop'
$f=Join-Path $PSScriptRoot 'update_campaign_scoped_preview_runtime_qa.ps1'
$s=[IO.File]::ReadAllText($f).Replace([string][char]13,'')
$a=[regex]::Matches($s,'(?ms)^\tfunction coopRefreshKitAction\( _action \)\n\t\{.*?^\t\}')
if($a.Count -ne 1){throw 'Scoped crossbow refresh method no longer matches.'}
$fixture=@'
local cancelled=0, updated=[], loaded=true;
local actor={getID=function(){return 57;}};
local env={ cancelCurrentAction=function(){++cancelled;},
    logInfo=function(_x){},
    Tactical={TurnSequenceBar={updateEntity=function(_id){
        updated.push([_id,loaded ? "actives.shoot_bolt" : "actives.reload_bolt"]);
    }}}};
local function expect(_yes,_case){if(!_yes)throw _case;}
local function report(_kind,_skill)
{
    return {Kind=_kind,Order={ Query={Skill=_skill,Actor=actor,Owner="party_B"} }};
}
coopRefreshKitAction.call(env,null);
coopRefreshKitAction.call(env,{Kind="enemy",After={}});
coopRefreshKitAction.call(env,report("melee","actives.thrust"));
expect(updated.len()==0 && cancelled==0,"no speculative refresh");
loaded=false;
coopRefreshKitAction.call(env,report("melee","actives.shoot_bolt"));
expect(updated.len()==1 && updated[0][0]==57 && updated[0][1]=="actives.reload_bolt" && cancelled==1,
    "committed shot reloads the same actor hotbar");
loaded=true;
coopRefreshKitAction.call(env,report("reload","actives.reload_bolt"));
expect(updated.len()==2 && updated[1][1]=="actives.shoot_bolt" && cancelled==2,"reload still refreshes");
coopRefreshKitAction.call(env,report("swap",0));
expect(updated.len()==3 && cancelled==3,"existing swap refresh preserved");
print("BB_COOP_CROSSBOW_HOTBAR_QA=PASS committed_shot_refresh reload_flip swap_preserved\n");
'@
$tmp=Join-Path ([IO.Path]::GetTempPath()) ('bbcoop-hotbar-'+[guid]::NewGuid().ToString('N')+'.nut')
try {
 [IO.File]::WriteAllText($tmp,$a[0].Value+[char]10+$fixture)
 $out=& $Sq $tmp 2>&1
 $out
 if($LASTEXITCODE -ne 0 -or ($out -join [char]10) -notmatch 'BB_COOP_CROSSBOW_HOTBAR_QA=PASS' -or
    ($out -join [char]10) -match 'AN ERROR'){throw 'Crossbow refresh test failed.'}
}
finally {if(Test-Path -LiteralPath $tmp -PathType Leaf){Remove-Item -LiteralPath $tmp}}
