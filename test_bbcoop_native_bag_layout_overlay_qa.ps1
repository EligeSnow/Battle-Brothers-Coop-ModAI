[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$ExpandedBag,[switch]$InputsOnly,[switch]$DryRun)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only an isolated generated BB role may receive strict packed bag placement.'
}
function Plain($p){
    for($i=$p;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
        if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected bag layout bench path'}
    }
}
function One($s,$a,$b){
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw "Missing exact bag layout seam: $a"}
    $s.Replace($a,$b)
}
$names=@('scripts\coop_tactical_roster_manifest.nut','scripts\coop_tactical_starter_kit.nut',
    'scripts\states\world_state.nut','scripts\states\tactical_state.nut')
$before=@(foreach($n in $names){$f=Get-Item -LiteralPath (Join-Path $r.FullName $n);Plain $f;[IO.File]::ReadAllText($f.FullName).Replace([string][char]13,'')})
$source=Get-Item -LiteralPath (Join-Path $PSScriptRoot 'src\scripts\coop_inventory_bag_address.nut')
Plain $source
$helper=Join-Path $r.FullName 'scripts\coop_inventory_bag_address.nut'
if($InputsOnly){
    $dep=Get-Item -LiteralPath $helper
    Plain $dep
    if((Get-FileHash -LiteralPath $dep.FullName).Hash -cne (Get-FileHash -LiteralPath $source.FullName).Hash -or
      !$before[0].Contains('scripts/coop_inventory_bag_address') -or
      !$before[1].Contains('items.addToBag(move.instance,move.bag)')){throw 'Installed bag projection differs from the reviewed helper'}
}else{
    if(Test-Path -LiteralPath $helper){throw 'Fresh strict bag layout role expected'}

$before[0]=One $before[0] '                local slot = item.getCurrentSlotType();' @'
                local slot = this.m.ExtendedItems ?
                    this.new("scripts/coop_inventory_bag_address").pack(p.getItems(),item,this.Const.ItemSlot) :
                    item.getCurrentSlotType();
'@

$before[1]=One $before[1] '"weapons/light_crossbow", "weapons/knife",' '"weapons/light_crossbow", "weapons/knife", "accessory/bandage_item",'
$before[1]=One $before[1] 'entry.slot >= this.Const.ItemSlot.COUNT || typeof entry.classHash != "integer")' @'
                typeof entry.classHash != "integer" ||
                this.new("scripts/coop_inventory_bag_address").unpack(entry.slot,this.Const.ItemSlot,16)==null)
'@
$before[1]=One $before[1] '    function prepare( _entries )' '    function prepare( _entries, _capacity )'
$before[1]=One $before[1] '        local placement = [];' @'
        local positions=this.new("scripts/coop_inventory_bag_address").validate(_entries,this.Const.ItemSlot,_capacity);
        if(positions==null) return null;
        local placement = [];
'@
$before[1]=One $before[1] '        foreach (entry in _entries)' '        foreach (i, entry in _entries)'
$before[1]=One $before[1] '(entry.slot != this.Const.ItemSlot.Bag && item.getSlotType() != entry.slot))' @'
                (positions[i].Bag==null && item.getSlotType()!=positions[i].Slot) ||
                (positions[i].Bag!=null && !item.isAllowedInBag()))
'@
$before[1]=One $before[1] '            placement.push({ slot = entry.slot, instance = item, state = entry });' @'
            placement.push({ slot = positions[i].Slot, bag = positions[i].Bag, instance = item, state = entry });
'@
$a=@'
        local placement = this.prepare(_entries);
        if (placement == null) return null;
        local items = _actor.getItems(), expected = this.key(_entries);
'@
$b=@'
        local items = _actor.getItems(), expected = this.key(_entries);
        local placement = this.prepare(_entries,items.getUnlockedBagSlots());
        if (placement == null) return null;
'@
$before[1]=One $before[1] $a $b
$before[1]=One $before[1] 'items.addToBag(move.instance) : items.equip(move.instance);' 'items.addToBag(move.instance,move.bag) : items.equip(move.instance);'
$before[1]=One $before[1] '            measured.slot <- item.getCurrentSlotType();' @'
            measured.slot <- this.new("scripts/coop_inventory_bag_address").pack(items,item,this.Const.ItemSlot);
'@

}

