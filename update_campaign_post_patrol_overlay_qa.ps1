param([Parameter(Mandatory=$true)][string]$World)
$ErrorActionPreference='Stop'
$s=[IO.File]::ReadAllText($World).Replace(([string][char]13+[char]10),[string][char]10)
function Replace-Unique([string]$from,[string]$to) {
    $from=$from.Replace(([string][char]13+[char]10),[string][char]10)
    $to=$to.Replace(([string][char]13+[char]10),[string][char]10)
    if ([regex]::Matches($script:s,[regex]::Escape($from)).Count -ne 1) {throw 'Expected post-patrol travel seam missing'}
    $script:s=$script:s.Replace($from,$to)
}
$a=@'
	function coopQAColdRoundTripTick()
'@
$b=@'
	function coopQAPostPatrolStep( _root, _s )
	{
		if (_s.Done) return;
		try
		{
			if (this.Time.getRealTimeF() - _s.Started > 35.0) throw "post-patrol-travel-timeout";
			if (_root.coopNativeWorldPhase() != "WORLD") throw "post-patrol-travel-phase";
			local player = this.getPlayer();
			local from = _s.Role == "party_A" ? 124 : 122;
			local x = _s.Role == "party_A" ? 125 : 121;
			local remoteStart = _s.Role == "party_A" ? 122 : 124;
			local remoteEnd = _s.Role == "party_A" ? 121 : 125;
			if (!("Sync" in _s))
			{
				local tile = player == null ? null : player.getTile();
				if (tile == null || tile.Coords.X != from || tile.Coords.Y != -4) throw "post-patrol-travel-origin";
				local sync = this.new("scripts/coop_world_sync");
				if (!sync.configure(_s.Role,_root.coopNativeSessionSeed())) throw "post-patrol-travel-sync";
				local nav = this.World.getNavigator();
				local settings = nav.createSettings();
				settings.ActionPointCosts = this.Const.World.TerrainTypeNavCost;
				settings.RoadMult = 1.0 / this.Const.World.MovementSettings.RoadMult;
				local target = this.World.getTile(x,-4);
				if (target == null) throw "post-patrol-travel-target";
				local path = nav.findPath(tile,target,settings,0);
				if (path.isEmpty()) throw "post-patrol-travel-path";
				_s.Sync <- sync;
				_s.Path <- path;
				_s.Target <- target;
				_s.MoveAt <- null;
				_s.Arrived <- false;
			}
			local doc = _root.coopNativeWorldSnapshot();
			if (doc != "UNAVAILABLE" && _s.Sync.acceptSnapshotText(doc))
			{
				local mark = _s.Sync.getRemoteEntity();
				local pos = mark == null ? null : mark.getTile();
				if (pos == null) throw "post-patrol-travel-marker";
				if (_s.MoveAt == null && pos.Coords.X == remoteStart && pos.Coords.Y == -4)
				{
					_s.MoveAt = this.Time.getRealTimeF()+1.5;
					_s.Marker <- mark.getID();
					this.logInfo("COOP_QA_CAMPAIGN_POST_PATROL_REMOTE role=" + _s.Role + " at=" +
						remoteStart + ",-4 entity=" + _s.Marker);
				}
			}
			if (_s.Path != null)
			{
				if (_s.MoveAt == null || this.Time.getRealTimeF() < _s.MoveAt) return;
				this.setAutoPause(false);
				this.setPause(false);
				this.World.setSpeedMult(2.0);
				player.setPath(_s.Path);
				_s.Path = null;
			}
			if (!_s.Arrived)
			{
				this.World.getCamera().update();
				this.World.update();
				if (player.getTile().ID != _s.Target.ID) return;
				player.setPath(null);
				this.setPause(true);
				_s.Arrived = true;
			}
			if (doc == "UNAVAILABLE" || doc.find(";A=125,-4;B=121,-4;") == null ||
				doc.find(";tick=1") == null) return;
			local mark = _s.Sync.getRemoteEntity();
			local pos = mark == null ? null : mark.getTile();
			if (pos == null || mark.getID() != _s.Marker || pos.Coords.X != remoteEnd || pos.Coords.Y != -4 ||
				!_s.Sync.detachBeforeSave())
				throw "post-patrol-travel-finish";
			_s.Done = true;
			this.logInfo("COOP_QA_CAMPAIGN_POST_PATROL_ARRIVED role=" + _s.Role + " local=" + x +
				",-4 remote=" + remoteEnd + ",-4 entity=" + _s.Marker + " phase=WORLD");
		}
		catch(e)
		{
			local player = this.getPlayer();
			if (player != null) player.setPath(null);
			this.setPause(true);
			if ("Sync" in _s) _s.Sync.detachBeforeSave();
			_s.Done = true;
			this.logWarning("COOP_QA_CAMPAIGN_TACTICAL_FAILED " + e);
		}
	}

	function coopQAColdRoundTripTick()
'@
Replace-Unique $a $b
$a=@'
		local s = root.CoopQABootstrap;
		if (s.Done)
'@
$b=@'
		if ("CoopQAPostPatrol" in root)
		{
			this.coopQAPostPatrolStep(root,root.CoopQAPostPatrol);
			return;
		}
		local s = root.CoopQABootstrap;
		if (s.Done)
'@
Replace-Unique $a $b
$a=@'
			this.saveCampaign(stem,stem);
			this.logInfo("COOP_QA_CAMPAIGN_RETURN role=" + p.Role + " roster=" + same +
'@
$b=@'
			this.saveCampaign(stem,stem);
			root.CoopQAPostPatrol <- { Role=p.Role, Started=this.Time.getRealTimeF(), Done=false };
			this.logInfo("COOP_QA_CAMPAIGN_RETURN role=" + p.Role + " roster=" + same +
'@
Replace-Unique $a $b
[IO.File]::WriteAllText($World,$s)
