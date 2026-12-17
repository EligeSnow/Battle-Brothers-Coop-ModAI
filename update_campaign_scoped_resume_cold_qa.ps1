[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$World,
    [Parameter(Mandatory=$true)][ValidatePattern('^F1;seed=\d+;seq=[1-9]\d*;tick=[012];roster=[1-9]\d*;command=\d+;host=\d+(?:,\d+){3}$')][string]$Frontier,
    [Parameter(Mandatory=$true)][ValidatePattern('^-?\d{1,6},-?\d{1,6}$')][string]$LocalTile
)
$ErrorActionPreference='Stop'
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
