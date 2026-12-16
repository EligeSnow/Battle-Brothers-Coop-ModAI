[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
# Fixed one-tile QA route, applied only AFTER the withdrawal return overlay.
# This is not a general-purpose free-roam route or a release feature.
$root=(Resolve-Path -LiteralPath $Mod).ProviderPath
if((Split-Path -Leaf $root) -cne 'mod' -or
   (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $root))) -cne 'role-qa'){
    throw 'Only an isolated role-qa mod may receive this fixture'
}
$file=Join-Path $root 'scripts\states\world_state.nut'
$code=[IO.File]::ReadAllText($file).Replace("`r`n","`n")
$old=@'
		if ("CoopLocalRoleWithdrawn" in rootCold) { rootCold.coopNativeWorldSnapshot(); return; }
'@
$payload=@'
		if ("CoopLocalRoleWithdrawn" in rootCold)
		{
			rootCold.coopNativeWorldSnapshot();
			local player = this.getPlayer();
			local state = rootCold.CoopLocalRoleWithdrawn;
			if (!("Route" in state))
			{
				local from = player.getTile(), target = this.World.getTile(121,-4);
				if (from == null || target == null || from.ID == target.ID ||
					rootCold.coopNativeWorldPhase() != "BATTLE") throw "BB_QA_RETREAT_ROUTE_START";
				local nav = this.World.getNavigator();
				local settings = nav.createSettings();
				settings.ActionPointCosts = this.Const.World.TerrainTypeNavCost;
				settings.RoadMult = 1.0 / this.Const.World.MovementSettings.RoadMult;
				local path = nav.findPath(from,target,settings,0);
				if (path.isEmpty()) throw "BB_QA_RETREAT_ROUTE_NO_PATH";
				state.Route <- { Tile=target, Step=0, At=this.Time.getRealTimeF() };
				this.setAutoPause(false);
				this.setPause(false);
				this.World.setSpeedMult(1.0);
				player.setPath(path);
			}
			local route = state.Route;
			if (route.Step == 0)
			{
				if (this.Time.getRealTimeF() - route.At > 18.0) throw "BB_QA_RETREAT_ROUTE_TIMEOUT";
				this.World.getCamera().update();
				this.World.update();
				if (player.getTile().ID != route.Tile.ID) return;
				player.setPath(null);
				this.setPause(true);
				route.Step = 1;
			}
			if (route.Step == 1 && rootCold.coopNativePublishPosition("121,-4") == "ACK")
			{
				route.Step = 2;
				this.logInfo("COOP_QA_RETREAT_GUEST_WALKED role=party_B phase=" + rootCold.coopNativeWorldPhase());
			}
			return;
		}
'@
$marker='[IO.File]::WriteAllText($World,$t)'
# Add an exact state-script substitution after the ordinary local-role branch is inserted.

if([regex]::Matches($code,[regex]::Escape($old)).Count -ne 1){
    throw 'Expected map-return fixture seam was not found'
}
[IO.File]::WriteAllText($file,$code.Replace($old,$payload))
