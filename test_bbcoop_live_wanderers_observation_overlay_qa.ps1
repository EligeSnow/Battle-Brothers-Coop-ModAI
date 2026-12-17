[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath $Mod).ProviderPath
$role=Split-Path -Parent $root
if ((Split-Path -Leaf $root) -cne 'mod' -or
    (Split-Path -Leaf (Split-Path -Parent $role)) -cne 'role-qa' -or
    (Split-Path -Leaf $role) -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$') {
    throw 'Only an isolated co-op role can receive the observation witness.'
}
$f=Join-Path $root 'scripts\states\world_state.nut'
if((Get-Item -Force -LiteralPath $f).Attributes -band [IO.FileAttributes]::ReparsePoint){
    throw 'Redirected map overlay targets are not allowed.'
}
$t=[IO.File]::ReadAllText($f).Replace([string][char]13,'')
$a='		CoopLiveWanderersNext = 0.0,'
$b=@'
		CoopLiveWanderersNext = 0.0,
		CoopLiveWanderersQA = null,
'@
if([regex]::Matches($t,[regex]::Escape($a)).Count -ne 1){throw 'Map observation data seam missing'}
$t=$t.Replace($a,$b)
$a='	function coopUpdateMapClockAndCompany( _root )'
$b=@'
	// Test-only on stock world after the paired checkpoint. Intentionally
	// uses real faction parties, including one hostile, neutral and beast.
	function coopLiveWanderersQATick( _root )
	{
		if (!this.coopLivePreviewWorld(_root) || this.m.CoopLiveWanderers == null ||
			_root.coopNativeWorldPauseState() != "RUNNING") return;
		local at=this.Time.getRealTimeF(), role=_root.coopNativeLocalPartyId();
		if (this.m.CoopLiveWanderersQA == null)
			this.m.CoopLiveWanderersQA={At=at, Initial={}, Done=false};
		local p=this.m.CoopLiveWanderersQA;
		if (p.Done) return;
		if (at-p.At > 18.0){p.Done=true; throw "COOP_WANDERING_NPC_QA_TIMEOUT "+role;}
		if (role == "party_A")
		{
			if (!("Units" in p))
			{
				local types=[this.Const.FactionType.Bandits,this.Const.FactionType.Settlement,this.Const.FactionType.Beasts];
				local troops=[this.Const.World.Spawn.Troops.BanditThug,this.Const.World.Spawn.Troops.BanditThug,
					this.Const.World.Spawn.Troops.Direwolf];
				local brush=["figure_bandit_01","figure_civilian_01","figure_werewolf_01"];
				p.Units <- [];
				for (local i=0;i<3;++i)
				{
					local f=this.World.FactionManager.getFactionOfType(types[i]);
					// One known tile between the paired checkpoint parties, not the far side of the host.
					local tile=this.World.getTile(123,-4);
					if (f == null || tile == null) throw "COOP_WANDERING_NPC_QA_SOURCE";
					local template=[{Cost=9,MovementSpeedMult=1.0,VisibilityMult=1.0,VisionMult=1.0,Body=brush[i],
						Troops=[{Type=troops[i],Num=1}]}];
					local u=f.spawnEntity(tile,"NPC observation proof "+i,false,template,9);
					if (u == null) throw "COOP_WANDERING_NPC_QA_SPAWN";
					if (u.getController() != null)
						u.getController().getBehavior(this.Const.World.AI.Behavior.ID.Attack).setEnabled(false);
					if (i == 1) u.setAttackable(false);
					u.setDiscovered(true);
					p.Units.push(u);
				}
			}
			local doc=this.m.CoopLiveWanderers.m.LastBody;
			if (doc == null) return;
			if (!("SentAt" in p))
			{
				foreach (i,u in p.Units)
					if (doc.find(";"+u.getID()+",123,-4,"+(i+1)) == null) return;
				p.SentAt <- at;
				this.logInfo("COOP_WANDERING_NPC_QA_CAPTURED allFamilies=1");
				return;
			}
			if (!("Moved" in p))
			{
				if (at-p.SentAt < 4.0) return;
				local dest=this.World.getTile(122,-4);
				p.Units[0].setPos(this.createVec(dest.Pos.X,dest.Pos.Y));
				p.Moved <- true;
				return;
			}
			// Latch evidence on the first confirming snapshot; the latest-only
			// document may change before the guest has finished its witness.
			if (!("MoveSentAt" in p) && doc.find(";"+p.Units[0].getID()+",122,-4,1") != null)
				p.MoveSentAt <- at;
			if ("MoveSentAt" in p && at-p.MoveSentAt >= 3.0)
			{
				p.Done=true;
				this.logInfo("COOP_WANDERING_NPC_QA_HOST_MOVED");
			}
		}
		else if (role == "party_B")
		{
			local view=_root.coopNativeRemoteHostileMap();
			local mirror=this.m.CoopLiveWanderers, parsed=mirror.decode(view,this.World);
			local between=this.World.getTile(123,-4), here=this.World.getTile(122,-4);
			if (!("LastView" in p) || p.LastView != view)
			{
				if (!("LastView" in p)) p.LastView <- view; else p.LastView=view;
				this.logInfo("COOP_WANDERING_NPC_QA_GUEST_VIEW decode="+(parsed != null)+
					" fog="+(!between.IsDiscovered)+","+(!here.IsDiscovered)+" markers="+mirror.m.Markers.len()+
					" seq="+(parsed == null ? "-" : parsed.Sequence));
			}
			foreach (id, marker in mirror.m.Markers)
			{
				local family=marker.getObservationFamily(), tile=marker.getTile();
				if (tile == null) continue;
				local xy=tile.Coords;
				if (xy.X == 123 && xy.Y == -4 && !(family in p.Initial))
				{
					if (marker.isAttackable() || marker.isPlayerControlled() || marker.getController() != null)
						throw "COOP_WANDERING_NPC_QA_MARKER_HAS_AUTHORITY";
					p.Initial[family] <- {Wire=id, Local=marker.getID()};
				}
				if (p.Initial.len() == 3 && family == 1 && xy.X == 122 && xy.Y == -4 &&
					p.Initial[1].Wire == id && p.Initial[1].Local == marker.getID())
				{
					p.Done=true;
					this.logInfo("COOP_WANDERING_NPC_QA_GUEST_RENDERED allFamilies=1 movedSameMarker=1 inert=1");
					return;
				}
			}
		}
	}

	function coopUpdateMapClockAndCompany( _root )
'@
if([regex]::Matches($t,[regex]::Escape($a)).Count -ne 1){throw 'Map observation function seam missing'}
$t=$t.Replace($a,$b)
$a='		this.coopUpdateLiveWanderers(rootCold);'
$b=@'
		this.coopUpdateLiveWanderers(rootCold);
		this.coopLiveWanderersQATick(rootCold);
'@
if([regex]::Matches($t,[regex]::Escape($a)).Count -ne 1){throw 'Map observation update seam missing'}
$t=$t.Replace($a,$b)
[IO.File]::WriteAllText($f,$t)
