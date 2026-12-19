[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$AimedOnly,[switch]$FromWorldGear,[switch]$DryRun)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only an isolated generated BB role may receive this bow bench.'
}
function Plain($p){
    for($i=$p;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
        if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected bow bench path'}
    }
}
function One($s,$a,$b){
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw "Missing exact bow bench seam: $a"}
    $s.Replace($a,$b)
}
$f=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\tactical_state.nut')
$scene=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\scenarios\tactical\coop_campaign_battle_qa.nut')
Plain $f; Plain $scene
if($FromWorldGear){
    $voucher=Get-Item -LiteralPath (Join-Path $r.Parent.Parent.Parent.Parent.Parent.FullName 'local\coop-campaign-1.5.0.15\scoped-v9-stock-ability-preview.marker')
    Plain $voucher
    if([IO.File]::ReadAllText($voucher.FullName).Trim() -cne 'BB-COOP-STOCK-ABILITY-QA-1'){throw 'Exact isolated ability Setup required'}
    $w=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\world_state.nut')
    Plain $w
    $sourceWorld=[IO.File]::ReadAllText($w.FullName).Replace([string][char]13,'')
}
$all=@('coop_scoped_player_controls.nut','coop_scoped_melee_order.nut','coop_scoped_battle_driver.nut',
       'coop_scoped_action_channel.nut','coop_ability_origin.nut')
