[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$r=(Resolve-Path -LiteralPath $Mod).ProviderPath
if((Split-Path -Leaf $r) -cne 'mod' -or (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $r))) -cne 'role-qa'){
    throw 'Only a disposable role-qa mod may receive the separate encounter test.'
}
$tf=Join-Path $r 'scripts\states\tactical_state.nut'
$wf=Join-Path $r 'scripts\states\world_state.nut'
$cf=Join-Path $r 'scripts\scenarios\tactical\coop_campaign_battle_qa.nut'
$t=[IO.File]::ReadAllText($tf).Replace([string][char]13,'')
$w=[IO.File]::ReadAllText($wf).Replace([string][char]13,'')
$c=[IO.File]::ReadAllText($cf).Replace([string][char]13,'')
function Replace-Unique([string]$Text,[string]$Old,[string]$New){
    if([regex]::Matches($Text,[regex]::Escape($Old)).Count -ne 1){throw "Separate encounter seam: $Old"}
    return $Text.Replace($Old,$New)
}
$c=Replace-Unique $c 'plan == null || plan.A.len() != 3 || plan.B.len() != 4' 'plan == null || (!("GuestSolo" in plan) && plan.A.len() != 3) || plan.B.len() != 4'
$c=Replace-Unique $c 'local y = side == 1 ? (i == 3 ? 17 : (i == 2 ? 18 : 15-i)) : 14+i;' 'if ("GuestSolo" in plan) x=i == 3 ? 16 : (i == 2 ? 12 : 13);
                local y = side == 1 ? (i == 3 ? 17 : (i == 2 ? 18 : 15-i)) : 14+i;'
$c=Replace-Unique $c 'enemy.setHitpoints(50);' 'enemy.setHitpoints("GuestSolo" in plan ? 42 : 50);'
$w=Replace-Unique $w 'Noted=false, CountB=b.len() };' 'Noted=false, CountB=b.len(), Source=src, Bootstrap=_s };'
$a=@'
				target.GuestMotion <- true;
				this.logInfo("COOP_COMPANY_WITHDRAW_QA_GUEST_MOVED tile="+target.Goal);
			}
		}
'@
$b=@'
				target.GuestMotion <- true;
				this.logInfo("COOP_COMPANY_WITHDRAW_QA_GUEST_MOVED tile="+target.Goal);
			}
			if ("GuestMotion" in target && !("CoopGuestSeparateBattle" in rootCold))
			{
				local src=target.Source, codec=this.new("scripts/coop_encounter_snapshot");
				local mapWire=rootCold.coopNativeRemoteHostileMap(), signedMap=src.HostileMap.decode(mapWire,this.World);
				if (signedMap != null && signedMap.Seq == "3" && !("SeparateIntent" in target))
				{
					if (!src.HostileMap.apply(mapWire,this.World)) throw "SEPARATE_BATTLE_QA_MAP";
					local mark=src.HostileMap.get(src.SideKey), view=codec.decode(rootCold.coopNativeEncounterSnapshot());
					if (mark == null || view == null || view.A.Id != target.Encounter || view.B.Id != "0" ||
						mark.getTile().getDistanceTo(tile) > 1) throw "SEPARATE_BATTLE_QA_SIDE_TARGET seq="+signedMap.Seq+" id="+src.SideKey+" mark="+(mark != null)+" shared="+(view == null ? "missing" : view.A.Id+","+view.B.Id)+" distance="+(mark == null ? -1 : mark.getTile().getDistanceTo(tile));
					target.SeparateIntent <- this.new("scripts/coop_guest_world_attack");
					if (!target.SeparateIntent.select({Role="party_B",Marker=mark,LocalMarkerId=mark.getID(),View=view,
						VerifiedHostile=true,HostOpponent=src.SideKey,Reinforce=false},this.Time))
						throw "SEPARATE_BATTLE_QA_SIDE_SELECTION";
				}
				if ("SeparateIntent" in target && target.SeparateIntent.update(rootCold,this.World,this.Time,player) == "assigned")
				{
					local view=codec.decode(rootCold.coopNativeEncounterSnapshot()), marker=src.HostileMap.get(src.SideKey);
					local s=target.Bootstrap, report=s.RosterModel.parseReport(s.RosterWire,s.Role,rootCold.coopNativeSessionSeed());
					if (view == null || view.A.Id != target.Encounter || view.B.Id == view.A.Id || view.B.Id == "0" ||
						view.B.Opponent != src.SideKey || view.B.Authority != "party_B" || marker == null || report == null ||
						report.brothers.len() != this.World.getPlayerRoster().getSize()) throw "SEPARATE_BATTLE_QA_ASSIGNMENT";
					rootCold.CoopGuestSeparateBattle <- { Id=view.B.Id, Other=view.A.Id, Opponent=view.B.Opponent, Acted=false, Complete=false };
					local scene=this.new("scripts/scenarios/tactical/coop_campaign_battle_qa");
					scene.configure({Role="party_B",A=[],B=report.brothers,GuestSolo=true,MapTerrain=marker.getTile().TacticalType,
						EnemySourceID=view.B.Opponent,EnemyScript="scripts/entity/tactical/enemies/bandit_thug"});
					this.m.CombatStartTime=this.Time.getVirtualTimeF();
					this.Time.setVirtualTime(0);
					this.Stash.setLocked(true);
					local layer=this.RootState.add("TacticalFromWorldState","scripts/states/tactical_state");
					layer.setScenario(scene);
					this.hide();
					return;
				}
			}
		}
