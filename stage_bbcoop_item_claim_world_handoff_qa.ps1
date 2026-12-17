[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
function Checked([string]$Path) {
    $file=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Path).ProviderPath
    for($i=$file;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
        if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected trophy world QA path.'}
    }
    $file
}
$r=Checked $Mod
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only an isolated generated BB role can stage the trophy save-time handoff.'
}
$f=Checked (Join-Path $r.FullName 'scripts\states\world_state.nut')
if($f.PSIsContainer -or $f.Length -gt 1MB){throw 'Unexpected generated world state.'}
$s=[IO.File]::ReadAllText($f.FullName).Replace([string][char]13,'')
if($s.Contains('BBCoopTrophyReceiptQA')){throw 'Trophy QA save handoff already staged.'}
function ReplaceExact([string]$a,[string]$b){
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($script:s,[regex]::Escape($a)).Count -ne 1){throw 'Unexpected verified raid or save agreement seam.'}
    $script:s=$script:s.Replace($a,$b)
}
$a=@'
			local raid="LocationResult" in state;
			local opponent=raid ? state.LocationResult.verifiedSiteForReturn(root,state.Flow) :
'@
$b=@'
			local raid="LocationResult" in state;
			local trophy=raid && "CoopTrophyDeposit" in state ? state.CoopTrophyDeposit : null;
			if (trophy != null && (trophy.m.State != "READY" ||
				!trophy.preflight(this.World.Assets.getStash()) ||
				state.NativeLocationLoot.m.ItemsWritten))
			{
				this.logWarning("COOP_TROPHY_WORLD_QA_PRECONDITION state="+trophy.m.State+
					" refusal="+trophy.m.Refusal+" stockWritten="+state.NativeLocationLoot.m.ItemsWritten);
				throw "COOP_TROPHY_WORLD_QA_PRECONDITION";
			}
			local opponent=raid ? state.LocationResult.verifiedSiteForReturn(root,state.Flow) :
'@
ReplaceExact $a $b
ReplaceExact '(raid && !state.NativeLocationLoot.canStash(this.Stash))' '(raid && trophy == null && !state.NativeLocationLoot.canStash(this.Stash))'
$a=@'
				if (!state.LocationResult.retire(root,state.Flow) ||
					!state.NativeLocationLoot.writeOwnerItems(this.Stash)) throw "LOCATION_PILOT_SITE_NOT_SETTLED";
'@
$b=@'
				if (!state.LocationResult.retire(root,state.Flow)) throw "LOCATION_PILOT_SITE_NOT_SETTLED";
				if (trophy == null)
				{
					if (!state.NativeLocationLoot.writeOwnerItems(this.Stash)) throw "LOCATION_PILOT_SITE_NOT_SETTLED";
				}
				else
				{
					// The armed board prevents fallback and waits to write until checkout.
					state.NativeLocationLoot.m.ItemsWritten=true;
				}
'@
ReplaceExact $a $b
$a=@'
		local s=_state.Checkpoint;
		if (s.Done) return;
'@
$b=@'
		local s=_state.Checkpoint;
		if (s.Done) return;
		if ("CoopTrophyDeposit" in _state && !("CoopTrophyDeposit" in s))
			s.CoopTrophyDeposit <- _state.CoopTrophyDeposit;
'@
ReplaceExact $a $b
$a=@'
			this.logInfo("COOP_PREVIEW_CHECKPOINT_VICTORY role="+_s.Role+" "+_s.ScopedVictory);
		}
		this.saveCampaign(stem,stem);
'@
$b=@'
			this.logInfo("COOP_PREVIEW_CHECKPOINT_VICTORY role="+_s.Role+" "+_s.ScopedVictory);
			if ("CoopTrophyDeposit" in _s)
			{
				local trophy=_s.CoopTrophyDeposit;
				local activeStash=this.World.Assets.getStash();
				if (trophy == null || _root.coopNativePeerLink() != "LIVE" || !trophy.preflight(activeStash))
				{
					this.logWarning("COOP_TROPHY_WORLD_QA_SAVE_PRECONDITION refusal="+(trophy==null ? "unbound" : trophy.m.Refusal));
					throw "COOP_TROPHY_WORLD_QA_SAVE_PRECONDITION";
				}
				local receipt=trophy.writeOnce(activeStash);
				if(receipt == null) throw "COOP_TROPHY_WORLD_QA_WRITE";
				local data=receipt.Board+";"+receipt.Role;
				foreach(token in receipt.Tokens) data+=";"+token;
				flags.set("BBCoopTrophyReceiptQA",data);
				// Separate shadow slot preserves the previous agreed save.
				// Stock saveCampaign returns no proof of persistence.
				stem+="_trophy_qa";
			}
		}
		this.saveCampaign(stem,stem);
		if ("CoopTrophyDeposit" in _s)
			this.logInfo("COOP_TROPHY_WORLD_QA_SHADOW_WRITTEN role="+_s.Role+" seq="+seq);
'@
ReplaceExact $a $b
[IO.File]::WriteAllText($f.FullName,$s)
'BB_COOP_TROPHY_WORLD_HANDOFF_STAGE=PASS guarded_shadow_save'
