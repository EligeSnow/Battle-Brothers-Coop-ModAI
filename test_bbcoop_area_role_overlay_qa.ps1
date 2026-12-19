[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[Parameter(Mandatory)]
      [ValidateSet('Split','Swing','RoundSwing','RoundFriendly')][string]$Case,[switch]$DryRun)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
$stage=Join-Path $PSScriptRoot 'stage_bbcoop_sync_area_role_qa.ps1'
$friendly=$Case -ceq 'RoundFriendly'
if($friendly){$Case='RoundSwing'}
& $stage -Mod $r.FullName -Case $Case -DryRun
function One($s,$a,$b){
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw "Missing exact area bench seam: $a"}
    $s.Replace($a,$b)
}
function Node($relative){
    $f=Get-Item -LiteralPath (Join-Path $r.FullName $relative)
    for($n=$f;$n;$n=if($n -is [IO.FileInfo]){$n.Directory}else{$n.Parent}){if($n.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected area bench'}}
    $f
}
function Text($f){[IO.File]::ReadAllText($f.FullName).Replace([string][char]13,'')}
$spec=@{Split=@('actives.split','greatsword','0');Swing=@('actives.swing','greatsword','0');
        RoundSwing=@('actives.round_swing','greataxe','1')}[$Case]
$world=Node 'scripts\states\world_state.nut'
$scene=Node 'scripts\scenarios\tactical\coop_campaign_battle_qa.nut'
$battle=Node 'scripts\states\tactical_state.nut'
$w=Text $world
$w=One $w '				local captureProbe = rm.captureLocal(roster);' @'
                if(_root.coopNativeLocalPartyId()=="party_A" && !("CoopAreaWorldGrant" in _root))
                {
                    local ar=roster.getAll()[0], inv=ar.getItems(), main=inv.getItemAtSlot(this.Const.ItemSlot.Mainhand),
                        off=inv.getItemAtSlot(this.Const.ItemSlot.Offhand);
                    if((off!=null && !inv.unequip(off)) || (main!=null && !inv.unequip(main)) ||
                        !inv.equip(this.new("scripts/items/weapons/__STOCK_ITEM__")) ||
                        !ar.getSkills().hasSkill("__STOCK_SKILL__"))
                            throw "BB_COOP_AREA_CAMPAIGN_GEAR_REFUSED";
                    _root.CoopAreaWorldGrant<-true;
                }
				local captureProbe = rm.captureLocal(roster);
'@
$s=Text $scene
if($friendly){
    $s=One $s '                this.Tactical.getTileSquare(x,y).removeObject();' @'
                if(side==1 && i==0){x=10;y=14;}
                this.Tactical.getTileSquare(x,y).removeObject();
'@
}
$s=One $s '        this.Tactical.getTileSquare(12,15).removeObject();' @'
        local origin=this.m.Rows[0].Actor.getTile(), footprint=this.new("scripts/qa/coop_aoe_witness_qa");
        if(__FRIENDLY__==1)
        {
            local ally=null;
            foreach(row in this.m.Rows)
                if(row.Company=="party_B" && row.Slot==1) ally=row.Actor;
            if(ally==null || origin.getDistanceTo(ally.getTile())!=1)
                throw "BB_COOP_AREA_ALLY_NOT_ADJACENT";
        }
        local two=null;
        for(local dir=0;dir<6;++dir)
        {
            if(!origin.hasNextTile(dir)) continue;
            local aim=origin.getNextTile(dir);
            if(aim==null || aim.IsOccupiedByActor || this.Math.abs(aim.Level-origin.Level)>1) continue;
            local candidate=footprint.synchronousFootprint("__STOCK_SKILL__",origin,aim);
            if(candidate==null) continue;
            local free=[];
            foreach(c in candidate)
                if(!c.IsOccupiedByActor && this.Math.abs(c.Level-origin.Level)<=1) free.push(c);
            if(free.len()>=2 && (__IS_RING__==1 || free[0].ID==aim.ID))
            {
                two=[free[0],free[1]];
                break;
            }
        }
        if(two==null) throw "BB_COOP_AREA_TWO_NATIVE_TILES_NOT_FOUND";
        two[0].removeObject();
        local primary=two[0].SquareCoords;
'@
$s=One $s '"scripts/entity/tactical/enemies/coop_scoped_departure_thug",12,15-12/2);' '"scripts/entity/tactical/enemies/coop_scoped_departure_thug",primary.X,primary.Y-primary.X/2);'
$s=One $s '            local x=12+idx, y=17;' @'
            local extra=two[1].SquareCoords;
            local x=idx==0?extra.X:12+idx, y=idx==0?extra.Y:17;
'@
$t=Text $battle
$t=One $t '				state.Enemies <- enemies;' @'
				state.Enemies <- enemies;
                state.AreaBench <- null;
                foreach(r in roster)
                {
                    if(r.Company!="party_A" || r.Slot!=1) continue;
                    local ar=r.Actor, main=ar.getItems().getItemAtSlot(this.Const.ItemSlot.Mainhand);
                    if(state.AreaBench!=null || main==null || main.getID()!="weapon.__STOCK_ITEM__" ||
                       !ar.getSkills().hasSkill("__STOCK_SKILL__"))
                        throw "BB_COOP_AREA_CAMPAIGN_GEAR_NOT_RECONSTRUCTED";
                    ar.getBaseProperties().MeleeSkill=115;
                    ar.getSkills().update();
                    state.AreaBench={Actor=ar,Done=false};
                    this.logInfo("BB_COOP_AREA_CAMPAIGN_GEAR role="+state.Role);
                }
                if(state.AreaBench==null) throw "BB_COOP_AREA_NO_HOST_FIGHTER";
'@
$t=One $t '							foreach(skill in ["actives.thrust","actives.chop","actives.slash","actives.stab"])' @'
                            local bench=state.AreaBench;
                            if(!bench.Done && current.getID()==bench.Actor.getID() && state.Role=="party_A")
                            {
                                local id="__STOCK_SKILL__", cell=tile;
                                local request=controls.query(current,current,1,cell,id);
                                if(controls.proposal("area",request,this.Tactical,this.Const)==null)
                                    throw "BB_COOP_AREA_NATIVE_READY_REFUSED:"+(controls.m.Area==null?"not-enabled":controls.m.Area.m.Reason);
                                local activeSkill=current.getSkills().getSkillByID(id);
                                this.setActionStateBySkill(current,activeSkill);
                                if(activeSkill.isTargeted()) this.executeEntitySkill(current,cell);
                                if(controls.pending()==null) throw "BB_COOP_AREA_STOCK_INPUT_REFUSED";
                                this.logInfo("BB_COOP_AREA_STOCK_INPUT role="+state.Role+" skill="+id);
                                sent=true;
                            }
							foreach(skill in sent || !bench.Done ? [] : ["actives.thrust","actives.chop","actives.slash","actives.stab"])
'@
$t=One $t '					if (outcome != null)' @'
                    if(outcome!=null && outcome.Kind=="area")
                    {
                        local bench=state.AreaBench, proof=outcome.After;
                        if(bench.Done || outcome.Order.Query.Owner!="party_A" ||
                            outcome.Order.Query.Skill!="__STOCK_SKILL__") throw "BB_COOP_AREA_WRONG_AUTHOR";
                        bench.Done=true;
                        this.logInfo("BB_COOP_AREA_STOCK_RESULT role="+state.Role+" "+proof.Proof);
                    }
					if (outcome != null)
'@
foreach($name in 'w','s','t'){
    $data=Get-Variable -Name $name -ValueOnly
    Set-Variable -Name $name -Value $data.Replace('__STOCK_SKILL__',$spec[0]).Replace('__STOCK_ITEM__',$spec[1]).Replace('__IS_RING__',$spec[2]).Replace('__FRIENDLY__',$(if($friendly){'1'}else{'0'}))
}
if($DryRun){'BB_COOP_AREA_BENCH_DRY=PASS no_write';return}
[IO.File]::WriteAllText($world.FullName,$w)
[IO.File]::WriteAllText($scene.FullName,$s)
[IO.File]::WriteAllText($battle.FullName,$t)
& $stage -Mod $r.FullName -Case $Case
'BB_COOP_AREA_BENCH_STAGE=PASS test_only'