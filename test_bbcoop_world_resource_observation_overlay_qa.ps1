[CmdletBinding(SupportsShouldProcess=$true)]
param([Parameter(Mandatory)][string]$Mod,[switch]$DryRun,[switch]$QuietAutoResume,[switch]$Mute,[switch]$EconomyNoEvents,[switch]$NaturalNPCProbe,[switch]$NaturalNPCNear,[switch]$MercenaryMotion)
$ErrorActionPreference='Stop'
$root=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if(!$root.PSIsContainer -or $root.Name -cne 'mod' -or
   $root.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or
   $root.Parent.Parent.Name -cne 'role-qa'){
    throw 'Resource witness may stage only into a disposable role-qa mod.'
}
$f=Get-Item -LiteralPath (Join-Path $root.FullName 'scripts/states/world_state.nut')
for($i=$f;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
    if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected resource stage path.'}
}
$s=[IO.File]::ReadAllText($f.FullName).Replace([string][char]13,'')
if($s.IndexOf('function coopLivePreviewWorld(') -lt 0 -or $s.IndexOf('CoopResourceObservationQA') -ge 0){
    throw 'Expected an uninstrumented v9 co-op world.'
}
function Replace-One([string]$Old,[string]$New){
    if([regex]::Matches($script:s,[regex]::Escape($Old)).Count -ne 1){throw "Resource witness seam missing: $Old"}
    $script:s=$script:s.Replace($Old,$New)
}
$tab2=([string][char]9)*2
$tab3=([string][char]9)*3
$newline=[string][char]10
$a=$tab2+'this.coopUpdateMapClockAndCompany(rootCold);'
$b=@($a,($tab2+'if (!("CoopResourceObservationQA" in rootCold))'),
    ($tab3+'rootCold.CoopResourceObservationQA <- this.new("scripts/coop_world_resource_observation_qa");'),
    ($tab2+'rootCold.CoopResourceObservationQA.frame(this,rootCold,this.World,this.Time);')) -join $newline
