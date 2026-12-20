[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
function Replace-Unique([string]$Text,[string]$Old,[string]$New) {
    if([regex]::Matches($Text,[regex]::Escape($Old)).Count -ne 1){
        throw 'Tactical UI patch does not match the reviewed script'
    }
    $Text.Replace($Old,$New)
}
$bar=Join-Path $Mod 'scripts\ui\screens\tactical\modules\turn_sequence_bar\turn_sequence_bar.nut'
$state=Join-Path $Mod 'scripts\states\tactical_state.nut'
$ui=[IO.File]::ReadAllText($bar).Replace("`r`n","`n")
$tactical=[IO.File]::ReadAllText($state).Replace("`r`n","`n")
$old=@'
	function convertEntitySkillsToUIData( _entity )
	{
'@
$new=@'
	function convertEntitySkillsToUIData( _entity )
	{
		// The vanilla player-controlled flag also includes allied co-op fighters.
		if (!this.coopIsLocallyOwned(_entity)) return [];
'@
$ui=Replace-Unique $ui $old $new
$old=@'
	function updateCursorAndTooltip( _skillSelected = false )
	{
'@
$new=@'
	function updateCursorAndTooltip( _skillSelected = false )
	{
		local root = this.getroottable();
		if ("CoopTacticalOwnership" in root && root.CoopTacticalOwnership != null &&
			!this.coopCanLocalInput(this.Tactical.TurnSequenceBar.getActiveEntity()))
		{
			// Discard the previous fighter's world-tile tooltip on a turn handoff.
			if (this.m.LastTileHovered != null)
			{
				this.Tooltip.mouseLeaveTile();
				this.m.LastTileHovered = null;
				this.m.LastTileHoveredHadEntity = false;
			}
			this.Cursor.setCursor(this.Const.UI.Cursor.Hand);
			return;
		}
'@
$tactical=Replace-Unique $tactical $old $new
$pointer=@'
		local cursorX = this.Cursor.getX();
		local cursorY = this.Cursor.getY();
'@
$quietPointer=@'
		local cursorX = this.Cursor.getX();
		local cursorY = this.Cursor.getY();
		// Targeted abilities can be selected before the first pointer event.
		// Tooltip drawing must not interrupt a valid action on that client.
		if (cursorX == null || cursorY == null)
		{
			if (this.m.LastTileHovered != null)
			{
				this.Tooltip.mouseLeaveTile();
				this.m.LastTileHovered = null;
				this.m.LastTileHoveredHadEntity = false;
			}
			return;
		}
'@
$tactical=Replace-Unique $tactical $pointer $quietPointer
$old=@'
			local manual = "CoopQACampaignManualAttack" in root && root.CoopQACampaignManualAttack;
			this.setInputLocked(!manual || !("OpeningOK" in p) || !p.OpeningOK ||
				"AttackIntent" in p || !this.coopCanLocalInput(this.Tactical.TurnSequenceBar.getActiveEntity()));
'@
$new=@'
			local manual = "CoopQACampaignManualAttack" in root && root.CoopQACampaignManualAttack;
			local localTurn = this.coopCanLocalInput(this.Tactical.TurnSequenceBar.getActiveEntity());
			// Clear pending previews, not committed movement or attack animations.
			if (!localTurn) this.cancelCurrentAction();
			this.setInputLocked(!manual || !("OpeningOK" in p) || !p.OpeningOK ||
				"AttackIntent" in p || !localTurn);
'@
$tactical=Replace-Unique $tactical $old $new
[IO.File]::WriteAllText($bar,$ui)
[IO.File]::WriteAllText($state,$tactical)
