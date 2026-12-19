[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[ValidateSet('DaggerMasteryGuestStab','DaggerMasteryStab','DaggerMasteryDeathblow','DaggerMasteryPuncture','Puncture','Hammer','CrushArmor','Impale','Strike','Prong','Flail','Lash','PolehammerBatter','DemolishArmor','Crumble','Deathblow','OverheadStrike','Cleave','Decapitate','Pound','KnockOut')][string]$Case='Puncture',[ValidatePattern('^[A-F0-9]{64}$')][string]$GuestBridgeSha256,[switch]$ApproachSeed,[switch]$LethalWitness,[switch]$TwinDaggerWitness,[ValidateSet('main','off')][string]$TwinFirst,[switch]$TwinCallback,[switch]$TwinCallbackGuest,[switch]$TwinDomCallback,[switch]$TwinRestoreProbe,[switch]$TwinEquipOrderProbe,[switch]$DryRun)
if($TwinFirst){$TwinDaggerWitness=$true}
if($TwinCallbackGuest -or $TwinDomCallback -or $TwinRestoreProbe -or $TwinEquipOrderProbe){$TwinCallback=$true}
if($TwinEquipOrderProbe -and ($TwinCallbackGuest -or $TwinDomCallback -or $TwinRestoreProbe)){throw "Separate host-only scoped equipment pilot"}
if($TwinCallback -and (!$TwinFirst -or $GuestBridgeSha256)){throw "Callback pilot needs a paired case and only its exact transport"}
if($LethalWitness -and $Case -cne 'Decapitate'){throw 'Only the Decapitate fixture may use the lethal witness'}
if($TwinDaggerWitness -and $Case -cne 'DaggerMasteryStab'){throw 'Twin dagger witness is strict host dagger mastery only'}
$FromWorldGear=$true
$author=if($TwinCallbackGuest -or $GuestBridgeSha256 -or $Case -ceq 'DaggerMasteryGuestStab'){'party_B'}else{'party_A'}
$spec=& (Join-Path $PSScriptRoot 'get_bbcoop_direct_weapon_case_qa.ps1') -Case $Case
$skill=$spec.Skill
$weapon=$spec.Weapon
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Name -cne 'role-qa' -or $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'This direct stock weapon bench only runs in an isolated disposable role.'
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
    if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw "Missing exact direct stock weapon bench seam: $a"}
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
$gearPath=Join-Path $r.Parent.Parent.Parent.Parent.Parent.FullName 'local\coop-campaign-1.5.0.15\scoped-v9-direct-gear-preview.marker'
$packaged=Test-Path -LiteralPath $gearPath
if($packaged -and [IO.File]::ReadAllText((Get-PlainFile $gearPath).FullName).Trim() -cne 'BB-COOP-DIRECT-GEAR-QA-1'){throw 'Invalid packaged direct gear marker'}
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
$scene=One $scene 'this.Tactical.getTileSquare(12,15).removeObject();' '        local benchStart=null, benchTarget=null;
        foreach(testRow in this.m.Rows)
            if(testRow.Company=="__BENCH_AUTHOR__" && testRow.Slot==1) benchStart=testRow.Actor.getTile();
        if(benchStart==null) throw "BB_COOP_DIRECT_WEAPON_BENCH_NO_AUTHOR";
        for(local dir=0;dir<6;++dir)
        {
            if(!benchStart.hasNextTile(dir)) continue;
            local candidate=benchStart.getNextTile(dir);
            if(candidate==null || candidate.IsOccupiedByActor ||
                this.Math.abs(candidate.Level-benchStart.Level)>1) continue;
            if(__STOCK_RANGE__==1){benchTarget=candidate;break;}
            for(local tap=0;tap<6;++tap)
            {
                if(!candidate.hasNextTile(tap)) continue;
                local far=candidate.getNextTile(tap);
                if(far!=null && !far.IsOccupiedByActor && benchStart.getDistanceTo(far)==2 &&
                    this.Math.abs(far.Level-benchStart.Level)<=1){benchTarget=far;break;}
            }
            if(benchTarget!=null) break;
        }
        if(benchTarget==null) throw "BB_COOP_DIRECT_WEAPON_BENCH_NO_ADJACENT_CELL";
        benchTarget.removeObject();'
$scene=One $scene 'local enemy = this.Tactical.spawnEntity("scripts/entity/tactical/enemies/coop_scoped_departure_thug",12,15-12/2);' '        local benchCoords=benchTarget.SquareCoords;
        local enemy=this.Tactical.spawnEntity("scripts/entity/tactical/enemies/coop_scoped_departure_thug",
            benchCoords.X,benchCoords.Y-benchCoords.X/2);
        if(enemy!=null && benchStart.getDistanceTo(enemy.getTile())!=__STOCK_RANGE__)
            throw "BB_COOP_DIRECT_WEAPON_BENCH_BAD_ADJACENCY";'
