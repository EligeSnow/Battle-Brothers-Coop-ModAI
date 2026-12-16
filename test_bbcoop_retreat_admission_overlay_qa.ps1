[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
# Apply to a disposable role after the ordinary tactical ownership UI patch.
$file=Join-Path $Mod 'scripts\states\tactical_state.nut'
$state=[IO.File]::ReadAllText($file).Replace("`r`n","`n")
$old='			local localTurn = this.coopCanLocalInput(this.Tactical.TurnSequenceBar.getActiveEntity());'
$audit=@'
			local localTurn = this.coopCanLocalInput(this.Tactical.TurnSequenceBar.getActiveEntity());
			if ("OpeningOK" in p && p.OpeningOK && !("RetreatAdmissionProbed" in p))
			{
				local gate = root.CoopTacticalOwnership;
				local actual = this.Tactical.TurnSequenceBar.getActiveEntity();
				local rows = this.m.Scenario.getQARows();
				local size = this.Tactical.getMapSize();
				local policy = this.new("scripts/coop_retreat_admission");
				local opposite = null;
				foreach (row in rows)
					if (row.Company == "party_B" && row.Slot == 1) opposite = row.Actor;
				if (actual == null || opposite == null || gate.ownerOf(actual.getID()) != "party_A")
					throw "BB_QA_RETREAT_ACTIVE_FIXTURE";
				local q = { Gate=gate, Battle=p.Battle, Active=actual, Actor=actual, Sender="party_A",
					Epoch=gate.m.LastEpoch, Slot=1, RosterRows=rows, Size=size, Arena=false, FleeProhibited=false, MovePending=false };
				local original = actual.getTile();
				local allyTile = opposite.getTile();
				if (policy.check(q).Why != "not-on-edge") throw "BB_QA_RETREAT_INTERIOR_ALLOWED";
				q.Arena=true;
				if (policy.check(q).Why != "flee-prohibited") throw "BB_QA_RETREAT_ARENA_ALLOWED";
				q.Arena=false; q.MovePending=true;
				if (policy.check(q).Why != "movement-pending") throw "BB_QA_RETREAT_MOVING_ALLOWED";
				q.MovePending=false; q.Slot=2;
				if (policy.check(q).Why != "wrong-slot") throw "BB_QA_RETREAT_SLOT_ALLOWED";
				q.Slot=1; q.Epoch="99";
				if (policy.check(q).Why != "wrong-turn") throw "BB_QA_RETREAT_EPOCH_ALLOWED";
				q.Epoch=gate.m.LastEpoch; q.Sender="party_B";
				if (policy.check(q).Why != "wrong-owner") throw "BB_QA_RETREAT_ALLY_ALLOWED";
				q.Sender="party_A";
				local edgeTile = this.Tactical.getTileSquare(0, 2);
				local actorId = actual.getID();
				q.Actor = {
					getID=function(){return actorId;},
					isAlive=function(){return true;},
					isPlayerControlled=function(){return true;},
					getTile=function(){return edgeTile;}
				};
				local allow = policy.check(q);
				if (allow.Why != "admitted" || allow.Receipt.find(";x=0;y=2;edge=west") == null ||
					original.ID != actual.getTile().ID || allyTile.ID != opposite.getTile().ID)
					throw "BB_QA_RETREAT_EDGE_DID_NOT_PROVE";
				p.RetreatAdmissionProbed <- true;
				this.logInfo("COOP_QA_RETREAT_ADMISSION_PASS role=" + p.Role + " " + allow.Receipt);
			}
'@

if([regex]::Matches($state,[regex]::Escape($old)).Count -ne 1){
    throw 'Expected tactical ownership UI seam was not found'
}
[IO.File]::WriteAllText($file,$state.Replace($old,$audit))