'@
$w=Replace-Unique $w $a $b
$t=Replace-Unique $t 'scope.A.Id != state.Encounter || scope.B.Id != "0" ||' 'scope.A.Id != state.Encounter || scope.B.Id == state.Encounter ||'
$a=@'
				this.Tactical.CameraDirector.update();
				this.Tactical.getCamera().update();
'@
$b=@'
				if ("MotionProof" in state && !("SidePublished" in state))
				{
					local s=state.Source, dst=this.World.getTile(122,-4);
					if (s.SideTarget == null || dst == null) throw "SEPARATE_BATTLE_QA_HOST_SOURCE";
					s.SideTarget.setPos(this.createVec(dst.Pos.X,dst.Pos.Y));
					local doc=s.HostileMap.capture("3",[s.NPC,s.SideTarget]);
					if (doc == null || root.coopNativePublishHostileMap(doc) != "QUEUED") throw "SEPARATE_BATTLE_QA_HOST_MAP";
					state.SidePublished <- true;
				}
				if ("SidePublished" in state && !("IndependentAdmitted" in state))
				{
					local req=root.coopNativeTakeGuestWorldEncounter();
					if (req != "UNAVAILABLE")
					{
						local codec=this.new("scripts/coop_encounter_snapshot"), f=codec.pieces(req,59);
						local world=codec.pieces(root.coopNativeWorldSnapshot(),59);
						local guest=world.len() == 6 && world[4].find("B=") == 0
							? this.new("scripts/coop_world_sync").parsePair(world[4].slice(2)) : null;
						local enemy=state.Source.SideTarget, xy=enemy.getTile().Coords;
						if (guest == null || f.len() != 8 || f[3] != "opponent="+enemy.getID() ||
							f[4] != "x="+xy.X || f[5] != "y="+xy.Y || f[6] != "join=0")
							throw "SEPARATE_BATTLE_QA_WRONG_REQUEST";
						local check=this.new("scripts/coop_world_combat_admission").check({Encounters=scope,
							Role="party_B",AttackerTile=this.World.getTile(guest.X,guest.Y),Opponent=enemy,
							ExpectedOpponent=enemy.getID().tostring(),ExpectedX=xy.X,ExpectedY=xy.Y,JoinEncounter=null,
							AlliedConsent=false,EntryAllowed=true,AllyTile=null});
						local result=check.Why == "initial" && !check.Together ? root.coopNativeDecideGuestWorldEncounter("solo|"+req) : "REJECT";
						if (result.find("ADMITTED:") != 0) throw "SEPARATE_BATTLE_QA_NATIVE_ASSIGNMENT";
						state.IndependentAdmitted <- result.slice(9);
					}
				}
				if ("IndependentAdmitted" in state && scope.B.Id == state.IndependentAdmitted && scope.A.Id == state.Encounter &&
					scope.B.Opponent != scope.A.Opponent && !("SeparateLogged" in state))
				{
					state.SeparateLogged <- true;
					this.logInfo("COOP_SEPARATE_BATTLE_QA_HOST A="+scope.A.Id+" B="+scope.B.Id);
				}
				this.Tactical.CameraDirector.update();
				this.Tactical.getCamera().update();
'@
$t=Replace-Unique $t $a $b
$a=@'
		if (this.m.Scenario != null && "CoopScopedNative" in root)
'@
$b=@'
		if (this.m.Scenario != null && "CoopGuestSeparateBattle" in root)
		{
			local trial=root.CoopGuestSeparateBattle, active=this.Tactical.TurnSequenceBar.getActiveEntity();
			local view=this.new("scripts/coop_encounter_snapshot").decode(root.coopNativeEncounterSnapshot());
			if (view == null || view.A.Id != trial.Other || view.B.Id != trial.Id || view.B.Opponent != trial.Opponent ||
				this.World.State.isVisible() || this.m.Scenario.getQARows().len() != 4) throw "SEPARATE_BATTLE_QA_GUEST_SCOPE";
			if (!trial.Acted && active != null && active.isPlayerControlled())
			{
				local target=this.m.Scenario.getQAEnemy(), skill=active.getSkills().getSkillByID("actives.thrust");
				if (target == null || skill == null || !skill.isUsableOn(target.getTile()) ||
					!skill.onVerifyTarget(active.getTile(),target.getTile())) throw "SEPARATE_BATTLE_QA_GUEST_ATTACK";
				trial.Exact <- {Actor=active,Target=target,AP=active.getActionPoints(),HP=target.getHitpoints()};
				trial.Acted=true;
				this.Math.seedRandomString("BBATTACKQA3");
				skill.use(target.getTile());
			}
			if (trial.Acted && !trial.Complete && trial.Exact.Actor.getActionPoints() < trial.Exact.AP &&
				trial.Exact.Target.getHitpoints() < trial.Exact.HP)
			{
				trial.Complete=true;
				this.logInfo("COOP_SEPARATE_BATTLE_QA_GUEST A="+view.A.Id+" B="+view.B.Id+
					" hp="+trial.Exact.HP+":"+trial.Exact.Target.getHitpoints());
			}
			this.setInputLocked(true);
			this.Tactical.CameraDirector.update();
			this.Tactical.getCamera().update();
			this.Tactical.update();
			this.updateScene();
			return;
		}
		if (this.m.Scenario != null && "CoopScopedNative" in root)
'@
$t=Replace-Unique $t $a $b
[IO.File]::WriteAllText($tf,$t)
[IO.File]::WriteAllText($wf,$w)
[IO.File]::WriteAllText($cf,$c)
