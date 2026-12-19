[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$DryRun,[switch]$RunActions,[ValidateSet(1,2)][int]$RollVariant=1,[switch]$Showcase,[switch]$SameTurnDagger,[switch]$MultiActions,[switch]$KeepNetworkInput)
$ErrorActionPreference='Stop'
if($KeepNetworkInput -and $RunActions){throw 'Use either the local batch or the scoped input driver'}
if($MultiActions -and (!$RunActions -or $SameTurnDagger)){throw 'MultiActions requires its own live batch'}
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^\d{8}-\d{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Name -cne 'role-qa' -or $r.Parent.Parent.Parent.Name -cne 'coop-campaign-1.5.0.15-build' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only an isolated co-op role can stage the stock batch'
}
function Node($p){
    $v=Get-Item -LiteralPath $p
    for($i=$v;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
        if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected batch fixture path'}
    }
    $v
}
function One($s,$a,$b){
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw "Missing exact batch fixture seam: $a"}
    $s.Replace($a,$b)
}
function ReadText($v){[IO.File]::ReadAllText($v.FullName).Replace([string][char]13,'')}
$world=Node (Join-Path $r.FullName 'scripts\states\world_state.nut')
$tactical=Node (Join-Path $r.FullName 'scripts\states\tactical_state.nut')
$w=ReadText $world;$t=ReadText $tactical
$w=One $w 'local captureProbe = rm.captureLocal(roster);' @'
if(!("CoopBatchWorldReady" in _root))
                {
                    if((_s.Role!="party_A" && _s.Role!="party_B") || roster.getSize()!=(_s.Role=="party_A"?3:4))
                        throw "BB_COOP_BATCH_WORLD_SOURCE_REFUSED";
                    local n=roster.getSize();
                    while(n<8)
                    {
                        local a=roster.create("scripts/entity/tactical/player");
                        if(a==null) throw "BB_COOP_BATCH_WORLD_RECRUIT_REFUSED";
                        a.m.HireTime=this.Time.getVirtualTimeF();
                        a.setStartValuesEx(["companion_1h_background"]);
                        a.setName("QA Batch "+_s.Role+" "+(n+1));
                        ++n;
                    }
                    if(roster.getSize()!=8) throw "BB_COOP_BATCH_WORLD_COUNT_REFUSED";
                    local catalog=this.new("scripts/coop_qa_battle_batch_stock").Rows;
                    foreach(i,bro in roster.getAll())
                    {
                        bro.setPlaceInFormation(i);
                        local entry=catalog[(_s.Role=="party_A"?0:8)+i], inv=bro.getItems();
                        local main=inv.getItemAtSlot(this.Const.ItemSlot.Mainhand),
                            off=inv.getItemAtSlot(this.Const.ItemSlot.Offhand);
                        if((off!=null && !inv.unequip(off)) || (main!=null && !inv.unequip(main)) ||
                            !inv.equip(this.new("scripts/items/"+entry.Weapon)))
                            throw "BB_COOP_BATCH_WORLD_WEAPON_REFUSED";
                    }
                    _root.CoopBatchWorldReady <- true;
                    this.logInfo("BB_COOP_BATCH_WORLD_ROSTER role="+_s.Role+" count=8");
                }
                local captureProbe = rm.captureLocal(roster);
'@
$w=One $w 'localParsed.brothers.len() != (_s.Role == "party_A" ? 3 : 4)' 'localParsed.brothers.len() != 8'
$w=One $w 'report.brothers.len() != (_s.Role == "party_A" ? 4 : 3)' 'report.brothers.len() != 8'
$w=One $w 'own.brothers.len() != (_s.Role == "party_A" ? 3 : 4)' 'own.brothers.len() != 8'
$w=One $w 'other.brothers.len() != (_s.Role == "party_B" ? 3 : 4)' 'other.brothers.len() != 8'
$w=One $w 'local scene=this.new("scripts/scenarios/tactical/coop_campaign_battle_qa");' 'local scene=this.new("scripts/scenarios/tactical/coop_qa_battle_batch_scene");'
$w=One $w 'scene.configure({ Role=_s.Role, A=a, B=b, MapTerrain=src.Terrain,' 'scene.configure({ BatchScript="stock-16",Role=_s.Role, A=a, B=b, MapTerrain=src.Terrain,'
$w=One $w 'local scenario = this.new("scripts/scenarios/tactical/coop_campaign_battle_qa");' @'
_root.CoopQACampaignEncounter.BatchScript <- "stock-16";
            local scenario = this.new("scripts/scenarios/tactical/coop_qa_battle_batch_scene");
'@
$t=One $t 'if ((!raid && (types.len() != 2 || tiles.len() != 3)) || (raid && (tiles.len() < 1 || tiles.len() > 24))) throw "MIXED_ENEMY_QA_MISSING_VARIETY";' @'
if (!("Steps" in this.m.Scenario.m) || this.m.Scenario.m.Steps.len()!=32 || raid ||
                    tiles.len()!=16 || state.CountA!=8 || state.CountB!=8)
                    throw "MIXED_ENEMY_QA_BATCH_COUNT_REFUSED";
