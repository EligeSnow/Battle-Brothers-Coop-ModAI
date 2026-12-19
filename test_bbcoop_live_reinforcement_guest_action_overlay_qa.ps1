[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod,[switch]$AllGuestSteps)
$ErrorActionPreference='Stop'
$r=(Resolve-Path -LiteralPath $Mod).ProviderPath
if((Split-Path -Leaf $r) -cne 'mod' -or (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $r))) -cne 'role-qa'){
    throw 'Only a disposable role-qa mod may receive the reinforcement action test.'
}
foreach($leaf in @('coop_scoped_turn_handoff.nut','coop_scoped_melee_order.nut','coop_scoped_player_controls.nut',
    'coop_scoped_action_channel.nut','coop_scoped_battle_driver.nut','coop_scoped_ai_turn.nut','coop_campaign_enemy_turn_qa.nut')){
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot $leaf) -Destination (Join-Path $r "scripts\$leaf")
}
$f=Join-Path $r 'scripts\states\tactical_state.nut'
$t=[IO.File]::ReadAllText($f).Replace([string][char]13,'')
function Replace-Exact([string]$s,[string]$a,[string]$b){
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw "Guest action seam: $a"}
    $s.Replace($a,$b)
}
$a=@'
				state.Noted=true;
				this.logInfo("COOP_LIVE_REINFORCE_QA_DEPLOYED role="+state.Role+" opponent="+state.Opponent+" "+layout.Receipt);
			}
			this.setInputLocked(true);
