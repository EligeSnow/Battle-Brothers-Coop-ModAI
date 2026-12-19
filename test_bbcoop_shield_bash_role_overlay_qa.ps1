[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$DryRun)
$ErrorActionPreference='Stop'
function Plain([string]$p){$f=Get-Item -LiteralPath (Resolve-Path -LiteralPath $p).ProviderPath;for($i=$f;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected shield test'}};$f}
function One($s,$a,$b){$a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'');if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw "Unexpected shield knock test seam: $a"};$s.Replace($a,$b)}
$r=Plain $Mod
$game=$r.Parent.Parent.Parent.Parent.Parent
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Name -cnotmatch '^\d{8}-\d{6}-[AB]-[a-f0-9]{8}$' -or $game.Parent.FullName -cne 'C:\Games' -or
   $game.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){throw 'Only a disposable shield role test'}
$w=Plain (Join-Path $r.FullName 'scripts\states\world_state.nut')
$t=Plain (Join-Path $r.FullName 'scripts\states\tactical_state.nut')
$c=Plain (Join-Path $r.FullName 'scripts\scenarios\tactical\coop_campaign_battle_qa.nut')
$sw=[IO.File]::ReadAllText($w.FullName).Replace([string][char]13,'')
$st=[IO.File]::ReadAllText($t.FullName).Replace([string][char]13,'')
$sc=[IO.File]::ReadAllText($c.FullName).Replace([string][char]13,'')
$sc=One $sc '(i == 0 ? 9 : 11)' '11'
$sc=One $sc ' : 14+i;' ' : (i == 0 ? 9 : 14+i);'
$sc=One $sc 'this.Tactical.getTileSquare(12,15).removeObject();' @'
                local from=this.m.Rows[0].Actor.getTile(), victimTile=null;
                for(local direction=0;direction<6;++direction)
                {
                    if(!from.hasNextTile(direction))continue;
                    local candidate=from.getNextTile(direction);
                    if(candidate==null || candidate.IsOccupiedByActor || candidate.Level!=from.Level)continue;
                    victimTile=candidate;break;
                }
                if(victimTile==null)throw "BB_COOP_SHIELD_BASH_TEST_NO_ADJACENT_CELL";
                victimTile.removeObject();
'@
$sc=One $sc 'local enemy = this.Tactical.spawnEntity("scripts/entity/tactical/enemies/coop_scoped_departure_thug",12,15-12/2);' @'
                local spot=victimTile.SquareCoords;
                local enemy=this.Tactical.spawnEntity("scripts/entity/tactical/enemies/coop_scoped_departure_thug",
                    spot.X,spot.Y-spot.X/2);
                if(enemy==null || from.getDistanceTo(enemy.getTile())!=1)
                    throw "BB_COOP_SHIELD_BASH_TEST_NO_NATIVE_ENEMY";
