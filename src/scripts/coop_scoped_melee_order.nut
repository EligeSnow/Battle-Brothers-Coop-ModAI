// Bounded targeted order for a scoped fight. Both engines validate the actor,
// the same native target slot, and the pre-strike state independently.
this.coop_scoped_melee_order <- {
    m={Applied=null},
    function plan( _q, _const )
    {
        local throwEnabled=_q!=null&&"ArsenalThrowQA" in _q&&_q.ArsenalThrowQA==true&&
            "Skill" in _q&&(_q.Skill=="actives.throw_axe"||_q.Skill=="actives.throw_javelin"||_q.Skill=="actives.throw_balls");
        local slingEnabled=_q!=null&&"ArsenalStaffSlingQA" in _q&&_q.ArsenalStaffSlingQA==true&&
            "Skill" in _q&&_q.Skill=="actives.sling_stone"&&"Owner" in _q&&_q.Owner=="party_A"&&_q.Slot==48;
        local spearEnabled=_q!=null&&"ArsenalSpearShieldQA" in _q&&_q.ArsenalSpearShieldQA==true&&
            "Skill" in _q&&_q.Skill=="actives.throw_spear"&&"Owner" in _q&&_q.Owner=="party_A"&&_q.Slot==51;
        local cascadeEnabled=_q!=null&&"ArsenalHostCascadeQA" in _q&&_q.ArsenalHostCascadeQA==true&&
            "Skill" in _q&&_q.Skill=="actives.cascade"&&"Owner" in _q&&_q.Owner=="party_A"&&_q.Slot==56;
        local stakeEnabled=_q!=null&&"ArsenalGoblinStakeQA" in _q&&_q.ArsenalGoblinStakeQA==true&&
            "Skill" in _q&&_q.Skill=="actives.shoot_stake"&&"Owner" in _q&&_q.Owner=="party_B"&&_q.Slot==47;
        local handgonneEnabled=_q!=null&&"ArsenalHandgonneQA" in _q&&_q.ArsenalHandgonneQA==true&&
            "Skill" in _q&&_q.Skill=="actives.fire_handgonne"&&"Owner" in _q&&_q.Slot==1;
        local lightningEnabled=_q!=null&&"ArsenalLightningQA" in _q&&_q.ArsenalLightningQA==true&&
            "Skill" in _q&&_q.Skill=="actives.slash_lightning"&&"Owner" in _q&&_q.Owner=="party_B"&&_q.Slot==5;
        local utilityEnabled=_q!=null&&"ArsenalUtilityQA" in _q&&_q.ArsenalUtilityQA==true&&
            "Skill" in _q&&(_q.Skill=="actives.disarm"||_q.Skill=="actives.repel");
        local provenBow=_q!=null&&"Owner" in _q&&(
            (_q.Owner=="party_A"&&"AllowHostBow" in _q&&_q.AllowHostBow)||
            (_q.Owner=="party_B"&&"AllowGuestBow" in _q&&_q.AllowGuestBow));
        if (_q == null || _q.Gate == null || _q.Actor == null || _q.Active == null ||
            _q.Rows == null || _q.Enemies == null || _q.TargetTile == null ||
            _q.Gate.m.BattleId != _q.Battle || _q.Gate.m.LastEpoch != _q.Epoch ||
            !_q.Gate.validU64(_q.Epoch) || _q.Epoch == "0" ||
            (_q.Owner != "party_A" && _q.Owner != "party_B") ||
            typeof _q.Slot != "integer" || _q.Slot < 1 || _q.Slot > 64 ||
            typeof _q.TargetSlot != "integer" || _q.TargetSlot < 1 || _q.TargetSlot > 24 ||
            typeof _q.Nonce != "integer" || _q.Nonce < 1 ||
            (_q.Skill != "actives.thrust" && _q.Skill != "actives.slash" &&
             _q.Skill != "actives.chop" && _q.Skill != "actives.stab" && _q.Skill != "actives.shoot_bolt" &&
             _q.Skill != "actives.bash" && _q.Skill != "actives.knock_back" && _q.Skill != "actives.split_shield" &&
             (!("AllowSplitMan" in _q) || !_q.AllowSplitMan || _q.Skill != "actives.split_man") &&
             (!provenBow ||
                (_q.Skill!="actives.quick_shot" && _q.Skill!="actives.aimed_shot")) &&
             (!utilityEnabled && 
              !throwEnabled && !spearEnabled && !slingEnabled && !stakeEnabled && !cascadeEnabled && !handgonneEnabled && !lightningEnabled &&
             (!("AllowDirectGear" in _q) || !_q.AllowDirectGear ||
                (_q.Skill!="actives.puncture" && _q.Skill!="actives.hammer" && _q.Skill!="actives.crush_armor")))))
            return null;

        local actor=_q.Actor, gate=_q.Gate, tile=_q.TargetTile;
        local allowed=_q.Owner == gate.m.LocalCompany ? gate.canLocalOrder(_q.Active,actor,_q.Epoch)
            : gate.canRemoteOrder(_q.Active,actor,_q.Epoch);
        if (!allowed || !actor.isPlacedOnMap() || gate.ownerOf(actor.getID()) != _q.Owner ||
            tile.IsEmpty || !tile.IsDiscovered) return null;
        local target=tile.getEntity();
        if (target == null || !this.isKindOf(target,"actor") || !target.isAlive() ||
            !target.isPlacedOnMap() || actor.isAlliedWith(target)) return null;
        local mine=0, theirs=0;
        foreach (r in _q.Rows)
            if (r.Company == _q.Owner && r.Slot == _q.Slot && r.Actor != null &&
                r.Actor.getID() == actor.getID()) ++mine;
        foreach (r in _q.Enemies)
            if (r.Slot == _q.TargetSlot && r.Actor != null && r.Actor.getID() == target.getID()) ++theirs;
        if (mine != 1 || theirs != 1) return null;

        local skill=actor.getSkills().getSkillByID(_q.Skill), twin=null;
        local root=this.getroottable();
        if(_q.Skill=="actives.stab" && "CoopTwinPairOrder" in root &&
            root.CoopTwinPairOrder.Actor==actor.getID())
        {
            local order=root.CoopTwinPairOrder, planner=this.new("scripts/coop_dual_melee_plan");
            local asked="FirstHand" in _q ? _q.FirstHand : null;
            local dynamic="DynamicHand" in order && order.DynamicHand==true;
            if((dynamic && asked==null) || (!dynamic && asked!=null && asked!=order.First)) return null;
            local first=dynamic ? asked : order.First;
            if(first!="main" && first!="off") return null;
            local starter=order.Resolve(first);
            if(starter==null) return null;
            local fee=starter.Skill.getActionPointCost()+actor.getCurrentProperties().AdditionalActionPointCost;
            if(typeof fee!="integer" && (typeof fee!="float" || fee.tointeger()!=fee)) return null;
            twin=planner.plan(order.Resolve("main"),order.Resolve("off"),first,
                fee.tointeger(),actor.getActionPoints().tointeger());
            if(twin==null) return null;
            skill=twin.First.Skill;
        }
        else if("FirstHand" in _q) return null;
        if (skill == null || !skill.isUsable() || !skill.isAffordable() || !skill.isInRange(tile) ||
            !skill.onVerifyTarget(actor.getTile(),tile)) return null;
        local gear=null;
        if(_q.Skill=="actives.puncture" || _q.Skill=="actives.hammer" || _q.Skill=="actives.crush_armor")
        {
            gear=this.new("scripts/coop_scoped_direct_weapon_proof").capture(actor,_q.Skill,tile,_const);
            if(gear==null || gear.Skill!=skill) return null;
        }
        local ammo=null, weapon=null, count=-1, arrowSource=null, axeSource=null,
            bow=_q.Skill=="actives.quick_shot" || _q.Skill=="actives.aimed_shot";
        if (_q.Skill=="actives.split_man")
        {
            local slots=_const.ItemSlot, inv=actor.getItems(), source=this.new("scripts/coop_ability_origin");
            local axe=source.capture(actor,_q.Skill,slots,"equip");
            if(axe==null || axe.Item!=inv.getItemAtSlot(slots.Mainhand) ||
                axe.Item.getID()!="weapon.greataxe" || !skill.isUsableOn(tile))
                return null;
            axeSource=";axe="+axe.Token;
        }
        if (bow)
        {
            local slots=_const.ItemSlot, inv=actor.getItems(), userTile=actor.getTile();
            weapon=inv.getItemAtSlot(slots.Mainhand);
            ammo=inv.getItemAtSlot(slots.Ammo);
            local origin=this.new("scripts/coop_ability_origin");
            local kit=origin.capture(actor,_q.Skill,slots,"equip");
            local extra=("ArsenalBowVariantsQA" in _q&&_q.ArsenalBowVariantsQA==true)?
                this.new("scripts/coop_arsenal_guest_bow_evidence_qa"):null;
            if(kit==null || kit.Item!=weapon || weapon==null || ammo==null ||
                (extra==null && weapon.getID()!="weapon.short_bow" && weapon.getID()!="weapon.hunting_bow" &&
                    weapon.getID()!="weapon.war_bow") ||
                ammo.getID()!="ammo.arrows" || ammo.getAmmoType()!=_const.Items.AmmoType.Arrows ||
                !skill.isUsableOn(tile) ||
                _const.Tactical.Common.getBlockedTiles(userTile,tile,actor.getFaction()).len()!=0)
                return null;
            count=ammo.getAmmo();
            if(typeof count!="integer" || count<1 || count>100 ||
                (extra!=null&&!extra.valid(_q.Owner,_q.Skill,weapon,ammo,count,skill.getAmmo()))) return null;
            local arrows=origin.itemProof(ammo,slots.Ammo,0,"equip");
            if(arrows==null || arrows.Ammo!=count) return null;
            arrowSource=";arrows="+count+";bow="+kit.Token+","+arrows.Token;
        }
        else if (_q.Skill == "actives.shoot_bolt")
        {
            ammo=actor.getItems().getItemAtSlot(_const.ItemSlot.Ammo);
            weapon=actor.getItems().getItemAtSlot(_const.ItemSlot.Mainhand);
            if (ammo == null || weapon == null || !weapon.isLoaded() || !skill.isUsableOn(tile)) return null;
            count=ammo.getAmmo().tointeger();
            if (count < 1 || count > 100) return null;
        }
        else if (stakeEnabled)
        {
            ammo=actor.getItems().getItemAtSlot(_const.ItemSlot.Ammo);
            weapon=actor.getItems().getItemAtSlot(_const.ItemSlot.Mainhand);
            if(ammo==null||weapon==null||!weapon.isLoaded()||!skill.isUsableOn(tile))return null;
            count=ammo.getAmmo().tointeger();
            if(count<1||count>100)return null;
        }
        else if (handgonneEnabled)
        {
            ammo=actor.getItems().getItemAtSlot(_const.ItemSlot.Ammo);
            weapon=actor.getItems().getItemAtSlot(_const.ItemSlot.Mainhand);
            if(ammo==null||weapon==null||!weapon.isLoaded()||!skill.isUsableOn(tile))return null;
            count=ammo.getAmmo().tointeger();
            if(count<1||count>100)return null;
        }
        local a=actor.getTile().SquareCoords, b=tile.SquareCoords;
        local ap=actor.getActionPoints(), fatigue=actor.getFatigue();
        local hp=target.getHitpoints(), head=target.getArmor(_const.BodyPart.Head).tointeger(),
            body=target.getArmor(_const.BodyPart.Body).tointeger();
        local wire="SA1;battle="+_q.Battle+";epoch="+_q.Epoch+";actor="+_q.Owner+":"+_q.Slot+
            ";target="+_q.TargetSlot+";nonce="+_q.Nonce+";skill="+_q.Skill+
            ";from="+a.X+","+a.Y+";to="+b.X+","+b.Y+";cost="+ap+","+fatigue+
            ";vitals="+hp+","+head+","+body;
        if(twin!=null) wire+=";pair="+twin.FirstSlot+","+twin.First.Token+","+twin.Second.Token;
        local berserk=null, perk=actor.getSkills().getSkillByID("perk.berserk");
        if(perk!=null && "m" in perk && "IsSpent" in perk.m && perk.m.IsSpent==false)
        {
            local cost=skill.getActionPointCost()+actor.getCurrentProperties().AdditionalActionPointCost;
            local max=actor.getActionPointsMax();
            if((typeof cost!="integer" && typeof cost!="float") || !(cost>=0 && cost<=ap && cost<=99) ||
                (typeof max!="integer" && typeof max!="float") || !(max>=ap && max<=99) ||
                cost.tointeger()!=cost || max.tointeger()!=max) return null;
            local costInt=cost.tointeger(), maxInt=max.tointeger();
            berserk={Skill=perk,Cost=costInt,Max=maxInt};
            wire+=";berserk="+costInt+","+maxInt;
        }
        local thrown=null;
        if(throwEnabled)
        {
            thrown=this.new("scripts/coop_arsenal_owner_throw_evidence_qa").prepare(_q.Owner,actor,tile,skill,_const);
            if(thrown==null)return null;
            wire+=";throwAmmo="+thrown.Count+";throwWeapon="+thrown.Token;
        }
        local sling=null;
        if(slingEnabled)
        {
            sling=this.new("scripts/coop_arsenal_sling_origin_qa").prepareHost(actor,target,tile,skill,_const);
            if(sling==null)return null;
            wire+=";staffSling="+(sling.Open.Reserve==null?"empty":sling.Open.Reserve)+
                ","+(sling.BeforeDazed?1:0)+","+(sling.BeforeShield*100.0+0.5).tointeger();
        }
        local spear=null;
        if(spearEnabled)
        {
            if(_const.Tactical.Common.getBlockedTiles(actor.getTile(),tile,actor.getFaction()).len()!=0)return null;
            local ev=this.new("scripts/coop_arsenal_throw_spear_shield_qa");
            spear=ev.prepare(actor,target,tile,_const);
            if(spear==null||spear.Skill!=skill||spear.After<=0||
               typeof spear.Shield.ClassNameHash!="integer"||spear.Shield.ClassNameHash==0)return null;
            wire+=";spearShield="+spear.Shield.ClassNameHash+":"+
                (spear.Before*100.0+0.5).tointeger()+":"+spear.Damage+":"+(spear.After*100.0+0.5).tointeger();
        }
        if(cascadeEnabled)
        {
            local c=actor.getItems().getItemAtSlot(_const.ItemSlot.Mainhand),
                exact=this.new("scripts/coop_ability_origin").capture(actor,"actives.cascade",_const.ItemSlot,"equip");
            if(c==null||c.getID()!="weapon.three_headed_flail"||exact==null||exact.Item!=c||exact.Skill!=skill||
                (actor.isHiddenToPlayer()&&!tile.IsVisibleForPlayer))return null;
        }
        local stake=null;
        if(stakeEnabled)
        {
            stake=this.new("scripts/coop_arsenal_goblin_stake_receipt_qa").opening(actor,target,tile,skill,_const);
            if(stake==null||stake.Reserve!=count)return null;
        }
        local handgonne=null;
        if(handgonneEnabled)
        {
            local exact=_q.Owner=="party_A"?"weapon.named_handgonne":"weapon.handgonne";
            if(weapon==null||weapon.getID()!=exact)return null;
            local witness=this.new("scripts/coop_arsenal_handgonne_witness_qa"), opening=witness.open(actor,tile,skill,_const),
                slots=[], includesPrimary=false;
            if(opening==null||opening.Reserve!=count)return null;
            foreach(cell in opening.Shape)
            {
                if(cell.Actor==null)continue;
                local found=null;
                foreach(r in _q.Enemies)
                {
                    if(r.Actor==null||r.Actor.getID()!=cell.ActorId)continue;
                    if(found!=null||r.Slot<1||r.Slot>24)return null;
                    found={Actor=r.Actor,Slot=r.Slot,Side="enemy"};
                }
                if(found==null)return null;
                if(found.Actor.getID()==target.getID())includesPrimary=true;
                slots.push(found);
            }
            if(slots.len()!=2||!includesPrimary)return null;
            handgonne={Opening=opening,Roster=slots};
        }
        local lightning=null;
        if(lightningEnabled)
        {
            local main=actor.getItems().getItemAtSlot(_const.ItemSlot.Mainhand),
                exact=this.new("scripts/coop_ability_origin").capture(actor,"actives.slash_lightning",_const.ItemSlot,"equip"),
                entries=[];
            if(main==null||main.getID()!="weapon.lightbringer_sword"||exact==null||exact.Item!=main||exact.Skill!=skill||
                _q.Enemies.len()!=4||(actor.isHiddenToPlayer()&&!tile.IsVisibleForPlayer))return null;
            foreach(e in _q.Enemies)
            {
                if(e.Actor==null)return null;
                if(e.Slot==4)
                {
                    local w=e.Actor.getItems().getItemAtSlot(_const.ItemSlot.Mainhand);
                    if(w==null||w.getID()!="weapon.bardiche")return null;
                }
                else entries.push({Actor=e.Actor,Slot=e.Slot,Side="enemy"});
            }
            lightning=this.new("scripts/coop_arsenal_lightbringer_lightning_qa").opening(actor,target,skill,entries,_const.BodyPart);
            if(lightning==null)return null;
        }
        local utility=null;
        if(utilityEnabled)
        {
            utility=this.new("scripts/coop_arsenal_utility_order_evidence_qa").prepare(actor,target,tile,skill,_const);
            if(utility==null)return null;
            wire+=";utility="+utility.Token;
        }
        if (axeSource!=null) wire+=axeSource;
        if(gear!=null) wire+=";weapon="+gear.Token;
        if (bow) wire+=arrowSource;
        else if (weapon != null) wire+=";ammo="+count+";loaded=1";
        local split=_q.Skill=="actives.split_shield";
        if (split)
        {
            local evidence=this.new("scripts/coop_split_shield_evidence");
            local setup=evidence.attacker(actor,skill,_const), shield=evidence.defender(target,_const);
            if (setup==null || shield==null || shield.Shield==0) return null;
            wire+=";shield="+setup+","+shield.Token;
        }
        local secondary=_q.Skill == "actives.knock_back" || _q.Skill == "actives.bash" || split || axeSource!=null || gear!=null || utility!=null;
        if (secondary)
        {
            local before=this.secondaryState(target);
            if (before == null) return null;
            if (_q.Skill == "actives.knock_back")
            {
                local shield=actor.getItems().getItemAtSlot(_const.ItemSlot.Offhand);
                if (shield == null || !shield.isItemType(_const.Items.ItemType.Shield)) return null;
                local dest=skill.findTileToKnockBackTo(actor.getTile(),tile);
                // No viable tile is a native no-push case, not a bypass of
                // the stock skill; tie both peers to the same decision.
                wire+=";push="+(dest == null ? "-" : dest.SquareCoords.X+","+dest.SquareCoords.Y+","+dest.Level);
            }
            wire+=";targetState="+before;
        }
        return { Wire=wire, Skill=skill, Tile=tile, Target=target, Actor=actor, AP=ap, HP=hp,
            Head=head, Body=body, Ammo=ammo, Count=count, Weapon=weapon, Bow=bow, Secondary=secondary, SplitShield=split, DirectGear=gear, Berserk=berserk, Twin=twin, Utility=utility, Thrown=thrown, SpearShield=spear, StaffSling=sling, Stake=stake, CascadeQA=cascadeEnabled, Handgonne=handgonne, Lightning=lightning };
    },

    function sawStockBerserkRefund(previous)
    {
        if(!("Berserk" in previous) || previous.Berserk==null || previous.Target.isAlive()) return false;
        local b=previous.Berserk, a=previous.Actor;
        local skill=a.getSkills().getSkillByID("perk.berserk");
        if(skill!=b.Skill || !("IsSpent" in skill.m) || skill.m.IsSpent!=true) return false;
        local expected=previous.AP-b.Cost+4;
        if(expected>b.Max) expected=b.Max;
        return a.getActionPoints()==expected;
    },

    function secondaryState( _target )
    {
        if (!_target.isAlive()) return "dead";
        if (!_target.isPlacedOnMap()) return null;
        local tile=_target.getTile(), skills=_target.getSkills();
        if (tile == null || skills == null) return null;
        local effects=0, i=0;
        foreach (id in ["effects.shieldwall","effects.spearwall","effects.riposte","effects.staggered"])
        {
            if (skills.hasSkill(id)) effects=effects | (1 << i);
            ++i;
        }
        return tile.SquareCoords.X+","+tile.SquareCoords.Y+","+tile.Level+","+
            _target.getFatigue()+","+_target.getMoraleState()+","+effects;
    },

    function stanceEffect( _id )
    {
        if (_id == "actives.spearwall") return "effects.spearwall";
        if (_id == "actives.shieldwall") return "effects.shieldwall";
        if (_id == "actives.riposte") return "effects.riposte";
        if (_id == "actives.indomitable") return "effects.indomitable";
        return null;
    },

    function planStance( _q )
    {
        if (_q == null) return null;
        local a=_q.Actor, gate=_q.Gate, effect=this.stanceEffect(_q.Skill), recover=_q.Skill=="actives.recover";
        local extended=_q.Skill=="actives.riposte" || _q.Skill=="actives.indomitable";
        if (extended && (!("AllowHostExtendedStances" in _q) || !_q.AllowHostExtendedStances ||
            (_q.Owner!="party_A" && (_q.Owner!="party_B" ||
                !("AllowGuestExtendedStances" in _q) || !_q.AllowGuestExtendedStances)))) return null;
        if (a == null || gate == null || (!recover && effect == null) || _q.TargetTile == null ||
            typeof _q.Nonce != "integer" || _q.Nonce < 1 || _q.Epoch == "0" ||
            gate.m.BattleId != _q.Battle || gate.m.LastEpoch != _q.Epoch ||
            !a.isAlive() || !a.isPlacedOnMap() || gate.ownerOf(a.getID()) != _q.Owner) return null;
        local permitted=_q.Owner == gate.m.LocalCompany ? gate.canLocalOrder(_q.Active,a,_q.Epoch) :
            gate.canRemoteOrder(_q.Active,a,_q.Epoch);
        local tile=a.getTile();
        if (!permitted || tile == null || tile.ID != _q.TargetTile.ID) return null;
        local skill=a.getSkills().getSkillByID(_q.Skill);
        if (skill == null || skill.isTargeted() || !skill.isUsable() || !skill.isAffordable() ||
            !skill.isUsableOn(tile)) return null;
        if (recover)
        {
            if (!a.getSkills().hasSkill("perk.recover")) return null;
            local native=this.new("scripts/coop_ability_origin").capture(a,_q.Skill,this.Const.ItemSlot,"native");
            if (native==null || native.Skill!=skill) return null;
            effect="perk.recover";
        }
        else if(a.getSkills().hasSkill(effect)) return null;
        local origin=null;
        if(extended)
        {
            local slots=this.Const.ItemSlot, riposte=_q.Skill=="actives.riposte";
            origin=this.new("scripts/coop_ability_origin").capture(a,_q.Skill,slots,riposte?"equip":"native");
            if(origin==null || origin.Skill!=skill) return null;
            if(riposte && (origin.Item.getCurrentSlotType()!=slots.Mainhand ||
                a.getItems().getItemAtSlot(slots.Mainhand)!=origin.Item)) return null;
            if(!riposte && !a.getSkills().hasSkill("perk.indomitable")) return null;
        }
        local ap=a.getActionPoints(), fat=a.getFatigue(), pos=tile.SquareCoords;
        local wire="SU1;battle="+_q.Battle+";epoch="+_q.Epoch+";actor="+_q.Owner+":"+_q.Slot+
            ";nonce="+_q.Nonce+";skill="+_q.Skill+";at="+pos.X+","+pos.Y+";cost="+ap+","+fat;
        if(origin!=null) wire+=";origin="+origin.Token;
        return { Wire=wire, Actor=a, Skill=skill, Tile=tile, AP=ap,Fat=fat,Effect=effect,Recover=recover };
    },

    function applyStance( _q, _receipt, _seed=null )
    {
        local plan=this.planStance(_q);
        if (plan == null || plan.Wire != _receipt || !this.admitNonce(_q)) return null;
        if (_seed != null) _seed(_receipt);
        plan.Skill.use(plan.Tile);
        return plan;
    },

    function admitNonce( _q )
    {
        if (this.m.Applied == null) this.m.Applied={};
        if (_q.Owner in this.m.Applied && this.m.Applied[_q.Owner] >= _q.Nonce) return false;
        this.m.Applied[_q.Owner] <- _q.Nonce;
        return true;
    },

    function apply( _q, _receipt, _const, _seedForFixture=null )
    {
        if (_receipt == null || typeof _receipt != "string" || _receipt.len() > 360) return null;
        local plan=this.plan(_q,_const);
        if (plan == null || plan.Wire != _receipt || !this.admitNonce(_q)) return null;
        // A deterministic seed is optional and supplied only by the isolated
        // scenario, not by a remote player's requested bytes.
        if(plan.Twin!=null)
        {
            if(_seedForFixture==null) throw "dual-pair-no-shared-seed";
            local order=this.getroottable().CoopTwinPairOrder;
            local proof=this.new("scripts/coop_dual_melee_native").execute(plan.Twin,
                plan.Actor,plan.Target,plan.Tile,order.Resolve,
                function(suffix){_seedForFixture(_receipt+":"+suffix);});
            if(proof==null) throw "dual-pair-native-execution-refused";
            plan.TwinResult <- proof;
        }
        else
        {
            if (_seedForFixture != null) _seedForFixture(_receipt);
            local used;
            if("SpearShield" in plan&&plan.SpearShield!=null)
            {
                if(_seedForFixture==null)throw "scoped-spear-shield-no-local-fixture-seed";
                used=this.new("scripts/coop_arsenal_throw_spear_shield_qa").useStock(plan.SpearShield);
                if(!used)throw "scoped-spear-shield-stock-use-refused";
            }
            else if("StaffSling" in plan&&plan.StaffSling!=null)
            {
                if(_seedForFixture==null)throw "scoped-staff-sling-no-local-fixture-seed";
                used=this.new("scripts/coop_arsenal_sling_origin_qa").playHost(plan.StaffSling);
                if(!used)throw "scoped-staff-sling-stock-use-refused";
            }
            else if("CascadeQA" in plan&&plan.CascadeQA)
            {
                if(_seedForFixture==null)throw "scoped-cascade-no-local-fixture-seed";
                local watch=this.new("scripts/coop_arsenal_cascade_witness_qa");
                plan.Cascade<-watch.arm(plan.Actor,plan.Target,plan.Tile,plan.Skill,_const,this.Time,
                    function(index,perform){_seedForFixture(_receipt+":cascade:"+index);return perform();});
                if(!watch.play(plan.Cascade))throw "scoped-cascade-stock-use-refused";
                used=true;
            }
            else if("Stake" in plan&&plan.Stake!=null)
            {
                if(_seedForFixture==null)throw "scoped-goblin-stake-no-local-fixture-seed";
                local p=plan.Stake,result=this.new("scripts/coop_arsenal_goblin_stake_receipt_qa").play(p,@() plan.Skill.use(plan.Tile));
                if(result==null)throw "scoped-goblin-stake-stock-use-refused";
                used=result.Hit;
            }
            else if("Handgonne" in plan&&plan.Handgonne!=null)
            {
                if(_seedForFixture==null)throw "scoped-handgonne-no-local-fixture-seed";
                used=this.new("scripts/coop_arsenal_handgonne_witness_qa").playNative(plan.Handgonne.Opening);
                if(!used)throw "scoped-handgonne-stock-use-refused";
            }
            else if("Lightning" in plan&&plan.Lightning!=null)
            {
                if(_seedForFixture==null)throw "scoped-lightbringer-no-local-fixture-seed";
                local result=this.new("scripts/coop_arsenal_lightbringer_lightning_qa").play(plan.Lightning,
                    @() plan.Skill.use(plan.Tile));
                if(result==null)throw "scoped-lightbringer-stock-use-refused";
                used=result.Slash;
            }
            else used=plan.Skill.use(plan.Tile);
            if("ArsenalPassiveQA" in _q&&_q.ArsenalPassiveQA&&_q.Owner=="party_A"&&_q.Slot==55&&
                _q.Skill=="actives.knock_out"&&plan.Target.getSkills().hasSkill("perk.battering_ram"))
                plan.NativeTestHit<-used;
            if("Utility" in plan&&plan.Utility!=null)plan.Utility.NativeResult<-used;

        }
        return plan;
    }
};