if($QuietAutoResume){
    if($root.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
        throw 'Quiet resource controls may run only in a dedicated fixture.'
    }
    $resume=@'
        if (this.coopLivePreviewWorld(rootCold) && this.isVisible() && !this.isInLoadingScreen() &&
            rootCold.coopNativeLocalPartyId()=="party_A" && rootCold.coopNativePeerLink()=="LIVE")
        {
            if (!("CoopResourceQuietStart" in rootCold)) rootCold.CoopResourceQuietStart <- this.Time.getRealTimeF();
            if (!("CoopResourceQuietResumed" in rootCold) &&
                this.Time.getRealTimeF()-rootCold.CoopResourceQuietStart >= 8.0)
            {
                if (rootCold.coopNativeWorldPauseState()!="RUNNING")
                    this.coopRequestSharedPause(false);
                if (rootCold.coopNativeWorldPauseState()=="RUNNING")
                {
                    rootCold.CoopResourceQuietResumed <- true;
                    this.logInfo("BB_COOP_RESOURCE_QUIET_RESUMED role=party_A");
                }
            }
        }
'@
    $b+=$newline+$resume
}
if($NaturalNPCNear -and !$NaturalNPCProbe){throw 'Nearby stock marker QA requires the natural NPC witness'}
if($NaturalNPCProbe){
    if(!$Mute -or !$QuietAutoResume -or
       $root.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
        throw 'Natural NPC observation belongs only in a muted disposable role.'
    }
    $b+=$newline+'        if (this.coopLivePreviewWorld(rootCold) && this.isVisible() && !this.isInLoadingScreen() &&
            !("CoopQAColdRestart" in rootCold && rootCold.CoopQAColdRestart) &&
            rootCold.coopNativePeerLink()=="LIVE")
        {
            if (!("CoopNaturalNPC" in rootCold))
                rootCold.CoopNaturalNPC <- {Next=0.0,Prev={},MaxMerc=0,MaxPatrol=0,Start=this.Time.getRealTimeF()};
            local proof=rootCold.CoopNaturalNPC, now=this.Time.getRealTimeF();
            if (now>=proof.Next)
            {
                proof.Next=now+3.0;
                local observed={}, merc=0, patrol=0, moving=0, footprints=this.Const.World.FootprintsType;
                local em=this.World.EntityManager; if("get" in em) em=em.get();
                local role=rootCold.coopNativeLocalPartyId();
                if(role=="party_B")
                {
                    local mirror="CoopLiveWanderers" in this.m ? this.m.CoopLiveWanderers : null;
                    local packet=rootCold.coopNativeRemoteHostileMap();
                    local wire=mirror==null ? null : mirror.decode(packet,this.World);
                    local wireMerc=0, wirePatrol=0, eligible=0, ids={};
                    if(wire!=null) foreach(row in wire.Rows)
                    {
                        if(row.Family==4) ++wireMerc;
                        else if(row.Family>=5 && row.Family<=7) ++wirePatrol;
                        else continue;
                        if(row.Tile.IsDiscovered){++eligible;ids[row.Id]<-row.Tile;}
                    }
                    if(mirror!=null) foreach(id,marker in mirror.m.Markers)
                    {
                        if(marker==null || !marker.isAlive()) continue;
                        local tile=marker.getTile(), kind=marker.getObservationFamily();
                        if(tile==null || kind<4 || kind>7 || !(id in ids) || tile.ID!=ids[id].ID) continue;
                        if(marker.isAttackable() || marker.isPlayerControlled() || marker.getController()!=null)
                            throw "BB_COOP_NATURAL_NPC_MARKER_HAS_AUTHORITY";
                        local xy=tile.Coords.X+","+tile.Coords.Y;
                        if(id in proof.Prev && xy!=proof.Prev[id]) ++moving;
                        if(__MERC_MOTION__ && kind==4)
                        {
                            if(!("MercTiles" in proof)) proof.MercTiles<-{};
                            local previous=id in proof.MercTiles ? proof.MercTiles[id]:null;
                            if(previous!=null && previous.Local==marker.getID() && previous.XY!=xy && previous.Seq!=wire.Sequence)
                                this.logInfo("BB_COOP_MERC_PROJECTED_STEP id="+id+" local="+marker.getID()+" from="+
                                    previous.XY+" to="+xy+" oldSeq="+previous.Seq+" seq="+wire.Sequence);
                            if(previous==null) proof.MercTiles[id]<-{Local=marker.getID(),XY=xy,Seq=wire.Sequence};
                            else proof.MercTiles[id]={Local=marker.getID(),XY=xy,Seq=wire.Sequence};
                        }
                        observed[id]<-xy;
                        if(kind==4) ++merc; else ++patrol;
                    }
                    this.logInfo("BB_COOP_QA_NATURAL_NPC_WIRE role="+role+" merc="+wireMerc+
                        " patrol="+wirePatrol+" eligible="+eligible+" available="+(packet!="UNAVAILABLE")+
                        " received="+(wire==null ? "0" : wire.Sequence)+
                        " drawn="+(mirror==null ? "0" : mirror.m.AcceptedSequence));
                }
                else
                {
                local mirror="CoopLiveWanderers" in this.m ? this.m.CoopLiveWanderers : null;
                local published=mirror==null || mirror.m.LastBody==null ? null :
                    mirror.decode("HM1;seq="+mirror.m.Sequence+";seed="+mirror.m.Seed+";"+mirror.m.LastBody,this.World);
                local visibleMerc=0,visiblePatrol=0,seenMerc=0,seenPatrol=0,nearMerc=10000,nearPatrol=10000;
                local hostTile=this.getPlayer().getTile(), stageNear=__NPC_QA_NEAR__;
                if(stageNear && !("PlacedNear" in proof)) proof.PlacedNear<-{};
                local stageNativeForSight=function(unit, kind)
                {
                    if(!stageNear || kind in proof.PlacedNear) return;
                    local known=kind==4 ? this.World.getTile(123,-4) : this.World.getTile(122,-4);
                    if(known==null || !known.IsDiscovered || hostTile==null || hostTile.getDistanceTo(known)>5) return;
                    // Isolated visibility fixture only: use a real stock spawn.
                    // Do not change discovery, visibility, faction or fog.
                    unit.setPath(null);
                    unit.setDestination(null);
                    unit.setPos(this.createVec(known.Pos.X,known.Pos.Y));
                    proof.PlacedNear[kind]<-unit.getID();
                    this.logInfo("BB_COOP_QA_NATURAL_NPC_NEAR_SETUP family="+kind);
                }.bindenv(this);
                if(published!=null) foreach(row in published.Rows)
                {
                    if(row.Family==4) ++visibleMerc;
                    else if(row.Family>=5 && row.Family<=7) ++visiblePatrol;
                }
                this.logInfo("BB_COOP_QA_NATURAL_NPC_HOST_SENT merc="+visibleMerc+" patrol="+visiblePatrol+
                    " sequence="+(mirror==null ? 0 : mirror.m.Sequence));
                foreach(ref in em.getMercenaries())
                    if (ref!=null && !ref.isNull() && ref.isAlive())
                    {
                        local u=ref.get();
                        stageNativeForSight(u,4);
                        local tile=u.getTile();
                        if(tile==null) continue;
                        local id=u.getID(), xy=tile.Coords.X+","+tile.Coords.Y;
                        if(__MERC_MOTION__ && 4 in proof.PlacedNear && proof.PlacedNear[4]==id)
                        {
                            if(!("MercSightAt" in proof) && visibleMerc>0 && xy=="123,-4") proof.MercSightAt<-now;
                            if("MercSightAt" in proof && !("MercPathSent" in proof) && now-proof.MercSightAt>=8.0)
                            {
                                local goal=this.World.getTile(122,-4), nav=this.World.getNavigator();
                                local path=goal==null || !goal.IsDiscovered ? null : nav.findPath(tile,goal,nav.createSettings(),0);
                                if(path==null || path.isEmpty()) throw "BB_COOP_MERC_NO_STOCK_PATH";
                                u.setPath(path);
                                proof.MercPathSent<-xy;
                                this.logInfo("BB_COOP_MERC_STOCK_PATH id="+id+" from="+xy+" goal=122,-4");
                            }
                            if("MercPathSent" in proof && xy!=proof.MercPathSent && !("MercHostLogged" in proof))
                            {
                                proof.MercHostLogged<-true;
                                this.logInfo("BB_COOP_MERC_STOCK_STEP id="+id+" from="+proof.MercPathSent+" to="+xy);
                            }
                        }
                        if(id in proof.Prev && xy!=proof.Prev[id]) ++moving;
                        observed[id]<-xy;
                        ++merc;
                        if(hostTile!=null) nearMerc=this.Math.min(nearMerc,hostTile.getDistanceTo(tile));
                        if(u.isDiscovered() && !u.isHiddenToPlayer()) ++seenMerc;
                    }
                foreach(f in this.World.FactionManager.getFactions())
                    if(f!=null) foreach(u in f.getUnits())
                    {
                        if(u==null || ("isNull" in u && u.isNull()) || !u.isAlive() || !u.isParty() || u.isLocation() || u.isPlayerControlled()) continue;
                        local kind=u.getFootprintType();
                        if(kind!=footprints.CityState && kind!=footprints.Nobles && kind!=footprints.Militia) continue;
                        stageNativeForSight(u,5);
                        local tile=u.getTile();
                        if(tile==null || u.getID() in observed) continue;
                        local id=u.getID(), xy=tile.Coords.X+","+tile.Coords.Y;
                        if(id in proof.Prev && xy!=proof.Prev[id]) ++moving;
                        observed[id]<-xy;
                        ++patrol;
                        if(hostTile!=null) nearPatrol=this.Math.min(nearPatrol,hostTile.getDistanceTo(tile));
                        if(u.isDiscovered() && !u.isHiddenToPlayer()) ++seenPatrol;
                    }
                this.logInfo("BB_COOP_QA_NATURAL_NPC_SCOUT seenMerc="+seenMerc+" seenPatrol="+seenPatrol+
                    " nearMerc="+nearMerc+" nearPatrol="+nearPatrol);
                }
                proof.Prev=observed;
                this.logInfo("BB_COOP_QA_NATURAL_NPC role="+rootCold.coopNativeLocalPartyId()+" merc="+merc+
                    " patrol="+patrol+" moving="+moving+" mercTick="+em.m.LastMercUpdateTime+
                    " worldTime="+this.Time.getVirtualTimeF());
            }
        }'
    $b=$b.Replace('__NPC_QA_NEAR__',$(if($NaturalNPCNear){'true'}else{'false'}))
    if($MercenaryMotion -and !$NaturalNPCNear){throw 'Mercenary motion needs the isolated natural-near fixture.'}
    $b=$b.Replace('__MERC_MOTION__',$(if($MercenaryMotion){'true'}else{'false'}))
}
Replace-One $a $b
$a=$tab3+'this.m.Assets.update(this);'
$b=@(($tab3+'rootCold.CoopResourceObservationQA.before(this,rootCold,this.World,this.Time);'),$a,
    ($tab3+'rootCold.CoopResourceObservationQA.after(this,rootCold,this.World,this.Time);')) -join $newline
