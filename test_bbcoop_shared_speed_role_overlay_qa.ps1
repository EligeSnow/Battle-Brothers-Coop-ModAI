[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$DryRun,[switch]$InstalledClock)
$ErrorActionPreference='Stop'
if(!$InstalledClock){
    & (Join-Path $PSScriptRoot 'stage_bbcoop_shared_speed_role_qa.ps1') -Mod $Mod -DryRun
    if($DryRun){return}
    & (Join-Path $PSScriptRoot 'stage_bbcoop_shared_speed_role_qa.ps1') -Mod $Mod
}
$root=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
$fixture=$root.Parent.Parent.Parent.Parent.Parent
$w=Get-Item -LiteralPath (Join-Path $Mod 'scripts\states\world_state.nut')
for($n=$w;$n;$n=if($n -is [IO.FileInfo]){$n.Directory}else{$n.Parent}){if($n.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected speed witness'}}
if($root.Name -cne 'mod' -or $root.Parent.Name -cnotmatch '^\d{8}-\d{6}-[AB]-[a-f0-9]{8}$' -or
   $root.Parent.Parent.Name -cne 'role-qa' -or $fixture.Parent.FullName -cne 'C:\Games' -or
   $fixture.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){throw 'Speed witness requires a disposable role'}
if($InstalledClock){
    $marker=Get-Item -LiteralPath (Join-Path $fixture.FullName 'local\coop-campaign-1.5.0.15\scoped-v9-shared-speed.marker')
    if(($marker.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
        [IO.File]::ReadAllText($marker.FullName).Trim() -cne 'BB-COOP-SHARED-SPEED-QA-1'){
        throw 'Expected the QA marker from the exact Setup'
    }
}
$s=[IO.File]::ReadAllText($w.FullName).Replace([string][char]13,'')
if($InstalledClock -and !$s.Contains('BB_COOP_SHARED_RATE_BUTTON')){throw 'The exact Setup did not stage shared speed'}
if($InstalledClock -and $DryRun){'BB_COOP_PACKED_SPEED_INPUT_ONLY_DRY=PASS';return}
$a='                else st.LastButton=null;'
$b=@'
                else st.LastButton=null;
                if(!("CoopSharedSpeedQA" in rt) && shared && !camp && !localModal && !this.isPaused())
                    rt.CoopSharedSpeedQA <- {At=now,Stage=0,Tried=false,SawPause=false,Held=null,Passed=false};
                if("CoopSharedSpeedQA" in rt)
                {
                    local q=rt.CoopSharedSpeedQA, sel=this.coopSelectedWorldRate(rt);
                    if(guest)
                    {
                        if(!q.Tried && shared && sel==1 && st.Channel.m.Seen>=2)
                        {
                            this.setFastTime();
                            this.setPausedTime();
                            q.Tried=true;
                            this.logInfo("BB_COOP_SPEED_QA_GUEST_BLOCKED unchanged="+
                                (rt.coopNativeWorldPauseState()=="RUNNING" && this.coopSelectedWorldRate(rt)==1));
                        }
                    }
                    else if(!camp && !localModal)
                    {
                        local span=now-q.At;
                        if(q.Stage==0 && span>=7.0 && shared && st.LastButton==1)
                        {
                            this.setFastTime();
                            q.Stage=1;
                        }
                        else if(q.Stage==1 && span>=18.0 && shared && st.LastButton==2 &&
                                this.World.getSpeedMult()==2.0)
                        {
                            this.topbar_daytime_module_onPauseButtonClicked();
                            q.Stage=2;
                        }
                        else if(q.Stage==2 && span>=24.0 && !shared && q.SawPause)
                        {
                            this.topbar_daytime_module_onPauseButtonClicked();
                            q.Stage=3;
                        }
                        else if(q.Stage==3 && span>=36.0 && shared && st.LastButton==2 &&
                                this.World.getSpeedMult()==2.0)
                        {
                            this.setNormalTime();
                            q.Stage=4;
                        }
                    }
                    if(!shared && this.isPaused() && this.World.getSpeedMult()==0.0)
                    {
                        local t=this.Time.getVirtualTimeF();
                        if(q.Held==null) q.Held={At=now,Tick=t};
                        if(!q.SawPause && now-q.Held.At>=2.0)
                        {
                            q.SawPause=true;
                            this.logInfo("BB_COOP_SPEED_QA_PAUSE_HELD role="+rt.coopNativeLocalPartyId()+
                                " stable="+(t-q.Held.Tick<0.08 && t-q.Held.Tick>-0.08)+" selected="+sel);
                        }
                        if(guest && q.SawPause && !q.Passed)
                        {
                            this.topbar_daytime_module_onPauseButtonClicked();
                            q.Passed=true;
                            this.logInfo("BB_COOP_SPEED_QA_GUEST_RESUME_BLOCKED unchanged="+
                                (rt.coopNativeWorldPauseState()=="PAUSED"));
                        }
                    }
                }
'@
$b=$b.Replace([string][char]13,'')
if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw 'QA speed button test requires exact scope'}
[IO.File]::WriteAllText($w.FullName,$s.Replace($a,$b),[Text.UTF8Encoding]::new($false))
'BB_COOP_SHARED_SPEED_NATIVE_QA=PASS'
