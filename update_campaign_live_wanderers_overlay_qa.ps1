[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath $Mod).ProviderPath
$role=Split-Path -Parent $root
if ((Split-Path -Leaf $root) -cne 'mod' -or
    (Split-Path -Leaf (Split-Path -Parent $role)) -cne 'role-qa' -or
    (Split-Path -Leaf $role) -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$') {
    throw 'Only an isolated co-op role can receive the live map observation overlay.'
}
$src=Join-Path $PSScriptRoot 'src\scripts'
$dst=Join-Path $root 'scripts'
$f=Join-Path $dst 'states\world_state.nut'
foreach($p in @($role,$root,$dst,(Split-Path -Parent $f),$f)){
    if((Get-Item -Force -LiteralPath $p).Attributes -band [IO.FileAttributes]::ReparsePoint){
        throw 'Redirected map overlay targets are not allowed.'
    }
}
$t=[IO.File]::ReadAllText($f).Replace([string][char]13,'')
function Replace-One([string]$Old,[string]$New) {
    if([regex]::Matches($script:t,[regex]::Escape($Old)).Count -ne 1){throw 'Map observation overlay seam missing'}
    $script:t=$script:t.Replace($Old,$New)
}
$a='		CoopQASharedPaused = false,'
$b=@'
		CoopQASharedPaused = false,
		CoopLiveWanderers = null,
		CoopLiveWanderersNext = 0.0,
'@
Replace-One $a $b
$a='	function coopUpdateMapClockAndCompany( _root )'
$b=@'
	function coopUpdateLiveWanderers( _root )
	{
		if (!this.coopLivePreviewWorld(_root) || _root.coopNativePeerLink() != "LIVE")
		{
			if (this.m.CoopLiveWanderers != null) this.m.CoopLiveWanderers.detachBeforeSave();
			return;
		}
		local now=this.Time.getRealTimeF();
		if (now < this.m.CoopLiveWanderersNext) return;
		this.m.CoopLiveWanderersNext=now+0.75;
		if (this.m.CoopLiveWanderers == null)
		{
			if (!("coopNativePublishHostileMap" in _root) || !("coopNativeRemoteHostileMap" in _root)) return;
			local mirror=this.new("scripts/coop_live_wanderers");
			if (!mirror.configure(_root.coopNativeSessionSeed())) return;
			this.m.CoopLiveWanderers=mirror;
		}
		local m=this.m.CoopLiveWanderers, role=_root.coopNativeLocalPartyId();
		if (role == "party_A") m.publish(_root,this.World);
		else if (role == "party_B")
		{
			local doc=_root.coopNativeRemoteHostileMap();
			if (doc != "UNAVAILABLE") m.draw(doc,this.World);
		}
	}

	function coopUpdateMapClockAndCompany( _root )
'@
Replace-One $a $b
$a='		this.coopUpdateMapClockAndCompany(rootCold);'
$b=@'
		this.coopUpdateMapClockAndCompany(rootCold);
		this.coopUpdateLiveWanderers(rootCold);
'@
Replace-One $a $b
$a='		this.World.save(_campaignFileName, _campaignLabel);'
$b=@'
		if (this.m.CoopLiveWanderers != null && !this.m.CoopLiveWanderers.detachBeforeSave())
			throw "COOP_PREVIEW_OBSERVATION_STILL_PRESENT";
		this.World.save(_campaignFileName, _campaignLabel);
'@
Replace-One $a $b
foreach($leaf in @('coop_live_wanderers.nut','coop_wanderer_marker.nut')){
    $from=Join-Path $src $leaf
    $to=Join-Path $dst $leaf
    if((Get-Item -Force -LiteralPath $from).Attributes -band [IO.FileAttributes]::ReparsePoint -or (Test-Path -LiteralPath $to)){
        throw 'Map observation module may not redirect or overwrite another module.'
    }
    [IO.File]::Copy($from,$to,$false)
}
[IO.File]::WriteAllText($f,$t)
