[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
# This only generates a real longer checkpoint in the regression fixture.
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if($r.Name -cne 'mod' -or $r.Parent.Name -cnotmatch '^\d{8}-\d{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only the disposable Preview role may stage a long clock witness.'
}
$f=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\world_state.nut')
for($i=$f;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
    if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected long clock witness path.'}
}
$w=[IO.File]::ReadAllText($f.FullName).Replace([string][char]13,'')
$a=@'
		if ("CoopScopedNative" in rootCold && rootCold.CoopScopedNative != null)
			this.coopScopedPreviewCheckpoint(rootCold,rootCold.CoopScopedNative);
'@
$b=@'
		if ("CoopScopedNative" in rootCold && rootCold.CoopScopedNative != null)
		{
			local battle=rootCold.CoopScopedNative;
			if ("Returned" in battle && battle.Returned)
			{
				local clockDoc=rootCold.coopNativeWorldSnapshot(), tickAt=clockDoc.find(";tick=");
				if (tickAt!=null && rootCold.coopNativePeerLink()=="LIVE" && rootCold.coopNativeWorldPhase()=="WORLD")
				{
					local snapshot=this.new("scripts/coop_encounter_snapshot").decode(rootCold.coopNativeEncounterSnapshot());
					if(snapshot!=null && snapshot.A.Id=="0" && snapshot.B.Id=="0")
					{
						local tick=clockDoc.slice(tickAt+6).tointeger(), pause=rootCold.coopNativeWorldPauseState(),
							role=rootCold.coopNativeLocalPartyId();
						if (tick>73) throw "LONG_CLOCK_FIXTURE_OVERSHOT";
						if (tick==73 && pause=="PAUSED")
						{
							if (!("LongClockFixtureReady" in rootCold))
							{
								rootCold.LongClockFixtureReady <- true;
								this.logInfo("COOP_LONG_CLOCK_FIXTURE_READY role="+role+" tick=73");
							}
							this.coopScopedPreviewCheckpoint(rootCold,battle);
						}
						else if (role=="party_A")
						{
							local left=73-tick;
							local cmd=(left==0 ? "pause":pause=="PAUSED" ? "resume":"advance:"+(left<24 ? left:24));
							if (rootCold.coopNativeWorldController(cmd)!="ACK") throw "LONG_CLOCK_FIXTURE_STEP_REFUSED";
						}
					}
				}
			}
			else this.coopScopedPreviewCheckpoint(rootCold,battle);
		}
'@
$a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
if([regex]::Matches($w,[regex]::Escape($a)).Count -ne 1){throw 'Long clock witness could not find the isolated checkpoint seam.'}
[IO.File]::WriteAllText($f.FullName,$w.Replace($a,$b))
'BB_COOP_LONG_CLOCK_FIXTURE_STAGE=PASS test_only'
