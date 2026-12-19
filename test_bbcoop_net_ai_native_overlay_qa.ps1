[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$ApplyFix,[switch]$DryRun)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^\d{8}-\d{6}-[AB]-[a-f0-9]{8}$' -or $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only a disposable role may run exact stock net AI tracing.'
}
function Plain($f){
    for($i=$f;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
        if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected net AI role path'}
    }
}
function Swap($s,$a,$b){
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw "Exact net AI seam changed: $a"}
    $s.Replace($a,$b)
}
Plain $r
$stock=Join-Path (Split-Path -Parent $PSScriptRoot) 'vanilla-1.5.0.15'
$agentRelative='scripts\ai\tactical\agent.nut'
$freeRelative='scripts\skills\actives\break_free_skill.nut'
$plan=@{}
foreach($spec in @(
    @($agentRelative,'1052D850A3248C122F93BB1A4F22BE945DCC689754C2E3277FB72CB8A475A51B'),
    @($freeRelative,'AF121CEA3CD4984AD5B81F3261BAAE9211BB5E88EA3301EF7A37C522C31900FC'))){
    $f=Get-Item -LiteralPath (Join-Path $stock $spec[0]); Plain $f
    if((Get-FileHash -LiteralPath $f.FullName).Hash -cne $spec[1]){throw 'Wrong stock net AI input'}
    $to=Join-Path $r.FullName $spec[0]
    if(Test-Path -LiteralPath $to){throw 'Refuse to replace an existing mod AI override'}
    $parent=Split-Path -Parent $to
    for($p=$parent;!(Test-Path -LiteralPath $p);$p=Split-Path -Parent $p){}
    Plain (Get-Item -LiteralPath $p)
    $plan[$to]=[IO.File]::ReadAllText($f.FullName).Replace([string][char]13,'')
}
$a=Join-Path $r.FullName $agentRelative
$f=Join-Path $r.FullName $freeRelative
$plan[$a]=Swap $plan[$a] '		local pick = this.Math.rand(1, chance);' @'
        local rt=this.getroottable(), coop="CoopNetAiWindow" in rt ? rt.CoopNetAiWindow:null;
        if(coop!=null && this.m.Actor.getID()==coop.Actor)
        {
            ++coop.Choice;
            if(coop.Fix) coop.Seed(coop.Key+":pick:"+coop.Choice);
        }
        local pick=this.Math.rand(1,chance);
        if(coop!=null && this.m.Actor.getID()==coop.Actor)
        {
            local scores="";
            for(local i=0;i<num;++i) scores+=(i==0?"":",")+this.m.SortedBehaviors[i].getID()+":"+this.m.SortedBehaviors[i].getScore();
            this.logInfo("BB_COOP_NET_AI_CHOICE role="+coop.Role+" epoch="+coop.Epoch+" ordinal="+
                coop.Choice+" pick="+pick+" of="+chance+" scores="+scores);
        }
'@
$plan[$f]=Swap $plan[$f] '		local rolled = this.Math.rand(1, 100);' @'
        local rt=this.getroottable(), coop="CoopNetAiWindow" in rt ? rt.CoopNetAiWindow:null;
        if(coop!=null && _user.getID()==coop.Actor)
        {
            ++coop.Attempt;
            if(coop.Fix) coop.Seed(coop.Key+":break-net:"+coop.Attempt);
        }
        local rolled=this.Math.rand(1,100);
        if(coop!=null && _user.getID()==coop.Actor)
            this.logInfo("BB_COOP_NET_AI_BREAK_FREE role="+coop.Role+" epoch="+coop.Epoch+
                " roll="+rolled+" chance="+toHit+" freed="+(rolled<=toHit));
'@
$module=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\coop_scoped_ai_turn.nut')
Plain $module
$s=[IO.File]::ReadAllText($module.FullName).Replace([string][char]13,'')
$s=Swap $s 'CycleKey=null, EmptyCycles=0, BeforeRound=null' 'CycleKey=null, EmptyCycles=0, BeforeRound=null, NetWindow=null'
$s=Swap $s '            _seed("BB-COOP-AI:"+seed+":"+c.Battle+":"+c.Epoch+":"+c.EnemySlot);' @'
            local key="BB-COOP-AI:"+seed+":"+c.Battle+":"+c.Epoch+":"+c.EnemySlot;
            _seed(key);
            if(actor.getSkills().hasSkill("effects.net") && actor.getCurrentProperties().IsRooted)
            {
                local sk=actor.getSkills().getSkillByID("actives.break_free");
                if(sk==null) throw "scoped-ai-net-missing-native-skill";
                this.m.NetWindow={Actor=actor.getID(),Key=key,Epoch=c.Epoch,Role=c.Role,Seed=_seed,
                    Choice=0,Attempt=0,Fix=__FIX_NET_RNG__};
                this.logInfo("BB_COOP_NET_AI_BASELINE role="+c.Role+" epoch="+c.Epoch+
                    " chance="+sk.getChance()+" ap="+this.m.Before.ap+
                    " zoc="+actor.getTile().getZoneOfControlCountOtherThan(actor.getAlliedFactions()));
            }
'@
$s=Swap $s '            _runAI();' @'
            if(this.m.NetWindow!=null)
            {
                if("CoopNetAiWindow" in _root) throw "scoped-ai-net-reentry";
                _root.CoopNetAiWindow <- this.m.NetWindow;
                try { _runAI(); }
                catch(e) { delete _root.CoopNetAiWindow; throw e; }
                delete _root.CoopNetAiWindow;
            }
            else _runAI();
'@
$s=Swap $s '            this.m.After=a;' @'
            if(this.m.NetWindow!=null)
            {
                local sk=actor.getSkills().getSkillByID("actives.break_free");
                local v=this.m.NetWindow, rooted=actor.getCurrentProperties().IsRooted;
                local witness=""+(rooted?1:0)+","+(sk==null?0:sk.getChance())+","+v.Attempt+","+v.Choice;
                a.body+=";net="+witness;
                foreach(ch in witness) a.sum=(a.sum*31+ch)%65521;
                this.logInfo("BB_COOP_NET_AI_TERMINAL role="+c.Role+" epoch="+c.Epoch+" net="+witness);
            }
            this.m.After=a;
'@
$plan[$module.FullName]=$s.Replace('__FIX_NET_RNG__',$(if($ApplyFix){'true'}else{'false'}))
if($DryRun){
    'BB_COOP_NET_AI_NATIVE_DRY=PASS no_write'
    return
}
foreach($to in $plan.Keys){
    $parent=Split-Path -Parent $to
    if(!(Test-Path -LiteralPath $parent)){[void][IO.Directory]::CreateDirectory($parent)}
    [IO.File]::WriteAllText($to,$plan[$to])
}
"BB_COOP_NET_AI_NATIVE_STAGE=PASS fix=$([bool]$ApplyFix)"
