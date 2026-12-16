[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath $Mod).ProviderPath
if ((Split-Path -Leaf $root) -cne 'mod' -or
    (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $root))) -cne 'role-qa') {
    throw 'Only a disposable role-qa mod may receive the scoped step fixture.'
}
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'coop_scoped_native_step.nut') -Destination (Join-Path $root 'scripts\coop_scoped_native_step.nut')
$f=Join-Path $root 'scripts\states\tactical_state.nut'
$t=[IO.File]::ReadAllText($f).Replace("`r`n","`n")
$a=@'
			this.setInputLocked(true); // Engine witness, never a user session.
'@
$b=@'
			root.coopNativeWorldSnapshot();
			if (state.Noted && actor != null)
			{
				local gate=root.CoopTacticalOwnership;
				local rows=this.m.Scenario.getQARows();
				if (!("Step" in state))
				{
					state.Step <- {Core=this.new("scripts/coop_scoped_native_step"), Choice=null,
						Revision=null, Began=false, Done=null, Reported=false, At=this.Time.getRealTimeF()};
					local step=state.Step;
					local makeQuery=function(target)
					{
						return { Battle=state.Encounter, Epoch=gate.m.LastEpoch, Owner="party_A", Slot=1,
							Nonce=21, Gate=gate, Actor=actor, Active=this.Tactical.TurnSequenceBar.getActiveEntity(),
							Target=target, Rows=rows };
					}.bindenv(this);
					step.MakeQuery <- makeQuery;
					root.CoopQAMoveIntent <- function(unit,target)
					{
						if (step.Choice != null || unit == null || unit.getID() != actor.getID()) return false;
						local q=makeQuery(target), plan=step.Core.plan(q,this.Tactical,this.Const);
						if (plan == null) return false;
						step.Choice={ Q=q, Wire=plan.Wire, AP=plan.AP, Fat=plan.Fat };
						return true;
					}.bindenv(this);
					local from=actor.getTile(), chosen=null;
					for (local k=0;k<6;++k)
						if (from.hasNextTile(k))
						{
							local target=from.getNextTile(k);
							if (target != null && step.Core.plan(makeQuery(target),this.Tactical,this.Const) != null)
							{
								chosen=target;
								break;
							}
						}
					if (chosen == null ||
						this.coopConfirmMoveFromUI(actor,chosen) != (state.Role == "party_A") ||
						this.coopConfirmMoveFromUI(actor,chosen))
						throw "SCOPED_STEP_QA_INPUT_OWNERSHIP";
				}
				local step=state.Step;
				local seed=root.coopNativeSessionSeed();
				local prefix="NPSB1;rev=0;COOP_SCOPED_MOVE1;seed="+seed+";";
				if (!step.Reported && this.Time.getRealTimeF()-step.At > 16.0)
					throw "SCOPED_STEP_QA_TIMEOUT";
				local ready=false;
				if (state.Role == "party_A")
				{
					if (step.Revision == null)
					{
						local out=root.coopNativePublishNpcEntityStream(prefix+step.Choice.Wire);
						if (out.slice(0,7) == "QUEUED:") step.Revision=out.slice(7);
					}
					else ready=root.coopNativeNpcEntityStreamAckedRevision() == step.Revision;
				}
				else if (step.Choice == null)
				{
					local out=root.coopNativeNextNpcEntityStream();
					if (out != "UNAVAILABLE")
					{
						local codec=this.new("scripts/coop_encounter_snapshot");
						if (out.find(prefix) != 0) throw "SCOPED_STEP_QA_FOREIGN_ORDER";
						local inner=out.slice(prefix.len()), fields=codec.pieces(inner,59);
						if (fields.len() != 9 || fields[6].find("to=") != 0) throw "SCOPED_STEP_QA_COORDINATE";
						local p=codec.pieces(fields[6].slice(3),44);
						if (p.len() != 2 || !codec.boundedDecimal(p[0],"255") || !codec.boundedDecimal(p[1],"255"))
							throw "SCOPED_STEP_QA_COORDINATE";
						local q=step.MakeQuery(this.Tactical.getTileSquare(p[0].tointeger(),p[1].tointeger()));
						local plan=step.Core.plan(q,this.Tactical,this.Const);
						if (plan == null || plan.Wire != inner) throw "SCOPED_STEP_QA_REPLICA_PLAN";
						step.Choice={Q=q,Wire=inner,AP=plan.AP,Fat=plan.Fat};
						ready=true;
					}
				}
				else ready=true;
				if (ready && !step.Began)
				{
					if (step.Core.begin(step.Choice.Q,step.Choice.Wire+";extra=1",this.Tactical,this.Const,this.Time) ||
						!step.Core.begin(step.Choice.Q,step.Choice.Wire,this.Tactical,this.Const,this.Time))
						throw "SCOPED_STEP_QA_BEGIN";
					step.Began=true;
				}
				if (step.Began && step.Done == null)
					step.Done=step.Core.tick(this.Tactical,this.Time);
				if (step.Done != null && !step.Reported)
				{
					local p=step.Done, actorId=actor.getID();
					local proof="TA1;seed="+seed+";battle="+state.Encounter+";epoch=1;company=party_B;slot=1;nonce=101;kind=move-receipt"+
						";x="+p.X+";y="+p.Y+";fat="+p.Fat+";ap="+p.AP;
					if (step.Core.begin(step.Choice.Q,step.Choice.Wire,this.Tactical,this.Const,this.Time) ||
						p.AP >= step.Choice.AP || p.Fat <= step.Choice.Fat || gate.ownerOf(actorId) != "party_A")
						throw "SCOPED_STEP_QA_REPEAT_OR_COST";
					if (state.Role == "party_A")
					{
						local got=root.coopNativeTakeGuestTactical();
						if (got != "UNAVAILABLE" && got != proof) throw "SCOPED_STEP_QA_FOREIGN_RECEIPT";
						step.Reported=got == proof;
					}
					else step.Reported=root.coopNativePublishGuestTactical(proof) == "QUEUED";
					if (step.Reported)
						this.logInfo("COOP_SCOPED_STEP_QA_APPLIED role="+state.Role+" STEP1;"+proof);
				}
			}
			this.setInputLocked(true); // Engine witness, never a user session.
'@
if([regex]::Matches($t,[regex]::Escape($a)).Count -ne 1){throw 'Scoped step fixture seam missing'}
[IO.File]::WriteAllText($f,$t.Replace($a,$b))