if(!$FromWorldGear){$t=One $t 'AllowRetreat=!raid,AllowBoundedCrossbow=true,AllowKitActions=true,RecoverRaidAI=raid}' 'AllowRetreat=!raid,AllowBoundedCrossbow=true,AllowKitActions=true,RecoverRaidAI=raid,AllowSplitMan=!raid}'}
$a='				state.Enemies <- enemies;'
$t=One $t $a ($a+"`n"+'                foreach(r in roster)
                {
                    if(r.Company!="__BENCH_AUTHOR__" || r.Slot!=1) continue;
                    local actor=r.Actor;
                    local equip=function(a){
                        local inv=a.getItems(), main=inv.getItemAtSlot(this.Const.ItemSlot.Mainhand),
                            off=inv.getItemAtSlot(this.Const.ItemSlot.Offhand);
                        return (off==null || inv.unequip(off)) && (main==null || inv.unequip(main)) &&
                            inv.equip(this.new("scripts/items/weapons/__STOCK_WEAPON__")) &&
                            a.getSkills().hasSkill("__STOCK_SKILL__");
                    }.bindenv(this);
                    if(!equip(actor)) throw "BB_COOP_DIRECT_WEAPON_BENCH_NO_GREATAXE";
                    if(state.Role=="__BENCH_AUTHOR__")
                    {
                        local worldActor=this.World.getPlayerRoster().getAll()[0];
                        if(worldActor==actor || worldActor.getID()!=r.WorldActorId || !equip(worldActor))
                            throw "BB_COOP_DIRECT_WEAPON_BENCH_NO_MATCHING_WORLD_WEAPON";
                    }
                    // A skilled test fighter makes the positive case likely;
                    // the engine still resolves the actual stock hit chance.
                    actor.getBaseProperties().MeleeSkill=115;
                    actor.getSkills().update();
                    state.DirectWeaponBench <- {Actor=actor,Done=false,Warned=false};
                }
                if(!("DirectWeaponBench" in state) || enemies.len()==0) throw "BB_COOP_DIRECT_WEAPON_BENCH_NO_TARGET";
                local foe=enemies[0].Actor, inv=foe.getItems();
                if(!inv.equip(this.new("scripts/items/armor/mail_hauberk")) ||
                    !inv.equip(this.new("scripts/items/helmets/closed_flat_top_helmet")))
                    throw "BB_COOP_DIRECT_WEAPON_BENCH_NO_ARMOR";')
$a='							foreach(skill in ["actives.thrust","actives.chop","actives.slash","actives.stab"])'
$t=One $t $a '                            local bench=state.DirectWeaponBench;
                            if(!bench.Done && bench.Actor==current && state.Role=="__BENCH_AUTHOR__")
                            {
                                local id="__STOCK_SKILL__";
                                foreach(row in state.Enemies)
                                {
                                    if(!row.Actor.isAlive() || !row.Actor.isPlacedOnMap()) continue;
                                    local cell=row.Actor.getTile(), req=controls.query(current,current,1,cell,id);
                                    if(controls.proposal("melee",req,this.Tactical,this.Const)==null) continue;
                                    this.setActionStateBySkill(current,current.getSkills().getSkillByID(id));
                                    this.executeEntitySkill(current,cell);
                                    if(controls.pending()==null) throw "BB_COOP_DIRECT_WEAPON_BENCH_REJECTED_INPUT";
                                    this.logInfo("BB_COOP_DIRECT_WEAPON_STOCK_INPUT role="+state.Role+" skill="+id);
                                    sent=true;break;
                                }
                                if(!sent && !bench.Warned)
                                {
                                    this.logWarning("BB_COOP_DIRECT_WEAPON_BENCH_NO_ELIGIBLE_TARGET");
                                    bench.Warned=true;
                                }
                            }
							foreach(skill in sent || !bench.Done ? [] : ["__STOCK_SKILL__","actives.thrust","actives.chop","actives.slash","actives.stab"])'
$a='					if (outcome != null)'
$t=One $t $a ('                    if(outcome!=null && outcome.Kind=="melee" &&
                       outcome.Order.Query.Skill=="__STOCK_SKILL__" && !state.DirectWeaponBench.Done)
                    {
                        local p=outcome.After, q=outcome.Order.Before;
                        state.DirectWeaponBench.Done=true;
                        this.logInfo("BB_COOP_DIRECT_WEAPON_BENCH_RESULT role="+state.Role+
                            " skill=__STOCK_SKILL__ effect="+p.WeaponEffect+" head="+q.Head+":"+p.Head+
                            " body="+q.Body+":"+p.Body+" hp="+q.HP+":"+p.HP+" ap="+p.AP+" fat="+p.Fat);
                    }'+"`n"+$a)
if($LethalWitness){
    $setup='throw "BB_COOP_DIRECT_WEAPON_BENCH_NO_ARMOR";'
    $t=One $t $setup @'
                    throw "BB_COOP_DIRECT_WEAPON_BENCH_NO_ARMOR";
                foe.setHitpoints(1);
                if(foe.getHitpoints()!=1 || !foe.isAlive())
                    throw "BB_COOP_DECAPITATE_LETHAL_FIXTURE";
'@
    & (Join-Path $PSScriptRoot 'test_bbcoop_decapitate_trace_qa.ps1') -Mod $r.FullName -DryRun:$DryRun | Out-Host
}
if($Case -ceq 'KnockOut'){
    $t=One $t 'actor.getBaseProperties().MeleeSkill=115;' @"
                    actor.getBaseProperties().MeleeSkill=115;
                    local maceSkills=actor.getSkills();
                    if(!maceSkills.hasSkill("perk.mastery.mace"))
                        maceSkills.add(this.new("scripts/skills/perks/perk_mastery_mace"));
                    maceSkills.update();
                    if(!actor.getCurrentProperties().IsSpecializedInMaces)
                        throw "BB_COOP_KNOCKOUT_FIXTURE_NO_MACE_MASTERY";
"@
}
if($Case -cin @('Cleave','KnockOut')){
    $armor=@'
                if(!inv.equip(this.new("scripts/items/armor/mail_hauberk")) ||
                    !inv.equip(this.new("scripts/items/helmets/closed_flat_top_helmet")))
                    throw "BB_COOP_DIRECT_WEAPON_BENCH_NO_ARMOR";
'@
    $health=@'
                foe.getBaseProperties().Hitpoints=150;
                foe.getSkills().update();
                foe.setHitpoints(150);
                if(foe.getHitpoints()!=150 || foe.getSkills().hasSkill("__DIRECT_STATUS__"))
                    throw "BB_COOP_DIRECT_STATUS_BAD_TARGET_PRESTATE";
'@
    $t=One $t $armor $health
    $line='                        state.DirectWeaponBench.Done=true;'
    $with=@'
                        local effected=q.Target;
                        this.logInfo("BB_COOP_DIRECT_STATUS_DIAGNOSTIC role="+state.Role+" skill=__STOCK_SKILL__"+
                            " hp="+q.HP+":"+p.HP+" head="+q.Head+":"+p.Head+" body="+q.Body+":"+p.Body+
                            " alive="+(effected!=null && effected.isAlive())+" immune="+
                            (effected!=null && "__DIRECT_STATUS__"=="effects.stunned" && effected.getCurrentProperties().IsImmuneToStun));
                        if(effected==null || !effected.isAlive() || !effected.getSkills().hasSkill("__DIRECT_STATUS__"))
                            throw "BB_COOP_DIRECT_STATUS_NOT_APPLIED";
                        this.logInfo("BB_COOP_DIRECT_STOCK_STATUS role="+state.Role+" effect=__DIRECT_STATUS__");
                        state.DirectWeaponBench.Done=true;
'@
    $t=One $t $line $with
    $t=$t.Replace('__DIRECT_STATUS__',$(if($Case -ceq 'Cleave'){'effects.bleeding'}else{'effects.stunned'}))
}
if(!$FromWorldGear){$t=One $t 'skill == "actives.shoot_bolt" || skill == "actives.bash"' 'skill == "actives.shoot_bolt" || skill == "__STOCK_SKILL__" || skill == "actives.bash"'}
if($FromWorldGear){
    $t=One $t 'if(!equip(actor)) throw "BB_COOP_DIRECT_WEAPON_BENCH_NO_GREATAXE";' @'
                    local axe=actor.getItems().getItemAtSlot(this.Const.ItemSlot.Mainhand);
                    if(axe==null || axe.getID()!="__STOCK_WEAPON_ID__" || !actor.getSkills().hasSkill("__STOCK_SKILL__"))
                        throw "BB_COOP_DIRECT_WEAPON_IMPORTED_GEAR_REFUSED";
                    this.logInfo("BB_COOP_DIRECT_WEAPON_RESTORED_FROM_WORLD role="+state.Role);
'@
    $t=One $t 'if(worldActor==actor || worldActor.getID()!=r.WorldActorId || !equip(worldActor))' @'
                        local original=worldActor.getItems().getItemAtSlot(this.Const.ItemSlot.Mainhand);
                        if(worldActor==actor || worldActor.getID()!=r.WorldActorId || original==null ||
                            original==axe || original.getID()!="__STOCK_WEAPON_ID__")
'@
    $sourceWorld=One $sourceWorld '				local captureProbe = rm.captureLocal(roster);' @'
                if(_root.coopNativeLocalPartyId()=="__BENCH_AUTHOR__" && !("CoopDirectWeaponWorldGrant" in _root))
                {
                    local ar=roster.getAll()[0], inv=ar.getItems(), main=inv.getItemAtSlot(this.Const.ItemSlot.Mainhand),
                        off=inv.getItemAtSlot(this.Const.ItemSlot.Offhand);
                    if((off!=null && !inv.unequip(off)) || (main!=null && !inv.unequip(main)) ||
                       !inv.equip(this.new("scripts/items/weapons/__STOCK_WEAPON__")))
                        throw "BB_COOP_DIRECT_WEAPON_WORLD_GEAR_REFUSED";
                    _root.CoopDirectWeaponWorldGrant<-true;
                }
				local captureProbe = rm.captureLocal(roster);
'@
}
if($packaged){
    if([regex]::Matches($t,'AllowDirectGear=!raid').Count -ne 1){throw 'Installed direct gear is not enabled'}
}else{$t=One $t 'AllowSplitMan=!raid}' 'AllowSplitMan=!raid,AllowDirectGear=!raid}'}
if($Case -ceq 'Lash'){
    $snap='					if (outcome != null)'
    $morale=@"
                    if(outcome!=null)
                    {
                        if(!("BBDiagnosticMoraleOrder" in state)) state.BBDiagnosticMoraleOrder<-0;
                        ++state.BBDiagnosticMoraleOrder;
                        local rowData=[], group=state.Driver.m.Controls.m.Ctx.Rows;
                        local describe=function(a){
                            if(a==null || !a.isAlive() || !a.isPlacedOnMap()) return "dead";
                            local xy=a.getTile().SquareCoords;
                            return a.getMoraleState()+","+a.getHitpoints()+","+a.getFatigue()+","+xy.X+","+xy.Y;
                        };
                        foreach(r in group) rowData.push(r.Company+":"+r.Slot+"="+describe(r.Actor));
                        foreach(r in state.Enemies) rowData.push("E:"+r.Slot+"="+describe(r.Actor));
                        local snapOut="";
                        foreach(row in rowData) snapOut+=";"+row;
                        this.logInfo("BB_COOP_MORALE_WITNESS role="+state.Role+" order="+state.BBDiagnosticMoraleOrder+
                            " kind="+outcome.Kind+" epoch="+root.CoopTacticalOwnership.m.LastEpoch+snapOut);
                    }
					if (outcome != null)
"@
    $t=One $t $snap $morale.TrimEnd()
}
$t=$t.Replace('__STOCK_SKILL__',$skill).Replace('__STOCK_WEAPON_ID__',$spec.ItemId).
    Replace('__STOCK_WEAPON__',$weapon)
$sourceWorld=$sourceWorld.Replace('__STOCK_WEAPON__',$weapon)
$scene=$scene.Replace('__STOCK_RANGE__',[string]$spec.Range).Replace('__BENCH_AUTHOR__',$author)
$t=$t.Replace('__BENCH_AUTHOR__',$author)
$sourceWorld=$sourceWorld.Replace('__BENCH_AUTHOR__',$author)
$kit=Get-PlainFile (Join-Path $r.FullName 'scripts\coop_tactical_starter_kit.nut')
$kitText=[IO.File]::ReadAllText($kit.FullName).Replace([string][char]13,'')
if($packaged){
    if(!$kitText.Contains('"weapons/greataxe", "weapons/dagger", "weapons/warhammer",')){throw 'Installed direct gear kit paths missing'}
}else{$kitText=One $kitText '"weapons/greataxe",' '"weapons/greataxe", "weapons/dagger", "weapons/warhammer",'}
foreach($name in @('coop_scoped_direct_weapon_proof.nut','coop_scoped_player_controls.nut',
    'coop_scoped_melee_order.nut','coop_scoped_action_channel.nut')+$(if($TwinCallback){@('coop_scoped_battle_driver.nut')}else{@()})){
    $dst=Join-Path $r.FullName ('scripts\'+$name)
    if(Test-Path -LiteralPath $dst){$null=Get-PlainFile $dst}
    $src=Get-PlainFile (Join-Path $PSScriptRoot ('src\scripts\'+$name))
    $files[$dst]=[IO.File]::ReadAllBytes($src.FullName)
}
if($packaged){
    # The disposable combined kit predates the separately verified Berserk fix.
    # Retain exactly that reviewed delta for late staging into both roles only.
    $reviewed=@{
        'coop_scoped_player_controls.nut'=@('C8D81D4C185A30BF35394F6DA70EAE55FBDCA2EF86FBD7246BBB8C50B8C69DAC','A500BAD1C9FE1571654CB083F79A5C4418EAA5C41FAB1B10278AC86E88D98399')
        'coop_scoped_melee_order.nut'=@('277FC4B4ECC434F3A3CAFDB768E8F4C1840D30E5131E36C9419C46783D1C5604','C524F981407153B438A19C2E604A6C885A5B3A407F939C980972E1859892EF4A')
    }
    $dynamicPins=@{
        'coop_scoped_melee_order.nut'=@('C524F981407153B438A19C2E604A6C885A5B3A407F939C980972E1859892EF4A','F5B11167547D6A99E3F1FEDB33BABF6A3FA81AEC7A8E650ED53059DE7C9A2322')
        'coop_scoped_player_controls.nut'=@('A500BAD1C9FE1571654CB083F79A5C4418EAA5C41FAB1B10278AC86E88D98399','500E4F33C9D1FF9A2E8C53824B0CD56ED1A6DA59735C3C87B10487C2F235E1A6')
        'coop_scoped_action_channel.nut'=@('7A16DD109CD9BB719E4628A5F06D159A0237DE6E77C7D06BBE1DFD8F68124B2D','7996EAA1EDECD467F398B131CFB545C9223560AA2A7EDCFFAECA871CA92BEA6E')
        'coop_scoped_battle_driver.nut'=@('5234CFC83463890A186856E5F0D314BCCD32D7B9FB0F96A45C0F55232A6ED1F2','85C6806EED6906BA6ED90840DCA23B8119A3634BD2B1294193D8F30EC6CB1554')
    }
    foreach($dst in @($files.Keys)){
        $actual=Get-PlainFile $dst
        $old=(Get-FileHash -LiteralPath $actual.FullName).Hash
        $new=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([byte[]]$files[$dst]))
        if($old -ceq $new){$files.Remove($dst);continue}
        if($TwinCallback -and $dynamicPins.ContainsKey($actual.Name)){
            $pin=$dynamicPins[$actual.Name]
            if($old -cne $pin[0] -or $new -cne $pin[1]){throw "Unexpected callback module $($actual.Name) $old $new"}
            continue
        }
        if($TwinFirst -and $actual.Name -ceq 'coop_scoped_melee_order.nut' -and
            $old -cin @('C524F981407153B438A19C2E604A6C885A5B3A407F939C980972E1859892EF4A',
                '277FC4B4ECC434F3A3CAFDB768E8F4C1840D30E5131E36C9419C46783D1C5604') -and
            $new -ceq 'A1F10DE16F0ABA60844E1E73D063F0C5634404314F8B313B1C088F22BB582E21'){continue}
        $pair=$reviewed[$actual.Name]
        if($null -eq $pair -or $old -cne $pair[0] -or $new -cne $pair[1]){
            throw "Installed direct gear module differs: $($actual.Name)"
        }
    }
}
if(($spec.Expanded -or $GuestBridgeSha256) -and !$packaged){throw 'Expanded direct scenarios require the combined installed fixture'}
if($Case -cin @('DaggerMasteryGuestStab','DaggerMasteryStab','DaggerMasteryDeathblow','DaggerMasteryPuncture')){
    $perkDst=Get-PlainFile (Join-Path $r.FullName 'scripts\coop_tactical_stock_perks.nut')
    $perkSrc=Get-PlainFile (Join-Path $PSScriptRoot 'src\scripts\coop_tactical_stock_perks.nut')
    if(![IO.File]::ReadAllText($perkSrc.FullName).Contains('Id="perk.mastery.dagger"')){throw 'Dagger mastery patch missing'}
    $files[$perkDst.FullName]=[IO.File]::ReadAllBytes($perkSrc.FullName)
    $sourceWorld=One $sourceWorld '_root.CoopDirectWeaponWorldGrant<-true;' @"
                    local mastery=this.new("scripts/skills/perks/perk_mastery_dagger");
                    if(!ar.getSkills().hasSkill(mastery.getID())) ar.getSkills().add(mastery);
                    ar.getSkills().update();
                    _root.CoopDirectWeaponWorldGrant<-true;
"@
    $t=One $t 'state.DirectWeaponBench <- {Actor=actor,Done=false,Warned=false};' @"
                    local daggerAction=actor.getSkills().getSkillByID("$skill");
                    if(!actor.getSkills().hasSkill("perk.mastery.dagger") || daggerAction==null ||
                       daggerAction.getActionPointCost()!=3 || daggerAction.getCostString().find("3 AP") == null)
                        throw "BB_COOP_DAGGER_MASTERY_NOT_PROJECTED";
                    state.DirectWeaponBench <- {Actor=actor,Done=false,Warned=false};
"@
    if($Case -cin @('DaggerMasteryGuestStab','DaggerMasteryStab')){
        $t=One $t '+p.WeaponEffect+" head="' '+(p.Head<q.Head || p.Body<q.Body ? "ARMOR" : p.HP<q.HP ? "HP" : "NO_DAMAGE")+" head="'
    }
    $t=One $t 'local p=outcome.After, q=outcome.Order.Before;' @"
                        local p=outcome.After, q=outcome.Order.Before;
                        if(q.AP-p.AP!=3) throw "BB_COOP_DAGGER_MASTERY_WRONG_DEBIT";
                        this.logInfo("BB_COOP_DAGGER_MASTERY_DEBIT role="+state.Role+" from="+q.AP+" to="+p.AP+" fee=3");
"@
}
if($TwinDaggerWitness){
    $t=One $t 'state.DirectWeaponBench <- {Actor=actor,Done=false,Warned=false};' @'
                    local handSlots=this.Const.ItemSlot, bag=actor.getItems(), secondary=bag.getItemAtSlot(handSlots.Offhand);
                    local testDagger=this.new("scripts/items/weapons/dagger"), root=this.getroottable();
                    if(testDagger==null || "CoopTwinDaggerWitnessActor" in root || (secondary!=null && !bag.unequip(secondary)))
                        throw "BB_COOP_TWIN_DAGGER_FIXTURE_REFUSED";
                    testDagger.m.SlotType=handSlots.Offhand;
                    root.CoopTwinDaggerWitnessActor <- actor.getID();
                    local equipped=false;
                    try { equipped=bag.equip(testDagger); }
                    catch(e){delete root.CoopTwinDaggerWitnessActor;throw e;}
                    delete root.CoopTwinDaggerWitnessActor;
                    if(!equipped) throw "BB_COOP_TWIN_DAGGER_EQUIP_REFUSED";
                    local origin=this.new("scripts/coop_dual_melee_origin"),
                        proof=this.new("scripts/coop_ability_origin");
                    local rule=@(hand,item,id) item.getID()=="weapon.dagger" && id=="actives.stab";
                    local first=origin.hand(actor,handSlots,"main","actives.stab",proof,rule),
                        second=origin.hand(actor,handSlots,"off","actives.stab",proof,rule);
                    local count=actor.getSkills().getAllSkillsByID("actives.stab").len(),
                        firstCost=first==null ? -1 : first.Skill.getActionPointCost(),
                        secondCost=second==null ? -1 : second.Skill.getActionPointCost();
                    local valid=first!=null && second!=null && first.Item!=second.Item &&
                        first.Skill!=second.Skill && second.Item==testDagger && firstCost==3 && secondCost==3;
                    this.logInfo("BB_COOP_TWIN_DAGGER_CANDIDATES role="+state.Role+
                        " count="+count+" ap="+firstCost+","+secondCost);
                    if(!bag.unequip(testDagger) || (secondary!=null && !bag.equip(secondary)) ||
                        actor.getSkills().getAllSkillsByID("actives.stab").len()!=1 ||
                        origin.hand(actor,handSlots,"main","actives.stab",proof,rule)==null)
                        throw "BB_COOP_TWIN_DAGGER_CLEANUP_REFUSED";
                    if(!valid) throw "BB_COOP_TWIN_DAGGER_DISTINCT_ACTION_REFUSED";
                    this.logInfo("BB_COOP_TWIN_DAGGER_NATIVE_SLOTS role="+state.Role+" slots=main,off ap=3,3 cleanup=true");
                    state.DirectWeaponBench <- {Actor=actor,Done=false,Warned=false};
'@
    if($TwinFirst){
        $cleanup=@'
                    if(!bag.unequip(testDagger) || (secondary!=null && !bag.equip(secondary)) ||
                        actor.getSkills().getAllSkillsByID("actives.stab").len()!=1 ||
                        origin.hand(actor,handSlots,"main","actives.stab",proof,rule)==null)
                        throw "BB_COOP_TWIN_DAGGER_CLEANUP_REFUSED";
                    if(!valid) throw "BB_COOP_TWIN_DAGGER_DISTINCT_ACTION_REFUSED";
                    this.logInfo("BB_COOP_TWIN_DAGGER_NATIVE_SLOTS role="+state.Role+" slots=main,off ap=3,3 cleanup=true");
'@
        $replace=@'
                    if(!valid || "CoopTwinPairOrder" in root) throw "BB_COOP_TWIN_DAGGER_DISTINCT_ACTION_REFUSED";
                    local resolve=function(hand){return origin.hand(actor,handSlots,hand,"actives.stab",proof,rule);};
                    root.CoopTwinPairOrder <- {Actor=actor.getID(),First="__TWIN_FIRST__",Resolve=resolve,Bag=bag,
                        Extra=testDagger,Prior=secondary};
'@
        $t=One $t $cleanup $replace.Replace('__TWIN_FIRST__',$TwinFirst)
        $t=One $t 'state.DirectWeaponBench.Done=true;' @'
                        state.DirectWeaponBench.Done=true;
                        local root=this.getroottable();
                        if(!("TwinResult" in q) || !("CoopTwinPairOrder" in root))
                            throw "BB_COOP_TWIN_SEQUENCE_NOT_WITNESSED";
                        local w=q.TwinResult, kit=root.CoopTwinPairOrder;
                        if(w.Second=="SKIP" || w.APBefore-w.AfterSecond!=3 ||
                            !kit.Bag.unequip(kit.Extra) || (kit.Prior!=null && !kit.Bag.equip(kit.Prior)))
                            throw "BB_COOP_TWIN_SEQUENCE_OR_CLEANUP_REFUSED";
                        delete root.CoopTwinPairOrder;
                        this.logInfo("BB_COOP_TWIN_DAGGER_SEQUENCE role="+state.Role+" first="+w.FirstSlot+
                            " second="+w.SecondSlot+" hits="+w.First+","+w.Second+
                            " ap="+w.APBefore+","+w.AfterFirst+","+w.AfterSecond+" cleanup=true");
'@
    }
    & (Join-Path $PSScriptRoot 'test_bbcoop_twin_dagger_slots_qa.ps1') -Mod $r.FullName -DryRun:$DryRun | Out-Host
}
if($TwinCallback){
    if($TwinCallbackGuest){
        $devBuild=Join-Path (Split-Path -Parent $PSScriptRoot) 'coop-campaign-1.5.0.15-build'
        $dual=Get-PlainFile (Join-Path $devBuild 'dual-hand-native-qa-5ec875588115413bb88826eabc23fbc9\Debug\bb-coop-bridge.dll')
        if((Get-FileHash -LiteralPath $dual.FullName).Hash -cne '6F08B11798404DC1697DA9A76C98BC1CBC9B9A84ED4F91D54CCF84258EE51CD5'){
            throw 'Unexpected dual hand transport build'
        }
        $roleBridge=Get-PlainFile (Join-Path $r.Parent.FullName 'bb-coop-bridge.dll')
        $files[$roleBridge.FullName]=[IO.File]::ReadAllBytes($dual.FullName)
    }
    $gen=Join-Path $PSScriptRoot 'test_bbcoop_dual_actionbar_native_qa.ps1'
    $bar=& $gen -SourceRoot $r.FullName -Kind Bar
    $t=& $gen -SourceRoot $r.FullName -Kind State -ReviewedText $t
    $t=One $t 'if(w.Second=="SKIP" || w.APBefore-w.AfterSecond!=3 ||' ('if(w.Second=="SKIP") this.logWarning("BB_COOP_DUAL_TWIN_RESULT_DIAG role="+state.Role+" first="+w.First+" skip="+w.SkipReason);'+"`n                        "+'if(w.Second=="SKIP" || w.APBefore-w.AfterSecond!=3 ||')
    $barPath=Join-Path $r.FullName 'scripts\ui\screens\tactical\modules\turn_sequence_bar\turn_sequence_bar.nut'
    $files[$barPath]=[Text.Encoding]::UTF8.GetBytes($bar)
    $gate='if(!bench.Done && bench.Actor==current && state.Role=="'+$author+'")'
    $wait=@"
if(!bench.Done && bench.Actor==current && state.Role=="$author" && this.isInputLocked() && !("Waited" in bench))
                            {
                                bench.Waited <- true;
                                this.logInfo("BB_COOP_DUAL_WAITING_FOR_INPUT role="+state.Role+" raw="+this.m.IsInputLocked+
                                    " camera="+this.Tactical.CameraDirector.isInputAllowed());
                            }
                            if(!bench.Done && bench.Actor==current && state.Role=="$author" && this.isInputLocked())
                                sent=true;
                            if(!bench.Done && bench.Actor==current && state.Role=="$author" && !this.isInputLocked())
"@
    $t=One $t $gate $wait
    $t=One $t ('First="'+$TwinFirst+'",Resolve=resolve,Bag=bag,') 'First=null,DynamicHand=true,Resolve=resolve,Bag=bag,'
    $t=One $t 'if(controls.proposal("melee",req,this.Tactical,this.Const)==null) continue;' ('if(req==null) continue; req.FirstHand <- "'+$TwinFirst+'"; if(controls.proposal("melee",req,this.Tactical,this.Const)==null) continue;')
    $t=One $t 'this.setActionStateBySkill(current,current.getSkills().getSkillByID(id));' @'
this.Tactical.TurnSequenceBar.onEntitySkillClicked({entityId=current.getID(),skillId=id,coopHand="__CALLBACK__"});
                                    local chosen=this.coopQaSelectedTwinHand(current);
                                    if(chosen==null || chosen.Slot!="__CALLBACK__")
                                    {
                                        local bar=this.Tactical.TurnSequenceBar, c=bar.getActiveEntity(), ui=bar.coopQaTwinPanel(current);
                                        local hand=ui==null ? null : ui.Model.resolveClick(id,"__CALLBACK__",ui.Resolve,ui.Plan);
                                        this.logInfo("BB_COOP_DUAL_CALLBACK_DIAG role="+state.Role+" activeSame="+(c==current)+
                                            " canInput="+this.coopCanLocalInput(current)+" locked="+this.isInputLocked()+
                                            " listener="+(bar.m.OnEntitySkillClickedListener!=null)+
                                            " ui="+(ui!=null)+" hand="+(hand!=null)+" canUse="+(hand!=null && hand.Skill.isUsable())+
                                            " afford="+(hand!=null && hand.Skill.isAffordable())+
                                            " stamp="+this.coopQaTwinStamp()+" state="+this.m.CurrentActionState);
                                        throw "BB_COOP_DUAL_NATIVE_CALLBACK_NOT_SELECTED";
                                    }
                                    this.logInfo("BB_COOP_DUAL_NATIVE_CALLBACK=PASS hand="+chosen.Slot);
'@.Replace('__CALLBACK__',$TwinFirst)
    if($TwinEquipOrderProbe){
        $t=One $t 'EnemyFallRecovery=true,Enemies=enemies' 'EnemyFallRecovery=true,AllowOffhandDagger=true,Enemies=enemies'
        $e='Extra=testDagger,Prior=secondary};'
        $t=One $t $e @'
Extra=testDagger,Prior=secondary};
                    local free=-1;
                    for(local n=0;n<bag.getUnlockedBagSlots();++n)
                        if(bag.getItemAtBagSlot(n)==null){free=n;break;}
                    if(free<0 || !this.new("scripts/coop_dual_dagger_bag").toBag(bag,free,testDagger,handSlots))
                        throw "BB_COOP_OFFHAND_EQUIP_SEED_REFUSED";
                    state.CoopTwinEquipIndex <- free;
                    state.CoopTwinEquipDone <- false;

'@
        $entry='local bench=state.DirectWeaponBench;'
        $t=One $t $entry @'
local bench=state.DirectWeaponBench;
                            if(!bench.Done && bench.Actor==current && state.Role=="party_A" && !state.CoopTwinEquipDone)
                            {
                                sent=true;
                                if(!this.isInputLocked())
                                    state.Driver.submit("off-equip",current,null,state.CoopTwinEquipIndex,this.Tactical,this.Const);
                            }
'@
        $gate='if(!bench.Done && bench.Actor==current && state.Role=="party_A" && !this.isInputLocked())'
        $t=One $t $gate 'if(!bench.Done && bench.Actor==current && state.Role=="party_A" && !this.isInputLocked() && state.CoopTwinEquipDone)'
        $t=One $t 'this.coopRefreshKitAction(outcome);' @'
this.coopRefreshKitAction(outcome);
                    if(outcome!=null && outcome.Kind=="off-equip")
                    {
                        local pa=outcome.After, witness=root.CoopTwinPairOrder;
                        if(state.CoopTwinEquipDone || pa.Charged<=0 || pa.BaseAP-pa.AP!=pa.Charged ||
                           witness.Bag.getItemAtSlot(this.Const.ItemSlot.Offhand)!=witness.Extra ||
                           witness.Bag.getItemAtBagSlot(state.CoopTwinEquipIndex)!=null)
                            throw "BB_COOP_OFFHAND_EQUIP_NATIVE_PROOF_REFUSED";
                        state.CoopTwinEquipDone=true;
                        this.logInfo("BB_COOP_OFFHAND_EQUIP_NATIVE=PASS role="+state.Role+
                            " ap="+pa.BaseAP+","+pa.AP+" cost="+pa.Charged);
                    }
'@
    }
    if($TwinRestoreProbe){
        $mark='Extra=testDagger,Prior=secondary};'
        $t=One $t $mark @'
Extra=testDagger,Prior=secondary};
                    // Isolated fixture roundtrip: the native item serializer and container deserializer
                    // run with the stock ordered values, without writing to any campaign save.
                    local writer={
                        Values=[],
                        writeBool=function(v){this.Values.push(v);},
                        writeU16=function(v){this.Values.push(v);},
                        writeF32=function(v){this.Values.push(v);},
                        writeU8=function(v){this.Values.push(v);}
                    };
                    testDagger.m.Condition=22.25;
                    testDagger.onSerialize(writer);
                    local reader={
                        Values=[bag.getUnlockedBagSlots(),1,handSlots.Offhand,testDagger.ClassNameHash],
                        At=0,
                        readBool=function(){return this.Values[this.At++];},
                        readU16=function(){return this.Values[this.At++];},
                        readF32=function(){return this.Values[this.At++];},
                        readU8=function(){return this.Values[this.At++];},
                        readI32=function(){return this.Values[this.At++];},
                        getMetaData=function(){return {getVersion=function(){return 58;}};}
                    };
                    reader.Values.extend(writer.Values);
                    if(!bag.unequip(testDagger)) throw "BB_COOP_DUAL_NATIVE_RESTORE_REMOVE_REFUSED";
                    root.CoopTwinRestoreWitnessActor <- actor.getID();
                    root.CoopTwinDaggerWitnessActor <- actor.getID();
                    try { bag.onDeserialize(reader); }
                    catch(e){delete root.CoopTwinRestoreWitnessActor;delete root.CoopTwinDaggerWitnessActor;throw e;}
                    delete root.CoopTwinRestoreWitnessActor;
                    delete root.CoopTwinDaggerWitnessActor;
                    local loaded=resolve("off");
                    if(loaded==null || loaded.Item==testDagger || loaded.Item.m.Condition!=22.25 || loaded.Item.getCondition()!=22 ||
                        reader.At!=reader.Values.len() || actor.getSkills().getAllSkillsByID("actives.stab").len()!=2)
                        throw "BB_COOP_DUAL_NATIVE_RESTORE_PROOF_REFUSED";
                    local free=-1;
                    for(local n=0;n<bag.getUnlockedBagSlots();++n)
                        if(bag.getItemAtBagSlot(n)==null){free=n;break;}
                    local transfer=this.new("scripts/coop_dual_dagger_bag");
                    if(free<0 || !transfer.toBag(bag,free,loaded.Item,handSlots) ||
                        bag.getItemAtBagSlot(free)!=loaded.Item || loaded.Item.getSlotType()!=handSlots.Mainhand)
                        throw "BB_COOP_DUAL_NATIVE_BAG_MOVE_REFUSED";
                    root.CoopTwinDaggerWitnessActor <- actor.getID();
                    local placed=false;
                    try{
                        placed=transfer.fromBag(bag,free,loaded.Item,handSlots,this.new("scripts/coop_dual_dagger_restore"));
                    }
                    catch(e){delete root.CoopTwinDaggerWitnessActor;throw e;}
                    delete root.CoopTwinDaggerWitnessActor;
                    local reequipped=resolve("off");
                    if(!placed || reequipped==null || reequipped.Item!=loaded.Item ||
                       reequipped.Item.m.Condition!=22.25 || bag.getItemAtBagSlot(free)!=null ||
                       actor.getSkills().getAllSkillsByID("actives.stab").len()!=2)
                        throw "BB_COOP_DUAL_NATIVE_BAG_REEQUIP_REFUSED";
                    this.logInfo("BB_COOP_DUAL_NATIVE_BAG_ROUNDTRIP=PASS role="+state.Role+" slot=off condition=22.25");
                    root.CoopTwinPairOrder.Extra=loaded.Item;
                    this.logInfo("BB_COOP_DUAL_NATIVE_RESTORE=PASS role="+state.Role+" slot=off condition=22.25");
'@
    }
    if($TwinDomCallback){
        $archive=Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'data\data_001.dat'
        $recipe=Join-Path $PSScriptRoot 'test_bbcoop_dual_actionbar_payload_qa.ps1'
        $js=& $recipe -DataArchive $archive -DomPilot
        $rel='ui\screens\tactical\modules\tactical_screen_turnsequencebar\turnsequencebar_module.js'
        $uiPath=Join-Path $r.FullName $rel
        if(Test-Path -LiteralPath $uiPath){throw 'Refuse replacing an existing QA UI asset'}
        $files[$uiPath]=[Text.Encoding]::UTF8.GetBytes($js)
        $t=One $t 'First=null,DynamicHand=true,Resolve=resolve,Bag=bag,' 'First=null,DynamicHand=true,DomPilot=true,Resolve=resolve,Bag=bag,'
        $call='this.Tactical.TurnSequenceBar.onEntitySkillClicked({entityId=current.getID(),skillId=id,coopHand="'+$TwinFirst+'"});'
        $source=@'
local bar=this.Tactical.TurnSequenceBar;
                                    local prior=this.coopQaSelectedTwinHand(current);
                                    if(prior==null)
                                    {
                                        local now=this.Time.getRealTimeF();
                                        if(!("DomRequested" in bench) || now-bench.DomRequested>0.4)
                                        {
                                            if("DomRequested" in bench) bench.DomRequested=now;
                                            else {
                                                bench.DomRequested <- now;
                                                bench.DomDeadline <- now+12.0;
                                                bar.updateEntity(current.getID());
                                                this.logInfo("BB_COOP_DUAL_DOM_REQUEST role="+state.Role+" hand=__DOM_HAND__");
                                            }
                                            if(now>bench.DomDeadline) throw "BB_COOP_DUAL_DOM_TIMEOUT";
                                            bar.m.JSHandle.asyncCall("coopQaTwinClick",{actor=current.getID(),hand="__DOM_HAND__"});
                                        }
                                        sent=true;break;
                                    }
'@
        $t=One $t $call $source.Replace('__DOM_HAND__',$TwinFirst)
    }
}
if($DryRun){'BB_COOP_DIRECT_WEAPON_OVERLAY_DRY=PASS no_write';return}
if(!$packaged){[IO.File]::WriteAllText($kit.FullName,$kitText)}
if($FromWorldGear){[IO.File]::WriteAllText($w.FullName,$sourceWorld)}
foreach($dst in $files.Keys){[IO.Directory]::CreateDirectory((Split-Path -Parent $dst))|Out-Null;[IO.File]::WriteAllBytes($dst,$files[$dst])}
[IO.File]::WriteAllText($f.FullName,$t)
[IO.File]::WriteAllText($sc.FullName,$scene)
if($spec.Expanded -or $GuestBridgeSha256){
    $opts=@{Mod=$r.FullName;DirectWeapons=$true;ReferenceWeapon=$spec.Weapon}
    if($ApproachSeed){$opts.ApproachSeed=$true}
    if($GuestBridgeSha256){$opts.GuestBridgeSha256=$GuestBridgeSha256}
    & (Join-Path $PSScriptRoot 'stage_bbcoop_weapon_perk_expansion_role_qa.ps1') @opts
}
'BB_COOP_DIRECT_WEAPON_OVERLAY_STAGE=PASS test_only'