'@
$t=One $t '";A=3;B=4;authority=B;turn=A");' '";A=8;B=8;authority=B;turn=A");'
$t=One $t 'this.logInfo("COOP_PREVIEW_INPUT_READY role="+state.Role);' @'
this.logInfo("COOP_PREVIEW_INPUT_READY role="+state.Role);
                this.logInfo("BB_COOP_BATCH_SPAWN_READY role="+state.Role+" friendly=16 enemy=16");
'@
if($MultiActions){
 $w=One $w 'BatchScript="stock-16",Role=_s.Role' 'BatchScript="stock-16",MultiActions=true,Role=_s.Role'
 $w=One $w '_root.CoopQACampaignEncounter.BatchScript <- "stock-16";' '_root.CoopQACampaignEncounter.BatchScript <- "stock-16";
            _root.CoopQACampaignEncounter.MultiActions <- true;'
}
$ready='if (state.Noted && !("Driver" in state))'
if([regex]::Matches($t,[regex]::Escape($ready)).Count -ne 1){throw 'Unreviewed tactical setup'}
$auth='if (state.Noted && "Driver" in state && !("PreviewError" in state))'
if([regex]::Matches($t,[regex]::Escape($auth)).Count -ne 1){throw 'Unreviewed tactical tick setup'}
# This first live checkpoint only validates spawning; no player, AI or campaign action is dispatched.
if($RunActions){
    $stateStart='if (!state.Noted && actor != null)'
    $stateEnd='root.coopNativeWorldSnapshot();'
    $start=$t.IndexOf($stateStart,[StringComparison]::Ordinal)
    if($start -lt 0){throw 'Missing batch readiness start'}
    $end=$t.IndexOf($stateEnd,$start,[StringComparison]::Ordinal)
    if($end -lt 0){throw 'Missing batch readiness exit'}
    $init=$t.Substring($start,$end-$start)
    $prev='local rows=this.m.Scenario.getQARows(), enemy=this.m.Scenario.getQAEnemy();'
    $init=One $init $prev @'
local rows=this.m.Scenario.getQARows(), enemy=this.m.Scenario.getQAEnemy();
                this.logInfo("BB_COOP_BATCH_ENTRY role="+state.Role+" view="+(view!=null)+
                    " rows="+rows.len()+" enemy="+(enemy!=null)+
                    " worldVisible="+this.World.State.isVisible()+" actor="+actor.getID());
'@
    $init=$init.Replace($stateStart,'if (!state.Noted && actor != null && !("BatchReadinessError" in state))')
    $guard=@'
try
            {
                __BATCH_INIT__
            }
            catch(e)
            {
                state.BatchReadinessError <- true;
                this.logWarning("COOP_PREVIEW_BATTLE_STOPPED BB_COOP_BATCH_ENTRY "+e);
            }
            if ("BatchReadinessError" in state) return;
            __BATCH_WORLD__
'@
    $t=$t.Substring(0,$start)+$guard.Replace('__BATCH_INIT__',$init).Replace('__BATCH_WORLD__',$stateEnd)+$t.Substring($end+$stateEnd.Length)
    $native=@'
            if (state.Noted && "Driver" in state && !("PreviewError" in state))
            {
                try
                {
                    if(__BATCH_MULTI__ && !("BatchPairedReady" in state))
                    {
                        local now=this.Time.getRealTimeF(), codec=this.new("scripts/coop_encounter_snapshot");
                        local view=codec.decode(root.coopNativeEncounterSnapshot());
                        if(view==null || view.A.Id!=state.Encounter || view.B.Id!=state.Encounter)
                            throw "BB_COOP_BATCH_PAIRED_SCOPE";
                        local seed=root.coopNativeSessionSeed();
                        local tag="NPSB1;rev=0;BATCH_BEGIN1;seed="+seed+";battle="+state.Encounter+";";
                        if(!("BatchBarrier" in state))
                            state.BatchBarrier<-{At=now,Revision=null,Proof=null,Ack=false,Go=null};
                        local p=state.BatchBarrier;
                        if(now-p.At>28.0) throw "BB_COOP_BATCH_PARTNER_NOT_READY";
                        if(state.Role=="party_A")
                        {
                            if(p.Proof==null) p.Proof=tag+"snapshot="+view.Revision;
                            if(p.Revision==null)
                            {
                                local rev=root.coopNativePublishNpcEntityStream(p.Proof);
                                if(rev.find("QUEUED:")==0) p.Revision=rev.slice(7);
                                return;
                            }
                            if(root.coopNativeNpcEntityStreamAckedRevision()!=p.Revision && p.Go==null) return;
                            if(!p.Ack)
                            {
                                local ack=root.coopNativeTakeGuestTactical(), since=p.Proof.slice((tag+"snapshot=").len());
                                if(ack=="UNAVAILABLE") return;
                                local proof="TA1;seed="+seed+";battle="+state.Encounter+
                                    ";epoch=1;company=party_B;slot=1;nonce=16382;kind=encounter-ready;snapshot="+since;
                                if(ack!=proof) throw "BB_COOP_BATCH_PAIRED_RECEIPT";
                                p.Ack=true;
                            }
                            if(p.Go==null)
                            {
                                local rev=root.coopNativePublishNpcEntityStream(tag+"go=1");
                                if(rev.find("QUEUED:")==0) p.Go=rev.slice(7);
                                return;
                            }
                            if(root.coopNativeNpcEntityStreamAckedRevision()!=p.Go) return;
                        }
                        else
                        {
                            if(p.Proof==null)
                            {
                                local wire=root.coopNativeNextNpcEntityStream(), prefix=tag+"snapshot=";
                                if(wire=="UNAVAILABLE") return;
                                if(wire.find(prefix)!=0) throw "BB_COOP_BATCH_PAIRED_OFFER";
                                local since=wire.slice(prefix.len());
                                if(!codec.boundedDecimal(since,"18446744073709551615") || since=="0")
                                    throw "BB_COOP_BATCH_PAIRED_REV";
                                p.Proof=since;
                            }
                            if(!p.Ack)
                            {
                                local proof="TA1;seed="+seed+";battle="+state.Encounter+
                                    ";epoch=1;company=party_B;slot=1;nonce=16382;kind=encounter-ready;snapshot="+p.Proof;
                                if(root.coopNativePublishGuestTactical(proof)!="QUEUED") return;
                                p.Ack=true;
                            }
                            local go=root.coopNativeNextNpcEntityStream();
                            if(go=="UNAVAILABLE") return;
                            if(go!=tag+"go=1") throw "BB_COOP_BATCH_PAIRED_GO";
                        }
                        state.BatchPairedReady<-true;
                        this.logInfo("BB_COOP_BATCH_PAIRED_READY role="+state.Role+" battle="+state.Encounter);
                    }
                    if (!("BatchNative" in state))
                    {
                        this.m.IsAIPaused=true;
                        state.BatchNative <- this.new("scripts/coop_qa_battle_batch_driver");
                        if (!state.BatchNative.configure(this.m.Scenario.getQARows(),this.m.Scenario.m.EnemyWitness,__BATCH_VARIANT__,__BATCH_SHOWCASE__,__BATCH_CHAIN__,__BATCH_MULTI__))
                            throw "BB_COOP_BATCH_QA_PLAN_REFUSED";
                        this.logInfo("BB_COOP_BATCH_NATIVE_BEGIN role="+state.Role);
                    }
                    state.BatchNative.tick(this.Tactical.TurnSequenceBar,root.CoopTacticalOwnership,
                        this.Time,this.Const,function(seed){this.Math.seedRandomString(seed);}.bindenv(this),
                        function(msg){this.logInfo(msg);}.bindenv(this));
                }
                catch(e)
                {
                    state.PreviewError <- true;
                    this.logWarning("COOP_PREVIEW_BATTLE_STOPPED "+e);
                }
            }
'@
    $native=$native.Replace('__BATCH_VARIANT__',[string]$RollVariant).Replace('__BATCH_SHOWCASE__',$(if($Showcase){'true'}else{'false'})).Replace('__BATCH_CHAIN__',$(if($SameTurnDagger){'true'}else{'false'}))
    $native=$native.Replace('__BATCH_MULTI__',$(if($MultiActions){'true'}else{'false'}))
    $t=One $t $auth ($native+[Environment]::NewLine+'            if (false && state.Noted && "Driver" in state && !("PreviewError" in state))')
}elseif(!$KeepNetworkInput){
    $t=One $t $auth 'if (false && state.Noted && "Driver" in state && !("PreviewError" in state))'
}
$files=@{}
foreach($rel in 'coop_qa_battle_batch.nut','coop_qa_battle_batch_stock.nut','coop_qa_battle_batch_driver.nut','scenarios\tactical\coop_qa_battle_batch_scene.nut'){
    $src=Node (Join-Path $PSScriptRoot ('src\scripts\'+$rel))
    $dest=Join-Path $r.FullName ('scripts\'+$rel)
    if(Test-Path -LiteralPath $dest){throw 'Batch scenario already present in target role'}
    $files[$dest]=[IO.File]::ReadAllBytes($src.FullName)
}
if($DryRun){'BB_COOP_BATCH_ROLE_STAGE_DRY=PASS no_write';return}
foreach($entry in $files.GetEnumerator()){[IO.File]::WriteAllBytes($entry.Key,$entry.Value)}
[IO.File]::WriteAllText($world.FullName,$w,[Text.UTF8Encoding]::new($false))
[IO.File]::WriteAllText($tactical.FullName,$t,[Text.UTF8Encoding]::new($false))
if($RunActions){'BB_COOP_BATCH_ROLE_STAGE=PASS actions'}else{'BB_COOP_BATCH_ROLE_STAGE=PASS smoke_only'}
