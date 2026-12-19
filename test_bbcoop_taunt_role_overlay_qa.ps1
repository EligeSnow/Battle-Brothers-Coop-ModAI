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
    if($v.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected taunt QA path'}
}}
Plain $r
$files=@{}
function Read($rel){$p=Get-Item -LiteralPath (Join-Path $r.FullName ('scripts\'+$rel));Plain $p;[IO.File]::ReadAllText($p.FullName).Replace([string][char]13,'')}
function One($s,$a,$b){
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw "Missing exact taunt QA seam: $a"}
    $s.Replace($a,$b)
}
foreach($n in 'coop_scoped_perk_evidence.nut','coop_scoped_taunt_order.nut'){
    $rel='scripts\'+$n
    if(Test-Path -LiteralPath (Join-Path $r.FullName $rel)){throw 'Taunt adapters already staged'}
    $p=Get-Item -LiteralPath (Join-Path $PSScriptRoot ('src\scripts\'+$n));Plain $p
    $files[$rel]=[IO.File]::ReadAllText($p.FullName)
}
$n='coop_tactical_stock_perks.nut'
$s=Read $n
$files['scripts\'+$n]=One $s '    Allowed=[' ('    Allowed=['+[char]10+'        {Path="scripts/skills/perks/perk_taunt",Id="perk.taunt",Active="actives.taunt"},')
$n='states\world_state.nut'
$s=Read $n
$s=One $s '				local captureProbe = rm.captureLocal(roster);' @'
                if(_root.coopNativeLocalPartyId()=="party_A" && !("CoopTauntWorldGrant" in _root))
                {
                    local ar=roster.getAll()[0], skills=ar.getSkills();
                    if(skills.hasSkill("perk.taunt")) throw "BB_COOP_TAUNT_DUPLICATE_QA_PERK";
                    skills.add(this.new("scripts/skills/perks/perk_taunt"));skills.update();
                    if(!skills.hasSkill("actives.taunt")) throw "BB_COOP_TAUNT_NOT_GRANTED";
                    _root.CoopTauntWorldGrant<-true;
                }
				local captureProbe = rm.captureLocal(roster);
'@
$files['scripts\'+$n]=$s
$n='scenarios\tactical\coop_campaign_battle_qa.nut'
$s=Read $n
$s=One $s '        this.Tactical.getTileSquare(12,15).removeObject();' @'
        local actorTile=this.m.Rows[0].Actor.getTile(), targetTile=null;
        for(local i=0;i<6;++i)
        {
            if(!actorTile.hasNextTile(i)) continue;
            local v=actorTile.getNextTile(i);
            if(!v.IsOccupiedByActor && this.Math.abs(v.Level-actorTile.Level)<=1){targetTile=v;break;}
        }
        if(targetTile==null) throw "BB_COOP_TAUNT_NO_QA_CELL";
        targetTile.removeObject();
        local xy=targetTile.SquareCoords;
'@
$s=One $s '"scripts/entity/tactical/enemies/coop_scoped_departure_thug",12,15-12/2);' '"scripts/entity/tactical/enemies/coop_scoped_departure_thug",xy.X,xy.Y-xy.X/2);'
$files['scripts\'+$n]=$s
$n='states\tactical_state.nut'
$s=Read $n
$s=One $s 'AllowDirectGear=!raid}' 'AllowDirectGear=!raid,AllowHostTaunt=!raid}'
$s=One $s '				state.Enemies <- enemies;' @'
				state.Enemies <- enemies;
                state.TauntBench <- {Done=false,Actor=null};
                foreach(r in roster)
                    if(r.Company=="party_A" && r.Slot==1) state.TauntBench.Actor=r.Actor;
                if(state.TauntBench.Actor==null || !state.TauntBench.Actor.getSkills().hasSkill("actives.taunt"))
                    throw "BB_COOP_TAUNT_REPLICA_NO_PERK";
'@
$s=One $s '							foreach(skill in ["actives.thrust","actives.chop","actives.slash","actives.stab"])' @'
                            local bench=state.TauntBench;
                            if(!bench.Done && current.getID()==bench.Actor.getID() && state.Role=="party_A")
                            {
                                local id="actives.taunt", req=controls.query(current,current,1,tile,id);
                                if(controls.proposal("taunt",req,this.Tactical,this.Const)==null)
                                    throw "BB_COOP_TAUNT_READY_REFUSED";
                                this.setActionStateBySkill(current,current.getSkills().getSkillByID(id));
                                this.executeEntitySkill(current,tile);
                                if(controls.pending()==null) throw "BB_COOP_TAUNT_INPUT_REFUSED";
                                this.logInfo("BB_COOP_TAUNT_STOCK_UI role="+state.Role+" skill="+id);
                                sent=true;
                            }
							foreach(skill in sent || !bench.Done ? [] : ["actives.thrust","actives.chop","actives.slash","actives.stab"])
'@
$s=One $s '					if (outcome != null)' @'
                    if(outcome!=null && outcome.Kind=="taunt")
                    {
                        if(state.TauntBench.Done || outcome.Order.Query.Owner!="party_A")
                            throw "BB_COOP_TAUNT_WRONG_AUTHOR";
                        state.TauntBench.Done=true;
                        this.logInfo("BB_COOP_TAUNT_STOCK_RESULT role="+state.Role+" "+outcome.After.Proof);
                    }
					if (outcome != null)
'@
$files['scripts\'+$n]=$s
$n='coop_scoped_player_controls.nut'
$s=Read $n
$s=One $s 'NextNonce=0, LastByOwner=null},' 'NextNonce=0, LastByOwner=null, Taunt=null},'
$s=One $s '        this.m.LastByOwner={};' @'
        if("AllowHostTaunt" in _ctx && _ctx.AllowHostTaunt)
            this.m.Taunt=this.new("scripts/coop_scoped_taunt_order");
        this.m.LastByOwner={};
'@
$s=One $s '        if (_kind == "net" && this.m.Net != null)' @'
        if(_kind=="taunt" && this.m.Taunt!=null && _q.Owner=="party_A")
        {
            local p=this.m.Taunt.plan(_q,_const);
            return p==null?null:p.Wire;
        }
        if (_kind == "net" && this.m.Net != null)
'@
$s=One $s '        else if (f.len() == 11 && f[0] == "SN1")' @'
        else if(f.len()==10 && f[0]=="SJ1")
        {
            kind="taunt";nonceAt=3;targetAt=5;skill="actives.taunt";
        }
        else if (f.len() == 11 && f[0] == "SN1")
'@
$s=One $s '        if (order.Kind == "net")' @'
        if(order.Kind=="taunt")
        {
            order.TauntResult<-this.m.Taunt.apply(q,_const,_wire,_fixtureSeed);
            ok=order.TauntResult!=null;
        }
        if (order.Kind == "net")
'@
$s=One $s '        if (order.Kind == "net" && _time.getRealTimeF()-busy.At>=0.35)' @'
        if(order.Kind=="taunt") after=order.TauntResult;
        if (order.Kind == "net" && _time.getRealTimeF()-busy.At>=0.35)
'@
$files['scripts\'+$n]=$s
$n='coop_scoped_battle_driver.nut'
$s=Read $n
$files['scripts\'+$n]=One $s '            if (skill=="actives.bandage_ally") kind="bandage";' @'
            if(skill=="actives.taunt") kind="taunt";
            if (skill=="actives.bandage_ally") kind="bandage";
'@
$n='coop_scoped_action_channel.nut'
$s=Read $n
$files['scripts\'+$n]=One $s '        if (kind == "net") return p.AP+","+p.Fat+","+p.Proof;' @'
        if(kind=="taunt") return p.Proof;
        if (kind == "net") return p.AP+","+p.Fat+","+p.Proof;
'@
if($DryRun){'BB_COOP_TAUNT_BENCH_DRY=PASS no_write';return}
foreach($entry in $files.GetEnumerator()){[IO.File]::WriteAllText((Join-Path $r.FullName $entry.Key),$entry.Value,[Text.UTF8Encoding]::new($false))}
'BB_COOP_TAUNT_BENCH_STAGE=PASS test_only'