[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$DryRun,[switch]$MoveProbe,[switch]$StockInitiative,[switch]$ReturnRout,[switch]$ReturnVictory,[switch]$ReturnReenter,[switch]$PlayerEdge,[switch]$GuestCompanyEdge,[switch]$GuestCompanyContinue,[switch]$BothCompaniesWithdraw)
$ErrorActionPreference='Stop'
if($ReturnReenter){
 if($ReturnRout -or $ReturnVictory){throw 'ReturnReenter already includes a rout'}
 $ReturnRout=$true
}
$ReturnProbe=$ReturnRout -or $ReturnVictory
if($BothCompaniesWithdraw){$GuestCompanyContinue=$true}
if($GuestCompanyContinue){$GuestCompanyEdge=$true}
if($GuestCompanyEdge){$PlayerEdge=$true}
if($PlayerEdge -and ($ReturnProbe -or !$MoveProbe -or $StockInitiative)){
 throw 'PlayerEdge requires only its own isolated edge fixture'
}
if(($ReturnRout -and $ReturnVictory) -or ($ReturnProbe -and (!$MoveProbe -or !$StockInitiative))){
 throw 'A single return result mode requires stock initiative and paired movement'
}
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if($r.FullName -cnotmatch '^C:\\Games\\Battle Brothers Co-op GUI regression [a-f0-9]{32}\\local\\coop-campaign-1\.5\.0\.15-build\\role-qa\\[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}\\mod$'){throw 'Not a two-role isolated v9 test'}
function Plain($p){for($i=$p;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected field entry test path'}}}
function Once($t,$a,$b){
 $a=$a.Replace("`r`n","`n");$b=$b.Replace("`r`n","`n")
 if([regex]::Matches($t,[regex]::Escape($a)).Count -ne 1){throw "Missing exact field overlay seam: $a"}
 return $t.Replace($a,$b)
}
$w=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\world_state.nut')
$t=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\tactical_state.nut')
foreach($target in $w,$t){Plain $target}
$world=[IO.File]::ReadAllText($w.FullName).Replace("`r`n","`n")
$tactical=[IO.File]::ReadAllText($t.FullName).Replace("`r`n","`n")
$world=Once $world 'if(this.m.CombatProperties!=null) throw "BB_GUEST_CTRL_QA_UNEXPECTED_LOCAL_BATTLE";' @"
if(this.m.CombatProperties!=null) throw "BB_GUEST_CTRL_QA_UNEXPECTED_LOCAL_BATTLE";
			this.coopQAGuestNeutralFieldEnter(root,qa,e,role);
"@
$world=Once $world 'function coopQAGuestNeutralConsent(root,nom,now)' @"
function coopQAGuestNeutralFieldEnter(root,qa,event,role)
	{
		local previous="CoopQANeutralTactical" in root?root.CoopQANeutralTactical:null, repeat=previous!=null;
		local boot="CoopScopedNative" in root?root.CoopScopedNative:null;
		local fresh=boot!=null && "Returned" in boot && boot.Returned &&
			"Checkpoint" in boot && boot.Checkpoint!=null && boot.Checkpoint.Done;
		local repeated=__REENTER__ && repeat && "Returned" in previous && previous.Returned &&
			"Rearmed" in previous && previous.Rearmed && previous.ReturnGate.m.Used && previous.Flow.m.NoCredit &&
			previous.Opponent==event.Opponent && previous.Encounter!=event.Encounter &&
			event.Serial>previous.Serial && (role!="party_A" || (qa.m.Proof!=null &&
			qa.m.Proof.NPC==previous.ReturnGate.m.Ticket.NPC));
		if((repeat?!repeated:!fresh) || event.Admission.Role!=role ||
			this.m.MenuStack.hasBacksteps() || this.isInLoadingScreen() || !this.isVisible())
			throw "BB_GUEST_CTRL_QA_SCENE_SCOPE";
		local f=event.Field, rev=event.Pair.Revision;
		local tile=this.World.getTile(f.X,f.Y);
		local c=this.new("scripts/coop_tactical_roster_manifest");
		if(!c.configure(role,f.Seed,true)) throw "BB_GUEST_CTRL_QA_SCENE_ROSTER";
		local a=c.parseReport(event.Pair.A,"party_A",f.Seed), b=c.parseReport(event.Pair.B,"party_B",f.Seed);
		if(a==null || b==null || a.revision!=rev || b.revision!=rev)
			throw "BB_GUEST_CTRL_QA_SCENE_PAIR";
		local scene=this.new("scripts/scenarios/tactical/coop_guest_neutral_field_scene");
		if(!scene.configureField(f,tile,qa.m.Catalog,event.Admission,role,a.brothers,b.brothers,__PLAYER_FIRST__,__PLAYER_EDGE__,__COMPANY_EDGE__))
			throw "BB_GUEST_CTRL_QA_SCENE_CONFIG";
		// Pin the authoritative world object before entering. No battle result
		// or roster/world side effect is applied by this preflight.
		local returnGate=this.new("scripts/coop_guest_neutral_world_return");
		if(!returnGate.prepare(root,event.Admission,f,role=="party_A"?qa.m.Proof:null))
			throw "BB_GUEST_CTRL_QA_FIELD_RETURN_PIN";
		local next={Role=role,Encounter=event.Encounter,Opponent=f.Opponent,Serial=event.Serial,
			CountA=a.brothers.len(),CountB=b.brothers.len(),CountE=f.Troops.len(),Scene=scene,ReturnGate=returnGate,Seen=false,
			MoveProbe=!repeated && __MOVE_PROBE__,PlayerEdge=__PLAYER_EDGE__,GuestCompanyEdge=__COMPANY_EDGE__,GuestCompanyContinue=__COMPANY_CONTINUE__,BothCompaniesWithdraw=__BOTH_WITHDRAW__,RequireAI=__REQUIRE_AI__,ReturnRout=__RETURN_ROUT__,ReturnProbe=!repeated && __RETURN_PROBE__,
			PreviousEncounter=repeated?previous.Encounter:null};
		if(repeat) root.CoopQANeutralTactical=next; else root.CoopQANeutralTactical<-next;
		// Isolated entry witness only. The previous checkpoint is complete;
		// discard its runtime driver, not player saves or campaign objects.
		if("CoopScopedNative" in root) delete root.CoopScopedNative;
		if("CoopTacticalOwnership" in root) delete root.CoopTacticalOwnership;
		this.m.CombatStartTime=this.Time.getVirtualTimeF();
		this.Time.setVirtualTime(0);
		this.Stash.setLocked(true);
		local layer=this.RootState.add("TacticalFromWorldState","scripts/states/tactical_state");
		layer.setScenario(scene);
		this.hide();
	}
	
	function coopQAGuestNeutralConsent(root,nom,now)
"@
$world=$world.Replace('__MOVE_PROBE__',$(if($MoveProbe){'true'}else{'false'})).
    Replace('__PLAYER_FIRST__',$(if($MoveProbe -and !$StockInitiative){'true'}else{'false'})).
    Replace('__REQUIRE_AI__',$(if($MoveProbe -and $StockInitiative){'true'}else{'false'})).
    Replace('__RETURN_ROUT__',$(if($ReturnRout){'true'}else{'false'})).
    Replace('__RETURN_PROBE__',$(if($ReturnProbe){'true'}else{'false'})).
    Replace('__REENTER__',$(if($ReturnReenter){'true'}else{'false'})).
    Replace('__PLAYER_EDGE__',$(if($PlayerEdge){'true'}else{'false'})).
    Replace('__COMPANY_EDGE__',$(if($GuestCompanyEdge){'true'}else{'false'})).
    Replace('__COMPANY_CONTINUE__',$(if($GuestCompanyContinue){'true'}else{'false'})).
    Replace('__BOTH_WITHDRAW__',$(if($BothCompaniesWithdraw){'true'}else{'false'}))
if($ReturnProbe){
 $liveAnchor='if ("CoopPreviewResumed" in _root && _root.CoopPreviewResumed) return true;'
 $liveNeutral=@"
if ("CoopQANeutralTactical" in _root)
		{
			local q=_root.CoopQANeutralTactical;
			if(q.ReturnProbe && "Returned" in q && q.Returned && q.ReturnGate.worldContinues(_root,q.Flow))
				return true;
		}
		if ("CoopPreviewResumed" in _root && _root.CoopPreviewResumed) return true;
"@
 $world=Once $world $liveAnchor $liveNeutral
 $returnAnchor="function onReturnedFromTactical()"+[char]10+[char]9+"{"
 $returnEntry=@"
function onReturnedFromTactical()
	{
		local neutralRoot=this.getroottable();
		if("CoopQANeutralTactical" in neutralRoot && neutralRoot.CoopQANeutralTactical.ReturnProbe)
		{
			local q=neutralRoot.CoopQANeutralTactical;
			if("Returned" in q) return;
			if(!("Left" in q) || q.Flow.m.Routed!=q.ReturnRout) throw "BB_NEUTRAL_QA_RETURN_WRONG_OUTCOME";
			local plan=q.ReturnGate.check(neutralRoot,this.World,q.Flow);
			local expected=q.ReturnRout?"preserve-world-party":"retire-exact-party";
			if(plan==null || (q.Role=="party_A" && plan.Action!=expected) ||
				(q.Role=="party_B" && plan.Action!="await-authoritative-map"))
				throw "BB_NEUTRAL_QA_RETURN_PREFLIGHT";
			local final=q.Flow.settleOwn(neutralRoot,this.World.getPlayerRoster(),this.World.Assets,this.World.Statistics.getFlags());
			if(final==null || (final.Paid==null)!=q.ReturnRout)
				throw "BB_NEUTRAL_QA_RETURN_SETTLE";
			local count=0;
			local defeat=function(npc){
				if(npc!=plan.NPC || !npc.isAlive()) return false;
				++count;
				npc.die();
				return !npc.isAlive();
			};
			if(!q.ReturnGate.commit(neutralRoot,this.World,q.Flow,defeat) ||
				q.ReturnGate.commit(neutralRoot,this.World,q.Flow,defeat) ||
				count!=(q.Role=="party_A" && !q.ReturnRout?1:0))
				throw "BB_NEUTRAL_QA_RETURN_COMMIT";
			q.Returned<-true;
			if("CoopTacticalOwnership" in neutralRoot && neutralRoot.CoopTacticalOwnership==q.Gate)
				delete neutralRoot.CoopTacticalOwnership;
			this.initLoadingScreenHandler();
			this.sendMessageToSiblings("FullyLoaded");
			this.Tactical.setActive(false);
			this.Time.setVirtualTime(this.m.CombatStartTime);
			this.m.CombatStartTime=0;
			this.setAutoPause(false);
			this.setPause(true);
			this.Stash.setLocked(false);
			this.show();
			local p=this.getPlayer(), tile=p==null?null:p.getTile();
			if(tile==null || !this.isVisible() || (q.Role=="party_A" && plan.NPC.isAlive()!=q.ReturnRout))
				throw "BB_NEUTRAL_QA_RETURN_VISIBLE";
			this.logInfo("BB_NEUTRAL_QA_RETURN_WORLD role="+q.Role+" opponent="+q.Opponent+
				" result="+q.Flow.m.Result+" tile="+tile.SquareCoords.X+","+tile.SquareCoords.Y+
				" disposition="+plan.Action+" worldCommits="+count);
			return;
		}
"@
 $world=Once $world $returnAnchor $returnEntry
}
if($ReturnReenter){
 $boot=@'
		if (!("CoopScopedNative" in _root) || _root.CoopScopedNative==null ||
			!("Returned" in _root.CoopScopedNative) || !_root.CoopScopedNative.Returned ||
			!("Checkpoint" in _root.CoopScopedNative) || _root.CoopScopedNative.Checkpoint==null ||
			!_root.CoopScopedNative.Checkpoint.Done || this.m.CoopLiveWanderers==null ||
			!("CoopLiveApplicationMux" in _root) || !_root.CoopLiveApplicationMux.ready()) return;
'@
 $again=@"
		if("CoopQANeutralTactical" in _root && "Returned" in _root.CoopQANeutralTactical)
		{
			local q=_root.CoopQANeutralTactical, qa=_root.CoopQAGuestNeutralPilot, now=this.Time.getRealTimeF();
			if(!this.isVisible() || this.isInLoadingScreen() || (!("Rearmed" in q) && !q.ReturnGate.worldContinues(_root,q.Flow))) return;
			if(!("Rearmed" in q))
			{
				if(!qa.rearmAfterRout(q.ReturnGate,q.Flow)) throw "BB_NEUTRAL_QA_SECOND_REARM_REFUSED";
				q.Rearmed<-true;
				q.SecondAt<-now;
				this.logInfo("BB_NEUTRAL_QA_SECOND_ARMED role="+q.Role+" opponent="+q.Opponent+
					" old="+q.Encounter+" floor="+qa.m.Nom.m.PreviousSeq);
			}
			if("SecondTimedOut" in q) return;
			if(now-q.SecondAt>32.0)
			{
				q.SecondTimedOut<-true;
				this.logInfo("BB_NEUTRAL_QA_SECOND_TIMEOUT role="+q.Role+" opponent="+q.Opponent);
				return;
			}
			if(q.Role=="party_B" && qa.m.Nom.m.LastSent==null && this.m.CoopLiveWanderers!=null &&
				!this.m.MenuStack.hasBacksteps() && !this.DialogScreen.isVisible() && !this.DialogScreen.isAnimating())
			{
				local m=this.m.CoopLiveWanderers, id=q.Opponent.tointeger();
				local target=id in m.m.Markers?m.m.Markers[id]:null;
				local seq=m.m.AcceptedSequence.tostring();
				if(target!=null && target.isAlive() && target.getObservationFamily()==4 &&
					this.new("scripts/coop_world_sync").compareDecimal(seq,qa.m.Nom.m.PreviousSeq)>0)
				{
					local pixel=this.coopQAGuestCtrlPixel(target);
					if(pixel!=null)
					{
						local was=this.m.IsForcingAttack, key={State=1,getState=function(){return this.State;},
							getKey=function(){return 95;},getModifier=function(){return 0;}};
						local mouse={X=pixel.X,Y=pixel.Y,getID=function(){return 1;},getState=function(){return 1;},
							getX=function(){return this.X;},getY=function(){return this.Y;}};
						try
						{
							this.onKeyInput(key);
							if(!this.m.IsForcingAttack) throw "BB_NEUTRAL_QA_SECOND_KEY_REFUSED";
							this.onMouseInput(mouse);
						}
						catch(e){this.m.IsForcingAttack=was;throw e;}
						this.m.IsForcingAttack=was;
						local sent=qa.m.Nom.m.LastSent, claim=sent==null?null:qa.m.Nom.decode(sent.Wire);
						if(claim!=null && claim.Id==id)
							this.logInfo("BB_NEUTRAL_QA_SECOND_CTRL role="+q.Role+" opponent="+id+" seq="+seq);
						else
						{
							local player=this.getPlayer();
							if(player!=null){player.setPath(null);player.setDestination(null);}
						}
					}
				}
			}
			this.coopQAGuestNeutralConsent(_root,qa.m.Nom,now);
			return;
		}
"@
 $world=Once $world $boot ($again+[char]10+$boot)
}
if($GuestCompanyEdge){
 $returnAnchor="function onReturnedFromTactical()"+[char]10+[char]9+"{"
 $returnCompany=@"
function onReturnedFromTactical()
	{
		local sg=this.getroottable();
		if("CoopQANeutralTactical" in sg)
		{
			local q=sg.CoopQANeutralTactical;
			if(q.BothCompaniesWithdraw && q.Role=="party_A" && "HostLeft" in q && q.HostLeft)
			{
				if("BothReturned" in q) return;
				local final=q.HostWithdraw.apply(sg,this.World,this.World.getPlayerRoster(),this.World.Assets.getMoney());
				if(final==null || final.Count!=q.CountA || this.World.Assets.getMoney()!=q.EdgeMoney)
					throw "BB_NEUTRAL_QA_BOTH_WITHDRAW_SETTLE";
				q.BothReturned<-true;
				this.initLoadingScreenHandler();
				this.sendMessageToSiblings("FullyLoaded");
				this.Tactical.setActive(false);
				this.Time.setVirtualTime(this.m.CombatStartTime);
				this.m.CombatStartTime=0;
				this.setAutoPause(false);
				this.setPause(true);
				this.Stash.setLocked(false);
				this.show();
				if(!this.isVisible() || !q.ReturnGate.m.Ticket.NPC.isAlive()) throw "BB_NEUTRAL_QA_BOTH_WITHDRAW_VISIBLE";
				this.logInfo("BB_NEUTRAL_QA_BOTH_WITHDRAW_HOST_MAP role="+q.Role+" id="+q.Encounter+
					" opponent="+q.Opponent+" hostSurvivors="+final.Count+" moneyUnchanged=true npcPreserved=true");
				return;
			}
			if(q.GuestCompanyEdge && q.Role=="party_B" && "CompanyExit" in q && q.CompanyExit)
			{
				if("CompanyReturned" in q) return;
				local own=q.Withdraw.applyGuest(sg,this.World.getPlayerRoster());
				if(own==null || own.Count!=q.CountB || this.World.Assets.getMoney()!=q.EdgeMoney)
					{
					this.logInfo("BB_NEUTRAL_QA_COMPANY_EDGE_SETTLE_REFUSED pin="+q.Withdraw.m.ReturnRevision+
						" view="+sg.coopNativeEncounterSnapshot()+" moneyUnchanged="+(this.World.Assets.getMoney()==q.EdgeMoney));
					throw "BB_NEUTRAL_QA_COMPANY_EDGE_SETTLE";
				}
				q.CompanyReturned<-true;
				if("CoopTacticalOwnership" in sg && sg.CoopTacticalOwnership==q.Gate)
					delete sg.CoopTacticalOwnership;
				this.initLoadingScreenHandler();
				this.sendMessageToSiblings("FullyLoaded");
				this.Tactical.setActive(false);
				this.Time.setVirtualTime(this.m.CombatStartTime);
				this.m.CombatStartTime=0;
				this.setAutoPause(false);
				this.setPause(true);
				this.Stash.setLocked(false);
				this.show();
				if(!this.isVisible() || !q.Withdraw.guestReturnVerified(sg)) throw "BB_NEUTRAL_QA_COMPANY_EDGE_WORLD";
				this.logInfo("BB_NEUTRAL_QA_COMPANY_EDGE_GUEST_MAP role="+q.Role+" id="+q.Encounter+
					" survivors="+own.Count+" moneyUnchanged=true");
				return;
			}
		}
"@
 $world=Once $world $returnAnchor $returnCompany
}
$anchor=@"
		if (this.m.Scenario != null && "CoopScopedNative" in root)
"@
$add=@"
		if ("CoopQANeutralTactical" in root)
		{
			local q=root.CoopQANeutralTactical, actor=this.Tactical.TurnSequenceBar.getActiveEntity();
			if(!q.Seen && !("Failed" in q) && actor!=null && this.m.Scenario==q.Scene)
			{
				local s=this.new("scripts/coop_encounter_snapshot").decode(root.coopNativeEncounterSnapshot());
				local scene=this.m.Scenario, rows=scene.getQARows(), enemies=scene.m.Enemies;
				if(s==null || this.new("scripts/coop_location_admission").agreed(s,{Opponent=q.Opponent})!=q.Encounter ||
					rows==null || rows.len()!=q.CountA+q.CountB || enemies==null || enemies.len()!=q.CountE ||
					this.World.State.isVisible()) throw "BB_GUEST_CTRL_QA_TACTICAL_ENTRY";
				local a=0,b=0,witness="";
				foreach(row in rows)
				{
					if(!row.Actor.isAlive() || !row.Actor.isPlacedOnMap()) throw "BB_GUEST_CTRL_QA_TACTICAL_PLAYER";
					if(row.Company=="party_A") ++a; else if(row.Company=="party_B") ++b;
					local xy=row.Actor.getTile().SquareCoords;
					witness+=";"+row.Company+","+row.Slot+","+xy.X+","+xy.Y+","+row.Actor.getHitpoints();
				}
				foreach(row in enemies)
				{
					local actual=row.Actor.getType();
					if(!row.Actor.isAlive() || !row.Actor.isPlacedOnMap() || !scene.acceptsLiveType(row.Declared,actual))
					{
						q.Failed<-true;
						this.logInfo("BB_GUEST_CTRL_QA_TACTICAL_NPC_MISMATCH role="+q.Role+
							" id="+q.Encounter+" slot="+row.Slot+" path="+row.Declared.Script+
							" expected="+row.Declared.Type+" actual="+actual+
							" alive="+row.Actor.isAlive()+" placed="+row.Actor.isPlacedOnMap());
						return;
					}
					local xy=row.Actor.getTile().SquareCoords;
					witness+=";E,"+row.Declared.Type+","+actual+","+row.Declared.Variant+","+xy.X+","+xy.Y+","+row.Actor.getHitpoints();
				}
				if(a!=q.CountA || b!=q.CountB) throw "BB_GUEST_CTRL_QA_TACTICAL_COMPANIES";
				q.Seen=true;
				if(q.PreviousEncounter!=null)
					this.logInfo("BB_NEUTRAL_QA_SECOND_FIELD role="+q.Role+" old="+q.PreviousEncounter+
						" new="+q.Encounter+" opponent="+q.Opponent+" serial="+q.Serial);
				this.logInfo("BB_GUEST_CTRL_QA_FIELD_ENTERED role="+q.Role+" id="+q.Encounter+
					" opponent="+q.Opponent+" a="+a+" b="+b+" enemies="+q.CountE+" roster="+witness);
			}
			if("RoutAt" in q && !("Failed" in q))
			{
				root.coopNativeWorldSnapshot();
				if("Left" in q) return;
				if(this.Time.getRealTimeF()-q.RoutAt>24.0)
				{
					q.Failed<-true;
					local s=q.Flow.m;
					this.logInfo("BB_NEUTRAL_QA_RETURN_TIMEOUT role="+q.Role+
						" reported="+s.Reported+" confirmed="+s.Confirmed+" closed="+s.Closed+
						" reply="+s.LastReturnReply+" link="+root.coopNativePeerLink()+
						" phase="+root.coopNativeWorldPhase()+" view="+root.coopNativeEncounterSnapshot());
					return;
				}
				local proved=false;
				try { proved=q.Flow.readyToReturn(root); }
				catch(e)
				{
					q.Failed<-true;
					this.logInfo("BB_NEUTRAL_QA_RETURN_COMPARISON_FAILED role="+q.Role+" reason="+e);
					return;
				}
				if(proved)
				{
					q.Left<-true;
					this.exitTactical();
				}
				return;
			}
			if(q.GuestCompanyContinue && q.Role=="party_A" && "CompanyExit" in q && !("HostContinued" in q))
			{
				root.coopNativeWorldSnapshot();
				local bar=this.Tactical.TurnSequenceBar, active=bar.getActiveEntity();
				if(this.Time.getRealTimeF()-q.WithdrawAt>(q.BothCompaniesWithdraw?52.0:34.0) || !q.Withdraw.splitVerified(root) ||
					this.Tactical.Entities.isCombatFinished())
				{
					q.HostContinued<-false;
					this.logInfo("BB_NEUTRAL_QA_COMPANY_EDGE_HOST_TURN_REFUSED role="+q.Role+
						" active="+(active==null?"none":active.getID().tostring())+
						" finished="+this.Tactical.Entities.isCombatFinished()+
						" view="+root.coopNativeEncounterSnapshot());
					return;
				}
				local slot=null;
				if(active!=null)
					foreach(row in q.Scene.getQARows())
						if(row.Company=="party_A" && row.Actor.getID()==active.getID()) slot=row.Slot;
				if(active!=null && !("HostTurnFrom" in q))
				{
					if(slot==null) throw "BB_NEUTRAL_QA_COMPANY_EDGE_HOST_OWNER";
					if("CoopTacticalOwnership" in root && root.CoopTacticalOwnership==q.Gate)
						delete root.CoopTacticalOwnership;
					q.HostTurnFrom<-slot;
					this.setInputLocked(false);
					bar.onNextTurnButtonPressed();
				}
				else if(slot!=null && slot!=q.HostTurnFrom && !("HostNextAt" in q))
				{
					q.HostNextAt<-this.Time.getRealTimeF();
					this.logInfo("BB_NEUTRAL_QA_COMPANY_EDGE_HOST_TURN_PASS role="+q.Role+" id="+q.Encounter+
						" from="+q.HostTurnFrom+" to="+slot+" opponent="+q.Opponent);
				}
				else if(slot!=null && "HostNextAt" in q &&
					(!q.BothCompaniesWithdraw || this.Time.getRealTimeF()-q.HostNextAt>=12.0))
				{
					q.HostContinued<-true;
					if(q.BothCompaniesWithdraw)
						this.logInfo("BB_NEUTRAL_QA_COMPANY_EDGE_SHOWCASE_SPLIT role="+q.Role+
							" id="+q.Encounter+" seconds="+(this.Time.getRealTimeF()-q.HostNextAt));
					if(q.BothCompaniesWithdraw)
					{
						// Explicit QA ending stimulus for the remaining solo team.
						// Never use this to automate a live player's withdrawal.
						local retreated=this.Tactical.getRetreatRoster(), rows=q.Scene.getQARows();
						foreach(row in rows)
						{
							if(row.Company!="party_A") continue;
							local unit=row.Actor;
							if(!unit.isAlive() || !unit.isPlacedOnMap()) throw "BB_NEUTRAL_QA_BOTH_WITHDRAW_ACTOR";
							unit.m.IsTurnDone=true;
							unit.m.IsAbleToDie=false;
							retreated.add(unit);
							unit.removeFromMap();
							if(bar.getCurrentEntities().find(unit)!=null) bar.removeEntity(unit);
						}
						local rules=this.Const.Tactical.CombatResult;
						this.Tactical.Entities.setLastCombatResult(rules.PlayerRetreated);
						this.Tactical.Entities.checkCombatFinished(true);
						q.HostWithdraw<-this.new("scripts/coop_neutral_host_withdrawal");
						local pin=q.ReturnGate.m.Ticket;
						if(!q.HostWithdraw.prepare(root,pin,this.World,this.Tactical,rows,rules,q.EdgeMoney))
						{
							local d=this.new("scripts/coop_encounter_snapshot").decode(root.coopNativeEncounterSnapshot());
							this.logInfo("BB_NEUTRAL_QA_BOTH_WITHDRAW_PREPARE_REFUSED finished="+
								this.Tactical.Entities.isCombatFinished()+" result="+this.Tactical.Entities.getCombatResult()+
								" expected="+rules.PlayerRetreated+" online="+q.HostWithdraw.available(root,pin)+
								" exactParty="+q.HostWithdraw.exactParty(this.World,pin)+" scope="+q.HostWithdraw.hostScope(d,pin)+
								" moneyType="+typeof q.EdgeMoney+" retreatRoster="+retreated.getAll().len());
							throw "BB_NEUTRAL_QA_BOTH_WITHDRAW_PREPARE";
						}
						if(!q.HostWithdraw.close(root,this.World))
						{
							this.logInfo("BB_NEUTRAL_QA_BOTH_WITHDRAW_CLOSE_REFUSED view="+root.coopNativeEncounterSnapshot());
							throw "BB_NEUTRAL_QA_BOTH_WITHDRAW_CLOSE";
						}
						q.HostLeft<-true;
						this.logInfo("BB_NEUTRAL_QA_BOTH_WITHDRAW_RETIRED role="+q.Role+" id="+q.Encounter+
							" disposition=PlayerRetreated view="+root.coopNativeEncounterSnapshot());
						this.exitTactical();
					}
					return;
				}
if(active!=null) this.updateCurrentEntity();
				this.Tactical.CameraDirector.update();
				this.Tactical.getCamera().update();
				this.Tactical.update();
				this.updateScene();
				this.updateOrientationOverlays();
				this.updateCameraScrolling();
				this.m.Factions.update();
				return;
			}
			if("Withdraw" in q && !("Failed" in q) && !("CompanyExit" in q))
			{
				root.coopNativeWorldSnapshot();
				if(this.Time.getRealTimeF()-q.WithdrawAt>24.0)
				{
					q.Failed<-true;
					this.logInfo("BB_NEUTRAL_QA_COMPANY_EDGE_TIMEOUT role="+q.Role+" peer="+q.Withdraw.m.PeerMatched+
						" committed="+q.Withdraw.m.Committed+" view="+root.coopNativeEncounterSnapshot());
					return;
				}
				local split=false;
				try {split=q.Withdraw.exchange(root);}
				catch(e)
				{
					q.Failed<-true;
					this.logInfo("BB_NEUTRAL_QA_COMPANY_EDGE_EXCHANGE_FAILED role="+q.Role+" reason="+e);
					return;
				}
				if(split)
				{
					q.CompanyExit<-true;
					if(q.Role=="party_B") this.exitTactical();
					else
					{
						if(this.Tactical.Entities.isCombatFinished() || this.World.Assets.getMoney()!=q.EdgeMoney ||
							this.Tactical.TurnSequenceBar.getActiveEntity()==null)
							throw "BB_NEUTRAL_QA_COMPANY_EDGE_HOST_CLOSED";
						this.Tactical.EventLog.log("Союзный отряд отступил. Вы можете продолжить бой или тоже отойти.");
						if(q.BothCompaniesWithdraw && "CoopMapRoleHudWitness" in root)
							this.m.TacticalScreen.m.JSHandle.asyncCall("coopFlashNotice","withdraw");
						this.logInfo("BB_NEUTRAL_QA_COMPANY_EDGE_NOTICE role="+q.Role+" id="+q.Encounter);
						this.logInfo("BB_NEUTRAL_QA_COMPANY_EDGE_HOST_STILL role="+q.Role+" id="+q.Encounter+
							" opponent="+q.Opponent+" hostOnMap="+q.CountA+" enemyOnMap="+q.CountE);
					}
				}
				return;
			}
			if(q.Seen && q.MoveProbe && !("MoveDone" in q) && !("Failed" in q))
			{
				local scene=this.m.Scenario, rows=scene.getQARows();
				if(!("Driver" in q))
				{
					local gate=this.new("scripts/coop_tactical_ownership"), enemies=[];
					if(actor==null || !gate.configure(q.Role,q.Encounter))
						throw "BB_GUEST_CTRL_QA_MOVE_OWNER_SCOPE";
					foreach(row in rows)
						if(!gate.bindActor(row.Actor,row.Company)) throw "BB_GUEST_CTRL_QA_MOVE_OWNER_BIND";
					if(!gate.recordHostTurn(actor,"1")) throw "BB_GUEST_CTRL_QA_MOVE_TURN";
					foreach(row in scene.m.Enemies) enemies.push({Slot=row.Slot,Actor=row.Actor});
					if(this.Const.AI.ParallelizationMode) this.Root.setBackgroundTaskCallback(null);
					root.CoopTacticalOwnership<-gate;
					q.Driver<-this.new("scripts/coop_scoped_battle_driver");
					if(!q.Driver.start({Role=q.Role,Battle=q.Encounter,Gate=gate,Rows=rows,Enemies=enemies,
						AllowRetreat=q.PlayerEdge,RecoverRaidAI=true},root,this.Tactical,this.Const)) throw "BB_GUEST_CTRL_QA_MOVE_START";
					q.Gate<-gate;
					if(q.PlayerEdge)
					{
						q.EdgeMoney<-this.World.Assets.getMoney();
						q.EdgeCount<-0;
						q.EdgeSeen<-{};
						q.EdgeSent<-false;
						if(!q.GuestCompanyEdge)
						{
							foreach(row in rows)
								if(row.Company=="party_B" && row.Slot==1)
								{
									local tile=row.Actor.getTile(), xy=tile.SquareCoords;
									if(xy.X!=1) throw "BB_NEUTRAL_QA_EDGE_WALK_BAD_START";
									q.EdgeStart<-{X=xy.X,Y=xy.Y,AP=row.Actor.getActionPoints()};
								}
							if(!("EdgeStart" in q)) throw "BB_NEUTRAL_QA_EDGE_WALK_NO_ACTOR";
							q.EdgeWalkAt<-null;
							q.EdgeWalkSent<-false;
						}
					}
					if(q.ReturnProbe)
					{
						q.Flow<-this.new("scripts/coop_qa_neutral_victory_flow");
						if(!q.Flow.arm(root,{Role=q.Role,Encounter=q.Encounter,Opponent=q.Opponent,
							Money=this.World.Assets.getMoney(),Loot=[0,0,0,0],NeutralRout=q.ReturnRout}))
							throw "BB_NEUTRAL_QA_RETURN_ARM";
					}
					q.Moves<-{};
					q.Denied<-false;
					q.AiCount<-0;
					q.MoveAt<-this.Time.getRealTimeF();
				}
				if(this.Time.getRealTimeF()-q.MoveAt>48.0)
				{
					q.Driver.stop(root);
					q.Failed<-true;
					this.logInfo("BB_GUEST_CTRL_QA_FIELD_MOVE_DRIVER_FAILED role="+q.Role+
						" reason=overall-timeout moves="+q.Moves.len()+" ai="+q.AiCount);
					return;
				}
				root.coopNativeWorldSnapshot();
				local result=null;
				try
				{
					result=q.Driver.tick(root,this.Tactical,this.Time,this.Const,this.updateCurrentEntity.bindenv(this),
						function(seed){this.Math.seedRandomString(seed);}.bindenv(this));
				}
				catch(e)
				{
					q.Failed<-true;
					local f=q.Driver.m.Channel.m.Flight;
					local status=f==null?"no-flight":"begun="+f.Begun+" report="+(f.Report!=null)+
						" revision="+f.Revision+" compared="+f.Compared+" final="+f.FinalSent+" release="+f.ReleaseRevision;
					this.logInfo("BB_GUEST_CTRL_QA_FIELD_MOVE_DRIVER_FAILED role="+q.Role+
						" reason="+e+" "+status);
					return;
				}
				if(result!=null && result.Kind=="retreat" && q.PlayerEdge)
				{
					local action=result.Order.Query, slot=action.Slot, count=q.EdgeCount+1;
					if(action.Owner!="party_B" || slot in q.EdgeSeen || slot<1 || slot>q.CountB)
						throw "BB_NEUTRAL_QA_PLAYER_EDGE_DUPLICATE_OR_WRONG_SLOT";
					local removed=null, hostAlive=0, guestAlive=0;
					foreach(row in rows)
					{
						if(row.Company=="party_B" && row.Slot==slot) removed=row.Actor;
						else if(row.Actor.isAlive() && row.Actor.isPlacedOnMap())
							if(row.Company=="party_A") ++hostAlive; else ++guestAlive;
					}
					local roster=this.Tactical.getRetreatRoster().getAll(), seen=0;
					foreach(unit in roster)
						if(removed!=null && unit.getID()==removed.getID()) ++seen;
					local e=this.new("scripts/coop_encounter_snapshot").decode(root.coopNativeEncounterSnapshot());
					if(removed==null || !removed.isAlive() || removed.isPlacedOnMap() || seen!=1 ||
						hostAlive!=q.CountA || guestAlive!=q.CountB-count || this.Tactical.Entities.isCombatFinished() ||
						e==null || e.A.Id!=q.Encounter || e.B.Id!=q.Encounter ||
						this.World.Assets.getMoney()!=q.EdgeMoney)
						throw "BB_NEUTRAL_QA_PLAYER_EDGE_STATE";
					foreach(row in scene.m.Enemies)
						if(!row.Actor.isAlive() || !row.Actor.isPlacedOnMap()) throw "BB_NEUTRAL_QA_PLAYER_EDGE_ENEMY";
					local a=result.After;
					if(a.Out!="party_B:"+slot) throw "BB_NEUTRAL_QA_PLAYER_EDGE_SLOT";
					if(!q.GuestCompanyEdge && (q.EdgeWalkAt==null || a.X!=0 || a.Y!=q.EdgeWalkY))
						throw "BB_NEUTRAL_QA_EDGE_WALK_NO_MATCHING_EXIT";
					q.EdgeSeen[slot]<-true;
					q.EdgeCount=count;
					q.EdgeSent=false;
					this.logInfo("BB_NEUTRAL_QA_PLAYER_EDGE_PASS role="+q.Role+" id="+q.Encounter+
						" out="+a.Out+" edge="+a.Edge+" next="+a.Next+" epoch="+a.Epoch+
						" hostOnMap="+hostAlive+" guestOnMap="+guestAlive+" enemyOnMap="+q.CountE);
					if(!q.GuestCompanyEdge || count==q.CountB)
					{
						q.Driver.stop(root);
						q.MoveDone<-true;
						if(q.GuestCompanyEdge)
						{
							q.Withdraw<-this.new("scripts/coop_neutral_guest_withdrawal");
							if(!q.Withdraw.prepare(root,q.Encounter,q.Opponent,rows,this.Tactical,a.Epoch))
								throw "BB_NEUTRAL_QA_COMPANY_EDGE_PREPARE";
							q.WithdrawAt<-this.Time.getRealTimeF();
						}
					}
					return;
				}
				if(result!=null && result.Kind=="move")
				{
					local m=result.Order.Query, a=result.After;
					if(q.PlayerEdge && !q.GuestCompanyEdge)
					{
						local moved=null;
						foreach(row in rows)
							if(row.Company=="party_B" && row.Slot==1) moved=row.Actor;
						if(m.Owner!="party_B" || m.Slot!=1 || moved==null || !moved.isPlacedOnMap() ||
							q.EdgeWalkAt!=null || moved.getTile().SquareCoords.X!=0 ||
							moved.getTile().SquareCoords.Y!=a.Y || a.X!=0 || a.AP>=q.EdgeStart.AP ||
							this.Tactical.getNavigator().isTravelling(moved))
							throw "BB_NEUTRAL_QA_EDGE_WALK_NOT_NATIVE";
						q.EdgeWalkY<-a.Y;
						q.EdgeWalkAt=this.Time.getRealTimeF();
						this.logInfo("BB_NEUTRAL_QA_EDGE_WALK_PASS role="+q.Role+" id="+q.Encounter+
							" actor=party_B:1 from="+q.EdgeStart.X+","+q.EdgeStart.Y+
							" to="+a.X+","+a.Y+" ap="+q.EdgeStart.AP+">"+a.AP);
					}
					if(m.Owner in q.Moves) throw "BB_GUEST_CTRL_QA_MOVE_REPLAY";
					q.Moves[m.Owner]<-true;
					this.logInfo("BB_GUEST_CTRL_QA_FIELD_MOVE role="+q.Role+" id="+q.Encounter+" owner="+m.Owner+
						" slot="+m.Slot+" to="+a.X+","+a.Y+" ap="+a.AP+" fatigue="+a.Fat);
				}
				if(result!=null && result.Kind=="enemy")
				{
					++q.AiCount;
					local e=result.After;
					this.logInfo("BB_GUEST_CTRL_QA_FIELD_STOCK_AI role="+q.Role+" id="+q.Encounter+
						" next="+e.Owner+":"+e.Slot+" epoch="+e.Epoch);
				}
				if(q.Moves.len()==2 && (!q.RequireAI || q.AiCount>0))
				{
					q.Driver.stop(root);
					q.MoveDone<-true;
					this.logInfo("BB_GUEST_CTRL_QA_FIELD_MOVE_PAIR_PASS role="+q.Role+" id="+q.Encounter);
					if(q.ReturnProbe)
					{
						// Explicit QA stimulus, using the same engine functions as
						// the stock "let the enemies flee" dialog. Not natural morale AI.
						if(this.Tactical.Entities.isCombatFinished()) throw "BB_NEUTRAL_QA_RETURN_TOO_LATE";
						local rules=this.Const.Tactical.CombatResult;
						if(q.ReturnRout)
						{
							this.Tactical.Entities.makeAllHostilesRetreat();
							this.Tactical.Entities.setLastCombatResult(rules.EnemyRetreated);
						}
						else
						{
							// Deterministic isolated fixture: actual native removals;
							// the engine, not the mod, determines EnemyDestroyed.
							foreach(row in scene.m.Enemies)
								if(row.Actor!=null && row.Actor.isAlive()) row.Actor.killSilently();
						}
						this.Tactical.Entities.checkCombatFinished(true);
						if(!this.Tactical.Entities.isCombatFinished() ||
							this.Tactical.Entities.getCombatResult()!=(q.ReturnRout?rules.EnemyRetreated:rules.EnemyDestroyed) ||
							!q.Flow.acceptNative(root,rows,this.Tactical.Entities,this.Const,q.Gate,
								this.World.Assets,this.World.Statistics.getFlags(),this.Tactical.getRetreatRoster(),q.Driver.m.Swaps))
							throw "BB_NEUTRAL_QA_RETURN_NATIVE_RESULT";
						q.RoutAt<-this.Time.getRealTimeF();
						this.logInfo("BB_NEUTRAL_QA_RETURN_NATIVE role="+q.Role+" "+q.Flow.m.Result);
					}
					return;
				}
				local localTurn=q.Driver.localInput(this.Tactical);
				if(q.PlayerEdge && !q.EdgeSent && actor!=null && localTurn)
				{
					if(q.Role!="party_B" || q.Gate.ownerOf(actor.getID())!="party_B")
						throw "BB_NEUTRAL_QA_PLAYER_EDGE_INTENT_OWNER";
					if(!q.GuestCompanyEdge && q.EdgeWalkAt==null)
					{
						if(!q.EdgeWalkSent)
						{
							local tile=actor.getTile();
							for(local d=0;d<6;++d)
							{
								if(!tile.hasNextTile(d)) continue;
								local target=tile.getNextTile(d);
								if(target.SquareCoords.X==0 && target.IsEmpty &&
									target.Type!=this.Const.Tactical.TerrainType.Impassable &&
									root.CoopQAMoveIntent(actor,target)){q.EdgeWalkSent=true;break;}
							}
							if(!q.EdgeWalkSent) throw "BB_NEUTRAL_QA_EDGE_WALK_NO_LEGAL_MOVE";
						}
					}
					else if(q.GuestCompanyEdge || this.Time.getRealTimeF()-q.EdgeWalkAt>1.5)
					{
						if(actor.getTile().SquareCoords.X!=0 || !root.CoopScopedRetreatIntent(actor))
							throw "BB_NEUTRAL_QA_PLAYER_EDGE_INTENT";
						q.EdgeSent=true;
						this.logInfo("BB_NEUTRAL_QA_PLAYER_EDGE_SENT role="+q.Role+" id="+q.Encounter);
					}
				}
				this.setInputLocked(!localTurn);
				if(localTurn) this.updateCurrentEntity();
				this.Tactical.CameraDirector.update();
				this.Tactical.getCamera().update();
				this.Tactical.update();
				this.updateScene();
				this.updateOrientationOverlays();
				this.updateCameraScrolling();
				this.m.Factions.update();
				actor=this.Tactical.TurnSequenceBar.getActiveEntity();
				if(q.PlayerEdge || actor==null || q.Driver.m.Channel.m.Flight!=null) return;
				local owner=q.Gate.ownerOf(actor.getID()), tile=actor.getTile(), target=null;
				if(owner==null || tile==null) return;
				for(local d=0;d<6;++d)
				{
					if(!tile.hasNextTile(d)) continue;
					local next=tile.getNextTile(d);
					if(next.IsEmpty && next.Type!=this.Const.Tactical.TerrainType.Impassable){target=next;break;}
				}
				if(owner!=q.Role)
				{
					if(!q.Denied && target!=null)
					{
						if(root.CoopQAMoveIntent(actor,target)) throw "BB_GUEST_CTRL_QA_FOREIGN_MOVE_ACCEPTED";
						q.Denied=true;
						this.logInfo("BB_GUEST_CTRL_QA_FOREIGN_MOVE_REFUSED role="+q.Role+" owner="+owner);
					}
				}
				else if(q.Driver.localInput(this.Tactical))
				{
					if(owner in q.Moves) root.CoopQAEndTurnIntent(actor);
					else if(target!=null) root.CoopQAMoveIntent(actor,target);
				}
			}
			// No rewards or world settlement are implied by this probe.
			return;
		}
		if (this.m.Scenario != null && "CoopScopedNative" in root)
"@
$tactical=Once $tactical $anchor $add
if($MoveProbe){
 $old='"LocationResult" in raidRoot.CoopScopedNative && !("Returned" in raidRoot.CoopScopedNative);'
 $new='"LocationResult" in raidRoot.CoopScopedNative && !("Returned" in raidRoot.CoopScopedNative);'+[Environment]::NewLine+
     '        if("CoopQANeutralTactical" in raidRoot && raidRoot.CoopQANeutralTactical.MoveProbe) serialRaid=true;'
 $tactical=Once $tactical $old $new
}
$files=@('coop_location_siege_scene.nut','coop_guest_neutral_field_scene.nut')
foreach($leaf in $files){
 $from=Get-Item -LiteralPath (Join-Path $PSScriptRoot "src\scripts\scenarios\tactical\$leaf")
 $to=Join-Path $r.FullName "scripts\scenarios\tactical\$leaf"
 Plain $from
 if(Test-Path -LiteralPath $to){Plain (Get-Item -LiteralPath $to)}
 if(!$DryRun){[IO.File]::Copy($from.FullName,$to,$true)}
}
$moduleName='coop_guest_neutral_world_return.nut'
$returnSrc=Get-Item -LiteralPath (Join-Path $PSScriptRoot "src\scripts\$moduleName")
$returnDst=Join-Path $r.FullName "scripts\$moduleName"
Plain $returnSrc
if(Test-Path -LiteralPath $returnDst){Plain (Get-Item -LiteralPath $returnDst)}
if(!$DryRun){[IO.File]::Copy($returnSrc.FullName,$returnDst,$true)}
if($ReturnProbe){
 $flowName='coop_scoped_victory_flow.nut'
 $flowSrc=Get-Item -LiteralPath (Join-Path $PSScriptRoot "src\scripts\$flowName")
 # The packaged later location overlay owns the original filename.
 # Keep this neutral-only test implementation separate from its stock copy.
 $flowDst=Join-Path $r.FullName 'scripts\coop_qa_neutral_victory_flow.nut'
 Plain $flowSrc
 if(Test-Path -LiteralPath $flowDst){throw 'Duplicate isolated neutral victory flow'}
 $flowCode=Once ([IO.File]::ReadAllText($flowSrc.FullName)) 'this.coop_scoped_victory_flow <- {' 'this.coop_qa_neutral_victory_flow <- {'
 if(!$flowCode.Contains('LastReturnReply') -or !$flowCode.Contains('NeutralRout')){throw 'Wrong source for isolated neutral victory flow'}
 if(!$DryRun){[IO.File]::WriteAllText($flowDst,$flowCode)}
}
if($GuestCompanyEdge){
 foreach($leaf in @('coop_neutral_guest_withdrawal.nut','coop_neutral_host_withdrawal.nut','coop_retreat_world_settlement.nut')){
   $dep=Get-Item -LiteralPath (Join-Path $PSScriptRoot "src\scripts\$leaf")
   $dst=Join-Path $r.FullName "scripts\$leaf"
   Plain $dep
   if(Test-Path -LiteralPath $dst){Plain (Get-Item -LiteralPath $dst)}
   if(!$DryRun){[IO.File]::Copy($dep.FullName,$dst,$true)}
 }
}
if(!$DryRun){[IO.File]::WriteAllText($w.FullName,$world);[IO.File]::WriteAllText($t.FullName,$tactical)}
'BB_GUEST_CTRL_QA_FIELD_ENTRY_STAGE=PASS'