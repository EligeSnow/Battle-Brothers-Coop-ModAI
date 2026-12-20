[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$World,
    [Parameter(Mandatory=$true)][ValidatePattern('^F1;seed=\d+;seq=[1-9]\d*;tick=(?:0|[1-9]\d{0,4});roster=[1-9]\d*;command=\d+;host=\d+(?:,\d+){3}$')][string]$Frontier,
    [Parameter(Mandatory=$true)][ValidatePattern('^-?\d{1,6},-?\d{1,6}$')][string]$LocalTile
)
$ErrorActionPreference='Stop'
$tick=[regex]::Match($Frontier,';tick=(0|[1-9][0-9]{0,4});')
if(!$tick.Success -or [int]$tick.Groups[1].Value -gt 87840){throw 'Saved logical clock is outside the supported bound.'}
$f=(Resolve-Path -LiteralPath $World).ProviderPath
if((Split-Path -Leaf $f) -cne 'world_state.nut' -or (Get-Item -LiteralPath $f).Attributes -band [IO.FileAttributes]::ReparsePoint){
    throw 'Expected the generated resume role world script.'
}
$s=[IO.File]::ReadAllText($f).Replace([string][char]13,'')
function Replace-One([string]$Old,[string]$New) {
    if([regex]::Matches($script:s,[regex]::Escape($Old)).Count -ne 1){throw "Preview resume seam changed: $Old"}
    $script:s=$script:s.Replace($Old,$New)
}
Replace-One 'if (tile == null || this.World.Assets.getName() != "Coop QA A") return;' 'if (tile == null || this.World.Assets.getName() == null || this.World.Assets.getName().len() == 0) return;'
# The preview validates the actual saved roster below; a fixed QA starter
# count would silently block a legitimate checkpoint after a casualty.
Replace-One '		if (names.len() != count) return;' '		if (names.len() < 1 || names.len() > 64) return; count = names.len();'
$clockOld=@'
		if ("CoopQAColdRestoreLogicalHour" in root && root.CoopQAColdRestoreLogicalHour)
		{
			local hour = root.CoopQAColdRestoreLogicalHour.tointeger();
			if (hour < 1 || hour > 2) throw "cold-logical-hour-invalid";
			if (role == "party_A" && !("CoopQAColdLogicalHourSent" in root))
			{
				if (root.coopNativeWorldController("advance:" + hour) != "ACK")
					throw "cold-logical-hour-authority";
				root.CoopQAColdLogicalHourSent <- true;
				return;
			}
			local world = root.coopNativeWorldSnapshot();
			local marker = world.find(";tick=" + hour);
			if (marker == null || world.slice(marker) != (";tick=" + hour) || root.coopNativeWorldPhase() != "WORLD")
				return;
			this.logInfo("COOP_QA_CAMPAIGN_REJOIN_LOGICAL_CLOCK role=" + role + " tick=" + hour + " phase=WORLD");
		}
'@
$clockNew=@'
		if (!("CoopColdClockRestore" in root))
		{
			local flags=this.World.Statistics.getFlags();
			if (!flags.has("BBCoopScopedCheckpointFrontier") ||
				flags.get("BBCoopScopedCheckpointFrontier")!="__FRONTIER__")
				throw "COOP_COLD_CLOCK_WRONG_SAVE";
			local restore=this.new("scripts/coop_cold_clock_restore");
			if (!restore.start(root,"__FRONTIER__")) throw "COOP_COLD_CLOCK_BAD_FRONTIER";
			root.CoopColdClockRestore <- restore;
		}
		local clock=root.CoopColdClockRestore.pump();
		if (clock=="REFUSED") throw "COOP_COLD_CLOCK_OUTSIDE_APPROVED_FRONTIER";
		if (clock!="READY") return;
		this.logInfo("COOP_QA_CAMPAIGN_REJOIN_LOGICAL_CLOCK role=" + role +
			" tick=" + root.CoopColdClockRestore.m.Target + " phase=WORLD");
'@
Replace-One ($clockOld.Replace([string][char]13,'')) ($clockNew.Replace([string][char]13,'').Replace('__FRONTIER__',$Frontier))
$a='		root.CoopQAColdLogged <- true;'
$b=@'
		local flags=this.World.Statistics.getFlags();
		local stored=flags.get("BBCoopScopedCheckpointFrontier"), completion=flags.get("BBCoopScopedCheckpointVictory");
		local expected=flags.get("BBCoopScopedCheckpointOwn");
		local state=this.new("scripts/coop_scoped_survivor_state").witnessOwn(this.World.getPlayerRoster());
		if (typeof completion != "string" || completion.find("WV1;seed="+root.coopNativeSessionSeed()+";") != 0 ||
			stored != "__FRONTIER__" || typeof expected != "string" || expected != state ||
			""+tile.Coords.X+","+tile.Coords.Y != "__LOCAL_TILE__")
			throw "SCOPED_PREVIEW_RESUME_VERIFICATION_FAILED";
		if (role == "party_A" && root.coopNativeWorldPauseState() != "PAUSED" &&
			root.coopNativeWorldController("pause") != "ACK") return;
		if (root.coopNativeWorldPauseState() != "PAUSED") return;
		this.coopReadSharedPause(root);
		this.m.CoopQAIntroState=2;
		this.m.CoopQAClockSamples=3;
		root.CoopQAColdRestart=false;
		root.CoopPreviewResumed <- true;
        if (role == "party_B") root.CoopQAGuestWorldAuthority <- true;
		this.logInfo("COOP_PREVIEW_RESUME_VERIFIED role="+role+" "+completion+" healthAndGear=match");
		root.CoopQAColdLogged <- true;
'@
$b=$b.Replace('__FRONTIER__',$Frontier).Replace('__LOCAL_TILE__',$LocalTile)
Replace-One $a $b
$old=@'
		local cursorX = this.Cursor.getX();
		local cursorY = this.Cursor.getY();
'@
$new=@'
		local cursorX = this.Cursor.getX();
		local cursorY = this.Cursor.getY();
		// The restored map can tick before its first pointer event.
		if (cursorX == null || cursorY == null) return;
'@
Replace-One $old $new
[IO.File]::WriteAllText($f,$s)