$copies=@{}
foreach($name in $all){
    if($FromWorldGear){continue}
    $src=Get-Item -LiteralPath (Join-Path $PSScriptRoot ('src\scripts\'+$name));Plain $src
    $dst=Join-Path $r.FullName ('scripts\'+$name)
    if(Test-Path -LiteralPath $dst){Plain (Get-Item -LiteralPath $dst)}
    $copies[$dst]=[IO.File]::ReadAllBytes($src.FullName)
}
$t=[IO.File]::ReadAllText($f.FullName).Replace([string][char]13,'')
$sceneSource=[IO.File]::ReadAllText($scene.FullName).Replace([string][char]13,'')
$sceneSource=One $sceneSource '(i == 0 ? 9 : 11)' '(i == 0 ? 8 : (i == 1 ? 16 : 11))'
$sceneSource=One $sceneSource ' : 14+i;' ' : (i == 0 ? 13 : i == 1 ? 13 : 14+i);'
if(!$FromWorldGear){$t=One $t 'AllowRetreat=!raid,AllowBoundedCrossbow=true,AllowKitActions=true,RecoverRaidAI=raid}' 'AllowRetreat=!raid,AllowBoundedCrossbow=true,AllowKitActions=true,RecoverRaidAI=raid,AllowHostBow=!raid}'}
$a='				state.Enemies <- enemies;'
$b=@'
				state.Enemies <- enemies;
                state.BowBench <- {};
                local equipBow=function(a) {
                    local inv=a.getItems(), main=inv.getItemAtSlot(this.Const.ItemSlot.Mainhand),
                        secondary=inv.getItemAtSlot(this.Const.ItemSlot.Offhand),
                        ammo=inv.getItemAtSlot(this.Const.ItemSlot.Ammo),
                        bow=this.new("scripts/items/weapons/hunting_bow"),
                        arrows=this.new("scripts/items/ammo/quiver_of_arrows");
                    if(bow==null || arrows==null ||
                        (main!=null && !inv.unequip(main)) || (secondary!=null && !inv.unequip(secondary)) ||
                        (ammo!=null && !inv.unequip(ammo))) return false;
                    arrows.setAmmo(1);
                    return inv.equip(bow) && inv.equip(arrows);
                }.bindenv(this);
                foreach(r in roster)
                {
                    if(r.Company!="party_A" || (r.Slot!=1 && r.Slot!=2)) continue;
                    local actor=r.Actor, id=r.Slot==1?"actives.quick_shot":"actives.aimed_shot";
                    if(!equipBow(actor) || !actor.getSkills().hasSkill(id)) throw "BB_COOP_BOW_BENCH_NO_STOCK_GEAR";
                    if(state.Role=="party_A")
                    {
                        local w=this.World.getPlayerRoster().getAll()[r.Slot-1];
                        if(w.getID()!=r.WorldActorId || w==actor || !equipBow(w))
                            throw "BB_COOP_BOW_BENCH_NO_MATCHING_WORLD_BOW";
                    }
                    state.BowBench[actor.getID()] <- {Skill=id,Done=false};
                }
                if(state.BowBench.len()!=2) throw "BB_COOP_BOW_BENCH_NO_ACTORS";
'@
$t=One $t $a $b
$a='							foreach(skill in ["actives.thrust","actives.chop","actives.slash","actives.stab"])'
$b=@'
                            local shotId=current.getID();
                            if(shotId in state.BowBench && !state.BowBench[shotId].Done)
                            {
                                local id=state.BowBench[shotId].Skill;
                                foreach(targetRow in state.Enemies)
                                {
                                    local foe=targetRow.Actor;
                                    if(!foe.isAlive() || !foe.isPlacedOnMap()) continue;
                                    local hit=foe.getTile(), req=controls.query(current,current,1,hit,id);
                                    if(controls.proposal("melee",req,this.Tactical,this.Const)==null) continue;
                                    this.setActionStateBySkill(current,current.getSkills().getSkillByID(id));
                                    this.executeEntitySkill(current,hit);
                                    if(controls.pending()==null)
                                    {
                                        this.logWarning("BB_COOP_BOW_BENCH_INPUT_REFUSED:"+id);
                                        state.BowBench[shotId].Done=true;
                                        break;
                                    }
                                    sent=true; break;
                                }
                                if(!sent)
                                {
                                    this.logWarning("BB_COOP_BOW_BENCH_NO_CLEAR_LANE:"+id);
                                    state.BowBench[shotId].Done=true;
                                }
                            }
                            local both=true;
                            foreach(row in state.BowBench) if(!row.Done) both=false;
							foreach(skill in sent || !both || shotId in state.BowBench ? [] : ["actives.thrust","actives.chop","actives.slash","actives.stab"])
'@
$t=One $t $a $b
$a=@'
							if (!sent)
							{
								local distance=own.getDistanceTo(tile), candidate=null;
'@
$t=One $t $a ($a.Replace('if (!sent)','if (!sent && !(shotId in state.BowBench))'))
$a='					if (outcome != null)'
$b=@'
                    if(outcome!=null && outcome.Kind=="melee" && "Arrows" in outcome.After)
                    {
                        local shot=outcome.Order.Query.Actor, row=state.BowBench[shot.getID()], p=outcome.After;
                        if(row.Done || row.Skill!=outcome.Order.Query.Skill || outcome.Order.Query.Owner!="party_A" ||
                            p.Arrows!=0) throw "BB_COOP_BOW_BENCH_RESULT_MISMATCH";
                        row.Done=true;
                        this.logInfo("BB_COOP_BOW_BENCH_PASS role="+state.Role+" action="+row.Skill+" arrows="+p.Arrows+
                            " ap="+p.AP+" fat="+p.Fat+" hp="+outcome.Order.Before.HP+":"+p.HP+" armor="+p.Head+","+p.Body);
                    }
					if (outcome != null)
'@
$t=One $t $a $b
if(!$FromWorldGear){$t=One $t 'skill == "actives.shoot_bolt" || skill == "actives.bash"' 'skill == "actives.shoot_bolt" || skill == "actives.aimed_shot" || skill == "actives.quick_shot" || skill == "actives.bash"'}
if($AimedOnly){
    $t=One $t 'r.Company!="party_A" || (r.Slot!=1 && r.Slot!=2)' 'r.Company!="party_A" || r.Slot!=1'
    $t=One $t 'id=r.Slot==1?"actives.quick_shot":"actives.aimed_shot"' 'id="actives.aimed_shot"'
    $t=One $t 'state.BowBench.len()!=2' 'state.BowBench.len()!=1'
}
if($FromWorldGear){
    if(!$AimedOnly){throw 'Use the one-actor stock bow fixture to isolate the exact equipped ammunition'}
    $t=One $t 'if(!equipBow(actor) || !actor.getSkills().hasSkill(id)) throw "BB_COOP_BOW_BENCH_NO_STOCK_GEAR";' @'
                    local items=actor.getItems(), bow=items.getItemAtSlot(this.Const.ItemSlot.Mainhand),
                        arrow=items.getItemAtSlot(this.Const.ItemSlot.Ammo);
                    if(bow==null || bow.getID()!="weapon.hunting_bow" ||
                        arrow==null || arrow.getID()!="ammo.arrows" || arrow.getAmmo()!=1 ||
                        !actor.getSkills().hasSkill(id))
                        throw "BB_COOP_BOW_BENCH_IMPORTED_LOADOUT_REFUSED";
'@
    $t=One $t 'if(w.getID()!=r.WorldActorId || w==actor || !equipBow(w))' @'
                        local qaArrow=w.getItems().getItemAtSlot(this.Const.ItemSlot.Ammo);
                        if(w.getID()!=r.WorldActorId || w==actor || qaArrow==null ||
                            qaArrow==arrow || qaArrow.getAmmo()!=1)
'@
    $t=One $t 'state.BowBench[actor.getID()] <- {Skill=id,Done=false};' @'
                    state.BowBench[actor.getID()] <- {Skill=id,Done=false};
                    this.logInfo("BB_COOP_BOW_BENCH_RESTORED_FROM_WORLD role="+state.Role+" arrows=1");
'@
    $sourceWorld=One $sourceWorld '				local captureProbe = rm.captureLocal(roster);' @'
                if(_root.coopNativeLocalPartyId()=="party_A" && !("CoopBowWorldGrant" in _root))
                {
                    local ar=roster.getAll()[0], inv=ar.getItems(),
                        a=inv.getItemAtSlot(this.Const.ItemSlot.Mainhand),
                        b=inv.getItemAtSlot(this.Const.ItemSlot.Offhand),
                        c=inv.getItemAtSlot(this.Const.ItemSlot.Ammo),
                        bow=this.new("scripts/items/weapons/hunting_bow"),
                        arrows=this.new("scripts/items/ammo/quiver_of_arrows");
                    arrows.setAmmo(1);
                    if((b!=null && !inv.unequip(b)) || (a!=null && !inv.unequip(a)) ||
                        (c!=null && !inv.unequip(c)) || !inv.equip(bow) || !inv.equip(arrows))
                        throw "BB_COOP_BOW_BENCH_WORLD_KIT_REFUSED";
                    _root.CoopBowWorldGrant <- ar.getID();
                }
				local captureProbe = rm.captureLocal(roster);
'@
    $sourceWorld=One $sourceWorld '			this.saveCampaign(stash,stash);' @'
            local rt=this.getroottable();
            if("CoopBowWorldGrant" in rt)
            {
                local ar=null;
                foreach(x in this.World.getPlayerRoster().getAll())
                    if(x.getID()==rt.CoopBowWorldGrant) ar=x;
                local quiver=ar==null?null:ar.getItems().getItemAtSlot(this.Const.ItemSlot.Ammo);
                if(quiver!=null && quiver.getID()=="ammo.arrows" && quiver.getAmmo()==0)
                    this.logInfo("BB_COOP_BOW_BENCH_CAMPAIGN_AMMO_DEBIT role=party_A arrows=0");
                else this.logWarning("BB_COOP_BOW_BENCH_CAMPAIGN_AMMO_DEBIT_REFUSED");
                delete rt.CoopBowWorldGrant;
            }
			this.saveCampaign(stash,stash);
'@
}
if($DryRun){'BB_COOP_BOW_BENCH_OVERLAY_DRY=PASS no_write';return}
if($FromWorldGear){[IO.File]::WriteAllText($w.FullName,$sourceWorld)}
foreach($dst in $copies.Keys){[IO.File]::WriteAllBytes($dst,$copies[$dst])}
[IO.File]::WriteAllText($f.FullName,$t)
[IO.File]::WriteAllText($scene.FullName,$sceneSource)
'BB_COOP_BOW_BENCH_OVERLAY_STAGE=PASS test_only'
