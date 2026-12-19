[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$r=(Resolve-Path -LiteralPath $Mod).ProviderPath
if((Split-Path -Leaf $r) -cne 'mod' -or (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $r))) -cne 'role-qa'){
    throw 'Only a disposable role-qa mod may receive the reinforcement replay test.'
}
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'coop_scoped_native_step.nut') -Destination (Join-Path $r 'scripts\coop_scoped_native_step.nut')
$wf=Join-Path $r 'scripts\states\world_state.nut'
$tf=Join-Path $r 'scripts\states\tactical_state.nut'
$w=[IO.File]::ReadAllText($wf).Replace([string][char]13,'')
$t=[IO.File]::ReadAllText($tf).Replace([string][char]13,'')
function Replace-Exact([string]$s,[string]$a,[string]$b){
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw "Opening replay seam: $a"}
    $s.Replace($a,$b)
}
$a='				if (!("JoinIntent" in source))'
$b=@'
				if (!("OpeningSeal" in source))
				{
					local opening=_root.coopNativeNextNpcEntityStream();
					if (opening == "UNAVAILABLE") return false;
					local prefix="NPSB1;rev=0;LIVE_RF_OPEN1;seed="+seed+";battle="+view.A.Id;
					if (opening.len() > 512 || opening.find(prefix+"|SM1;") != 0)
						throw "LIVE_RF_OPENING_QA_STALE_MAP";
					source.OpeningSeal <- opening;
				}
				if (!("JoinIntent" in source))
'@
$w=Replace-Exact $w $a $b
$t=Replace-Exact $t 'foe == null || !foe.isAlive() || this.Tactical.getNavigator().isTravelling(actor))' 'foe == null || !foe.isAlive() || (!("Opening" in state) && this.Tactical.getNavigator().isTravelling(actor)))'
$a='				if (state.Role == "party_A" && view.B.Id == "0")'
$b=@'
				if (!this.coopQALiveReinforceOpening(root,state,actor,rows))
				{
					this.Tactical.CameraDirector.update();
					this.Tactical.getCamera().update();
					this.Tactical.update();
					this.updateScene();
					return;
				}
				if (state.Role == "party_A" && view.B.Id == "0")
'@
$t=Replace-Exact $t $a $b
$a='	function updateCursorAndTooltip( _skillSelected = false )'
$b=@'
	function coopQALiveReinforceOpening( _root, _state, _actor, _rows )
	{
		local tactical=this.Tactical, seed=_root.coopNativeSessionSeed();
		local prefix="NPSB1;rev=0;LIVE_RF_OPEN1;seed="+seed+";battle="+_state.Encounter;
		if (!("Opening" in _state))
		{
			local gate=this.new("scripts/coop_tactical_ownership");
			if (!gate.configure(_state.Role,_state.Encounter) || !gate.bindActor(_actor,"party_A") ||
				!gate.recordHostTurn(_actor,"1")) throw "LIVE_RF_OPENING_QA_OWNERSHIP";
			local core=this.new("scripts/coop_scoped_native_step"), from=_actor.getTile();
			local q={Role=_state.Role,Battle=_state.Encounter,Epoch="1",Owner="party_A",Slot=1,Nonce=1,
				Actor=_actor,Active=_actor,Rows=_rows,Gate=gate,Target=null};
			local plan=null, expected=null;
			if (_state.Role == "party_A")
			{
				for (local d=0; d<6 && plan == null; ++d)
					if (from.hasNextTile(d))
					{
						q.Target=from.getNextTile(d);
						plan=core.plan(q,tactical,this.Const);
					}
			}
			else
			{
				local codec=this.new("scripts/coop_encounter_snapshot"), seal=_state.Source.OpeningSeal;
				local parts=codec.pieces(seal,124);
				local fields=parts.len() == 3 && parts[0] == prefix ? codec.pieces(parts[1],59) : [];
				local to=fields.len() == 10 && fields[0] == "SM1" && fields[6].find("to=") == 0 && fields[9].find("path=") == 0
					? this.new("scripts/coop_world_sync").parsePair(fields[6].slice(3)) : null;
				local size=tactical.getMapSize();
				if (to == null || to.X < 0 || to.Y < 0 || to.X >= size.X || to.Y >= size.Y)
					throw "LIVE_RF_OPENING_QA_BAD_DEST";
				q.Target=tactical.getTileSquare(to.X,to.Y);
				plan=core.plan(q,tactical,this.Const);
				if (plan == null || plan.Wire != parts[1]) throw "LIVE_RF_OPENING_QA_STALE_RECEIPT";
				expected=parts[2];
			}
			if (plan == null || !core.begin(q,plan.Wire,tactical,this.Const,this.Time))
				throw "LIVE_RF_OPENING_QA_BEGIN";
			_state.Opening <- {Core=core,Wire=plan.Wire,Expected=expected,After=null,Revision=null,Proved=false};
		}
		local open=_state.Opening;
		if (open.After == null)
		{
			local step=open.Core.tick(tactical,this.Time);
			if (step == null) return false;
			open.After=""+step.X+","+step.Y+","+step.AP+","+step.Fat;
		}
		if (_state.Role == "party_A")
		{
			if (open.Revision == null)
			{
				local sent=_root.coopNativePublishNpcEntityStream(prefix+"|"+open.Wire+"|"+open.After);
				if (sent.find("QUEUED:") == 0) open.Revision=sent.slice(7);
				return false;
			}
			if (_root.coopNativeNpcEntityStreamAckedRevision() != open.Revision) return false;
		}
		else if (open.After != open.Expected) throw "LIVE_RF_OPENING_QA_STATE_MISMATCH";
		if (!open.Proved)
		{
			open.Proved=true;
			this.logInfo("COOP_LIVE_RF_OPENING_QA role="+_state.Role+" "+open.After);
		}
		return true;
	}

	function updateCursorAndTooltip( _skillSelected = false )
'@
$t=Replace-Exact $t $a $b
[IO.File]::WriteAllText($wf,$w)
[IO.File]::WriteAllText($tf,$t)
