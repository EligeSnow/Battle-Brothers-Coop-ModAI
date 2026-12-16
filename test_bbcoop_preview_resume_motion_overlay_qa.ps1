[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$World,
    [Parameter(Mandatory=$true)][ValidatePattern('^-?\d{1,6},-?\d{1,6}$')][string]$GuestStart
)
$ErrorActionPreference='Stop'
$f=(Resolve-Path -LiteralPath $World).ProviderPath
$s=[IO.File]::ReadAllText($f).Replace([string][char]13,'')
$xy=$GuestStart.Split(',')
$goalX=[int]$xy[0]-1
$goalY=[int]$xy[1]
$a=@'
	function onUpdate()
	{
		local rootCold = this.getroottable();
'@
$b=@'
	function coopPreviewResumeMotionProbe( _root )
	{
		if (!("CoopPreviewResumed" in _root) || !this.m.CoopQAReadyBoth) return;
		local role=_root.coopNativeLocalPartyId(), player=this.getPlayer(), at=player.getTile();
		if (!("CoopPreviewMotionProbe" in _root))
			_root.CoopPreviewMotionProbe <- {At=this.Time.getRealTimeF(),Sent=false,Announced=false};
		local p=_root.CoopPreviewMotionProbe;
		if (p.Announced) return;
		if (this.Time.getRealTimeF()-p.At > 18.0) throw "PREVIEW_RESUME_MOTION_QA_TIMEOUT";
		if (role == "party_A")
		{
			if (!p.Sent && this.Time.getRealTimeF()-p.At >= 3.0)
			{
				this.setNormalTime();
				if (_root.coopNativeWorldPauseState() != "RUNNING") throw "PREVIEW_RESUME_MOTION_QA_HOST_RESUME";
				p.Sent=true;
			}
			if (p.Sent)
			{
				local wire=_root.coopNativeWorldSnapshot();
				if (wire.find(";B=__GOAL_X__,__GOAL_Y__;") != null)
				{
					this.logInfo("COOP_PREVIEW_RESUME_MOVED role=party_A guest=__GOAL_X__,__GOAL_Y__");
					p.Announced=true;
				}
			}
			return;
		}
		if (!("ProbedPause" in p))
		{
			if (_root.coopNativeWorldPauseState() != "PAUSED") throw "PREVIEW_RESUME_MOTION_QA_GUEST_EARLY";
			this.setNormalTime();
			if (_root.coopNativeWorldPauseState() != "PAUSED" || !this.isPaused())
				throw "PREVIEW_RESUME_MOTION_QA_GUEST_UNPAUSED";
			p.ProbedPause <- true;
			this.logInfo("COOP_PREVIEW_RESUME_GUEST_PAUSE_BLOCKED");
		}
		if (_root.coopNativeWorldPauseState() != "RUNNING" || this.isPaused()) return;
		local xy=at.Coords;
		if (!p.Sent)
		{
			if (xy.X != __START_X__ || xy.Y != __START_Y__) throw "PREVIEW_RESUME_MOTION_QA_WRONG_START";
			local goal=this.World.getTile(__GOAL_X__,__GOAL_Y__), nav=this.World.getNavigator(), settings=nav.createSettings();
			settings.ActionPointCosts=this.Const.World.TerrainTypeNavCost;
			settings.RoadMult=1.0/this.Const.World.MovementSettings.RoadMult;
			local path=nav.findPath(at,goal,settings,0);
			if (goal == null || path.isEmpty()) throw "PREVIEW_RESUME_MOTION_QA_NO_ROUTE";
			player.setPath(path);
			p.Sent=true;
			return;
		}
		if (xy.X == __GOAL_X__ && xy.Y == __GOAL_Y__ &&
			_root.coopNativePublishPosition(xy.X+","+xy.Y) == "ACK")
		{
			this.logInfo("COOP_PREVIEW_RESUME_MOVED role=party_B guest=__GOAL_X__,__GOAL_Y__");
			p.Announced=true;
		}
	}

	function onUpdate()
	{
		local rootCold = this.getroottable();
		this.coopPreviewResumeMotionProbe(rootCold);
'@
$b=$b.Replace('__START_X__',$xy[0]).Replace('__START_Y__',$xy[1]).Replace('__GOAL_X__',[string]$goalX).Replace('__GOAL_Y__',[string]$goalY)
if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw 'Resume motion probe seam missing'}
[IO.File]::WriteAllText($f,$s.Replace($a,$b))
