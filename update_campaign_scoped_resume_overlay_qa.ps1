[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$World)
$ErrorActionPreference='Stop'
$f=(Resolve-Path -LiteralPath $World).ProviderPath
if((Split-Path -Leaf $f) -cne 'world_state.nut' -or (Get-Item -LiteralPath $f).Attributes -band [IO.FileAttributes]::ReparsePoint){
    throw 'Expected the generated role world script.'
}
$s=[IO.File]::ReadAllText($f).Replace([string][char]13,'')
function Replace-One([string]$Old,[string]$New) {
    if([regex]::Matches($script:s,[regex]::Escape($Old)).Count -ne 1){throw "Scoped preview checkpoint seam missing: $Old"}
    $script:s=$script:s.Replace($Old,$New)
}
$a=@'
		local x = _s.Role == "party_A" ? 125 : 121;
		local remoteEnd = _s.Role == "party_A" ? 121 : 125;
		local stem = _s.Role == "party_A" ? "bbcoop_qa_campaign_journey_A" : "bbcoop_qa_campaign_journey_B";
		this.saveCampaign(stem,stem);
		this.logInfo("COOP_QA_CAMPAIGN_JOURNEY_SAVED role=" + _s.Role + " stem=" + stem + " local=" + x + ",-4");
'@
$b=@'
		local x = _s.Role == "party_A" ? 125 : 121;
		local y = -4;
		local remoteEnd = _s.Role == "party_A" ? 121 : 125;
		local stem = _s.Role == "party_A" ? "bbcoop_qa_campaign_journey_A" : "bbcoop_qa_campaign_journey_B";
		if ("ScopedVictory" in _s)
		{
			local tile=this.getPlayer().getTile();
			if (tile == null) throw "scoped-checkpoint-no-world-tile";
			x=tile.Coords.X; y=tile.Coords.Y;
			local found=state.World.find(_s.Role == "party_A" ? ";A="+x+","+y+";" : ";B="+x+","+y+";");
			if (found == null) throw "scoped-checkpoint-position-differs";
			local witness=this.new("scripts/coop_scoped_survivor_state").witnessOwn(this.World.getPlayerRoster());
			if (witness == null) throw "scoped-checkpoint-survivors-unavailable";
			local flags=this.World.Statistics.getFlags();
			flags.set("BBCoopScopedCheckpointVictory",_s.ScopedVictory);
			flags.set("BBCoopScopedCheckpointFrontier",state.Frontier);
			flags.set("BBCoopScopedCheckpointOwn",witness);
			this.logInfo("COOP_PREVIEW_CHECKPOINT_VICTORY role="+_s.Role+" "+_s.ScopedVictory);
		}
		this.saveCampaign(stem,stem);
		this.logInfo("COOP_QA_CAMPAIGN_JOURNEY_SAVED role=" + _s.Role + " stem=" + stem + " local=" + x + "," + y);
		if ("ScopedVictory" in _s)
		{
			this.logInfo("COOP_PREVIEW_CHECKPOINT_SAVED role="+_s.Role+" seq="+seq+" local="+x+","+y);
			return;
		}
'@
Replace-One $a $b
$a=@'
	function onUpdate()
	{
		local rootCold = this.getroottable();
'@
$b=@'
	function coopScopedPreviewCheckpoint( _root, _state )
	{
		if (!("Returned" in _state) || _root.coopNativeWorldPhase() != "WORLD" || !this.isPaused()) return;
		if (!("Checkpoint" in _state))
		{
			local doc=_root.coopNativeWorldSnapshot(), view=this.new("scripts/coop_encounter_snapshot").decode(_root.coopNativeEncounterSnapshot());
			if (view == null || view.A.Id != "0" || view.B.Id != "0" || doc.find("W1;seq=") != 0)
				return;
			_state.Checkpoint <- { Role=_state.Role, Sync=this.new("scripts/coop_world_sync"),
				ScopedVictory=_state.Flow.m.Result, Done=false, Agreement={
					World=doc,At=this.Time.getRealTimeF(),Frontier=null,Proposed=null,
					Commit=null,Allowed=null,Seen=false,Sent=false} };
		}
		local s=_state.Checkpoint;
		if (s.Done) return;
		try { this.coopQAJourneySaveAgreement(_root,s); }
		catch(e)
		{
			s.Done=true;
			this.logWarning("COOP_PREVIEW_CHECKPOINT_REFUSED role="+s.Role+" "+e);
		}
	}

	function onUpdate()
	{
		local rootCold = this.getroottable();
		if ("CoopScopedNative" in rootCold && rootCold.CoopScopedNative != null)
			this.coopScopedPreviewCheckpoint(rootCold,rootCold.CoopScopedNative);
'@
Replace-One $a $b
[IO.File]::WriteAllText($f,$s)
