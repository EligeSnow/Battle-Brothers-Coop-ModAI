[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath $Mod).ProviderPath
if ((Split-Path -Leaf $root) -cne 'mod' -or
    (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $root))) -cne 'role-qa') {
    throw 'Only a disposable role-qa mod may receive the action channel fixture.'
}
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'coop_scoped_action_channel.nut') -Destination (Join-Path $root 'scripts\coop_scoped_action_channel.nut')
$f=Join-Path $root 'scripts\states\tactical_state.nut'
$t=[IO.File]::ReadAllText($f).Replace([string][char]13,'')
$i=$t.IndexOf('			root.coopNativeWorldSnapshot();'+[char]10+'			if (state.Noted && actor != null)',[StringComparison]::Ordinal)
$j=$t.IndexOf('			this.setInputLocked(true); // Engine witness, never a user session.',$i,[StringComparison]::Ordinal)
if($i -lt 0 -or $j -le $i){throw 'Scoped network fixture seams missing'}
$b=@'
			root.coopNativeWorldSnapshot();
			if (state.Noted && actor != null)
			{
				local gate=root.CoopTacticalOwnership, turnbar=this.Tactical.TurnSequenceBar;
				local rows=this.m.Scenario.getQARows(), target=this.m.Scenario.getQAEnemy();
				if (!("ActionDriver" in state))
				{
					state.ActionDriver <- { Phase=0, Attempted=-1, At=this.Time.getRealTimeF(),
						Controls=this.new("scripts/coop_scoped_player_controls"),
						Channel=this.new("scripts/coop_scoped_action_channel") };
					local driver=state.ActionDriver;
					if (!driver.Controls.configure({Gate=gate,Battle=state.Encounter,Role=state.Role,
							Rows=rows,Enemies=[{Slot=1,Actor=target}]}) ||
						!driver.Channel.configure(state.Role,state.Encounter,root.coopNativeSessionSeed(),driver.Controls))
						throw "SCOPED_ACTION_QA_CONFIGURE";
					root.CoopQAMoveIntent <- function(unit,tile)
					{
						return driver.Channel.choose("move",unit,tile,null,this.Tactical,this.Const);
					}.bindenv(this);
					root.CoopQAEndTurnIntent <- function(unit)
					{
						return driver.Channel.choose("turn",unit,null,null,this.Tactical,this.Const);
					}.bindenv(this);
					root.CoopScopedAttackIntent <- function(unit,tile,skill)
					{
						return driver.Channel.choose("melee",unit,tile,skill,this.Tactical,this.Const);
					}.bindenv(this);
				}
				local d=state.ActionDriver;
				if (d.Phase < 3)
				{
					if (this.Time.getRealTimeF()-d.At > 16.0) throw "SCOPED_ACTION_QA_PHASE_TIMEOUT";
					if (d.Attempted != d.Phase)
					{
						d.Attempted=d.Phase;
						if (d.Phase == 0)
						{
							local pos=actor.getTile(), chosen=null;
							for (local k=0;k<6;++k)
								if (pos.hasNextTile(k))
								{
									local next=pos.getNextTile(k), q=d.Controls.query(actor,actor,1,next,null);
									if (d.Controls.proposal("move",q,this.Tactical,this.Const) != null)
									{
										chosen=next;
										break;
									}
								}
							if (chosen == null || this.coopConfirmMoveFromUI(actor,chosen) != (state.Role == "party_A") ||
								this.coopConfirmMoveFromUI(actor,chosen)) throw "SCOPED_ACTION_QA_MOVE_INPUT";
						}
						if (d.Phase == 1)
						{
							turnbar.onNextTurnButtonPressed();
							turnbar.onNextTurnButtonPressed();
							if ((d.Controls.pending() != null) != (state.Role == "party_A"))
								throw "SCOPED_ACTION_QA_TURN_INPUT";
						}
						if (d.Phase == 2)
						{
							local good=null;
							foreach(skill in ["actives.thrust","actives.chop","actives.slash","actives.stab"])
								if (d.Controls.proposal("melee",d.Controls.query(actor,actor,1,target.getTile(),skill),
									this.Tactical,this.Const) != null){good=skill;break;}
							if (good == null || this.coopConfirmScopedAttackFromUI(actor,actor.getTile(),good) ||
								this.coopConfirmScopedAttackFromUI(actor,target.getTile(),good) != (state.Role == "party_B") ||
								this.coopConfirmScopedAttackFromUI(actor,target.getTile(),good))
								throw "SCOPED_ACTION_QA_MELEE_INPUT";
						}
					}
					local result=d.Channel.tick(root,this.Tactical,this.Const,this.Time,
						function(_ignored){this.Math.seedRandomString("BBATTACKQA3");}.bindenv(this));
					if (result != null)
					{
						if ((d.Phase == 0 && (result.Kind != "move" || result.Order.Query.Owner != "party_A")) ||
							(d.Phase == 1 && (result.Kind != "turn" || result.After.Owner != "party_B" || result.After.Epoch != "2")) ||
							(d.Phase == 2 && (result.Kind != "melee" || result.Order.Query.Owner != "party_B" ||
							 result.After.HP >= result.Order.Before.HP)))
							throw "SCOPED_ACTION_QA_WRONG_RESULT";
						this.logInfo("COOP_SCOPED_ACTION_QA_RESULT role="+state.Role+" phase="+d.Phase+
							" "+result.Kind+";"+d.Channel.aftermath(result));
						d.Phase+=1;
						d.At=this.Time.getRealTimeF();
					}
				}
			}
'@
$t=$t.Substring(0,$i)+$b+[char]10+$t.Substring($j)
[IO.File]::WriteAllText($f,$t)
