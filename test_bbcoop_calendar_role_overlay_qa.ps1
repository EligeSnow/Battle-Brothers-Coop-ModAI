[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$NativeMenu,[switch]$InstalledClock,[switch]$DryRun)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Calendar pilot only runs in an isolated generated Battle Brothers QA copy.'
}
function Plain($f){
    for($i=$f;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
        if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected calendar pilot file'}
    }
}
$world=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\world_state.nut')
Plain $world
if($InstalledClock){
    if(!$NativeMenu){throw 'Always run the actual menu with the installed clock'}
    $v=Get-Item -LiteralPath (Join-Path $r.Parent.Parent.Parent.Parent.Parent.FullName 'local\coop-campaign-1.5.0.15\scoped-v9-calendar-preview.marker')
    Plain $v
    if([IO.File]::ReadAllText($v.FullName).Trim() -cne 'BB-COOP-CALENDAR-QA-1'){throw 'Exact installed Calendar candidate expected'}
}
$s=[IO.File]::ReadAllText($world.FullName).Replace([string][char]13,'')
$a='		this.coopUpdateMapClockAndCompany(rootCold);'
$b=@'
		this.coopUpdateMapClockAndCompany(rootCold);
        if(this.coopLivePreviewWorld(rootCold) && this.isVisible() && !this.isInLoadingScreen() &&
           ("CoopLiveApplicationMux" in rootCold) && rootCold.coopNativePeerLink()=="LIVE" &&
           rootCold.coopNativeWorldPhase()=="WORLD")
        {
            if(!("CoopCalendarProbe" in rootCold) && rootCold.coopNativeWorldPauseState()=="RUNNING" &&
                !this.m.MenuStack.hasBacksteps() && !this.isPaused())
            {
                local cal=this.new("scripts/coop_world_calendar_channel");
                if(!cal.configure(rootCold,rootCold.CoopLiveApplicationMux,1))
                    throw "BB_COOP_CALENDAR_WIRE_TEST_CONFIG";
                rootCold.CoopCalendarProbe <- {Cal=cal,Till=null,DelayAt=null,Started=false,Done=false,
                    SawFast=false,LastHostStamp=this.Time.getRealTimeF(),LastRange=null};
            }
            if("CoopCalendarProbe" in rootCold)
            {
                local w=rootCold.CoopCalendarProbe, a=w.Cal, now=this.Time.getRealTimeF(),
                    virtual=this.Time.getVirtualTimeF(), guest=rootCold.coopNativeLocalPartyId()=="party_B";
                local modal=this.m.MenuStack.hasBacksteps() || this.m.IsGameAutoPaused;
                if(guest && !w.Started && !modal && a.m.Seen>=2 &&
                    rootCold.coopNativeWorldPauseState()=="RUNNING")
                {
                    this.setAutoPause(true);
                    w.Started=true; w.Till=now+9.0; w.DelayAt=virtual; modal=true;
                    this.logInfo("BB_COOP_CALENDAR_QA_LOCAL_GUEST_PAUSE started="+virtual);
                }
                if(guest && w.Till!=null && now>=w.Till)
                {
                    this.setAutoPause(false); w.Till=null; modal=this.m.MenuStack.hasBacksteps();
                    this.logInfo("BB_COOP_CALENDAR_QA_LOCAL_GUEST_RESUME world="+virtual+" stoppedAt="+w.DelayAt);
                }
                local speed=a.step(now,virtual,modal?"LOCAL_MODAL":"WORLD",1);
                if(!guest && now-w.LastHostStamp>=5.0)
                {
                    w.LastHostStamp=now;
                    local day=this.World.getTime();
                    this.logInfo("BB_COOP_CALENDAR_QA_HOST_STOCK role=party_A seq="+a.m.Seq+
                        " world="+virtual+" day="+day.Days+" hour="+day.Hours);
                }
                if(guest && w.Started && w.Till==null && !modal && speed!=null && speed>0.0 &&
                    rootCold.coopNativeWorldPauseState()=="RUNNING")
                {
                    this.World.setSpeedMult(speed);
                    if(speed>1.0 && !w.SawFast)
                    {
                        w.SawFast=true;
                        this.logInfo("BB_COOP_CALENDAR_QA_STOCK_RATE role=party_B speed="+speed);
                    }
                    local pacer=a.m.Pacer.m;
                    if(w.SawFast && !w.Done && pacer.Remote!=null && speed==1.0)
                    {
                        local delta=pacer.Remote.Tick+now-pacer.LastAt-virtual;
                        if(delta>=-0.75 && delta<=0.35)
                        {
                            w.Done=true;
                            local day=this.World.getTime();
                            this.logInfo("BB_COOP_CALENDAR_QA_STOCK_CAUGHT_UP role=party_B delta="+delta+
                                " day="+day.Days+" hour="+day.Hours);
                        }
                    }
                }
            }
        }
