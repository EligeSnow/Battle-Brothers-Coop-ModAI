[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath $Mod).ProviderPath
if ((Split-Path -Leaf $root) -cne 'mod' -or
    (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $root))) -cne 'role-qa') {
    throw 'Only a disposable role-qa mod may receive the encounter gate fixture.'
}
foreach($leaf in @('coop_encounter_snapshot.nut','coop_world_combat_admission.nut')){
    $target=Join-Path $root "scripts\$leaf"
    if(!(Test-Path -LiteralPath $target)){Copy-Item -LiteralPath (Join-Path $PSScriptRoot $leaf) -Destination $target}
}
$f=Join-Path $root 'scripts\states\world_state.nut'
$t=[IO.File]::ReadAllText($f).Replace("`r`n","`n")
$a='						if (receipt != ready) throw "world-party-guest-source-receipt";'
$b=@'
						if (receipt != ready) throw "world-party-guest-source-receipt";
						local codec=this.new("scripts/coop_encounter_snapshot");
						local view=codec.decode(_root.coopNativeEncounterSnapshot());
						local wire=codec.pieces(_root.coopNativeWorldSnapshot(),59);
						local pair=wire.len() == 6 && wire[4].slice(0,2) == "B="
							? this.new("scripts/coop_world_sync").parsePair(wire[4].slice(2)) : null;
						if (view == null || pair == null || view.A.Id != "0" || view.B.Id != "0")
							throw "WORLD_GATE_QA_NO_SHARED_VIEW";
						local tile=source.NPC.getTile(), coords=tile.Coords;
						local allyTile=this.World.getTile(pair.X,pair.Y);
						local gate=this.new("scripts/coop_world_combat_admission");
						local request={ Encounters=view, Role="party_A", AttackerTile=localTile, Opponent=source.NPC,
							ExpectedOpponent=source.HostID, ExpectedX=coords.X, ExpectedY=coords.Y,
							JoinEncounter=null, AlliedConsent=true, EntryAllowed=true, AllyTile=allyTile };
						local initial=gate.check(request);
						if (initial.Why != "initial" || !initial.Together || initial.Opponent != source.HostID ||
							initial.Terrain != source.Terrain) throw "WORLD_GATE_QA_NEAR_PAIR_"+initial.Why;
						local trial=clone request; trial.AlliedConsent=false;
						if (gate.check(trial).Together) throw "WORLD_GATE_QA_UNINVITED";
						trial=clone request; trial.AllyTile=null;
						if (gate.check(trial).Together) throw "WORLD_GATE_QA_MISSING_ALLY";
						trial=clone request; trial.ExpectedX+=1;
						if (gate.check(trial).Why != "opponent-moved") throw "WORLD_GATE_QA_STALE_TILE";
						trial=clone request; trial.ExpectedOpponent="1";
						if (gate.check(trial).Why != "opponent") throw "WORLD_GATE_QA_STALE_ID";
						trial=clone request; trial.Encounters=codec.decode("E1;seq=1;A=0,0,0,0,A;B=12,"+source.HostID+",0,0,B");
						if (gate.check(trial).Why != "opponent-reserved") throw "WORLD_GATE_QA_DOUBLE_ASSIGN";
						trial.JoinEncounter="13";
						if (gate.check(trial).Why != "different-battle") throw "WORLD_GATE_QA_SCOPE";
						trial.JoinEncounter="12"; trial.EntryAllowed=false;
						if (gate.check(trial).Why != "entry-not-granted") throw "WORLD_GATE_QA_UNCLEARED";
						trial.EntryAllowed=true;
						if (gate.check(trial).Why != "reinforcement") throw "WORLD_GATE_QA_VALID_JOIN";
						trial=clone request; trial.Encounters=codec.decode("E1;seq=1;A=12,"+source.HostID+",0,0,A;B=0,0,0,0,A");
						if (gate.check(trial).Why != "busy") throw "WORLD_GATE_QA_BUSY_ROLE";
						this.logInfo("COOP_WORLD_GATE_QA_PASS nativeHostile=true nearbyConsent=true");
'@
if([regex]::Matches($t,[regex]::Escape($a)).Count -ne 1){throw 'World encounter verification seam missing'}
[IO.File]::WriteAllText($f,$t.Replace($a,$b))
