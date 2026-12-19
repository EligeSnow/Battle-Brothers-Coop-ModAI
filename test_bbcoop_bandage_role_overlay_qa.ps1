[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$PackagedLogic,[switch]$DryRun)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only an isolated generated BB role may receive a bandage bench.'
}
function Plain($p){
    for($i=$p;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
        if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected bandage bench path'}
    }
}
function One($s,$a,$b){
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw "Missing exact bandage bench seam: $a"}
    $s.Replace($a,$b)
}
$f=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\tactical_state.nut')
$world=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\world_state.nut')
$scene=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\scenarios\tactical\coop_campaign_battle_qa.nut')
Plain $f; Plain $world; Plain $scene
$benchScene=[IO.File]::ReadAllText($scene.FullName).Replace([string][char]13,'')
$benchScene=One $benchScene '(i == 3 ? 16 : (i == 2 ? 12 : 13))' '(i == 3 ? 19 : (i == 2 ? 12 : 13))'
$benchScene=One $benchScene '(i == 3 ? 17 : (i == 2 ? 18 : 15-i))' '(i == 3 ? 10 : (i == 2 ? 18 : 15-i))'
$w=[IO.File]::ReadAllText($world.FullName).Replace([string][char]13,'')
$all=@('coop_scoped_player_controls.nut','coop_scoped_action_channel.nut','coop_scoped_battle_driver.nut',
       'coop_scoped_bandage_order.nut','coop_bandage_evidence.nut','coop_ability_origin.nut','coop_scoped_victory_flow.nut')