'@
$b=$b.Replace([string][char]13,'')
if($NativeMenu){
    $open='                    this.setAutoPause(true);'
    $close='                    this.setAutoPause(false); w.Till=null; modal=this.m.MenuStack.hasBacksteps();'
    if([regex]::Matches($b,[regex]::Escape($open)).Count -ne 1 -or
       [regex]::Matches($b,[regex]::Escape($close)).Count -ne 1){throw 'Exact stock menu QA seam missing'}
    $b=$b.Replace($open,@'
                    this.toggleMenuScreen();
                    if(!this.m.MenuStack.hasBacksteps() || !this.m.IsGameAutoPaused)
                    {
                        if(!("MenuOpenWarned" in w)) this.logWarning("BB_COOP_CALENDAR_QA_STOCK_MENU_NOT_OPEN");
                        w.MenuOpenWarned<-true;
                        return;
                    }
                    this.logInfo("BB_COOP_CALENDAR_QA_STOCK_MENU_OPEN role=party_B");
'@.Replace([string][char]13,''))
    $b=$b.Replace('if(guest && w.Till!=null && now>=w.Till)','if(guest && w.Till!=null && now>=w.Till && !this.m.WorldMenuScreen.isAnimating())')
    $b=$b.Replace($close,@'

                    this.main_menu_module_onResumePressed();
                    w.Till=null; modal=this.m.MenuStack.hasBacksteps() || this.m.IsGameAutoPaused;
                    if(!modal) this.logInfo("BB_COOP_CALENDAR_QA_STOCK_MENU_CLOSED role=party_B");
'@.Replace([string][char]13,''))
}
if($InstalledClock){
    $old=@'
                local cal=this.new("scripts/coop_world_calendar_channel");
                if(!cal.configure(rootCold,rootCold.CoopLiveApplicationMux,1))
                    throw "BB_COOP_CALENDAR_WIRE_TEST_CONFIG";
'@
    $new=@'
                local cal=rootCold.CoopInstalledCalendar.Channel;
'@
    $old=$old.Replace([string][char]13,'');$new=$new.Replace([string][char]13,'')
    if([regex]::Matches($b,[regex]::Escape($old)).Count -ne 1){throw 'Missing independent clock constructor seam'}
    $b=$b.Replace($old,$new).
        Replace('if(!("CoopCalendarProbe" in rootCold) &&','if(("CoopInstalledCalendar" in rootCold) && !("CoopCalendarProbe" in rootCold) &&').
        Replace('local speed=a.step(now,virtual,modal?"LOCAL_MODAL":"WORLD",1);','local speed=guest && !modal ? this.World.getSpeedMult() : null;').
        Replace('                    this.World.setSpeedMult(speed);','')
}
if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw 'Calendar overlay exact world seam missing'}
$s=$s.Replace($a,$b)
$copy=@{}
foreach($name in @('coop_world_calendar_channel.nut','coop_world_calendar_sample.nut',
                   'coop_world_calendar_reconciler.nut','coop_live_application_mux.nut')){
    if($InstalledClock){continue}
    $source=Get-Item -LiteralPath (Join-Path $PSScriptRoot ('src\scripts\'+$name))
    Plain $source
    $dst=Join-Path $r.FullName ('scripts\'+$name)
    if(Test-Path -LiteralPath $dst){Plain (Get-Item -LiteralPath $dst)}
    $copy[$dst]=[IO.File]::ReadAllBytes($source.FullName)
}
if($DryRun){'BB_COOP_WORLD_CALENDAR_OVERLAY_DRY=PASS no_write';return}
foreach($p in $copy.Keys){[IO.File]::WriteAllBytes($p,$copy[$p])}
[IO.File]::WriteAllText($world.FullName,$s)
'BB_COOP_WORLD_CALENDAR_OVERLAY_STAGE=PASS mute_only'
