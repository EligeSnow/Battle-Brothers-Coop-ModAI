[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$DryRun)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if($r.Name -cne 'mod' -or $r.Parent.Name -cnotmatch '^\d{8}-\d{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Name -cne 'role-qa' -or $r.Parent.Parent.Parent.Name -cne 'coop-campaign-1.5.0.15-build' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$' -or
   $r.Parent.Parent.Parent.Parent.Parent.Parent.FullName -cne 'C:\Games'){
    throw 'Only generated tactical QA roles are supported'
}
function Plain($p){for($v=$p;$v;$v=if($v -is [IO.FileInfo]){$v.Directory}else{$v.Parent}){
    if($v.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected rally QA path'}
}}
Plain $r
$files=@{}
function Read($rel){$p=Get-Item -LiteralPath (Join-Path $r.FullName ('scripts\'+$rel));Plain $p;[IO.File]::ReadAllText($p.FullName).Replace([string][char]13,'')}
function One($s,$a,$b){
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw "Missing exact rally QA seam: $a"}
    $s.Replace($a,$b)
}
foreach($n in 'coop_scoped_perk_evidence.nut','coop_scoped_rally_order.nut'){
    $rel='scripts\'+$n
    if(Test-Path -LiteralPath (Join-Path $r.FullName $rel)){throw 'Rally adapters already staged'}
    $p=Get-Item -LiteralPath (Join-Path $PSScriptRoot ('src\scripts\'+$n));Plain $p
    $files[$rel]=[IO.File]::ReadAllText($p.FullName)
}
$n='coop_tactical_stock_perks.nut'
$s=Read $n
$files['scripts\'+$n]=One $s '    Allowed=[' ('    Allowed=['+[char]10+'        {Path="scripts/skills/perks/perk_rally_the_troops",Id="perk.rally_the_troops",Active="actives.rally_the_troops"},')
$n='states\world_state.nut'
$s=Read $n
$s=One $s '				local captureProbe = rm.captureLocal(roster);' @'
                if(_root.coopNativeLocalPartyId()=="party_A" && !("CoopRallyWorldGrant" in _root))
                {
                    local ar=roster.getAll()[0], skills=ar.getSkills();
                    if(skills.hasSkill("perk.rally_the_troops")) throw "BB_COOP_RALLY_DUPLICATE_QA_PERK";
                    skills.add(this.new("scripts/skills/perks/perk_rally_the_troops"));skills.update();
                    if(!skills.hasSkill("actives.rally_the_troops")) throw "BB_COOP_RALLY_NOT_GRANTED";
                    _root.CoopRallyWorldGrant<-true;
                }
				local captureProbe = rm.captureLocal(roster);
'@
$files['scripts\'+$n]=$s
$n='scenarios\tactical\coop_campaign_battle_qa.nut'
$s=Read $n
$s=One $s '                this.Tactical.getTileSquare(x,y).removeObject();' @'
                if(side==1 && i==0){x=10;y=14;}
                this.Tactical.getTileSquare(x,y).removeObject();
'@
$files['scripts\'+$n]=$s
$n='states\tactical_state.nut'
$s=Read $n
$s=One $s 'AllowDirectGear=!raid}' 'AllowDirectGear=!raid,AllowHostRally=!raid}'
$s=One $s '				state.Enemies <- enemies;' @'
				state.Enemies <- enemies;
                state.RallyBench <- {Done=false,Actor=null};
                local other=null;
                foreach(r in roster)
                {
                    if(r.Company=="party_A" && r.Slot==1) state.RallyBench.Actor=r.Actor;
                    if(r.Company=="party_B" && r.Slot==1) other=r.Actor;
                }
                local leader=state.RallyBench.Actor;
                if(leader==null || other==null || !leader.getSkills().hasSkill("actives.rally_the_troops") ||
                   leader.getTile().getDistanceTo(other.getTile())!=1)
                    throw "BB_COOP_RALLY_MISSING_ACTOR_OR_RECIPIENT";
                leader.getBaseProperties().Bravery=120;
                leader.getSkills().update();
                other.setMoraleState(this.Const.MoraleState.Wavering);
                if(other.getMoraleState()!=this.Const.MoraleState.Wavering)
                    throw "BB_COOP_RALLY_MORALE_PRESTATE";
'@
$s=One $s '							foreach(skill in ["actives.thrust","actives.chop","actives.slash","actives.stab"])' @'
                            local bench=state.RallyBench;
                            if(!bench.Done && current.getID()==bench.Actor.getID() && state.Role=="party_A")
                            {
                                local id="actives.rally_the_troops", req=controls.query(current,current,1,own,id);
                                if(controls.proposal("rally",req,this.Tactical,this.Const)==null)
                                    throw "BB_COOP_RALLY_READY_REFUSED";
                                this.setActionStateBySkill(current,current.getSkills().getSkillByID(id));

                                if(controls.pending()==null) throw "BB_COOP_RALLY_INPUT_REFUSED";
                                this.logInfo("BB_COOP_RALLY_STOCK_UI role="+state.Role+" skill="+id);
                                sent=true;
                            }
							foreach(skill in sent || !bench.Done ? [] : ["actives.thrust","actives.chop","actives.slash","actives.stab"])
'@
$s=One $s '					if (outcome != null)' @'
                    if(outcome!=null && outcome.Kind=="rally")
                    {
                        if(state.RallyBench.Done || outcome.Order.Query.Owner!="party_A" || outcome.After.Changed<1)
                            throw "BB_COOP_RALLY_WRONG_AUTHOR";
                        state.RallyBench.Done=true;
                        this.logInfo("BB_COOP_RALLY_STOCK_RESULT role="+state.Role+" "+outcome.After.Proof);
                    }
					if (outcome != null)
'@
$files['scripts\'+$n]=$s
$n='coop_scoped_player_controls.nut'
$s=Read $n
$s=One $s 'NextNonce=0, LastByOwner=null},' 'NextNonce=0, LastByOwner=null, Rally=null},'
$s=One $s '        this.m.LastByOwner={};' @'
        if("AllowHostRally" in _ctx && _ctx.AllowHostRally)
            this.m.Rally=this.new("scripts/coop_scoped_rally_order");
        this.m.LastByOwner={};
'@
$s=One $s '        if (_kind == "net" && this.m.Net != null)' @'
        if(_kind=="rally" && this.m.Rally!=null && _q.Owner=="party_A")
        {
            local p=this.m.Rally.plan(_q,_const,_tactical);
            return p==null?null:p.Wire;
        }
        if (_kind == "net" && this.m.Net != null)
'@
$s=One $s '_wire.len() > 360 ||' '_wire.len()>(_wire.find("SF1;")==0 && this.m.Rally!=null?900:360) ||'
$s=One $s '        else if (f.len() == 11 && f[0] == "SN1")' @'
        else if(f.len()==9 && f[0]=="SF1")
        {
            kind="rally";nonceAt=3;targetAt=5;skill="actives.rally_the_troops";
        }
        else if (f.len() == 11 && f[0] == "SN1")
'@
$s=One $s '        if (order.Kind == "net")' @'
        if(order.Kind=="rally")
        {
            order.RallyResult<-this.m.Rally.apply(q,_const,_tactical,_wire,_fixtureSeed);
            ok=order.RallyResult!=null;
        }
        if (order.Kind == "net")
'@
$s=One $s '        if (order.Kind == "net" && _time.getRealTimeF()-busy.At>=0.35)' @'
        if(order.Kind=="rally") after=order.RallyResult;
        if (order.Kind == "net" && _time.getRealTimeF()-busy.At>=0.35)
'@
$files['scripts\'+$n]=$s
$n='coop_scoped_battle_driver.nut'
$s=Read $n
$files['scripts\'+$n]=One $s '            if (skill=="actives.bandage_ally") kind="bandage";' @'
            if(skill=="actives.rally_the_troops") kind="rally";
            if (skill=="actives.bandage_ally") kind="bandage";
'@
$n='coop_scoped_action_channel.nut'
$s=Read $n
$files['scripts\'+$n]=One $s '        if (kind == "net") return p.AP+","+p.Fat+","+p.Proof;' @'
        if(kind=="rally") return p.Proof;
        if (kind == "net") return p.AP+","+p.Fat+","+p.Proof;
'@
if($DryRun){'BB_COOP_RALLY_BENCH_DRY=PASS no_write';return}
foreach($entry in $files.GetEnumerator()){[IO.File]::WriteAllText((Join-Path $r.FullName $entry.Key),$entry.Value,[Text.UTF8Encoding]::new($false))}
'BB_COOP_RALLY_BENCH_STAGE=PASS test_only'