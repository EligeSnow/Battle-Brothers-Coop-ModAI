[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$DryRun)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
$stage=Join-Path $PSScriptRoot 'stage_bbcoop_weapon_perk_expansion_role_qa.ps1'
& $stage -Mod $r.FullName -Rotation -DryRun
function One($s,$a,$b){
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw "Missing exact Rotation bench seam: $a"}
    $s.Replace($a,$b)
}
function Node($relative){
    $f=Get-Item -LiteralPath (Join-Path $r.FullName $relative)
    for($n=$f;$n;$n=if($n -is [IO.FileInfo]){$n.Directory}else{$n.Parent}){
        if($n.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected Rotation bench path'}
    }
    $f
}
function Text($f){[IO.File]::ReadAllText($f.FullName).Replace([string][char]13,'')}
$world=Node 'scripts\states\world_state.nut'
$scene=Node 'scripts\scenarios\tactical\coop_campaign_battle_qa.nut'
$battle=Node 'scripts\states\tactical_state.nut'
$w=Text $world
$w=One $w '				local captureProbe = rm.captureLocal(roster);' @'
                if(_root.coopNativeLocalPartyId()=="party_A" && !("CoopRotationWorldGrant" in _root))
                {
                    local ar=roster.getAll()[0], skills=ar.getSkills();
                    if(!skills.hasSkill("perk.rotation"))
                        skills.add(this.new("scripts/skills/perks/perk_rotation"));
                    if(!skills.hasSkill("actives.rotation")) throw "BB_COOP_ROTATION_CAMPAIGN_GRANT_REFUSED";
                    _root.CoopRotationWorldGrant<-true;
                }
				local captureProbe = rm.captureLocal(roster);
'@
$s=Text $scene
$s=One $s '                this.Tactical.getTileSquare(x,y).removeObject();' @'
                if(side==1 && i==0){x=9;y=15;}
                this.Tactical.getTileSquare(x,y).removeObject();
'@
$t=Text $battle
$t=One $t '				state.Enemies <- enemies;' @'
				state.Enemies <- enemies;
                state.RotationBench <- {Host=null,Guest=null,Done=false};
                foreach(r in roster)
                {
                    if(r.Slot!=1) continue;
                    if(r.Company=="party_A") state.RotationBench.Host=r.Actor;
                    if(r.Company=="party_B") state.RotationBench.Guest=r.Actor;
                }
                local bench=state.RotationBench;
                if(bench.Host==null || bench.Guest==null || !bench.Host.getSkills().hasSkill("perk.rotation") ||
                    !bench.Host.getSkills().hasSkill("actives.rotation") ||
                    bench.Host.getTile().getDistanceTo(bench.Guest.getTile())!=1)
                    throw "BB_COOP_ROTATION_NATIVE_ADJACENT_ALLY_MISSING";
                this.logInfo("BB_COOP_ROTATION_CAMPAIGN_PERK role="+state.Role);
'@
$t=One $t '							foreach(skill in ["actives.thrust","actives.chop","actives.slash","actives.stab"])' @'
                            local bench=state.RotationBench;
                            if(!bench.Done && current.getID()==bench.Host.getID() && state.Role=="party_A")
                            {
                                local id="actives.rotation", slot=bench.Guest.getTile();
                                local ask=controls.query(current,current,1,slot,id);
                                if(controls.proposal("rotation",ask,this.Tactical,this.Const)==null)
                                {
                                    local why=ask==null ? "no-query" : controls.m.Rotation==null ? "no-rotation-scope" :
                                        controls.m.Rotation.m.Refusal;
                                    throw "BB_COOP_ROTATION_NATIVE_CONDITIONS_REFUSED:"+why;
                                }
                                this.setActionStateBySkill(current,current.getSkills().getSkillByID(id));
                                this.executeEntitySkill(current,slot);
                                if(controls.pending()==null) throw "BB_COOP_ROTATION_STOCK_INPUT_REFUSED";
                                this.logInfo("BB_COOP_ROTATION_STOCK_INPUT role="+state.Role+" ally=party_B:1");
                                sent=true;
                            }
							foreach(skill in sent || !bench.Done ? [] : ["actives.thrust","actives.chop","actives.slash","actives.stab"])
'@
$t=One $t '					if (outcome != null)' @'
                    if(outcome!=null && outcome.Kind=="rotation")
                    {
                        local bench=state.RotationBench;
                        if(bench.Done || outcome.Order.Query.Owner!="party_A" ||
                           outcome.Order.Query.Actor.getID()!=bench.Host.getID())
                            throw "BB_COOP_ROTATION_DOUBLE_OR_WRONG_AUTHOR";
                        bench.Done=true;
                        this.logInfo("BB_COOP_ROTATION_STOCK_RESULT role="+state.Role+" "+outcome.After.Proof);
                    }
					if (outcome != null)
'@
if($DryRun){'BB_COOP_ROTATION_BENCH_DRY=PASS no_write';return}
[IO.File]::WriteAllText($world.FullName,$w)
[IO.File]::WriteAllText($scene.FullName,$s)
[IO.File]::WriteAllText($battle.FullName,$t)
& $stage -Mod $r.FullName -Rotation
'BB_COOP_ROTATION_BENCH_STAGE=PASS test_only'