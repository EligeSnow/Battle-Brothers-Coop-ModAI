[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath $Mod).ProviderPath
if ((Split-Path -Leaf $root) -cne 'mod' -or
    (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $root))) -cne 'role-qa') {
    throw 'Only a disposable role-qa mod may receive the handoff fixture.'
}
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'coop_scoped_turn_handoff.nut') -Destination (Join-Path $root 'scripts\coop_scoped_turn_handoff.nut')
$tf=Join-Path $root 'scripts\states\tactical_state.nut'
$cf=Join-Path $root 'scripts\scenarios\tactical\coop_campaign_battle_qa.nut'
$t=[IO.File]::ReadAllText($tf).Replace("`r`n","`n")
$c=[IO.File]::ReadAllText($cf).Replace("`r`n","`n")
function Replace-One([string]$Text,[string]$Old,[string]$New) {
    if([regex]::Matches($Text,[regex]::Escape($Old)).Count -ne 1){throw 'Scoped handoff fixture seam missing'}
    $Text.Replace($Old,$New)
}
$c=Replace-One $c 'side == 0 ? 235 : 165' 'side == 0 ? 235 : 205'
$c=Replace-One $c 'local x = side == 0 ? (i == 0 ? 9 : 11) : (i == 3 ? 16 : (i == 2 ? 12 : 13));' 'local x = side == 0 ? (i == 0 ? 9 : 11) : (i == 0 ? 15 : (i == 3 ? 16 : (i == 2 ? 12 : 13)));'
$a='			this.setInputLocked(true); // Engine witness, never a user session.'
$b=@'
			if ("Step" in state && state.Step.Reported && actor != null)
			{
				local gate=root.CoopTacticalOwnership, turnbar=this.Tactical.TurnSequenceBar;
				local seed=root.coopNativeSessionSeed(), rows=this.m.Scenario.getQARows();
				if (!("Hand" in state))
				{
					local active=actor;
					state.Hand <- { Core=this.new("scripts/coop_scoped_turn_handoff"), Revision=null,
						Intent=null, Committed=false, Next=null, At=this.Time.getRealTimeF() };
					local hand=state.Hand;
					hand.Q <- { Gate=gate, Battle=state.Encounter, Epoch="1", Owner="party_A", Slot=1, Nonce=22,
						Actor=active, Active=active, Rows=rows };
					root.CoopQAEndTurnIntent <- function(unit)
					{
						if (hand.Intent != null || unit == null || unit.getID() != active.getID()) return false;
						hand.Intent=hand.Core.prepare(hand.Q);
						return hand.Intent != null;
					};
					turnbar.onNextTurnButtonPressed();
					turnbar.onNextTurnButtonPressed();
					if ((hand.Intent != null) != (state.Role == "party_A")) throw "SCOPED_HANDOFF_QA_INPUT";
				}
				local h=state.Hand;
				if (h.Next == null)
				{
					if (this.Time.getRealTimeF()-h.At > 15.0) throw "SCOPED_HANDOFF_QA_TIMEOUT";
					if (h.Committed)
					{
						h.Next=h.Core.next(turnbar);
						if (h.Next != null)
						{
							if (h.Next.Owner != "party_B" || h.Next.Epoch != "2" || h.Next.Slot != 1 ||
								gate.canLocalOrder(h.Next.Actor,h.Next.Actor,"2") != (state.Role == "party_B"))
								throw "SCOPED_HANDOFF_QA_WRONG_NEXT";
							delete root.CoopQAEndTurnIntent;
							delete root.CoopQAMoveIntent;
							this.logInfo("COOP_SCOPED_HANDOFF_QA_OWNER role="+state.Role+" next=party_B:1 epoch=2");
						}
					}
					else
					{
						local prefix="NPSB1;rev=0;COOP_SCOPED_TURN1;seed="+seed+";";
						local receipt=h.Core.prepare(h.Q), ready=false;
						if (receipt == null) throw "SCOPED_HANDOFF_QA_TURN_INVALID";
						if (state.Role == "party_A")
						{
							if (h.Revision == null)
							{
								local wrote=root.coopNativePublishNpcEntityStream(prefix+h.Intent);
								if (wrote.slice(0,7) == "QUEUED:") h.Revision=wrote.slice(7);
							}
							else ready=root.coopNativeNpcEntityStreamAckedRevision() == h.Revision;
						}
						else
						{
							local read=root.coopNativeNextNpcEntityStream();
							if (read != "UNAVAILABLE" && read != prefix+receipt) throw "SCOPED_HANDOFF_QA_FOREIGN_TURN";
							ready=read == prefix+receipt;
						}
						if (ready)
						{
							if (h.Core.commit(h.Q,receipt+";extra=1",turnbar) || !h.Core.commit(h.Q,receipt,turnbar))
								throw "SCOPED_HANDOFF_QA_PERMIT";
							h.Committed=true;
						}
					}
				}
				else
				{
					local bActor=h.Next.Actor;
					if (!("MoveB" in h))
					{
						h.MoveB <- {Core=this.new("scripts/coop_scoped_native_step"), Choice=null, Revision=null,
							GuestSent=false, Began=false, Done=null, Reported=false, At=this.Time.getRealTimeF()};
						local move=h.MoveB;
						local query=function(target)
						{
							return { Battle=state.Encounter, Epoch="2", Owner="party_B", Slot=1, Nonce=31,
								Gate=gate, Actor=bActor, Active=turnbar.getActiveEntity(), Target=target, Rows=rows };
						}.bindenv(this);
						move.Query <- query;
						root.CoopQAMoveIntent <- function(unit,target)
						{
							if (move.Choice != null || unit == null || unit.getID() != bActor.getID()) return false;
							local q=query(target), planned=move.Core.plan(q,this.Tactical,this.Const);
							if (planned == null) return false;
							move.Choice={Q=q,Plan=planned};
							return true;
						}.bindenv(this);
						local from=bActor.getTile(), target=null;
						for (local k=0;k<6;++k)
							if (from.hasNextTile(k) && move.Core.plan(query(from.getNextTile(k)),this.Tactical,this.Const) != null)
							{
								target=from.getNextTile(k);
								break;
							}
						if (target == null ||
							this.coopConfirmMoveFromUI(bActor,target) != (state.Role == "party_B") ||
							this.coopConfirmMoveFromUI(bActor,target)) throw "SCOPED_HANDOFF_QA_GUEST_MOVE_INPUT";
					}
					local move=h.MoveB;
					if (!move.Reported && this.Time.getRealTimeF()-move.At > 17.0)
						throw "SCOPED_HANDOFF_QA_GUEST_MOVE_TIMEOUT";
					local makeRequest=function(plan)
					{
						local from=bActor.getTile().SquareCoords;
						return "TA1;seed="+seed+";battle="+state.Encounter+";epoch=2;company=party_B;slot=1;nonce=111;kind=move"+
							";fromX="+from.X+";fromY="+from.Y+";x="+plan.X+";y="+plan.Y+";ap="+plan.AP+";fat="+plan.Fat;
					};
					local prefix="NPSB1;rev=0;SCOPED_GUEST_MOVE1;seed="+seed+";";
					local ready=false;
					if (!move.Began)
					{
						if (state.Role == "party_B")
						{
							if (!move.GuestSent)
								move.GuestSent=root.coopNativePublishGuestTactical(makeRequest(move.Choice.Plan)) == "QUEUED";
							else
							{
								local read=root.coopNativeNextNpcEntityStream();
								if (read != "UNAVAILABLE" && read != prefix+move.Choice.Plan.Wire)
									throw "SCOPED_HANDOFF_QA_GUEST_COMMIT";
								ready=read == prefix+move.Choice.Plan.Wire;
							}
						}
						else if (move.Choice == null)
						{
							local doc=root.coopNativeTakeGuestTactical();
							if (doc != "UNAVAILABLE")
							{
								local codec=this.new("scripts/coop_encounter_snapshot"), f=codec.pieces(doc,59);
								if (f.len() != 14 || f[10].find("x=") != 0 || f[11].find("y=") != 0 ||
									!codec.boundedDecimal(f[10].slice(2),"255") || !codec.boundedDecimal(f[11].slice(2),"255"))
									throw "SCOPED_HANDOFF_QA_GUEST_COORDS";
								local q=move.Query(this.Tactical.getTileSquare(f[10].slice(2).tointeger(),f[11].slice(2).tointeger()));
								local plan=move.Core.plan(q,this.Tactical,this.Const);
								if (plan == null || makeRequest(plan) != doc) throw "SCOPED_HANDOFF_QA_GUEST_REQUEST";
								move.Choice={Q=q,Plan=plan};
							}
						}
						else if (move.Revision == null)
						{
							local queued=root.coopNativePublishNpcEntityStream(prefix+move.Choice.Plan.Wire);
							if (queued.slice(0,7) == "QUEUED:") move.Revision=queued.slice(7);
						}
						else ready=root.coopNativeNpcEntityStreamAckedRevision() == move.Revision;
						if (ready)
						{
							if (!move.Core.begin(move.Choice.Q,move.Choice.Plan.Wire,this.Tactical,this.Const,this.Time))
								throw "SCOPED_HANDOFF_QA_GUEST_BEGIN";
							move.Began=true;
						}
					}
					if (move.Began && move.Done == null) move.Done=move.Core.tick(this.Tactical,this.Time);
					if (move.Done != null && !move.Reported)
					{
						local p=move.Done;
						local receipt="TA1;seed="+seed+";battle="+state.Encounter+";epoch=2;company=party_B;slot=1;nonce=112;kind=move-receipt"+
							";x="+p.X+";y="+p.Y+";fat="+p.Fat+";ap="+p.AP;
						if (state.Role == "party_B")
							move.Reported=root.coopNativePublishGuestTactical(receipt) == "QUEUED";
						else
						{
							local delivered=root.coopNativeTakeGuestTactical();
							if (delivered != "UNAVAILABLE" && delivered != receipt)
								throw "SCOPED_HANDOFF_QA_GUEST_RECEIPT";
							move.Reported=delivered == receipt;
						}
						if (move.Reported)
							this.logInfo("COOP_SCOPED_HANDOFF_QA_GUEST_STEP role="+state.Role+" HAND1;"+receipt);
					}
				}
			}
			this.setInputLocked(true); // Engine witness, never a user session.
'@
$t=Replace-One $t $a $b
[IO.File]::WriteAllText($tf,$t)
[IO.File]::WriteAllText($cf,$c)
