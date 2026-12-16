[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath $Mod).ProviderPath
if ((Split-Path -Leaf $root) -cne 'mod' -or
    (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $root))) -cne 'role-qa') {
    throw 'Only a disposable role-qa mod may receive the unified controls fixture.'
}
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'coop_scoped_player_controls.nut') -Destination (Join-Path $root 'scripts\coop_scoped_player_controls.nut')
$f=Join-Path $root 'scripts\states\tactical_state.nut'
$t=[IO.File]::ReadAllText($f).Replace([string][char]13,'')
function Replace-One([string]$Text,[string]$Old,[string]$New) {
    if([regex]::Matches($Text,[regex]::Escape($Old)).Count -ne 1){throw "Unified controls fixture seam missing: $Old"}
    $Text.Replace($Old,$New)
}
$a='local makeQuery=function(target)'
$b=@'
local enemy=this.m.Scenario.getQAEnemy();
					state.Controls <- this.new("scripts/coop_scoped_player_controls");
					if (!state.Controls.configure({Gate=gate,Battle=state.Encounter,Role=state.Role,
						Rows=rows, Enemies=[{Slot=1,Actor=enemy}]}))
						throw "SCOPED_STEP_QA_SHARED_CONFIG";
					local makeQuery=function(target)
'@
$t=Replace-One $t $a $b
$t=Replace-One $t 'Nonce=21, Gate=gate' 'Nonce=1, Gate=gate'
$t=Replace-One $t 'if (plan == null) return false;
						step.Choice={ Q=q, Wire=plan.Wire, AP=plan.AP, Fat=plan.Fat };' 'if (plan == null || !state.Controls.choose("move",unit,target,null,this.Tactical,this.Const) ||
							state.Controls.pending().Wire != plan.Wire) return false;
						step.Choice={ Q=q, Wire=plan.Wire, AP=plan.AP, Fat=plan.Fat };'
$t=Replace-One $t 'step.Core.begin(step.Choice.Q,step.Choice.Wire+";extra=1",this.Tactical,this.Const,this.Time)' 'state.Controls.begin(step.Choice.Wire+";extra=1",this.Tactical,this.Const,this.Time)'
$t=$t.Replace('step.Core.begin(step.Choice.Q,step.Choice.Wire,this.Tactical,this.Const,this.Time)','state.Controls.begin(step.Choice.Wire,this.Tactical,this.Const,this.Time)')
$t=Replace-One $t 'if (step.Began && step.Done == null)
					step.Done=step.Core.tick(this.Tactical,this.Time);' 'if (step.Began && step.Done == null)
				{
					local done=state.Controls.tick(this.Tactical,this.Const,this.Time);
					if (done != null) step.Done=done.After;
				}'
$t=Replace-One $t 'Slot=1, Nonce=22,' 'Slot=1, Nonce=2,'
$t=Replace-One $t 'hand.Intent=hand.Core.prepare(hand.Q);
						return hand.Intent != null;' 'if (!state.Controls.choose("turn",unit,null,null,this.Tactical,this.Const)) return false;
						hand.Intent=state.Controls.pending().Wire;
						return hand.Intent == hand.Core.prepare(hand.Q);'
$t=Replace-One $t 'return hand.Intent == hand.Core.prepare(hand.Q);
					};' 'return hand.Intent == hand.Core.prepare(hand.Q);
					}.bindenv(this);'
$t=Replace-One $t 'h.Next=h.Core.next(turnbar);' 'local done=state.Controls.tick(this.Tactical,this.Const,this.Time);
						if (done != null) h.Next=done.After;'
$t=Replace-One $t 'h.Core.commit(h.Q,receipt+";extra=1",turnbar) || !h.Core.commit(h.Q,receipt,turnbar)' 'state.Controls.begin(receipt+";extra=1",this.Tactical,this.Const,this.Time) ||
								!state.Controls.begin(receipt,this.Tactical,this.Const,this.Time)'
$t=Replace-One $t 'Nonce=31, Actor=bActor,' 'Nonce=1, Actor=bActor,'
$t=Replace-One $t 'if (plan == null) return false;
							run.Choice={Q=q,Plan=plan};' 'if (plan == null || !state.Controls.choose("melee",unit,tile,skill,this.Tactical,this.Const) ||
								state.Controls.pending().Wire != plan.Wire) return false;
							run.Choice={Q=q,Plan=plan};'
$t=Replace-One $t 'if (run.Core.apply(run.Choice.Q,run.Choice.Plan.Wire+";extra=1",this.Const) != null)
								throw "SCOPED_MELEE_QA_CHANGED_ORDER";
							local result=run.Core.apply(run.Choice.Q,run.Choice.Plan.Wire,this.Const,seedSwing);
							if (result == null || run.Core.apply(run.Choice.Q,run.Choice.Plan.Wire,this.Const) != null)
								throw "SCOPED_MELEE_QA_NATIVE_MELEE";
							run.Applied={AP=result.AP,HP=result.HP,Head=head,Armor=armor};' 'local doc=run.Choice.Plan.Wire;
							if (state.Controls.begin(doc+";extra=1",this.Tactical,this.Const,this.Time))
								throw "SCOPED_MELEE_QA_CHANGED_ORDER";
							if (!state.Controls.begin(doc,this.Tactical,this.Const,this.Time,seedSwing) ||
								state.Controls.begin(doc,this.Tactical,this.Const,this.Time))
								throw "SCOPED_MELEE_QA_NATIVE_MELEE";
							run.Applied={AP=run.Choice.Plan.AP,HP=run.Choice.Plan.HP,Head=head,Armor=armor,Outcome=null};'
$t=Replace-One $t 'local before=run.Applied;
						if (ap < before.AP' 'local before=run.Applied;
						if (before.Outcome == null) before.Outcome=state.Controls.tick(this.Tactical,this.Const,this.Time);
						if (before.Outcome != null && before.Outcome.After.AP == ap && before.Outcome.After.HP == hp &&
							before.Outcome.After.Head.tointeger() == head && before.Outcome.After.Body.tointeger() == armor &&
							ap < before.AP'
[IO.File]::WriteAllText($f,$t)
