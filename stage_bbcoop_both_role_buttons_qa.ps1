[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$WeaponButtons,[switch]$KitButtons,[switch]$LargeTeam,[switch]$HostDaggerAuthority)
$ErrorActionPreference='Stop'
if($HostDaggerAuthority -and !$LargeTeam){throw 'Use the isolated large battle.'}
if($LargeTeam){$KitButtons=$true}
if($KitButtons){$WeaponButtons=$true}
& (Join-Path $PSScriptRoot 'test_bbcoop_extended_stances_role_overlay_qa.ps1') -Mod $Mod -GuestAuthor -FromPacked -BothRoleTransport
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
$f=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\tactical_state.nut')
$src=Get-Item -LiteralPath (Join-Path $PSScriptRoot 'src\scripts\qa\coop_weapon_bench_qa.nut')
foreach($v in $f,$src){for($n=$v;$n;$n=if($n -is [IO.FileInfo]){$n.Directory}else{$n.Parent}){if($n.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected batch module'}}}
$t=[IO.File]::ReadAllText($f.FullName).Replace([string][char]13,'')
function Exact($s,$a,$b){$a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'');if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw "Missing exact paired stance seam: $a"};$s.Replace($a,$b)}
$first=$t.IndexOf('                state.StanceBench <- {};',[StringComparison]::Ordinal)
$endmark='throw "BB_COOP_EXTENDED_STANCE_BENCH_NO_ACTORS";'
$last=if($first -ge 0){$t.IndexOf($endmark,$first,[StringComparison]::Ordinal)}else{-1}
if($first -lt 0 -or $last -lt $first){throw 'Missing role phase actor setup'}
$last+=$endmark.Length
$setup=@'

                state.StanceBench <- {};
                if(__WEAPON_BUTTONS__)
                {
                    // More durable opponents in this disposable scene only.
                    // Ordinary action cost, target validation and damage stay stock.
                    foreach(row in enemies)
                    {
                        local target=row.Actor;
                        target.getBaseProperties().Hitpoints=240;
                        target.getSkills().update();
                        target.setHitpoints(240);
                        if(target.getHitpoints()!=240) throw "BB_BOTH_ROLE_WEAPON_TARGET_SETUP";
                    }
                }
                local bench=this.new("scripts/coop_weapon_bench_qa");
                foreach(r in roster)
                {
                    if(r.Company!="party_A" && r.Company!="party_B") continue;
                    local first=r.Slot==1, second=r.Slot==(r.Company=="party_A"?2:4), third=r.Slot==3,
                          guard=r.Company=="party_B" && r.Slot==2 || __LARGE_TEAM__ && r.Company=="party_A" && r.Slot==4,
                          extra=__LARGE_TEAM__ && r.Slot>=5 && r.Slot<=8;
                    if(!first && !second && !third && !guard && !extra) continue;
                    local actor=r.Actor, keys=null, gear=null, bag=null, spareSlot=null;
                    if(extra)
                    {
                        if(r.Slot==5){gear=["weapons/hand_axe"];keys=["actives.chop"];}
                        else if(r.Slot==6){gear=["weapons/dagger"];keys=["actives.stab"];}
                        else if(r.Slot==7){gear=["weapons/morning_star"];keys=["actives.bash"];}
                        else {gear=["weapons/arming_sword","shields/wooden_shield"];keys=["actives.knock_back"];}
                    }
                    else if(first)
                    {
                        gear=["weapons/arming_sword"];
                        keys=__WEAPON_BUTTONS__?["actives.riposte","actives.slash"]:["actives.riposte"];
                        if(__KIT_BUTTONS__)
                        {
                            local inv=actor.getItems(), spare=this.new("scripts/items/weapons/dagger");
                            for(local i=0;i<inv.getUnlockedBagSlots();++i)
                                if(inv.getItemAtBagSlot(i)==null){spareSlot=i;break;}
                            if(spareSlot==null || spare==null || !inv.addToBag(spare,spareSlot))
                                throw "BB_BOTH_ROLE_KIT_SPARE_SLOT";
                            keys.push("gear.swap_main");
                            keys.push("actives.throw_net");
                        }
                    }
                    else if(second)
                    {
                        if(!actor.getSkills().hasSkill("perk.indomitable"))
                            actor.getSkills().add(this.new("scripts/skills/perks/perk_indomitable"));
                        local inv=actor.getItems(), bandage=this.new("scripts/items/accessory/bandage_item");
                        for(local i=0;i<inv.getUnlockedBagSlots();++i)
                            if(inv.getItemAtBagSlot(i)==null){bag=i;break;}
                        if(bag==null || actor.getSkills().hasSkill("actives.bandage_ally") ||
                           bandage==null || !inv.addToBag(bandage,bag))
                            throw "BB_BOTH_ROLE_BUTTONS_BAG_SETUP:"+r.Company;
                        actor.getSkills().add(this.new("scripts/skills/effects/bleeding_effect"));
                        if(!actor.getSkills().hasSkill("effects.bleeding"))
                            throw "BB_BOTH_ROLE_BUTTONS_NO_BLEEDING:"+r.Company;
                        keys=["actives.bandage_ally","actives.indomitable"];
                    }
                    else
                    {
                        gear=["weapons/militia_spear","shields/wooden_shield"];
                        keys=guard?["actives.shieldwall"]:(r.Company=="party_B" || __LARGE_TEAM__?["actives.spearwall"]:["actives.spearwall","actives.shieldwall"]);
                                                if(__WEAPON_BUTTONS__ && !guard) keys.push("actives.thrust");
                        if(!guard && !actor.getSkills().hasSkill("perk.mastery.spear"))
                            actor.getSkills().add(this.new("scripts/skills/perks/perk_mastery_spear"));
                    }
                    if(gear!=null)
                    {
                        if(!bench.loadout(actor,gear,null)) throw "BB_BOTH_ROLE_BUTTONS_LOADOUT";
                        // Test equipment is tactical only; do not mutate a campaign roster.
                    }
                    foreach(id in keys) if(id!="gear.swap_main" && id!="actives.throw_net" && !actor.getSkills().hasSkill(id)) throw "BB_BOTH_ROLE_BUTTONS_SKILL_MISSING:"+id;
                    state.StanceBench[actor.getID()] <- {Skills=keys,At=0,Owner=r.Company,Slot=r.Slot,Done=false,NextRound=1,Bag=bag,SpareSlot=spareSlot};
                }
                if(state.StanceBench.len()!=(__LARGE_TEAM__?16:7)) throw "BB_BOTH_ROLE_BUTTONS_ACTOR_COUNT";

'@
$t=$t.Substring(0,$first)+$setup.Replace('__WEAPON_BUTTONS__',$(if($WeaponButtons){'true'}else{'false'})).Replace('__KIT_BUTTONS__',$(if($KitButtons){'true'}else{'false'})).Replace('__LARGE_TEAM__',$(if($LargeTeam){'true'}else{'false'}))+$t.Substring($last)
$t=Exact $t 'local id=state.StanceBench[idq].Skill, req=controls.query(current,current,1,own,id);' 'local lane=state.StanceBench[idq], id=lane.Skills[lane.At], req=controls.query(current,current,1,own,id);'
$old=@'
                        if(row.Done || row.Skill!=outcome.Order.Query.Skill || outcome.Order.Query.Owner!="party_B" ||
                            !source.getSkills().hasSkill(outcome.After.Effect))
                            throw "BB_COOP_EXTENDED_STANCE_BENCH_RESULT_MISMATCH";
                        row.Done=true;
                        this.logInfo("BB_COOP_EXTENDED_STANCE_BENCH_PASS role="+state.Role+" action="+row.Skill+
                            " effect="+outcome.After.Effect+" ap="+outcome.After.AP+" fat="+outcome.After.Fat);
'@
$new=@'
                        local skill=outcome.Kind=="swap"?"gear.swap_main":outcome.Order.Query.Skill, after=outcome.After, witness=null;
                        if(row.Done || row.Skills[row.At]!=skill || outcome.Order.Query.Owner!=row.Owner)
                            throw "BB_BOTH_ROLE_BUTTONS_RESULT_MISMATCH";
                        if(outcome.Kind=="bandage")
                        {
                            if(after.SourceIndex!=row.Bag || source.getItems().getItemAtBagSlot(row.Bag)!=null ||
                               source.getSkills().hasSkill("effects.bleeding"))
                                throw "BB_BOTH_ROLE_BUTTONS_BAG_RESULT_MISMATCH";
                            witness="effects.bleeding_removed";
                            this.logInfo("BB_COOP_ROLE_BAG_RECEIPT observer="+state.Role+" owner="+row.Owner+
                                " slot="+row.Slot+" bag="+after.SourceIndex+" patient="+after.Patient+
                                " ap="+after.AP+" fat="+after.Fat);
                        }
                        else if(outcome.Kind=="swap")
                        {
                            local inv=source.getItems(), main=inv.getItemAtSlot(this.Const.ItemSlot.Mainhand),
                                  spare=inv.getItemAtBagSlot(row.SpareSlot);
                            if(outcome.Order.Query.Skill!=row.SpareSlot || main==null || spare==null ||
                               main.ClassNameHash!=after.Main || spare.ClassNameHash!=after.Spare ||
                               main.getID()!="weapon.dagger")
                                throw "BB_BOTH_ROLE_KIT_SWAP_RESULT_MISMATCH";
                            witness="effects.kit_swap";
                            this.logInfo("BB_COOP_ROLE_KIT_RECEIPT observer="+state.Role+" owner="+row.Owner+
                                " slot="+row.Slot+" bag="+row.SpareSlot+" main="+main.getID()+" spare="+spare.getID()+
                                " ap="+after.AP+" fat="+after.Fat);
                            // The net is fixture equipment for the next turn, not
                            // evidence of an offhand swap or a campaign inventory write.
                            if(inv.getItemAtSlot(this.Const.ItemSlot.Offhand)!=null ||
                               !inv.equip(this.new("scripts/items/tools/throwing_net")))
                                throw "BB_BOTH_ROLE_KIT_NET_LOADOUT";
                            source.getSkills().update();
                        }
                        else if(outcome.Kind=="net")
                        {
                            if(source.getItems().getItemAtSlot(this.Const.ItemSlot.Offhand)!=null ||
                               after.SourceItem!="tool.throwing_net" || after.Proof.find("1,0,1,1,")!=0)
                                throw "BB_BOTH_ROLE_KIT_NET_RESULT_MISMATCH";
                            witness="effects.net";
                            this.logInfo("BB_COOP_ROLE_NET_RECEIPT observer="+state.Role+" owner="+row.Owner+
                                " slot="+row.Slot+" proof="+after.Proof+" ap="+after.AP+" fat="+after.Fat);
                        }
                        else if(outcome.Kind=="melee")
                        {
                            local before=outcome.Order.Before;
                            if(before==null || after.AP>=before.AP) throw "BB_BOTH_ROLE_WEAPON_AP_MISMATCH";
                            local hit=after.HP<before.HP || after.Head<before.Head || after.Body<before.Body;
                            if(skill=="actives.knock_back")
                            {
                                if(!("TargetState" in after)) throw "BB_BOTH_ROLE_NO_KNOCK_BACK_STATE";
                                local pos=before.Tile.SquareCoords;
                                local moved=after.TargetState.find(pos.X+","+pos.Y+",")!=0;
                                this.logInfo("BB_COOP_ROLE_DISPLACE_RECEIPT observer="+state.Role+" owner="+row.Owner+
                                    " slot="+row.Slot+" skill="+skill+" moved="+moved+" from="+pos.X+","+pos.Y+
                                    " to="+after.TargetState);
                            }
                            witness=hit?"effects.weapon_impact":"effects.weapon_miss";
                            this.logInfo("BB_COOP_ROLE_WEAPON_RECEIPT observer="+state.Role+" owner="+row.Owner+
                                " slot="+row.Slot+" skill="+skill+" hit="+hit+" before="+before.HP+","+
                                before.Head.tointeger()+","+before.Body.tointeger()+" after="+after.HP+","+
                                after.Head.tointeger()+","+after.Body.tointeger()+" ap="+before.AP+","+after.AP);
                        }
                        else
                        {
                            if(!source.getSkills().hasSkill(after.Effect)) throw "BB_BOTH_ROLE_BUTTONS_EFFECT_MISMATCH";
                            witness=after.Effect;
                        }
                        row.NextRound=this.Time.getRound()+1;
                        ++row.At;
                        row.Done=row.At==row.Skills.len();
                        this.logInfo("BB_COOP_ROLE_BUTTON_RECEIPT observer="+state.Role+" owner="+row.Owner+
                            " slot="+row.Slot+" skill="+skill+" effect="+witness+
                            " ap="+outcome.After.AP+" fat="+outcome.After.Fat);
                        local genuine=true;
                        foreach(witness in state.StanceBench) if(!witness.Done) genuine=false;
                        if(genuine)
                        {
                            state.RoleButtonsComplete<-true;
                            this.logInfo("BB_COOP_ROLE_BUTTONS_COMPLETE role="+state.Role+" actions=__TOTAL_BUTTONS__");
                        }
'@
$t=Exact $t $old $new.Replace('__TOTAL_BUTTONS__',$(if($LargeTeam){'26'}elseif($KitButtons){'18'}elseif($WeaponButtons){'14'}else{'10'}))
$t=Exact $t 'if(outcome!=null && outcome.Kind=="stance" && outcome.Order.Query.Actor.getID() in state.StanceBench)' 'if(outcome!=null && (outcome.Kind=="stance" || outcome.Kind=="bandage" || outcome.Kind=="melee" || outcome.Kind=="swap" || outcome.Kind=="net") && outcome.Order.Query.Actor.getID() in state.StanceBench)'
$reject=@"
                                if(controls.proposal("stance",req,this.Tactical,this.Const)==null)
                                    throw "BB_COOP_EXTENDED_STANCE_BENCH_STOCK_REFUSED:"+id;
                                this.setActionStateBySkill(current,current.getSkills().getSkillByID(id));
                                if(controls.pending()==null) throw "BB_COOP_EXTENDED_STANCE_BENCH_INPUT_REFUSED:"+id;
                                sent=true;
"@
$retry=@"
                                if(lane.NextRound<=this.Time.getRound())
                                {
                                                                        local melee=["actives.thrust","actives.slash","actives.chop","actives.stab","actives.bash","actives.knock_back"].find(id)!=null, net=id=="actives.throw_net",
                                        swap=id=="gear.swap_main";
                                    local kind=swap?"swap":(net?"net":(melee?"melee":(id=="actives.bandage_ally"?"bandage":"stance"))),
                                        target=melee||net?tile:own;
                                    if(swap) req=controls.query(current,current,1,null,lane.SpareSlot);
                                    if(melee || net) {req=controls.query(current,current,1,target,id); weaponApproach=true;}
                                    if((melee || net) && (req==null || controls.proposal(kind,req,this.Tactical,this.Const)==null))
                                    {
                                        local nearest=null, near=999, legal=false;
                                        foreach(foe in state.Enemies)
                                        {
                                            if(foe.Actor==null || !foe.Actor.isAlive() || !foe.Actor.isPlacedOnMap()) continue;
                                            local other=foe.Actor.getTile(), d=own.getDistanceTo(other),
                                                tryIt=controls.query(current,current,1,other,id);
                                            if(d<near){nearest=other;near=d;}
                                            if(tryIt!=null && controls.proposal(kind,tryIt,this.Tactical,this.Const)!=null)
                                            {target=other;req=tryIt;legal=true;break;}
                                        }
                                        if(!legal && nearest!=null) tile=nearest;
                                    }
                                    if(req==null || controls.proposal(kind,req,this.Tactical,this.Const)==null)
                                    {
                                        if(!melee && !net) lane.NextRound=this.Time.getRound()+1;
                                        this.logInfo("BB_COOP_ROLE_BUTTON_STOCK_REFUSED owner="+lane.Owner+" skill="+id+
                                            " round="+this.Time.getRound()+" ap="+current.getActionPoints()+
                                            " fat="+current.getFatigue()+" max="+current.getFatigueMax());
                                    }
                                    else
                                    {
                                        if(swap)
                                        {
                                            local item=current.getItems().getItemAtBagSlot(lane.SpareSlot);
                                            if(item==null) throw "BB_BOTH_ROLE_KIT_NO_SPARE";
                                            this.m.CharacterScreen.onEquipBagItem([current.getID(),item.getInstanceID()]);
                                        }
                                        else
                                        {
                                            this.setActionStateBySkill(current,current.getSkills().getSkillByID(id));
                                            if(kind=="bandage" || melee || net) this.executeEntitySkill(current,target);
                                        }
                                        if(controls.pending()==null) throw "BB_COOP_EXTENDED_STANCE_BENCH_INPUT_REFUSED:"+id;
                                        sent=true;
                                    }
                                }
"@
$t=Exact $t $reject $retry
$t=Exact $t 'local idq=current.getID();' 'local idq=current.getID(), weaponApproach=false;'
$t=Exact $t 'local distance=own.getDistanceTo(tile), candidate=null;' 'local distance=own.getDistanceTo(tile), candidate=null;'
$move=@"
							if (!sent)
							{
								local distance=own.getDistanceTo(tile), candidate=null;
"@
$t=Exact $t $move $move.Replace('if (!sent)','if (!sent && (allStances || weaponApproach))')
if($LargeTeam -and !$HostDaggerAuthority){
    $native='local outcome=routed ? null : state.Driver.tick(root,this.Tactical,this.Time,this.Const,this.updateCurrentEntity.bindenv(this),'
    $benchAI=@"
                    // Player-button verification in this disposable arena:
                    // passive NPC target keeps the ordinary co-op turn receipt.
                    local targetOnlyTurn=function()
                    {
                        local unit=this.Tactical.TurnSequenceBar.getActiveEntity();
                        if(unit==null || unit.isPlayerControlled() || unit.getAIAgent()==null)
                            throw "BB_BOTH_ROLE_PASSIVE_TARGET_NOT_ENEMY";
                        unit.getAIAgent().setFinished(true);
                    }.bindenv(this);
                    local outcome=routed ? null : state.Driver.tick(root,this.Tactical,this.Time,this.Const,targetOnlyTurn,
"@
    $t=Exact $t $native $benchAI
    $w="this.logInfo(""BB_COOP_BATCH_SPAWN_READY role=""+state.Role+"" friendly=16 enemy=16"");"
    $t=Exact $t $w ($w+[char]10+'                this.logInfo("BB_COOP_ROLE_BUTTONS_TARGETS_PASSIVE role="+state.Role);')
}
if($HostDaggerAuthority){
    $flags=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\config\coop_qa_autostart.nut')
    if(([IO.File]::ReadAllText($flags.FullName)).Contains('CoopHostDaggerAuthorityPilot')){throw 'Dagger pilot is already staged'}
    foreach($n in 'coop_scoped_ai_authority.nut','coop_scoped_ai_authority_channel.nut','coop_scoped_ai_dagger_replay.nut','coop_scoped_ai_dagger_pilot.nut','coop_scoped_ai_turn.nut'){
        $srcModule=Get-Item -LiteralPath (Join-Path $PSScriptRoot ('src\scripts\'+$n))
        $dst=Join-Path $r.FullName ('scripts\'+$n)
        foreach($z in @($srcModule,(Get-Item -LiteralPath $dst -ErrorAction SilentlyContinue),$flags)){
            for($v=$z;$v;$v=if($v -is [IO.FileInfo]){$v.Directory}else{$v.Parent}){
                if($v.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected dagger pilot module'}
            }
        }
        [IO.File]::Copy($srcModule.FullName,$dst,($n -ceq 'coop_scoped_ai_turn.nut'))
    }
    [IO.File]::AppendAllText($flags.FullName,[Environment]::NewLine+'this.getroottable().CoopHostDaggerAuthorityPilot <- true;'+[Environment]::NewLine)
}
$live='if (state.Noted && "Driver" in state && !("PreviewError" in state))'
$t=Exact $t $live ('if ("RoleButtonsComplete" in state) return;' + [char]10 + $live)
if($HostDaggerAuthority){
    $actorLine='local actor=this.Tactical.TurnSequenceBar.getActiveEntity();'
    $notedLine='if (!state.Noted && actor != null)'
    $firstSlot=$actorLine+[char]10+"`t`t`t"+$notedLine
    $recoverSlot=@'
            // Test-only recovery of the stock first-slot UI callback.
            // Never fabricate a turn or acknowledge an actor not in the native queue.
            if (actor==null && !state.Noted && !this.isInLoadingScreen() && !this.World.State.isVisible())
            {
                local bar=this.Tactical.TurnSequenceBar, queue=bar.getCurrentEntities();
                if (bar.m.IsLocked && queue.len()>0 && this.Time.getRound()==1)
                {
                    if (!("DaggerFirstSlotAt" in state)) state.DaggerFirstSlotAt <- this.Time.getRealTimeF();
                    if (this.Time.getRealTimeF()-state.DaggerFirstSlotAt>=5.0 && !("DaggerFirstSlotRecovered" in state))
                    {
                        local first=queue[0], matches=0;
                        if(first==null || !first.isAlive() || !first.isPlacedOnMap() || !first.isPlayerControlled())
                            throw "BB_COOP_DAGGER_FIRST_SLOT_INVALID";
                        foreach(row in this.m.Scenario.getQARows())
                            if(row.Company=="party_A" && row.Actor.getID()==first.getID())++matches;
                        if(matches!=1)throw "BB_COOP_DAGGER_FIRST_SLOT_ROLE_INVALID";
                        bar.onEntityEnteredFirstSlotFully(first.getID());
                        actor=bar.getActiveEntity();
                        if(actor==null || actor.getID()!=first.getID())throw "BB_COOP_DAGGER_FIRST_SLOT_LOCKED";
                        state.DaggerFirstSlotRecovered <- true;
                        this.logInfo("BB_COOP_HOST_AI_DAGGER_FIRST_SLOT_RECOVERED role="+state.Role);
                    }
                }
            }
'@
    $t=Exact $t $firstSlot ($actorLine+[char]10+$recoverSlot+[char]10+"`t`t`t"+$notedLine)
    $readyLine=$live+[char]10+"`t`t`t{"
    $gate=@'
                if (!("DaggerRoleReady" in state))
                {
                    if (!("DaggerReadyAt" in state)) state.DaggerReadyAt <- this.Time.getRealTimeF();
                    local ready="TA1;seed="+root.coopNativeSessionSeed()+";battle="+state.Encounter+
                        ";epoch=1;company=party_B;slot=1;nonce=16382;kind=ai-receipt;ap=0;fat=0;stamp=63051";
                    if(state.Role=="party_B")
                    {
                        if(root.coopNativePublishGuestTactical(ready)!="QUEUED")return;
                    }
                    else
                    {
                        local msg=root.coopNativeTakeGuestTactical();
                        if(msg=="UNAVAILABLE")
                        {
                            if(this.Time.getRealTimeF()-state.DaggerReadyAt>60.0)
                                throw "BB_COOP_DAGGER_GUEST_TACTICAL_READY_TIMEOUT";
                            return;
                        }
                        if(msg!=ready)throw "BB_COOP_DAGGER_GUEST_READY_BAD_MESSAGE";
                    }
                    state.DaggerRoleReady <- true;
                    this.logInfo("BB_COOP_HOST_AI_DAGGER_PAIR_READY role="+state.Role);
                }
'@
    $t=Exact $t $readyLine ($readyLine+[char]10+$gate)
}
[IO.File]::Copy($src.FullName,(Join-Path $r.FullName 'scripts\coop_weapon_bench_qa.nut'),$false)
[IO.File]::WriteAllText($f.FullName,$t)
if($LargeTeam){
    $file=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\scenarios\tactical\coop_qa_battle_batch_scene.nut')
    $terrain=[IO.File]::ReadAllText($file.FullName).Replace([string][char]13,'')
    $terrain=Exact $terrain '            local target=null, dirFound=null;' '            local target=null, dirFound=null, qaRange=(i==1 || i==11)?3:steps[i].Spec.Range;'
    $terrain=Exact $terrain 'hops<steps[i].Spec.Range' 'hops<qaRange'
    $terrain=Exact $terrain 'player.getDistanceTo(spot)==steps[i].Spec.Range' 'player.getDistanceTo(spot)==qaRange'
    $terrain=Exact $terrain '        props.Initiative=step.Initiative;' ('        props.Initiative=step.Initiative;'+[char]10+'        if(step.Owner!="enemy") props.Stamina=140;')
    [IO.File]::WriteAllText($file.FullName,$terrain)
}else{
$layout=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\scenarios\tactical\coop_campaign_battle_qa.nut')
for($n=$layout;$n;$n=if($n -is [IO.FileInfo]){$n.Directory}else{$n.Parent}){if($n.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected trial layout'}}
$terrain=[IO.File]::ReadAllText($layout.FullName).Replace([string][char]13,'')
$terrain=Exact $terrain 'local x = side == 0 ? (i == 0 ? 9 : 11)' 'local x = side == 0 ? (i == 0 ? 9 : (i == 1 ? 7 : 11))'
$terrain=Exact $terrain 'if (i == 0) actor.getBaseProperties().Initiative = side == 0 ? 235 : 165;' @"
                if (i == 0) actor.getBaseProperties().Initiative = side == 0 ? 235 : 165;
                if (side == 0 && i == 1) actor.getBaseProperties().Initiative = 220;
"@
[IO.File]::WriteAllText($layout.FullName,$terrain)
}
$sq=Get-Item -LiteralPath (Join-Path (Split-Path -Parent $PSScriptRoot) 'tools\bbros-v9\bin\sq.exe')
if((Get-FileHash -LiteralPath $sq.FullName).Hash -cne '9C56F6D0961BD602FCF2CFAEC045E8AD5BB1FDA4EBA774C8F119BC50AB42FC57'){throw 'Unexpected compiler'}
$tmp=Join-Path $r.Parent.FullName ('both-role-buttons-'+[guid]::NewGuid().ToString('N')+'.cnut')
try{
    $o=& $sq.FullName -c -o $tmp $f.FullName 2>&1 | Out-String
    if(!(Test-Path -LiteralPath $tmp -PathType Leaf) -or $o -match 'Error'){throw $o}
}finally{if(Test-Path -LiteralPath $tmp -PathType Leaf){Remove-Item -LiteralPath $tmp}}
'BB_COOP_BOTH_ROLE_BUTTONS_GAME_STAGE=PASS'