$a='				local captureProbe = rm.captureLocal(roster);'
$b=@'
                if(_s.Role=="party_B")
                {
                    local a=roster.getAll()[3], inv=a.getItems();
                    if(inv.getUnlockedBagSlots()<2 || inv.getItemAtBagSlot(0)!=null ||
                        inv.getItemAtBagSlot(1)!=null ||
                        !inv.addToBag(this.new("scripts/items/accessory/bandage_item"),1))
                        throw "BB_COOP_BAG_LAYOUT_WORLD_SLOT_REFUSED";
                    _root.CoopBandageBenchWorld <- {Id=a.getID(),Bag=1,RosterSlot=4};
                    this.logInfo("BB_COOP_BAG_LAYOUT_NATIVE_SOURCE role=party_B slot=1 gap=0");
                }
				local captureProbe = rm.captureLocal(roster);
'@
$before[2]=One $before[2] $a $b
$a=@'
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
'@
$b=@'
                    local actor=r.Actor, inv=actor.getItems(), slot=1;
                    local imported=inv.getItemAtBagSlot(slot);
                    if(inv.getItemAtBagSlot(0)!=null || imported==null || imported.getID()!="accessory.bandage" ||
                        !actor.getSkills().hasSkill("actives.bandage_ally"))
                        throw "BB_COOP_BAG_LAYOUT_IMPORTED_WRONG_SLOT";
                    this.logInfo("BB_COOP_BAG_LAYOUT_NATIVE_TACTICAL role="+state.Role+" slot=1 gap=0");
'@
$before[3]=One $before[3] $a $b
if($ExpandedBag){
    $before[2]=One $before[2] '                    if(inv.getUnlockedBagSlots()<2 || inv.getItemAtBagSlot(0)!=null ||' @'
                    a.getSkills().add(this.new("scripts/skills/perks/perk_bags_and_belts"));
                    a.getSkills().update();
                    if(inv.getUnlockedBagSlots()!=4 || inv.getItemAtBagSlot(0)!=null ||
'@
    $before[2]=One $before[2] '                        inv.getItemAtBagSlot(1)!=null ||' '                        inv.getItemAtBagSlot(1)!=null || inv.getItemAtBagSlot(2)!=null || inv.getItemAtBagSlot(3)!=null ||'
    $before[2]=One $before[2] 'new("scripts/items/accessory/bandage_item"),1))' 'new("scripts/items/accessory/bandage_item"),3))'
    $before[2]=One $before[2] '{Id=a.getID(),Bag=1,RosterSlot=4}' '{Id=a.getID(),Bag=3,RosterSlot=4}'
    $before[2]=One $before[2] 'role=party_B slot=1 gap=0' 'role=party_B slot=3 gap=0,1,2 perk=1'
    $before[3]=One $before[3] 'local actor=r.Actor, inv=actor.getItems(), slot=1;' 'local actor=r.Actor, inv=actor.getItems(), slot=3;'
    $before[3]=One $before[3] 'if(inv.getItemAtBagSlot(0)!=null || imported==null' @'
                    if(inv.getUnlockedBagSlots()!=4 || !actor.getSkills().hasSkill("perk.bags_and_belts") ||
                        inv.getItemAtBagSlot(0)!=null || inv.getItemAtBagSlot(1)!=null ||
                        inv.getItemAtBagSlot(2)!=null || imported==null
'@
    $before[3]=One $before[3] '+" slot=1 gap=0");' '+" slot=3 gap=0,1,2 perk=1");'
    if(!$InputsOnly){
    $scene=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\scenarios\tactical\coop_campaign_battle_qa.nut')
    Plain $scene
    $perk=Get-Item -LiteralPath (Join-Path $PSScriptRoot 'src\scripts\coop_tactical_stock_perks.nut')
    Plain $perk
    $perkTarget=Join-Path $r.FullName 'scripts\coop_tactical_stock_perks.nut'
    if(Test-Path -LiteralPath $perkTarget){throw 'Fresh expanded bag role expected'}
    $made=One ([IO.File]::ReadAllText($scene.FullName).Replace([string][char]13,'')) '                local worn = kit.apply(actor, list[i].items);' @'
                if(!this.new("scripts/coop_tactical_stock_perks").restore(actor,list[i]))
                    throw "BB_COOP_BAG_LAYOUT_CANONICAL_PERK_REJECTED";
                local worn = kit.apply(actor, list[i].items);
'@
    if(!$DryRun){[IO.File]::Copy($perk.FullName,$perkTarget,$false);[IO.File]::WriteAllText($scene.FullName,$made)}
    }
}
if($DryRun){'BB_COOP_BAG_LAYOUT_OVERLAY_DRY=PASS no_write';return}
if(!$InputsOnly){[IO.File]::Copy($source.FullName,$helper,$false)}
for($i=$(if($InputsOnly){2}else{0});$i -lt $names.Count;++$i){[IO.File]::WriteAllText((Join-Path $r.FullName $names[$i]),$before[$i])}
'BB_COOP_BAG_LAYOUT_OVERLAY_STAGE=PASS test_only'
