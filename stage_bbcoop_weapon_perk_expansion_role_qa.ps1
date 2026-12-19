[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$DryRun,[switch]$CheckSyntax,[switch]$Adrenaline,[switch]$DirectWeapons,[switch]$Rotation,[switch]$ApproachSeed,[ValidatePattern('^[A-F0-9]{64}$')][string]$GuestBridgeSha256,[ValidatePattern('^(?:[a-z0-9_]+/)?[a-z0-9_]+$')][string]$ReferenceWeapon)
$ErrorActionPreference='Stop'
if(!$Adrenaline -and !$DirectWeapons -and !$Rotation){throw 'Choose the lanes being tested'}
$m=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
function Plain($p){for($n=$p;$n;$n=if($n -is [IO.FileInfo]){$n.Directory}else{$n.Parent}){
    if($n.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected combat expansion path'}
}}
Plain $m
if(!$m.PSIsContainer -or $m.Name -cne 'mod' -or
   $m.Parent.Name -cnotmatch '^\d{8}-\d{6}-[AB]-[a-f0-9]{8}$' -or $m.Parent.Parent.Name -cne 'role-qa' -or
   $m.Parent.Parent.Parent.Name -cne 'coop-campaign-1.5.0.15-build' -or
   $m.Parent.Parent.Parent.Parent.Name -cne 'local' -or
   $m.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$' -or
   $m.Parent.Parent.Parent.Parent.Parent.Parent.FullName -cne 'C:\Games'){throw 'Not a generated disposable combat role'}
$project=Join-Path $m.Parent.Parent.Parent.Parent.FullName 'coop-campaign-1.5.0.15'
$marker=Get-Item -LiteralPath (Join-Path $project 'scoped-v9-direct-gear-preview.marker')
Plain $marker
if($marker.PSIsContainer -or [IO.File]::ReadAllText($marker.FullName).Trim() -cne 'BB-COOP-DIRECT-GEAR-QA-1' -or
    (Test-Path -LiteralPath (Join-Path $project 'scoped-v9-player-preview.marker'))){throw 'Expansion is QA-only on the combined fixture'}
if($GuestBridgeSha256){
    $native=Get-Item -LiteralPath (Join-Path $m.Parent.Parent.Parent.FullName 'bb-coop-bridge.dll')
    Plain $native
    if($native.PSIsContainer -or (Get-FileHash -LiteralPath $native.FullName).Hash -cne $GuestBridgeSha256){
        throw 'Guest route requires the explicitly reviewed isolated native module'
    }
}
function Read-Module($rel){$f=Get-Item -LiteralPath (Join-Path $m.FullName $rel);Plain $f;[IO.File]::ReadAllText($f.FullName).Replace([string][char]13,'')}
function One($text,$old,$replacement){
    $old=$old.Replace([string][char]13,'');$replacement=$replacement.Replace([string][char]13,'')
    if([regex]::Matches($text,[regex]::Escape($old)).Count -ne 1){throw "Missing exact combat seam: $old"}
    $text.Replace($old,$replacement)
}
$stateRel='scripts\states\tactical_state.nut'
$meleeRel='scripts\coop_scoped_melee_order.nut'
$ctlRel='scripts\coop_scoped_player_controls.nut'
$state=Read-Module $stateRel
$melee=Read-Module $meleeRel
$ctl=Read-Module $ctlRel
$all=@{}
function Add-Review($name){
    $source=Get-Item -LiteralPath (Join-Path $PSScriptRoot ('src\scripts\'+$name))
    Plain $source
    if($source.PSIsContainer -or $source.Length -gt 12KB){throw 'Unexpected reviewed adapter source'}
    $path=Join-Path $m.FullName ('scripts\'+$name)
    if(Test-Path -LiteralPath $path){throw 'Optional adapter already staged'}
    [IO.File]::ReadAllText($source.FullName)
}
if($DirectWeapons){
    $profile='coop_scoped_single_weapon_profile.nut'
    $all['scripts\'+$profile]=Add-Review $profile
    $state=One $state 'AllowDirectGear=!raid}' 'AllowDirectGear=!raid,AllowExpandedDirect=!raid}'
    $ctl=One $ctl '            AllowDirectGear="AllowDirectGear" in ctx && ctx.AllowDirectGear && row.Company=="party_A",' @'
            AllowExpandedDirect="AllowExpandedDirect" in ctx && ctx.AllowExpandedDirect && row.Company=="party_A",
            AllowDirectGear="AllowDirectGear" in ctx && ctx.AllowDirectGear && row.Company=="party_A",
'@
    $melee=One $melee '        if (_q == null || _q.Gate == null || _q.Actor == null || _q.Active == null ||' @'
        local expansion=null;
        if(_q!=null && "AllowExpandedDirect" in _q && _q.AllowExpandedDirect && typeof _q.Skill=="string")
        {
            local profiles=this.new("scripts/coop_scoped_single_weapon_profile");
            if(_q.Skill in profiles.Profiles) expansion=profiles;
        }
        if (_q == null || _q.Gate == null || _q.Actor == null || _q.Active == null ||
'@
    $melee=One $melee '             (!("AllowDirectGear" in _q) || !_q.AllowDirectGear ||' '             expansion==null && (!("AllowDirectGear" in _q) || !_q.AllowDirectGear ||'
    $melee=One $melee '        local gear=null;' @'
        local gear=null;
        if(expansion!=null)
        {
            gear=expansion.capture(actor,target,tile,_q.Skill,_const.ItemSlot);
            if(gear==null || gear.Skill!=skill) return null;
            gear.IgnoresArmor<-false;
        }
'@
    $startBefore=@"
        if (this.m.Ctx == null || typeof _wire != "string" || _wire.len() > 360 ||
            this.m.Busy != null || _tactical.Entities.isCombatFinished()) return null;
"@
    $startAfter=@"
        if (this.m.Ctx == null || typeof _wire != "string" || _wire.len() > 360 ||
            this.m.Busy != null || _tactical.Entities.isCombatFinished())
        {
            if(typeof _wire=="string" && _wire.find("SA1;")==0)
                this.logWarning("BB_COOP_EXPANDED_DIRECT_REPLAY_STATE_FAIL chars="+_wire.len()+
                    " busy="+(this.m.Busy!=null)+" finished="+_tactical.Entities.isCombatFinished());
            return null;
        }
"@
    $ctl=One $ctl $startBefore $startAfter
    $ctxAnchor=@"
        if (q == null || (q.Owner in this.m.LastByOwner && this.m.LastByOwner[q.Owner] >= nonce) ||
            this.proposal(kind,q,_tactical,_const) != _wire) return null;
"@
    $ctxNext=@"
        if(q==null || (q.Owner in this.m.LastByOwner && this.m.LastByOwner[q.Owner]>=nonce))
        {
            if(kind=="melee") this.logWarning("BB_COOP_EXPANDED_DIRECT_REPLAY_SCOPE_FAIL kind="+kind+" nonce="+nonce);
            return null;
        }
        local planned=this.proposal(kind,q,_tactical,_const);
        if(planned!=_wire)
        {
            if(kind=="melee")
                this.logWarning("BB_COOP_EXPANDED_DIRECT_REPLAY_PLAN_FAIL kind="+kind+" received="+_wire+" local="+(planned==null?"none":planned));
            return null;
        }
"@
    $ctl=One $ctl $ctxAnchor $ctxNext
    $kitRel='scripts\coop_tactical_starter_kit.nut'
    $kit=Read-Module $kitRel
    $reviewed=@('pike','billhook','spetum','flail','polehammer','oriental/polemace','oriental/qatal_dagger','greatsword','military_cleaver','two_handed_flail','winged_mace')
    if($ReferenceWeapon -and $ReferenceWeapon -cnotin ($reviewed+@('dagger','warhammer'))){throw 'Unexpected stock weapon for this pilot'}
    $selected=if(!$ReferenceWeapon){$reviewed}elseif($ReferenceWeapon -cin $reviewed){@($ReferenceWeapon)}else{@()}
    $stock=Join-Path (Split-Path -Parent $PSScriptRoot) 'vanilla-1.5.0.15\scripts\items\weapons'
    $allowed='"weapons/warhammer",'
    foreach($suffix in $selected){
        $local=Get-Item -LiteralPath (Join-Path $stock ($suffix+'.nut'))
        Plain $local
        if($local.PSIsContainer){throw 'Missing stock class for this pilot'}
        $allowed+=' "weapons/'+$suffix+'",'
    }
    $kit=One $kit '"weapons/warhammer",' $allowed
    $all[$kitRel]=$kit
}
if($Adrenaline){
    $evidence='coop_scoped_perk_evidence.nut'
    $all['scripts\'+$evidence]=Add-Review $evidence
    $key=if($DirectWeapons){'AllowExpandedDirect=!raid}'}else{'AllowDirectGear=!raid}'}
    $state=One $state $key ($key.TrimEnd('}')+',AllowHostAdrenaline=!raid}')
    $ctl=One $ctl '            AllowHostExtendedStances="AllowHostExtendedStances" in ctx && ctx.AllowHostExtendedStances,' @'
            AllowHostAdrenaline="AllowHostAdrenaline" in ctx && ctx.AllowHostAdrenaline && row.Company=="party_A",
            AllowHostExtendedStances="AllowHostExtendedStances" in ctx && ctx.AllowHostExtendedStances,
'@
    $driverRel='scripts\coop_scoped_battle_driver.nut'
    $driver=Read-Module $driverRel
    $driver=One $driver 'skill=="actives.break_free") kind="stance";' 'skill=="actives.break_free" || skill=="actives.adrenaline") kind="stance";'
    $all[$driverRel]=$driver
    $perksRel='scripts\coop_tactical_stock_perks.nut'
    $perks=Read-Module $perksRel
    $perks=One $perks '{Path="scripts/skills/perks/perk_indomitable",Id="perk.indomitable",Active="actives.indomitable"}' @'
{Path="scripts/skills/perks/perk_indomitable",Id="perk.indomitable",Active="actives.indomitable"},
        {Path="scripts/skills/perks/perk_adrenalin",Id="perk.adrenaline",Active="actives.adrenaline"}
'@
    $all[$perksRel]=$perks
    $melee=One $melee '        if (_id == "actives.indomitable") return "effects.indomitable";' @'
        if (_id == "actives.indomitable") return "effects.indomitable";
        if (_id == "actives.adrenaline") return "effects.adrenaline";
'@
    $melee=One $melee '        local extended=_q.Skill=="actives.riposte" || _q.Skill=="actives.indomitable";' @'
        local adrenaline=_q.Skill=="actives.adrenaline";
        if(adrenaline && (!("AllowHostAdrenaline" in _q) || !_q.AllowHostAdrenaline)) return null;
        local extended=_q.Skill=="actives.riposte" || _q.Skill=="actives.indomitable";
'@
    $melee=One $melee '        local ap=a.getActionPoints(), fat=a.getFatigue(), pos=tile.SquareCoords;' @'
        local initiative=null;
        if(adrenaline)
        {
            local ev=this.new("scripts/coop_scoped_perk_evidence");
            origin=ev.source(a,_q.Skill,this.Const.ItemSlot);
            if(origin==null || origin.Skill!=skill) return null;
            initiative={Prior=a.getCurrentProperties().InitiativeForTurnOrderAdditional,
                Before=ev.sample(a,effect), AP=skill.getActionPointCost()+a.getCurrentProperties().AdditionalActionPointCost,
                Fat=skill.getFatigueCost()};
            if(initiative.Before==null) return null;
            origin.Token+=","+initiative.Prior+","+initiative.AP+","+initiative.Fat;
        }
        local ap=a.getActionPoints(), fat=a.getFatigue(), pos=tile.SquareCoords;
'@
    $melee=One $melee 'Effect=effect,Recover=recover };' 'Effect=effect,Recover=recover,Initiative=initiative };'
    $ctl=One $ctl '                    after={AP=p.Actor.getActionPoints(),Fat=fat,Effect=p.Effect};' @'
                {
                    if(("Initiative" in p) && p.Initiative!=null)
                    {
                        local v=p.Initiative, ev=this.new("scripts/coop_scoped_perk_evidence"),
                            now=p.Actor.getCurrentProperties().InitiativeForTurnOrderAdditional,
                            result=ev.selfOutcome("actives.adrenaline",v.Before,ev.sample(p.Actor,p.Effect),v.AP,v.Fat);
                        if(result==null || now-v.Prior!=2000) throw "scoped-adrenaline-stock-effect-differs";
                        after={AP=p.Actor.getActionPoints(),Fat=fat,Effect=p.Effect+",priority="+now};
                    }
                    else after={AP=p.Actor.getActionPoints(),Fat=fat,Effect=p.Effect};
                }
'@
}
if($GuestBridgeSha256){
    $tail=if($Adrenaline){'AllowHostAdrenaline=!raid}'}elseif($DirectWeapons){'AllowExpandedDirect=!raid}'}else{'AllowDirectGear=!raid}'}
    $state=One $state $tail ($tail.TrimEnd('}')+',AllowGuestStock=!raid}')
    $ctl=One $ctl 'AllowDirectGear="AllowDirectGear" in ctx && ctx.AllowDirectGear && row.Company=="party_A",' @"
AllowDirectGear="AllowDirectGear" in ctx && ctx.AllowDirectGear && (row.Company=="party_A" ||
                ("AllowGuestStock" in ctx && ctx.AllowGuestStock && row.Company=="party_B")),
"@
    if($DirectWeapons){
        $ctl=One $ctl 'AllowExpandedDirect="AllowExpandedDirect" in ctx && ctx.AllowExpandedDirect && row.Company=="party_A",' @"
AllowExpandedDirect="AllowExpandedDirect" in ctx && ctx.AllowExpandedDirect && (row.Company=="party_A" ||
                ("AllowGuestStock" in ctx && ctx.AllowGuestStock && row.Company=="party_B")),
"@
    }
    if($Adrenaline){
        $ctl=One $ctl 'AllowHostAdrenaline="AllowHostAdrenaline" in ctx && ctx.AllowHostAdrenaline && row.Company=="party_A",' @"
AllowHostAdrenaline="AllowHostAdrenaline" in ctx && ctx.AllowHostAdrenaline && (row.Company=="party_A" ||
                ("AllowGuestStock" in ctx && ctx.AllowGuestStock && row.Company=="party_B")),
"@
    }
    $driverRel='scripts\coop_scoped_battle_driver.nut'
    $driver=if($all.ContainsKey($driverRel)){$all[$driverRel]}else{Read-Module $driverRel}
    $driver=One $driver '        if (_ctx.Role=="party_A" && "AllowGuestNet" in _ctx && _ctx.AllowGuestNet &&' @"
        if (_ctx.Role=="party_A" && "AllowGuestStock" in _ctx && _ctx.AllowGuestStock &&
            (!("coopNativeArmScopedExtendedStances" in _root) ||
             _root.coopNativeArmScopedExtendedStances(_ctx.Battle)!="READY")) return false;
        if (_ctx.Role=="party_A" && "AllowGuestNet" in _ctx && _ctx.AllowGuestNet &&
"@
    $all[$driverRel]=$driver
}
if($ApproachSeed){
    if(!$DirectWeapons -or $GuestBridgeSha256){throw 'The approach seed witness is restricted to the host-authored direct QA path'}
    $stepRel='scripts\coop_scoped_native_step.nut'
    $step=Read-Module $stepRel
    $step=One $step 'Reaction=0, Hit=null, Released=false, Hook=null };' 'Reaction=0, Hit=null, Released=false, Hook=null, ApproachSeed=_seed, ApproachWire=_receipt };'
    $step=One $step '        actor.onUpdate();' @"
        // Do not change the native morale formula or accept a mismatched report.
        // Seed the synchronous native entry points for an agreed ordinary step,
        // keeping the distinct stock departure/AOO sequence unchanged.
        local syncApproach=p.Foe==null && !run.Released && run.ApproachSeed!=null;
        if(syncApproach) run.ApproachSeed(run.ApproachWire+":stock-step-morale");
        actor.onUpdate();
        if(syncApproach) run.ApproachSeed(run.ApproachWire+":stock-step-morale");
"@
    $all[$stepRel]=$step
}
if($Rotation){
    if($GuestBridgeSha256){throw 'Rotation needs independent live guest transport verification'}
    $rotationSource='coop_scoped_rotation_order.nut'
    $evidence='coop_scoped_perk_evidence.nut'
    $all['scripts\'+$rotationSource]=Add-Review $rotationSource
    if(!$Adrenaline){$all['scripts\'+$evidence]=Add-Review $evidence}
    $tail=if($Adrenaline){'AllowHostAdrenaline=!raid}'}elseif($DirectWeapons){'AllowExpandedDirect=!raid}'}else{'AllowDirectGear=!raid}'}
    $state=One $state $tail ($tail.TrimEnd('}')+',AllowHostRotation=!raid}')
    $driverRel='scripts\coop_scoped_battle_driver.nut'
    $driver=if($all.ContainsKey($driverRel)){$all[$driverRel]}else{Read-Module $driverRel}
    $driver=One $driver '            if (skill=="actives.bandage_ally") kind="bandage";' @"
            if (skill=="actives.rotation") kind="rotation";
            if (skill=="actives.bandage_ally") kind="bandage";
"@
    $all[$driverRel]=$driver
    $perksRel='scripts\coop_tactical_stock_perks.nut'
    $perks=if($all.ContainsKey($perksRel)){$all[$perksRel]}else{Read-Module $perksRel}
    $perks=One $perks '    Allowed=[' @"
    Allowed=[
        {Path="scripts/skills/perks/perk_rotation",Id="perk.rotation",Active="actives.rotation"},
"@
    $all[$perksRel]=$perks
    $ctl=One $ctl 'NextNonce=0, LastByOwner=null},' 'NextNonce=0, LastByOwner=null, Rotation=null},'
    $ctl=One $ctl '        this.m.LastByOwner={};' @"
        if("AllowHostRotation" in _ctx && _ctx.AllowHostRotation)
            this.m.Rotation=this.new("scripts/coop_scoped_rotation_order");
        this.m.LastByOwner={};
"@
    $ctl=One $ctl '        if (_kind == "net" && this.m.Net != null)' @"
        if (_kind == "rotation" && this.m.Rotation!=null && _q.Owner=="party_A")
        {
            local p=this.m.Rotation.plan(_q,_const.ItemSlot,_tactical.TurnSequenceBar.getCurrentRound());
            return p==null?null:p.Wire;
        }
        if (_kind == "net" && this.m.Net != null)
"@
    $ctl=One $ctl '        else if (f.len() == 11 && f[0] == "SN1")' @"
        else if (f.len() == 11 && f[0] == "SP1")
        {
            kind="rotation";nonceAt=4;targetAt=8;skill="actives.rotation";
        }
        else if (f.len() == 11 && f[0] == "SN1")
"@
    $ctl=One $ctl '        if (order.Kind == "net")' @"
        if (order.Kind == "rotation")
            ok=this.m.Rotation.begin(q,_const.ItemSlot,_tactical.TurnSequenceBar.getCurrentRound(),_wire);
        if (order.Kind == "net")
"@
    $ctl=One $ctl '        if (order.Kind == "net" && _time.getRealTimeF()-busy.At>=0.35)' @"
        if (order.Kind == "rotation")
        {
            local proof=this.m.Rotation.next(_tactical.getNavigator(),this.m.Ctx.Gate.m.LastEpoch,
                _tactical.TurnSequenceBar.getCurrentRound());
            if(proof!=null) after={Proof=proof};
        }
        if (order.Kind == "net" && _time.getRealTimeF()-busy.At>=0.35)
"@
    $laneRel='scripts\coop_scoped_action_channel.nut'
    $lane=Read-Module $laneRel
    $lane=One $lane '        if (kind == "net") return p.AP+","+p.Fat+","+p.Proof;' @"
        if (kind == "rotation") return p.Proof;
        if (kind == "net") return p.AP+","+p.Fat+","+p.Proof;
"@
    $all[$laneRel]=$lane
}
$all[$stateRel]=$state;$all[$meleeRel]=$melee;$all[$ctlRel]=$ctl
if($CheckSyntax){
    if(!$DryRun){throw 'Syntax check must not write to the live role'}
    if((Get-PSDrive C).Free -lt 36GB){throw 'Insufficient reserve for QA'}
    $sq=Get-Item -LiteralPath (Join-Path (Split-Path -Parent $PSScriptRoot) 'tools\bbros-v9\bin\sq.exe')
    Plain $sq
    $scratch=Join-Path $m.Parent.Parent.Parent.FullName ('weapon-perk-syntax-'+[guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($scratch)
    foreach($rel in $all.Keys){
        $test=Join-Path $scratch (Split-Path -Leaf $rel)
        [IO.File]::WriteAllText($test,$all[$rel])
        & $sq.FullName -c -o ($test+'.cnut') $test
        if($LASTEXITCODE){throw "Squirrel rejected $rel"}
    }
    "BB_COOP_WEAPON_PERK_EXPANSION_SYNTAX=PASS modules=$($all.Count)"
}
if($DryRun){"BB_COOP_WEAPON_PERK_EXPANSION_STAGE_DRY=PASS modules=$($all.Count)";return}
foreach($rel in $all.Keys){
    $dst=Join-Path $m.FullName $rel
    if(Test-Path -LiteralPath $dst){Plain (Get-Item -LiteralPath $dst)}
    [IO.File]::WriteAllText($dst,$all[$rel])
}
"BB_COOP_WEAPON_PERK_EXPANSION_STAGE=PASS modules=$($all.Count)"