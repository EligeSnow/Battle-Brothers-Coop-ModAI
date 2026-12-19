[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$DryRun)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^\d{8}-\d{6}-[AB]-[a-f0-9]{8}$' -or $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only the exact disposable solo receipt scenario may stage the paired save pilot.'
}
function Plain($f){
    for($i=$f;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
        if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected solo paired-save input'}
    }
}
function One($s,$a,$b){
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw "Exact paired-save seam missing: $a"}
    $s.Replace($a,$b)
}
$w=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\world_state.nut');Plain $w
$f=Get-Item -LiteralPath (Join-Path $PSScriptRoot 'src\scripts\coop_solo_save_attachment.nut');Plain $f
$d=Join-Path $r.FullName 'scripts\coop_solo_save_attachment.nut'
if(Test-Path -LiteralPath $d){throw 'Fresh solo save attachment expected'}
$s=[IO.File]::ReadAllText($w.FullName).Replace([string][char]13,'')
$old=@'
			flags.set("BBCoopScopedCheckpointVictory",_s.ScopedVictory);
			flags.set("BBCoopScopedCheckpointFrontier",state.Frontier);
'@
$new=@'
            if("SoloResult" in _s)
            {
                if(!("CoopSoloResultPilot" in _root) || !_root.CoopSoloResultPilot.hasConfirmed(_s.SoloResult) ||
                    !("PreviousFrontier" in _s) || !flags.has("BBCoopScopedCheckpointFrontier") ||
                    flags.get("BBCoopScopedCheckpointFrontier")!=_s.PreviousFrontier ||
                    !flags.has("BBCoopScopedCheckpointVictory") || flags.get("BBCoopScopedCheckpointVictory")!=_s.ScopedVictory)
                    throw "solo-checkpoint-receipt-or-previous-frontier-mismatch";
                if(flags.has("BBCoopSoloOutcome1"))
                {
                    local parse=_root.CoopSoloResultPilot.m.Proof,
                        last=parse.parse(flags.get("BBCoopSoloOutcome1")), next=parse.parse(_s.SoloResult);
                    if(last==null || next==null || !parse.ahead(next.Id,last.Id))
                        throw "solo-checkpoint-already-saved-or-stale";
                }
            }
			flags.set("BBCoopScopedCheckpointVictory",_s.ScopedVictory);
			flags.set("BBCoopScopedCheckpointFrontier",state.Frontier);
'@
$s=One $s $old $new
$old=@'
			local latestKey="NONE";
			if ("CoopTrophyDeposit" in _s)
'@
$new=@'
			local latestKey="NONE";
            if("SoloResult" in _s && flags.has("BBCoopV9LatestTrophyReceipt"))
                latestKey=flags.get("BBCoopV9LatestTrophyReceipt");
			if ("CoopTrophyDeposit" in _s)
'@
$s=One $s $old $new
$old=@'
			this.logInfo("COOP_PREVIEW_CHECKPOINT_VICTORY role="+_s.Role+" "+_s.ScopedVictory);
		}
		this.saveCampaign(stem,stem);
'@
$new=@'
            if("SoloResult" in _s)
            {
                flags.set("BBCoopSoloOutcome1",_s.SoloResult);
                if(flags.get("BBCoopSoloOutcome1")!=_s.SoloResult) throw "solo-checkpoint-witness-write-refused";
            }
			this.logInfo("COOP_PREVIEW_CHECKPOINT_VICTORY role="+_s.Role+" "+_s.ScopedVictory);
		}
		this.saveCampaign(stem,stem);
        if("SoloResult" in _s) this.logInfo("BB_COOP_SOLO_NATIVE_CHECKPOINT_WRITTEN role="+_s.Role+" seq="+seq+" "+_s.SoloResult);
'@
$s=One $s $old $new
$a=@'
                if(confirmed!=null)
                    this.logInfo("BB_COOP_SOLO_RESULT_PEER_CONFIRMED role="+rootCold.coopNativeLocalPartyId()+" "+confirmed);
'@
$b=@'
                if(confirmed!=null)
                {
                    this.logInfo("BB_COOP_SOLO_RESULT_PEER_CONFIRMED role="+rootCold.coopNativeLocalPartyId()+" "+confirmed);
                    if(!("CoopSoloSavePilot" in rootCold))
                    {
                        local prior="CoopScopedNative" in rootCold && rootCold.CoopScopedNative!=null &&
                            "Checkpoint" in rootCold.CoopScopedNative?rootCold.CoopScopedNative.Checkpoint:null;
                        local save=this.new("scripts/coop_solo_save_attachment");
                        if(save.begin(rootCold,rootCold.CoopSoloResultPilot,this.World,prior,confirmed))
                            rootCold.CoopSoloSavePilot <- save;
                        else this.logWarning("BB_COOP_SOLO_SAVE_PILOT_NO_EXISTING_CHECKPOINT");
                    }
                }
                if("CoopSoloSavePilot" in rootCold && !rootCold.CoopSoloSavePilot.m.Done &&
                    !rootCold.CoopSoloSavePilot.m.Failed)
                {
                    local save=rootCold.CoopSoloSavePilot;
                    if(rootCold.coopNativeLocalPartyId()=="party_A" &&
                        "CoopRetreatWalkQA" in rootCold && rootCold.CoopRetreatWalkQA.Arrived &&
                        "CoopHostDefenseAdapter" in rootCold && rootCold.CoopHostDefenseAdapter.m.WorldClock!=null &&
                        rootCold.CoopHostDefenseAdapter.m.WorldClock.m.Debt==null &&
                        !this.m.MenuStack.hasBacksteps() && !("CoopSoloPauseForDisk" in rootCold) &&
                        rootCold.coopNativeWorldPauseState()=="RUNNING")
                    {
                        this.coopRequestSharedPause(true);
                        if(rootCold.coopNativeWorldPauseState()=="PAUSED")
                            rootCold.CoopSoloPauseForDisk <- true;
                    }
                    try {save.drive(rootCold,this,this.Time.getRealTimeF(),this.coopQAJourneySaveAgreement.bindenv(this));}
                    catch(e){this.logWarning("BB_COOP_SOLO_SAVE_PILOT_REFUSED "+e);}
                }
'@
$s=One $s $a $b
if($DryRun){'BB_COOP_SOLO_NATIVE_SAVE_PILOT_DRY=PASS';return}
[IO.File]::Copy($f.FullName,$d,$false)
[IO.File]::WriteAllText($w.FullName,$s)
'BB_COOP_SOLO_NATIVE_SAVE_PILOT_STAGE=PASS test_only'