'@
$b=@'
				state.Noted=true;
				this.logInfo("COOP_LIVE_REINFORCE_QA_DEPLOYED role="+state.Role+" opponent="+state.Opponent+" "+layout.Receipt);
				local gate=this.new("scripts/coop_tactical_ownership");
				if (!gate.configure(state.Role,state.Encounter)) throw "LIVE_RF_GUEST_ACTION_QA_GATE";
				foreach(row in rows) if (!gate.bindActor(row.Actor,row.Company)) throw "LIVE_RF_GUEST_ACTION_QA_BIND";
				if (!gate.recordHostTurn(actor,"1") || gate.ownerOf(actor.getID()) != "party_A")
					throw "LIVE_RF_GUEST_ACTION_QA_OPENING_OWNER";
				root.CoopTacticalOwnership <- gate;
				state.Driver <- this.new("scripts/coop_scoped_battle_driver");
				state.AllGuestSteps <- __ALL_STEPS__;
				state.GuestMoved <- {};
				state.GuestPassed <- {};
				if (!state.Driver.start({Role=state.Role,Battle=state.Encounter,Gate=gate,Rows=rows,
					Enemies=[{Slot=1,Actor=foe}],AllowRetreat=false},root,this.Tactical,this.Const))
					throw "LIVE_RF_GUEST_ACTION_QA_DRIVER";
			}
			if ("Driver" in state) root.coopNativeWorldSnapshot();
			if ("Driver" in state && !("SceneReady" in state))
			{
				local ready="TA1;seed="+root.coopNativeSessionSeed()+";battle="+state.Encounter+
					";epoch=1;company=party_B;slot=1;nonce=722;kind=ai-receipt;ap=0;fat=0;stamp=26812";
				if (state.Role == "party_A")
				{
					local seen=root.coopNativeTakeGuestTactical();
					if (seen != "UNAVAILABLE" && seen != ready) throw "LIVE_RF_GUEST_ACTION_QA_SCENE_RECEIPT";
					if (seen == ready) state.SceneReady <- true;
				}
				else if (root.coopNativePublishGuestTactical(ready) == "QUEUED") state.SceneReady <- true;
				if ("SceneReady" in state) this.logInfo("COOP_LIVE_RF_GUEST_ACTION_QA_SCENE_READY role="+state.Role);
			}
			if ("SceneReady" in state && !("Finished" in state))
			{
				local gate=root.CoopTacticalOwnership, current=turns.getActiveEntity();
				local owns=state.Driver.localInput(this.Tactical);
				if (current != null && gate.ownerOf(current.getID()) == "party_B")
				{
					local from=current.getTile(), dst=null;
					for (local d=0; d<6 && dst == null; ++d)
						if (from.hasNextTile(d) && from.getNextTile(d).IsEmpty) dst=from.getNextTile(d);
					if (state.Role == "party_A" && (owns || (dst != null && this.coopConfirmMoveFromUI(current,dst))))
						throw "LIVE_RF_GUEST_ACTION_QA_HOST_CONTROLLED_GUEST";
					if (owns)
					{
						local slot=null;
						foreach (row in rows)
							if(row.Company=="party_B" && row.Actor.getID()==current.getID()) slot=row.Slot;
						if(slot==null) throw "LIVE_RF_GUEST_ACTION_QA_NO_SLOT";
						if(slot in state.GuestMoved)
						{
							if(!root.CoopQAEndTurnIntent(current)) throw "LIVE_RF_GUEST_ACTION_QA_GUEST_PASS";
						}
						else
						{
						local controls=state.Driver.m.Controls;
						local tried=false;
						for (local d=0; d<6 && !tried; ++d)
							if (from.hasNextTile(d))
							{
								local to=from.getNextTile(d), ask=controls.query(current,current,1,to,null);
								if (controls.proposal("move",ask,this.Tactical,this.Const) != null)
									tried=this.coopConfirmMoveFromUI(current,to);
							}
						if (!tried) throw "LIVE_RF_GUEST_ACTION_QA_NO_SAFE_STEP";
						}
					}
				}
				else if (owns && !root.CoopQAEndTurnIntent(current)) throw "LIVE_RF_GUEST_ACTION_QA_HOST_TURN";
				local event=null;
				try
				{
					event=state.Driver.tick(root,this.Tactical,this.Time,this.Const,this.updateCurrentEntity.bindenv(this),
						function(seed){this.Math.seedRandomString(seed);}.bindenv(this));
				}
				catch (e)
				{
					local x=state.Driver.m.Channel.m.Flight;
					this.logInfo("COOP_LIVE_RF_GUEST_ACTION_QA_WAIT role="+state.Role+" stage="+(x == null ? "none" :
						"rev="+x.Revision+" begun="+x.Begun+" report="+(x.Report != null)+" result="+x.ResultRevision+
						" compared="+x.Compared+" release="+x.ReleaseRevision)+" ack="+root.coopNativeNpcEntityStreamAckedRevision());
					throw e;
				}
				if (event != null && event.Kind == "move" && event.Order.Query.Owner == "party_B")
				{
					local q=event.Order.Query, a=event.After;
					if(q.Slot in state.GuestMoved) throw "LIVE_RF_GUEST_ACTION_QA_DUPLICATE_STEP";
					state.GuestMoved[q.Slot] <- true;
					if(!state.AllGuestSteps){state.Finished <- true;state.Driver.stop(root);}
					this.logInfo("COOP_LIVE_RF_GUEST_ACTION_QA role="+state.Role+" B"+q.Slot+
						";epoch="+q.Epoch+";end="+a.X+","+a.Y+";ap="+a.AP+";fat="+a.Fat);
				}
				if(state.AllGuestSteps && event!=null && event.Kind=="turn" && event.Order.Query.Owner=="party_B")
				{
					local q=event.Order.Query;
					if(!(q.Slot in state.GuestMoved) || q.Slot in state.GuestPassed)
						throw "LIVE_RF_GUEST_ACTION_QA_DUPLICATE_PASS";
					state.GuestPassed[q.Slot] <- true;
					this.logInfo("COOP_LIVE_RF_GUEST_PASS_QA role="+state.Role+" B"+q.Slot+";epoch="+q.Epoch);
					if(state.GuestPassed.len()==4){state.Finished <- true;state.Driver.stop(root);}
				}
			}
			this.setInputLocked(true);
'@
$t=Replace-Exact $t $a ($b.Replace('__ALL_STEPS__',$(if($AllGuestSteps){'true'}else{'false'})))
[IO.File]::WriteAllText($f,$t)