$copies=@{}
if($PackagedLogic){
    $pkg=Join-Path $r.Parent.Parent.Parent.Parent.Parent.FullName 'local\coop-campaign-1.5.0.15\scoped-v9-bag-preview.marker'
    $tag=Get-Item -LiteralPath $pkg
    Plain $tag
    if([IO.File]::ReadAllText($tag.FullName).Trim() -cne 'BB-COOP-SCOPED-V9-BAG-QA-1'){throw 'Verified bag package required'}
}
if($PackagedLogic){$all=@()}
foreach($name in $all){
    $src=Get-Item -LiteralPath (Join-Path $PSScriptRoot ('src\scripts\'+$name));Plain $src
    $dst=Join-Path $r.FullName ('scripts\'+$name)
    if(Test-Path -LiteralPath $dst){Plain (Get-Item -LiteralPath $dst)}
    $copies[$dst]=[IO.File]::ReadAllBytes($src.FullName)
}
$t=[IO.File]::ReadAllText($f.FullName).Replace([string][char]13,'')
if($PackagedLogic){
    if(!$t.Contains('RecoverRaidAI=raid,AllowBandage=!raid}')){throw 'Packaged runtime did not arm Bandage'}
}else{
    $t=One $t 'AllowRetreat=!raid,AllowBoundedCrossbow=true,AllowKitActions=true,RecoverRaidAI=raid}' 'AllowRetreat=!raid,AllowBoundedCrossbow=true,AllowKitActions=true,RecoverRaidAI=raid,AllowBandage=!raid}'
}
$a='				state.Enemies <- enemies;'
$b=@"
				state.Enemies <- enemies;
                foreach(r in roster)
                {
                    if(r.Company!="party_B" || r.Slot!=4) continue;
                    local actor=r.Actor, inv=actor.getItems(), slot=null;
                    for(local i=0;i<inv.getUnlockedBagSlots();++i)
                        if(inv.getItemAtBagSlot(i)==null){slot=i;break;}
                    if(slot==null || actor.getSkills().hasSkill("actives.bandage_ally") ||
                        !inv.addToBag(this.new("scripts/items/accessory/bandage_item"),slot))
                        throw "BB_COOP_BANDAGE_BENCH_NO_EXACT_SLOT";
                    if(state.Role=="party_B")
                    {
                        local stock=this.World.getPlayerRoster().getAll()[r.Slot-1], gear=stock.getItems();
                        if(stock.getID()!=r.WorldActorId || stock==actor ||
                           gear.getItemAtBagSlot(slot)!=null ||
                           !gear.addToBag(this.new("scripts/items/accessory/bandage_item"),slot))
                            throw "BB_COOP_BANDAGE_BENCH_WORLD_BAG_REFUSED";
                        this.getroottable().CoopBandageBenchWorld <- {Id=r.WorldActorId,Bag=slot,RosterSlot=r.Slot};
                    }
                    actor.getSkills().add(this.new("scripts/skills/effects/bleeding_effect"));
                    if(!actor.getSkills().hasSkill("effects.bleeding")) throw "BB_COOP_BANDAGE_BENCH_NO_BLEEDING";
                    state.BandageBench <- {Slot=slot,Actor=actor};
                    this.logInfo("BB_COOP_BANDAGE_BENCH_SETUP role="+state.Role+" slot="+slot);
                }
                if(!("BandageBench" in state)) throw "BB_COOP_BANDAGE_BENCH_NO_PATIENT";
"@
$t=One $t $a $b
$a='							foreach(skill in ["actives.thrust","actives.chop","actives.slash","actives.stab"])'
$b=@"
                            if (!("BandageBenchDone" in state))
                            {
                                if (state.Role=="party_B" && current.getID()==state.BandageBench.Actor.getID())
                                {
                                    local id="actives.bandage_ally", req=controls.query(current,current,1,own,id);
                                    if(controls.proposal("bandage",req,this.Tactical,this.Const)==null)
                                    {
                                        local s=current.getSkills().getSkillByID(id), ev=this.new("scripts/coop_bandage_evidence");
                                        local src=this.new("scripts/coop_ability_origin").capture(current,id,this.Const.ItemSlot,"bag");
                                        this.logInfo("BB_COOP_BANDAGE_BENCH_REFUSE loc="+own.SquareCoords.X+","+own.SquareCoords.Y+
                                            " zoc="+own.hasZoneOfControlOtherThan(current.getAlliedFactions())+
                                            " ownAlly="+current.isAlliedWith(current)+" discovered="+own.IsDiscovered+
                                            " source="+(src!=null)+" skill="+(s!=null)+" patient="+ev.patient(current).Token);
                                        if(s!=null) this.logInfo("BB_COOP_BANDAGE_BENCH_NATIVE usable="+s.isUsable()+
                                            " afford="+s.isAffordable()+" range="+s.isInRange(own)+" target="+s.onVerifyTarget(own,own));
                                        throw "BB_COOP_BANDAGE_BENCH_STOCK_TARGET_REFUSED";
                                    }
                                    this.setActionStateBySkill(current,current.getSkills().getSkillByID(id));
                                    this.executeEntitySkill(current,own);
                                    if(controls.pending()==null) throw "BB_COOP_BANDAGE_BENCH_INPUT_REFUSED";
                                    sent=true;
                                }
                            }
							foreach(skill in sent || !("BandageBenchDone" in state) ||
                                current.getID()==state.BandageBench.Actor.getID() ? [] : ["actives.thrust","actives.chop","actives.slash","actives.stab"])
"@
$t=One $t $a $b
$motion=@"
							if (!sent)
							{
								local distance=own.getDistanceTo(tile), candidate=null;
"@
$still=$motion.Replace('if (!sent)','if (!sent && current.getID()!=state.BandageBench.Actor.getID())')
$t=One $t $motion $still
$a='					if (outcome != null)'
$b=@"
                    if(outcome!=null && outcome.Kind=="bandage")
                    {
                        local proof=outcome.After, actor=state.BandageBench.Actor;
                        if(proof.SourceIndex!=state.BandageBench.Slot || actor.getItems().getItemAtBagSlot(proof.SourceIndex)!=null ||
                            actor.getSkills().hasSkill("effects.bleeding") || outcome.Order.Query.Owner!="party_B")
                            throw "BB_COOP_BANDAGE_BENCH_RESULT_MISMATCH";
                        state.BandageBenchDone <- true;
                        this.logInfo("BB_COOP_BANDAGE_BENCH_PASS role="+state.Role+" patient="+proof.Patient+" slot="+proof.SourceIndex+" ap="+proof.AP+" fat="+proof.Fat);
                    }
					if (outcome != null)
"@
$t=One $t $a $b
if(!$PackagedLogic){
    $t=One $t '&& _action.Kind != "stance" && !equipmentSkill)' '&& _action.Kind != "stance" && _action.Kind != "bandage" && !equipmentSkill)'
}
$a='			this.saveCampaign(stash,stash);'
$b=@"
            local bandageRoot=this.getroottable();
            if("CoopBandageBenchWorld" in bandageRoot)
            {
                local proof=bandageRoot.CoopBandageBenchWorld, owner=null;
                foreach(p in this.World.getPlayerRoster().getAll()) if(p.getID()==proof.Id) owner=p;
                if(owner==null || owner.getItems().getItemAtBagSlot(proof.Bag)!=null)
                    throw "BB_COOP_BANDAGE_BENCH_CAMPAIGN_DEBIT_REFUSED";
                this.logInfo("BB_COOP_BANDAGE_BENCH_CAMPAIGN_DEBIT role=party_B slot="+proof.Bag);
                delete bandageRoot.CoopBandageBenchWorld;
            }
			this.saveCampaign(stash,stash);
"@
$w=One $w $a $b
if($DryRun){'BB_COOP_BANDAGE_BENCH_OVERLAY_DRY=PASS no_write';return}
foreach($dst in $copies.Keys){[IO.File]::WriteAllBytes($dst,$copies[$dst])}
[IO.File]::WriteAllText($f.FullName,$t)
[IO.File]::WriteAllText($world.FullName,$w)
[IO.File]::WriteAllText($scene.FullName,$benchScene)
'BB_COOP_BANDAGE_BENCH_OVERLAY_STAGE=PASS test_only'