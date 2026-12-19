[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[Parameter(Mandatory)]
      [ValidateSet('CoatPoison','CoatSpider','CurePoison')][string]$Case,[switch]$DryRun,[switch]$CheckSyntax)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
$stage=Join-Path $PSScriptRoot 'stage_bbcoop_consumable_role_qa.ps1'
& $stage -Mod $r.FullName -DryRun
function One($s,$a,$b){
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw "Missing exact consumable bench seam: $a"}
    $s.Replace($a,$b)
}
function Node($relative){
    $f=Get-Item -LiteralPath (Join-Path $r.FullName $relative)
    for($n=$f;$n;$n=if($n -is [IO.FileInfo]){$n.Directory}else{$n.Parent}){
        if($n.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected consumable bench path'}
    }
    $f
}
function Text($f){[IO.File]::ReadAllText($f.FullName).Replace([string][char]13,'')}
$spec=@{CoatPoison=@('poison_item','actives.coat_with_poison','accessory.poison','0');
        CoatSpider=@('spider_poison_item','actives.coat_with_spider_poison','accessory.spider_poison','0');
        CurePoison=@('antidote_item','actives.drink_antidote','accessory.antidote','1')}[$Case]
$world=Node 'scripts\states\world_state.nut'
$battle=Node 'scripts\states\tactical_state.nut'
$w=Text $world
$w=One $w '				local captureProbe = rm.captureLocal(roster);' @'
                if(_root.coopNativeLocalPartyId()=="party_A" && !("CoopConsumableWorldGrant" in _root))
                {
                    local ar=roster.getAll()[0], inv=ar.getItems(), item=this.new("scripts/items/accessory/__STOCK_ITEM__");
                    if(!inv.addToBag(item)) throw "BB_COOP_CONSUMABLE_CAMPAIGN_GRANT_REFUSED";
                    if(!ar.getSkills().hasSkill("__STOCK_SKILL__")) throw "BB_COOP_CONSUMABLE_WORLD_SKILL_MISSING";
                    local exact=this.new("scripts/coop_ability_origin").capture(ar,"__STOCK_SKILL__",this.Const.ItemSlot,"bag");
                    if(exact==null || exact.Item!=item) throw "BB_COOP_CONSUMABLE_WORLD_SLOT_NOT_BOUND";
                    _root.CoopConsumableWorldGrant<-{Id=ar.getID(),Index=exact.Index};
                }
				local captureProbe = rm.captureLocal(roster);
'@
$t=Text $battle
$t=One $t '				state.Enemies <- enemies;' @'
				state.Enemies <- enemies;
                state.ConsumableBench <- null;
                foreach(r in roster)
                {
                    if(r.Company!="party_A" || r.Slot!=1) continue;
                    local actor=r.Actor,s=actor.getSkills();
                    local item=this.new("scripts/coop_ability_origin").capture(actor,"__STOCK_SKILL__",this.Const.ItemSlot,"bag");
                    if(state.ConsumableBench!=null || item==null || item.Item.getID()!="__STOCK_ID__")
                        throw "BB_COOP_CONSUMABLE_CAMPAIGN_ITEM_NOT_RECONSTRUCTED";
                    if(__NEEDS_POISON__==1)
                        s.add(this.new("scripts/skills/effects/goblin_poison_effect"));
                    state.ConsumableBench={Actor=actor,Bag=item.Index,Done=false};
                    this.logInfo("BB_COOP_CONSUMABLE_CAMPAIGN_GEAR role="+state.Role+" source="+item.Index);
                }
                if(state.ConsumableBench==null) throw "BB_COOP_CONSUMABLE_NO_HOST_FIGHTER";
'@
$t=One $t '							foreach(skill in ["actives.thrust","actives.chop","actives.slash","actives.stab"])' @'
                            local bench=state.ConsumableBench;
                            if(!bench.Done && current.getID()==bench.Actor.getID() && state.Role=="party_A")
                            {
                                local id="__STOCK_SKILL__", request=controls.query(current,current,1,own,id);
                                if(controls.proposal("consumable",request,this.Tactical,this.Const)==null)
                                {
                                    local why=request==null?"no-query":controls.m.Consumable==null?"no-scope":controls.m.Consumable.m.Refusal;
                                    throw "BB_COOP_CONSUMABLE_STOCK_READY_REFUSED:"+why;
                                }
                                local activeSkill=current.getSkills().getSkillByID(id);
                                this.setActionStateBySkill(current,activeSkill);
                                if(activeSkill.isTargeted()) this.executeEntitySkill(current,own);
                                if(controls.pending()==null) throw "BB_COOP_CONSUMABLE_STOCK_INPUT_REFUSED";
                                this.logInfo("BB_COOP_CONSUMABLE_STOCK_INPUT role="+state.Role+" skill="+id);
                                sent=true;
                            }
							foreach(skill in sent || !bench.Done ? [] : ["actives.thrust","actives.chop","actives.slash","actives.stab"])
'@
$t=One $t '					if (outcome != null)' @'
                    if(outcome!=null && outcome.Kind=="consumable")
                    {
                        local bench=state.ConsumableBench, proof=outcome.After;
                        if(bench.Done || outcome.Order.Query.Owner!="party_A" || bench.Bag!=proof.SourceSlot ||
                            outcome.Order.Query.Skill!="__STOCK_SKILL__" || proof.SourceItem!="__STOCK_ID__")
                            throw "BB_COOP_CONSUMABLE_OWNER_OR_SLOT_DIFFERS";
                        bench.Done=true;
                        this.logInfo("BB_COOP_CONSUMABLE_STOCK_RESULT role="+state.Role+" skill=__STOCK_SKILL__ after="+
                            proof.SourceSlot+","+proof.Effect+","+proof.AP+","+proof.Fat);
                    }
					if (outcome != null)
'@
$saveAnchor='			this.logInfo("COOP_PREVIEW_CHECKPOINT_VICTORY role="+_s.Role+" "+_s.ScopedVictory);'
$saveProof=@"
            local worldRoot=this.getroottable();
            if(_s.Role=="party_A" && "CoopConsumableWorldGrant" in worldRoot)
            {
                local rec=worldRoot.CoopConsumableWorldGrant, owner=null;
                foreach(p in this.World.getPlayerRoster().getAll())
                    if(p.getID()==rec.Id) owner=p;
                if(owner==null || owner.getItems().getItemAtBagSlot(rec.Index)!=null)
                    throw "BB_COOP_CONSUMABLE_OWNER_CAMPAIGN_DEBIT_MISSING";
                this.logInfo("BB_COOP_CONSUMABLE_OWNER_CAMPAIGN_DEBIT role=party_A slot="+rec.Index);
            }
			this.logInfo("COOP_PREVIEW_CHECKPOINT_VICTORY role="+_s.Role+" "+_s.ScopedVictory);
"@
$w=One $w $saveAnchor $saveProof.TrimEnd()
$w=$w.Replace('__STOCK_ITEM__',$spec[0]).Replace('__STOCK_SKILL__',$spec[1])
$t=$t.Replace('__STOCK_SKILL__',$spec[1]).Replace('__STOCK_ID__',$spec[2]).Replace('__NEEDS_POISON__',$spec[3])
if($CheckSyntax){
    if(!$DryRun -or (Get-PSDrive C).Free -lt 36GB){throw 'Use the bounded no-install compile check'}
    $sq=Get-Item -LiteralPath (Join-Path (Split-Path -Parent $PSScriptRoot) 'tools\bbros-v9\bin\sq.exe')
    for($i=$sq;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected compiler'}}
    $scratch=Join-Path $r.Parent.Parent.Parent.FullName ('consumable-bench-syntax-'+[guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($scratch)
    foreach($check in @(@('world_state.nut',$w),@('tactical_state.nut',$t))){
        $file=Join-Path $scratch $check[0];[IO.File]::WriteAllText($file,$check[1])
        & $sq.FullName -c -o ($file+'.cnut') $file
        if($LASTEXITCODE){throw "Squirrel rejected $($check[0])"}
    }
    "BB_COOP_CONSUMABLE_BENCH_SYNTAX=PASS case=$Case"
}
if($DryRun){'BB_COOP_CONSUMABLE_BENCH_DRY=PASS no_role_write';return}
[IO.File]::WriteAllText($world.FullName,$w)
[IO.File]::WriteAllText($battle.FullName,$t)
& $stage -Mod $r.FullName
'BB_COOP_CONSUMABLE_BENCH_STAGE=PASS test_only'