Replace-One $a $b
if($EconomyNoEvents){
    if(!$Mute -or !$QuietAutoResume -or
       $root.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
        throw 'A controlled economy window may run only in a muted disposable role.'
    }
    # Keep stock world, contracts, combat and Assets.update untouched.
    # Defer spontaneous local event/ambition popups only for this test
    # until after vanilla's day-two wages at hour 9.
    $pair=@(($tab3+'this.m.Events.update();'),($tab3+'this.m.Ambitions.update();')) -join $newline
    $gate=@(
        ($tab3+'local qaDate=this.World.getTime();'),
        ($tab3+'if (qaDate.Days>2 || (qaDate.Days==2 && qaDate.Hours>=10))'),
        ($tab3+'{'),
        ($tab3+[char]9+'this.m.Events.update();'),
        ($tab3+[char]9+'this.m.Ambitions.update();'),
        ($tab3+'}')
    ) -join $newline
    Replace-One $pair $gate
}
# Read-only diagnostic: identify which stock dialog auto-paused a test role.
$trace=@(
    @('function showEventScreen( _event, _isContract = false, _playSound = true )','event'),
    @('function showCombatDialog( _isPlayerInitiated = true, _isCombatantsVisible = true, _allowFormationPicking = true, _properties = null, _pos = null )','combat')
)
foreach($entry in $trace){
    $sig=[string][char]9+$entry[0]+$newline+[string][char]9+'{'
    $record=@(
        $sig,
        ($tab2+'if ("CoopResourceObservationQA" in this.getroottable())'),
        ($tab3+'this.logInfo("COOP_RESOURCE_QA_STOCK_DIALOG kind='+$entry[1]+' role="+this.getroottable().coopNativeLocalPartyId());')
    ) -join $newline
    Replace-One $sig $record
}
$auto=Join-Path $root.FullName 'scripts/config/coop_qa_autostart.nut'
if($Mute){
    if($root.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
        throw 'Mute may stage only into a fully isolated role profile.'
    }
    $autoRecord=Get-Item -LiteralPath $auto
    if($autoRecord.PSIsContainer -or ($autoRecord.Attributes -band [IO.FileAttributes]::ReparsePoint)){
        throw 'Redirected isolated startup script.'
    }
    $original=[IO.File]::ReadAllText($auto)
    if($original.Contains('BB_COOP_QA_SOUND_MUTED')){throw 'Mute is already staged.'}
    $pre=@'
// Pinned GOG 1.5.0.15: Master, Music, Effects, Ambience. This config
// is loaded before some stock config definitions and before the menu.
foreach(qaChannel in [-1,0,1,2])
{
    this.Settings.setSoundVolume(qaChannel,0.0);
    if(this.Settings.getSoundVolume(qaChannel)!=0.0) throw "BB_COOP_QA_SOUND_NOT_MUTED";
}
this.logInfo("BB_COOP_QA_SOUND_MUTED isolated profile");
'@
}
if($DryRun){
    if($Mute){'BB_COOP_RESOURCE_MUTED_START_DRY=PASS'}
    "BB_COOP_RESOURCE_STAGE_DRY=PASS nativeUpdates=$([regex]::Matches($s,'this[.]m[.]Assets[.]update[(]this[)];').Count)"
    return
}
$module='coop_world_resource_observation_qa.nut'
$to=Join-Path $root.FullName "scripts/$module"
if(Test-Path -LiteralPath $to){throw 'Resource witness already staged.'}
if($PSCmdlet.ShouldProcess($root.FullName,'Add disposable read-only resource witness')){
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot "src/scripts/$module") -Destination $to
    if($Mute){[IO.File]::WriteAllText($auto,$pre+[Environment]::NewLine+$original,[Text.UTF8Encoding]::new($false))}
    [IO.File]::WriteAllText($f.FullName,$s)
}
