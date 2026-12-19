[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$DryRun)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
for($i=$r;$i;$i=$i.Parent){if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected speed test'}}
$fixture=$r.Parent.Parent.Parent.Parent.Parent
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^\d{8}-\d{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Name -cne 'role-qa' -or $fixture.Parent.FullName -cne 'C:\Games' -or
   $fixture.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Shared speed pilot is confined to a disposable test role'
}
$w=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\world_state.nut')
for($i=$w;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
    if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected world script'}
}
$s=[IO.File]::ReadAllText($w.FullName).Replace([string][char]13,'')
function One($body,$a,$b){
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($body,[regex]::Escape($a)).Count -ne 1){throw "Missing exact world speed seam: $a"}
    $body.Replace($a,$b)
}
$a='\tfunction coopReadSharedPause( _root )'.Replace('\t',[string][char]9)
$b=@'
    function coopSelectedWorldRate( rt )
    {
        return "CoopWorldSelectedRate" in rt ? rt.CoopWorldSelectedRate : 1;
    }

    function coopRequestWorldRate( n )
    {
        local rt=this.getroottable();
        if(!this.coopLivePreviewWorld(rt)) return false;
        if(rt.coopNativeLocalPartyId()!="party_A" || rt.coopNativePeerLink()!="LIVE" ||
           this.m.MenuStack.hasBacksteps() || this.m.IsGameAutoPaused || this.World.Assets.isCamping() ||
           this.m.EscortedEntity!=null || (n!=1 && n!=2)) return true;
        rt.CoopWorldSelectedRate <- n;
        this.coopRequestSharedPause(false);
        return true;
    }

	function coopReadSharedPause( _root )
'@
$s=One $s $a $b
$plainPause='(this.m.IsGamePaused != paused || (!paused && !this.m.IsGameAutoPaused && this.World.getSpeedMult() != 1.0)))';
$clockPause=@"
(this.m.IsGamePaused != paused || (!paused && !this.m.IsGameAutoPaused && this.World.getSpeedMult() != 1.0 &&
                    (!("CoopHostDefenseAdapter" in _root) || _root.CoopHostDefenseAdapter.m.WorldClock==null ||
                        _root.CoopHostDefenseAdapter.m.WorldClock.m.Debt==null))))
"@
if($s.Contains($plainPause)){$s=One $s $plainPause '(this.m.IsGamePaused != paused))'}
else{$s=One $s $clockPause '(this.m.IsGamePaused != paused))'}
$s=One $s 'this.coopLivePreviewWorld(this.getroottable()) ? 1.0 :' 'this.coopLivePreviewWorld(this.getroottable()) ? this.coopSelectedWorldRate(this.getroottable()).tofloat() :'
$s=One $s 'if (this.coopRequestSharedPause(false)) return;' 'if (this.coopRequestWorldRate(1) || this.coopRequestSharedPause(false)) return;'
$s=One $s 'if (this.coopUsesSharedClock(this.getroottable())) return;' 'if (this.coopRequestWorldRate(2) || this.coopUsesSharedClock(this.getroottable())) return;'
$a=@'
                local st=rt.CoopInstalledCalendar, rate=null;
                if(!camp || rt.coopNativeLocalPartyId()=="party_B")
                    rate=st.Channel.step(this.Time.getRealTimeF(),this.Time.getVirtualTimeF(),
                        camp?"LOCAL_MODAL":mode,1);
                if(rt.coopNativeLocalPartyId()=="party_B" && shared && !camp && !localModal && !this.isPaused())
                {
                    local applied=rate!=null && rate>0.0;
                    if(applied || st.Pacing)
                    {
                        this.World.setSpeedMult(applied?rate:1.0);
                        if(!st.Pacing || !applied || rate==1.0)
                            this.World.TopbarDayTimeModule.updateTimeButtons(1);
                        st.Pacing=applied && rate!=1.0;
                    }
                }
'@
$b=@'
                local st=rt.CoopInstalledCalendar, now=this.Time.getRealTimeF(), rate=null,
                    guest=rt.coopNativeLocalPartyId()=="party_B";
                if(!("LastButton" in st)) st.LastButton <- null;
                if(!camp || guest)
                    rate=st.Channel.step(now,this.Time.getVirtualTimeF(),camp?"LOCAL_MODAL":mode,
                        this.coopSelectedWorldRate(rt));
                if(guest && st.Channel.m.Seen>=2 && !st.Channel.m.Frozen)
                {
                    local p=st.Channel.m.Pacer.m;
                    if(p.Remote!=null && p.Remote.Rate>0 && now-p.LastAt<=2.0)
                        rt.CoopWorldSelectedRate <- p.Remote.Rate;
                }
                if(shared && !camp && !localModal && !this.isPaused())
                {
                    local n=this.coopSelectedWorldRate(rt), applied=guest && rate!=null && rate>0.0,
                        target=applied?rate:n.tofloat();
                    local soloCatchUp=!guest && "CoopHostDefenseAdapter" in rt &&
                        rt.CoopHostDefenseAdapter.m.WorldClock!=null && rt.CoopHostDefenseAdapter.m.WorldClock.m.Debt!=null;
                    if(!soloCatchUp && this.World.getSpeedMult()!=target) this.World.setSpeedMult(target);
                    if(st.LastButton!=n)
                    {
                        this.World.TopbarDayTimeModule.updateTimeButtons(n);
                        st.LastButton=n;
                        this.logInfo("BB_COOP_SHARED_RATE_BUTTON role="+rt.coopNativeLocalPartyId()+
                            " rate="+n+" effective="+target);
                    }
                }
                else st.LastButton=null;
'@
$s=One $s $a $b
if($DryRun){'BB_COOP_SHARED_SPEED_ROLE_OVERLAY_DRY=PASS';return}
[IO.File]::WriteAllText($w.FullName,$s,[Text.UTF8Encoding]::new($false))
'BB_COOP_SHARED_SPEED_ROLE_OVERLAY=PASS'
