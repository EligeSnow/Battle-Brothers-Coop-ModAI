[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$FromWorldGear,[switch]$DryRun)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Name -cne 'role-qa' -or $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'This greataxe bench only runs in an isolated disposable role.'
}
function Get-PlainFile($path){
    $file=Get-Item -LiteralPath $path
    for($i=$file;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
        if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected greataxe test path'}
    }
    $file
}
function One($s,$a,$b){
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw "Missing exact greataxe bench seam: $a"}
    $s.Replace($a,$b)
}
$f=Get-PlainFile (Join-Path $r.FullName 'scripts\states\tactical_state.nut')
$sc=Get-PlainFile (Join-Path $r.FullName 'scripts\scenarios\tactical\coop_campaign_battle_qa.nut')
if($FromWorldGear){
    $voucher=Get-PlainFile (Join-Path $r.Parent.Parent.Parent.Parent.Parent.FullName 'local\coop-campaign-1.5.0.15\scoped-v9-stock-ability-preview.marker')
    if([IO.File]::ReadAllText($voucher.FullName).Trim() -cne 'BB-COOP-STOCK-ABILITY-QA-1'){throw 'Exact isolated ability Setup required'}
    $w=Get-PlainFile (Join-Path $r.FullName 'scripts\states\world_state.nut')
    $sourceWorld=[IO.File]::ReadAllText($w.FullName).Replace([string][char]13,'')
}
$files=@{}
foreach($name in @('coop_scoped_player_controls.nut','coop_scoped_melee_order.nut','coop_scoped_battle_driver.nut',
                  'coop_scoped_action_channel.nut','coop_ability_origin.nut')){
    if($FromWorldGear){continue}
    $dst=Join-Path $r.FullName ('scripts\'+$name)
    if(Test-Path -LiteralPath $dst){$null=Get-PlainFile $dst}
    $src=Get-PlainFile (Join-Path $PSScriptRoot ('src\scripts\'+$name))
    $files[$dst]=[IO.File]::ReadAllBytes($src.FullName)
}
$t=[IO.File]::ReadAllText($f.FullName).Replace([string][char]13,'')
$scene=[IO.File]::ReadAllText($sc.FullName).Replace([string][char]13,'')
$scene=One $scene '(i == 0 ? 9 : 11)' '11'
$scene=One $scene ' : 14+i;' ' : (i == 0 ? 9 : 14+i);'
# Place only the test's original armored opponent on a valid neighboring tile.
$scene=One $scene 'this.Tactical.getTileSquare(12,15).removeObject();' '        local benchStart=this.m.Rows[0].Actor.getTile(), benchTarget=null;
        for(local dir=0;dir<6;++dir)
        {
            if(!benchStart.hasNextTile(dir)) continue;
            local candidate=benchStart.getNextTile(dir);
            if(candidate==null || candidate.IsOccupiedByActor ||
                this.Math.abs(candidate.Level-benchStart.Level)>1) continue;
            benchTarget=candidate;break;
        }
        if(benchTarget==null) throw "BB_COOP_SPLIT_MAN_BENCH_NO_ADJACENT_CELL";
        benchTarget.removeObject();'
$scene=One $scene 'local enemy = this.Tactical.spawnEntity("scripts/entity/tactical/enemies/coop_scoped_departure_thug",12,15-12/2);' '        local benchCoords=benchTarget.SquareCoords;
        local enemy=this.Tactical.spawnEntity("scripts/entity/tactical/enemies/coop_scoped_departure_thug",
            benchCoords.X,benchCoords.Y-benchCoords.X/2);
        if(enemy!=null && benchStart.getDistanceTo(enemy.getTile())!=1)
            throw "BB_COOP_SPLIT_MAN_BENCH_BAD_ADJACENCY";'
if(!$FromWorldGear){$t=One $t 'AllowRetreat=!raid,AllowBoundedCrossbow=true,AllowKitActions=true,RecoverRaidAI=raid}' 'AllowRetreat=!raid,AllowBoundedCrossbow=true,AllowKitActions=true,RecoverRaidAI=raid,AllowSplitMan=!raid}'}
$a='				state.Enemies <- enemies;'
$t=One $t $a ($a+"`n"+'                foreach(r in roster)
                {
                    if(r.Company!="party_A" || r.Slot!=1) continue;
                    local actor=r.Actor;
                    local equip=function(a){
                        local inv=a.getItems(), main=inv.getItemAtSlot(this.Const.ItemSlot.Mainhand),
                            off=inv.getItemAtSlot(this.Const.ItemSlot.Offhand);
                        return (off==null || inv.unequip(off)) && (main==null || inv.unequip(main)) &&
                            inv.equip(this.new("scripts/items/weapons/greataxe")) &&
                            a.getSkills().hasSkill("actives.split_man");
                    }.bindenv(this);
                    if(!equip(actor)) throw "BB_COOP_SPLIT_MAN_BENCH_NO_GREATAXE";
                    if(state.Role=="party_A")
                    {
                        local worldActor=this.World.getPlayerRoster().getAll()[0];
                        if(worldActor==actor || worldActor.getID()!=r.WorldActorId || !equip(worldActor))
                            throw "BB_COOP_SPLIT_MAN_BENCH_NO_MATCHING_WORLD_WEAPON";
                    }
                    state.SplitManBench <- {Actor=actor,Done=false,Warned=false};
                }
                if(!("SplitManBench" in state) || enemies.len()==0) throw "BB_COOP_SPLIT_MAN_BENCH_NO_TARGET";
                local foe=enemies[0].Actor, inv=foe.getItems();
                // A stock lethal first hit correctly skips the bonus hit.
                // Give only the QA target enough HP for a separate dual-hit case.
                foe.getBaseProperties().Hitpoints=120;
                foe.getSkills().update();
                foe.setHitpoints(120);
                if(!inv.equip(this.new("scripts/items/armor/mail_hauberk")) ||
                    !inv.equip(this.new("scripts/items/helmets/closed_flat_top_helmet")))
                    throw "BB_COOP_SPLIT_MAN_BENCH_NO_ARMOR";')
$a='							foreach(skill in ["actives.thrust","actives.chop","actives.slash","actives.stab"])'
$t=One $t $a '                            local bench=state.SplitManBench;
                            if(!bench.Done && bench.Actor==current && state.Role=="party_A")
                            {
                                local id="actives.split_man";
                                foreach(row in state.Enemies)
                                {
                                    if(!row.Actor.isAlive() || !row.Actor.isPlacedOnMap()) continue;
                                    local cell=row.Actor.getTile(), req=controls.query(current,current,1,cell,id);
                                    if(controls.proposal("melee",req,this.Tactical,this.Const)==null) continue;
                                    this.setActionStateBySkill(current,current.getSkills().getSkillByID(id));
                                    this.executeEntitySkill(current,cell);
                                    if(controls.pending()==null) throw "BB_COOP_SPLIT_MAN_BENCH_REJECTED_INPUT";
                                    sent=true;break;
                                }
                                if(!sent && !bench.Warned)
                                {
                                    this.logWarning("BB_COOP_SPLIT_MAN_BENCH_NO_ELIGIBLE_TARGET");
                                    bench.Warned=true;
                                }
                            }
							foreach(skill in sent || !bench.Done ? [] : ["actives.split_man","actives.thrust","actives.chop","actives.slash","actives.stab"])'
$a='					if (outcome != null)'
$t=One $t $a ('                    if(outcome!=null && outcome.Kind=="melee" &&
                       outcome.Order.Query.Skill=="actives.split_man" && !state.SplitManBench.Done)
                    {
                        local p=outcome.After, q=outcome.Order.Before;
                        state.SplitManBench.Done=true;
                        local both=p.Head<q.Head && p.Body<q.Body;
                        this.logInfo("BB_COOP_SPLIT_MAN_BENCH_RESULT role="+state.Role+
                            " code="+(both?"BOTH":"NO_DUAL_HIT")+" head="+q.Head+":"+p.Head+
                            " body="+q.Body+":"+p.Body+" hp="+q.HP+":"+p.HP+" ap="+p.AP+" fat="+p.Fat);
                    }'+"`n"+$a)
if(!$FromWorldGear){$t=One $t 'skill == "actives.shoot_bolt" || skill == "actives.bash"' 'skill == "actives.shoot_bolt" || skill == "actives.split_man" || skill == "actives.bash"'}
if($FromWorldGear){
    $t=One $t 'if(!equip(actor)) throw "BB_COOP_SPLIT_MAN_BENCH_NO_GREATAXE";' @'
                    local axe=actor.getItems().getItemAtSlot(this.Const.ItemSlot.Mainhand);
                    if(axe==null || axe.getID()!="weapon.greataxe" || !actor.getSkills().hasSkill("actives.split_man"))
                        throw "BB_COOP_SPLIT_MAN_IMPORTED_GEAR_REFUSED";
                    this.logInfo("BB_COOP_SPLIT_MAN_RESTORED_FROM_WORLD role="+state.Role);
'@
    $t=One $t 'if(worldActor==actor || worldActor.getID()!=r.WorldActorId || !equip(worldActor))' @'
                        local original=worldActor.getItems().getItemAtSlot(this.Const.ItemSlot.Mainhand);
                        if(worldActor==actor || worldActor.getID()!=r.WorldActorId || original==null ||
                            original==axe || original.getID()!="weapon.greataxe")
'@
    $sourceWorld=One $sourceWorld '				local captureProbe = rm.captureLocal(roster);' @'
                if(_root.coopNativeLocalPartyId()=="party_A" && !("CoopGreataxeWorldGrant" in _root))
                {
                    local ar=roster.getAll()[0], inv=ar.getItems(), main=inv.getItemAtSlot(this.Const.ItemSlot.Mainhand),
                        off=inv.getItemAtSlot(this.Const.ItemSlot.Offhand);
                    if((off!=null && !inv.unequip(off)) || (main!=null && !inv.unequip(main)) ||
                       !inv.equip(this.new("scripts/items/weapons/greataxe")))
                        throw "BB_COOP_SPLIT_MAN_WORLD_GEAR_REFUSED";
                    _root.CoopGreataxeWorldGrant<-true;
                }
				local captureProbe = rm.captureLocal(roster);
'@
}
if($DryRun){'BB_COOP_SPLIT_MAN_OVERLAY_DRY=PASS no_write';return}
if($FromWorldGear){[IO.File]::WriteAllText($w.FullName,$sourceWorld)}
foreach($dst in $files.Keys){[IO.File]::WriteAllBytes($dst,$files[$dst])}
[IO.File]::WriteAllText($f.FullName,$t)
[IO.File]::WriteAllText($sc.FullName,$scene)
'BB_COOP_SPLIT_MAN_OVERLAY_STAGE=PASS test_only'