'@
$a='\t\t\t\tlocal captureProbe = rm.captureLocal(roster);'.Replace('\t',[string][char]9)
$sw=One $sw $a (@'
                if(_root.coopNativeLocalPartyId()=="party_A" && !("CoopShieldBashTestWorld" in _root))
                {
                    local a=roster.getAll()[0], inv=a.getItems(), off=inv.getItemAtSlot(this.Const.ItemSlot.Offhand);
                    if((off!=null && !inv.unequip(off)) || !inv.equip(this.new("scripts/items/shields/wooden_shield")))
                        throw "BB_COOP_SHIELD_BASH_TEST_WORLD_EQUIP";
                    _root.CoopShieldBashTestWorld<-true;
                }
'@+[char]10+$a)
$a='\t\t\t\tstate.Enemies <- enemies;'.Replace('\t',[string][char]9)
$st=One $st $a ($a+[char]10+@'
                foreach(row in roster)if(row.Company=="party_A" && row.Slot==1)
                {
                    local actor=row.Actor, skills=actor.getSkills(),
                        shield=actor.getItems().getItemAtSlot(this.Const.ItemSlot.Offhand);
                    if(shield==null || !shield.isItemType(this.Const.Items.ItemType.Shield) ||
                       !skills.hasSkill("actives.knock_back"))throw "BB_COOP_SHIELD_BASH_TEST_GEAR";
                    skills.add(this.new("scripts/skills/perks/perk_shield_bash"));
                    actor.getBaseProperties().MeleeSkill=115;
                    skills.update();
                    if(!skills.hasSkill("perk.shield_bash"))throw "BB_COOP_SHIELD_BASH_TEST_PERK";
                    state.ShieldBashTest <- {Actor=actor,Done=false,Warned=false};
                }
'@)
$a='\t\t\t\t\t\t\tforeach(skill in ["actives.thrust","actives.chop","actives.slash","actives.stab"])'.Replace('\t',[string][char]9)
$st=One $st $a @'
                            if("ShieldBashTest" in state && state.Role=="party_A" &&
                               state.ShieldBashTest.Actor==current && !state.ShieldBashTest.Done)
                            {
                                local skill=current.getSkills().getSkillByID("actives.knock_back");
                                foreach(row in state.Enemies)
                                {
                                    local foe=row.Actor;
                                    if(foe==null || !foe.isAlive() || !foe.isPlacedOnMap())continue;
                                    local tile=foe.getTile(), q=controls.query(current,current,1,tile,"actives.knock_back");
                                    if(controls.proposal("melee",q,this.Tactical,this.Const)==null)continue;
                                    local landing=skill.findTileToKnockBackTo(current.getTile(),tile);
                                    if(landing==null || landing.Level!=tile.Level)continue;
                                    this.setActionStateBySkill(current,skill);
                                    this.executeEntitySkill(current,tile);
                                    if(controls.pending()==null)throw "BB_COOP_SHIELD_BASH_TEST_NATIVE_INPUT_REFUSED";
                                    this.logInfo("BB_COOP_SHIELD_BASH_TEST_NATIVE_INPUT role=party_A");
                                    sent=true;break;
                                }
                                if(!sent && !state.ShieldBashTest.Warned)
                                {
                                    state.ShieldBashTest.Warned=true;
                                    this.logWarning("BB_COOP_SHIELD_BASH_TEST_NO_LEGAL_PUSH");
                                }
                            }
                            foreach(skill in sent?[]:["actives.thrust","actives.chop","actives.slash","actives.stab"])
'@
$a='\t\t\t\t\tif (outcome != null)'.Replace('\t',[string][char]9)
$st=One $st $a (@'
                    if(outcome!=null && outcome.Kind=="melee" && outcome.Order.Query.Skill=="actives.knock_back")
                    {
                        local qa=state.ShieldBashTest, before=outcome.Order.Before, after=outcome.After,
                            origin=outcome.Order.Query.Target.SquareCoords;
                        local onto=before.Target.isAlive()?before.Target.getTile():null;
                        if(onto!=null && (origin.X!=onto.SquareCoords.X || origin.Y!=onto.SquareCoords.Y) &&
                           (after.HP<before.HP || after.Body<before.Body || after.Head<before.Head))
                        {
                            qa.Done=true;
                            this.logInfo("BB_COOP_SHIELD_BASH_TEST_STOCK_RESULT role="+state.Role+
                                " from="+origin.X+","+origin.Y+" to="+onto.SquareCoords.X+","+onto.SquareCoords.Y+
                                " hp="+before.HP+":"+after.HP+" body="+before.Body+":"+after.Body+
                                " ap="+after.AP+" fat="+after.Fat);
                        }
                    }
'@+[char]10+$a)
if($DryRun){'BB_COOP_SHIELD_BASH_TEST_OVERLAY_DRY=PASS';return}
[IO.File]::WriteAllText($w.FullName,$sw,[Text.UTF8Encoding]::new($false))
[IO.File]::WriteAllText($t.FullName,$st,[Text.UTF8Encoding]::new($false))
[IO.File]::WriteAllText($c.FullName,$sc,[Text.UTF8Encoding]::new($false))
'BB_COOP_SHIELD_BASH_TEST_OVERLAY=PASS'
