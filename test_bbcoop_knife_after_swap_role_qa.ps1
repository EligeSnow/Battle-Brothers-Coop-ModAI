param([Parameter(Mandatory)][string]$Mod,[switch]$DryRun)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if($r.FullName -cnotmatch '^C:\\Games\\Battle Brothers Co-op GUI regression [a-f0-9]{32}\\local\\coop-campaign-1\.5\.0\.15-build\\role-qa\\\d{8}-\d{6}-[AB]-[a-f0-9]{8}\\mod$'){throw 'Only isolated regression roles'}
$f=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\tactical_state.nut')
for($n=$f;$n;$n=if($n -is [IO.FileInfo]){$n.Directory}else{$n.Parent}){
    if($n.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected regression role'}
}
function Replace-One($s,$a,$b){
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw "Missing exact swap regression seam: $a"}
    $s.Replace($a,$b)
}
function Patch-KnifeSwap([string]$t){
    $t=Replace-One $t '				state.Enemies <- enemies;' @'
                state.Enemies <- enemies;
                state.KnifeSwapQA <- {Step=0,Actor=null,Old=null,New=null};
                foreach(testRow in roster)
                    if(testRow.Company=="party_A" && testRow.Slot==3) state.KnifeSwapQA.Actor=testRow.Actor;
                local testActor=state.KnifeSwapQA.Actor;
                if(testActor==null) throw "BB_COOP_KNIFE_SWAP_NO_ACTOR";
                local ki=testActor.getItems(), km=ki.getItemAtSlot(this.Const.ItemSlot.Mainhand), kb=ki.getItemAtBagSlot(0);
                if(km==null || kb==null || !testActor.getSkills().hasSkill("actives.shoot_bolt") ||
                   (kb.getID()!="weapon.dagger" && kb.getID()!="weapon.knife"))
                    throw "BB_COOP_KNIFE_SWAP_EXPECTED_CAMPAIGN_GEAR";
                state.KnifeSwapQA.Old=km.getID();state.KnifeSwapQA.New=kb.getID();
                testActor.getBaseProperties().MeleeSkill=115;
                testActor.getSkills().update();
'@
    $t=Replace-One $t '							foreach(skill in ["actives.thrust","actives.chop","actives.slash","actives.stab"])' @'
                            local bench=state.KnifeSwapQA;
                            if(state.Role=="party_A" && bench.Actor==current && bench.Step<2)
                            {
                                if(bench.Step==0)
                                {
                                    local request=controls.query(current,current,1,null,0);
                                    if(controls.proposal("swap",request,this.Tactical,this.Const)!=null)
                                    {
                                        local backup=current.getItems().getItemAtBagSlot(0);
                                        this.m.CharacterScreen.onEquipBagItem([current.getID(),backup.getInstanceID()]);
                                        if(controls.pending()==null) throw "BB_COOP_KNIFE_SWAP_UI_REFUSED";
                                        this.logInfo("BB_COOP_KNIFE_SWAP_STOCK_BAG_UI");
                                        sent=true;
                                    }
                                }
                                else
                                {
                                    foreach(row in state.Enemies)
                                    {
                                        if(row.Actor==null || !row.Actor.isAlive() || !row.Actor.isPlacedOnMap()) continue;
                                        local id="actives.stab", cell=row.Actor.getTile(), request=controls.query(current,current,1,cell,id);
                                        if(controls.proposal("melee",request,this.Tactical,this.Const)==null) continue;
                                        this.setActionStateBySkill(current,current.getSkills().getSkillByID(id));
                                        this.executeEntitySkill(current,cell);
                                        if(controls.pending()==null) throw "BB_COOP_KNIFE_SWAP_STAB_UI_REFUSED";
                                        sent=true;break;
                                    }
                                }
                            }
                            foreach(skill in sent || bench.Step<2 ? [] : ["actives.thrust","actives.chop","actives.slash","actives.stab"])
'@
    $t=Replace-One $t '					if (outcome != null)' @'
                    if(outcome!=null && "Order" in outcome && outcome.Order.Query.Owner=="party_A" && outcome.Order.Query.Slot==3)
                    {
                        local bench=state.KnifeSwapQA;
                        if(outcome.Kind=="swap" && bench.Step==0)
                        {
                            local inv=bench.Actor.getItems(), current=inv.getItemAtSlot(this.Const.ItemSlot.Mainhand), bag=inv.getItemAtBagSlot(0);
                            if(current==null || current.getID()!=bench.New || bag==null || bag.getID()!=bench.Old ||
                                !bench.Actor.getSkills().hasSkill("actives.stab") || bench.Actor.getSkills().hasSkill("actives.shoot_bolt"))
                                throw "BB_COOP_KNIFE_SWAP_POSTSTATE";
                            bench.Step=1;
                            this.logInfo("BB_COOP_KNIFE_SWAP_COMMITTED role="+state.Role+" main="+bench.New+" bag="+bench.Old+" ap="+outcome.After.AP);
                        }
                        if(outcome.Kind=="melee" && outcome.Order.Query.Skill=="actives.stab" && bench.Step==1)
                        {
                            local before=outcome.Order.Before, after=outcome.After;
                            if(!(after.HP<before.HP || after.Head<before.Head || after.Body<before.Body))
                                throw "BB_COOP_KNIFE_SWAP_NO_POSITIVE_DAMAGE";
                            bench.Step=2;
                            this.logInfo("BB_COOP_KNIFE_SWAP_STAB role="+state.Role+" hp="+before.HP+":"+after.HP+
                                " head="+before.Head+":"+after.Head+" body="+before.Body+":"+after.Body+" ap="+after.AP);
                        }
                    }
                    if(outcome!=null)
'@
$diagA=@'
			local actor=this.Tactical.TurnSequenceBar.getActiveEntity();
			if (!state.Noted && actor != null)
'@
$diagB=@'
			local actor=this.Tactical.TurnSequenceBar.getActiveEntity();
            if(!state.Noted)
            {
                local qaNow=this.Time.getRealTimeF();
                if(!("QAStartupTraceNext" in state)) state.QAStartupTraceNext <- 0.0;
                if(qaNow>=state.QAStartupTraceNext)
                {
                    state.QAStartupTraceNext=qaNow+5.0;
                    local qaBar=this.Tactical.TurnSequenceBar, qaQueue=qaBar.getCurrentEntities();
                    this.logInfo("BB_COOP_QA_TACTICAL_STARTUP role="+state.Role+
                        " locked="+qaBar.m.IsLocked+" queue="+qaQueue.len()+
                        " first="+(qaQueue.len()==0?"none":qaQueue[0].getID().tostring())+
                        " active="+(actor==null?"null":actor.getID().tostring())+
                        " loading="+this.isInLoadingScreen()+" worldVisible="+this.World.State.isVisible()+
                        " link="+root.coopNativePeerLink());
                }
            }
			if (!state.Noted && actor != null)
'@
    $t=Replace-One $t $diagA $diagB
    return $t
}
$t=Patch-KnifeSwap ([IO.File]::ReadAllText($f.FullName).Replace([string][char]13,''))
$sc=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\scenarios\tactical\coop_campaign_battle_qa.nut')
for($n=$sc;$n;$n=if($n -is [IO.FileInfo]){$n.Directory}else{$n.Parent}){
    if($n.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected tactical scenario'}
}
$s=[IO.File]::ReadAllText($sc.FullName).Replace([string][char]13,'')
$s=Replace-One $s 'this.Tactical.getTileSquare(12,15).removeObject();' @'
        local qaStart=null, qaCell=null;
        foreach(testRow in this.m.Rows)
            if(testRow.Company=="party_A" && testRow.Slot==3) qaStart=testRow.Actor.getTile();
        if(qaStart==null) throw "BB_COOP_KNIFE_SWAP_NO_HOST_FIGHTER";
        for(local i=0;i<6;++i)
        {
            if(!qaStart.hasNextTile(i)) continue;
            local cell=qaStart.getNextTile(i);
            if(cell==null || cell.IsOccupiedByActor || this.Math.abs(cell.Level-qaStart.Level)>1) continue;
            qaCell=cell;break;
        }
        if(qaCell==null) throw "BB_COOP_KNIFE_SWAP_NO_ADJACENT_TILE";
        qaCell.removeObject();
'@
$s=Replace-One $s 'local enemy = this.Tactical.spawnEntity("scripts/entity/tactical/enemies/coop_scoped_departure_thug",12,15-12/2);' @'
        local cc=qaCell.SquareCoords;
        local enemy=this.Tactical.spawnEntity("scripts/entity/tactical/enemies/coop_scoped_departure_thug",cc.X,cc.Y-cc.X/2);
        if(enemy==null || qaStart.getDistanceTo(enemy.getTile())!=1) throw "BB_COOP_KNIFE_SWAP_WRONG_CELL";
'@
if($DryRun){'BB_COOP_KNIFE_SWAP_DRY=PASS no_write';return}
[IO.File]::WriteAllText($f.FullName,$t,[Text.UTF8Encoding]::new($false))
[IO.File]::WriteAllText($sc.FullName,$s,[Text.UTF8Encoding]::new($false))
'BB_COOP_KNIFE_SWAP_STAGE=PASS test_only'
