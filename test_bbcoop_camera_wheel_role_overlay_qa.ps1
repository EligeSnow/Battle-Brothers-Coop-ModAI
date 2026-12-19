[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$DryRun)
$ErrorActionPreference='Stop'
function Plain([string]$p){
   $f=Get-Item -LiteralPath (Resolve-Path -LiteralPath $p).ProviderPath
   for($n=$f;$n;$n=if($n -is [IO.FileInfo]){$n.Directory}else{$n.Parent}){
      if($n.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected camera proof'}
   }
   $f
}
function One($s,$a,$b){
   $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
   if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw "Unexpected exact camera proof seam: $a"}
   $s.Replace($a,$b)
}
$r=Plain $Mod
$fixture=$r.Parent.Parent.Parent.Parent.Parent
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^\d{8}-\d{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Name -cne 'role-qa' -or $fixture.Parent.FullName -cne 'C:\Games' -or
   $fixture.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){throw 'Camera proof only runs in isolated roles'}
$w=Plain (Join-Path $r.FullName 'scripts\states\world_state.nut')
$t=Plain (Join-Path $r.FullName 'scripts\states\tactical_state.nut')
$wx=[IO.File]::ReadAllText($w.FullName).Replace([string][char]13,'')
$tx=[IO.File]::ReadAllText($t.FullName).Replace([string][char]13,'')
$a='\t\tthis.coopUpdateMapClockAndCompany(rootCold);'.Replace('\t',[string][char]9)
$b=@'
		this.coopUpdateMapClockAndCompany(rootCold);
        if(this.coopLivePreviewWorld(rootCold) && this.isVisible() && !this.isInLoadingScreen() &&
            !this.m.MenuStack.hasBacksteps() && rootCold.coopNativePeerLink()=="LIVE" &&
            !("CoopQANativeWorldZoom" in rootCold))
        {
            local cam=this.World.getCamera(), old=cam.Zoom;
            local ev={Wheel=old>4.6?3:4,getID=function(){return 7;},getState=function(){return this.Wheel;}};
            local first=ev.Wheel;
            if(!this.onMouseInput(ev)) throw "BB_CAMERA_QA_WORLD_WHEEL_NOT_HANDLED";
            local next=cam.Zoom;
            ev.Wheel=first==4?3:4;
            if(!this.onMouseInput(ev)) throw "BB_CAMERA_QA_WORLD_REVERSE_NOT_HANDLED";
            local restored=cam.Zoom;
            if((first==4?next-old:old-next)<=0.05 || (first==4?next-restored:restored-next)<=0.05)
                throw "BB_CAMERA_QA_WORLD_WHEEL_NO_CHANGE";
            rootCold.CoopQANativeWorldZoom<-true;
            this.logInfo("BB_COOP_CAMERA_QA_WORLD role="+rootCold.coopNativeLocalPartyId()+
                " zoom="+old+":"+next+":"+restored);
        }
'@
$wx=One $wx $a $b
$a='                    local outcome=routed ? null : state.Driver.tick(root,this.Tactical,this.Time,this.Const,this.updateCurrentEntity.bindenv(this),'
# Retain the existing indentation exactly.
$a=$a.TrimStart()
$b=@'
if(!this.isInLoadingScreen() && !this.m.IsBattleEnded &&
                       (state.Role=="party_A" || !state.Driver.localInput(this.Tactical)))
                    {
                        local cam=this.Tactical.getCamera(), now=this.Time.getRealTimeF();
                        if(!("CoopQANativeZoom" in state))
                        {
                            local old=cam.Zoom, d=old>2.5?3:4;
                            local v=this.Settings.getVideoMode();
                            local event={Wheel=d,X=(v.Width/2).tointeger(),Y=(v.Height/2).tointeger(),
                                getID=function(){return 7;},getState=function(){return this.Wheel;},
                                getX=function(){return this.X;},getY=function(){return this.Y;}};
                            if(!this.onMouseInput(event)) throw "BB_CAMERA_QA_TACTICAL_WHEEL_NOT_HANDLED";
                            state.CoopQANativeZoom<-{At=now,Old=old,Next=null,Event=event,Done=false};
                        }
                        local q=state.CoopQANativeZoom;
                        if(!q.Done && now-q.At>=0.55)
                        {
                            local z=cam.Zoom;
                            if(q.Next==null)
                            {
                                if((q.Event.Wheel==4?z-q.Old:q.Old-z)<=0.04)
                                    throw "BB_CAMERA_QA_TACTICAL_WHEEL_NO_CHANGE";
                                q.Next=z;q.At=now;q.Event.Wheel=q.Event.Wheel==4?3:4;
                                if(!this.onMouseInput(q.Event)) throw "BB_CAMERA_QA_TACTICAL_REVERSE_NOT_HANDLED";
                            }
                            else
                            {
                                if((q.Event.Wheel==4?z-q.Next:q.Next-z)<=0.04)
                                    throw "BB_CAMERA_QA_TACTICAL_REVERSE_NO_CHANGE";
                                q.Done=true;
                                this.logInfo("BB_COOP_CAMERA_QA_TACTICAL role="+state.Role+
                                    " zoom="+q.Old+":"+q.Next+":"+z+
                                    " nonOwner="+(!state.Driver.localInput(this.Tactical)));
                            }
                        }
                    }
                    local outcome=routed ? null : state.Driver.tick(root,this.Tactical,this.Time,this.Const,this.updateCurrentEntity.bindenv(this),
'@
$tx=One $tx $a $b
if($DryRun){'BB_COOP_CAMERA_WHEEL_OVERLAY_DRY=PASS';return}
[IO.File]::WriteAllText($w.FullName,$wx,[Text.UTF8Encoding]::new($false))
[IO.File]::WriteAllText($t.FullName,$tx,[Text.UTF8Encoding]::new($false))
'BB_COOP_CAMERA_WHEEL_OVERLAY=PASS'
