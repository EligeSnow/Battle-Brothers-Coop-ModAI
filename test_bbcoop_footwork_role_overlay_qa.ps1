[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$DryRun,[switch]$GuestActor)
$ErrorActionPreference='Stop'
function Plain([string]$p){
   $f=Get-Item -LiteralPath (Resolve-Path -LiteralPath $p).ProviderPath
   for($n=$f;$n;$n=if($n -is [IO.FileInfo]){$n.Directory}else{$n.Parent}){
      if($n.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected Footwork test file'}
   }
   $f
}
function One($s,$a,$b){
   $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
   if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw "Missing exact Footwork test seam: $a"}
   $s.Replace($a,$b)
}
$r=Plain $Mod
$fixture=$r.Parent.Parent.Parent.Parent.Parent
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or $r.Parent.Name -cnotmatch '^\d{8}-\d{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Name -cne 'role-qa' -or $fixture.Parent.FullName -cne 'C:\Games' -or
   $fixture.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){throw 'Footwork is only enabled in a local isolated test role'}
$m=Plain (Join-Path $fixture.FullName 'local\coop-campaign-1.5.0.15\scoped-v9-stock-ability-preview.marker')
if([IO.File]::ReadAllText($m.FullName).Trim() -cne 'BB-COOP-STOCK-ABILITY-QA-1'){throw 'Expected pinned stock ability test Setup'}
$files=@{}
foreach($key in @('coop_scoped_player_controls','coop_scoped_action_channel','coop_scoped_battle_driver',
    'states\tactical_state','scenarios\tactical\coop_campaign_battle_qa')){
    $f=Plain (Join-Path $r.FullName ('scripts\'+$key+'.nut'))
    $files[$key]=@{File=$f;Text=[IO.File]::ReadAllText($f.FullName).Replace([string][char]13,'')}
}
$f=Plain (Join-Path $PSScriptRoot 'src\scripts\coop_scoped_footwork_order.nut')
$dst=Join-Path $r.FullName 'scripts\coop_scoped_footwork_order.nut'
if(Test-Path -LiteralPath $dst){throw 'Unexpected existing Footwork test module'}

$x=$files['coop_scoped_player_controls']
$s=$x.Text
$s=One $s 'BreakFree=null, Kit=null' 'BreakFree=null, Footwork=null, Kit=null'
$s=One $s '        this.m.LastByOwner={};' @'
        if("AllowHostFootwork" in _ctx && _ctx.AllowHostFootwork)
            this.m.Footwork=this.new("scripts/coop_scoped_footwork_order");
        this.m.LastByOwner={};
'@
$s=One $s '            AllowPlayerBreakFree="AllowPlayerBreakFree" in ctx && ctx.AllowPlayerBreakFree,' @'
            AllowPlayerBreakFree="AllowPlayerBreakFree" in ctx && ctx.AllowPlayerBreakFree,
            AllowFootwork="AllowHostFootwork" in ctx && ctx.AllowHostFootwork && row.Company=="party_A",
'@
$s=One $s '        if (_kind == "stance")' @'
        if (_kind=="footwork" && this.m.Footwork!=null)
        {
            local p=this.m.Footwork.plan(_q,_tactical,_const);
            return p==null?null:p.Wire;
        }
        if (_kind == "stance")
'@
$s=One $s '        else if (f.len() == 11 && f[0] == "SN1")' @'
        else if(f.len()==10 && f[0]=="SF1")
        {
            kind="footwork";nonceAt=4;targetAt=6;skill="actives.footwork";
        }
        else if (f.len() == 11 && f[0] == "SN1")
'@
$s=One $s '        if (order.Kind == "retreat") ok=this.m.Retreat.begin(q,_wire,_tactical,this.m.Ctx);' @'
        if(order.Kind=="footwork")
        {
            order.Footwork <- this.m.Footwork.begin(q,_tactical,_const,_wire,_time.getRealTimeF());
            ok=order.Footwork!=null;
        }
        if (order.Kind == "retreat") ok=this.m.Retreat.begin(q,_wire,_tactical,this.m.Ctx);
'@
$s=One $s '        if (order.Kind == "move") after=this.m.Step.tick(_tactical,_time,_const);' @'
        if(order.Kind=="footwork")
        {
            if(_time.getRealTimeF()-busy.At<0.35 || _time.hasEventScheduled(this.TimeUnit.Virtual))return null;
            after=this.m.Footwork.finish(order.Footwork,_tactical,_const,_time.getRealTimeF());
            if(after==null && this.m.Footwork.m.Frozen) throw "scoped-footwork-stock-postcondition";
            if(after!=null)_tactical.TurnSequenceBar.updateEntity(order.Query.Actor.getID());
        }
        if (order.Kind == "move") after=this.m.Step.tick(_tactical,_time,_const);
'@
$x.Text=$s

$x=$files['coop_scoped_action_channel']
$x.Text=One $x.Text '        if (kind == "bandage") return p.AP+","+p.Fat+","+p.SourceIndex+","+p.Patient;' @'
        if(kind=="footwork")return p.X+","+p.Y+","+p.AP+","+p.Fat+","+p.HP;
        if (kind == "bandage") return p.AP+","+p.Fat+","+p.SourceIndex+","+p.Patient;
'@

$x=$files['coop_scoped_battle_driver']
$x.Text=One $x.Text '            if (skill=="actives.throw_net") kind="net";' @'
            if (skill=="actives.throw_net") kind="net";
            if (skill=="actives.footwork") kind="footwork";
'@
$x=$files['scenarios\tactical\coop_campaign_battle_qa']
$s=$x.Text
$s=One $s '(i == 0 ? 9 : 11)' '11'
$s=One $s ' : 14+i;' ' : (i == 0 ? 9 : 14+i);'
$s=One $s 'this.Tactical.getTileSquare(12,15).removeObject();' @'
                local testFrom=this.m.Rows[0].Actor.getTile(), adjacent=null;
                for(local d=0;d<6;++d)
                {
                    if(!testFrom.hasNextTile(d))continue;
                    local p=testFrom.getNextTile(d);
                    if(p==null || p.IsOccupiedByActor || this.Math.abs(p.Level-testFrom.Level)>1)continue;
                    adjacent=p;break;
                }
                if(adjacent==null)throw "BB_COOP_FOOTWORK_TEST_SETUP_NO_ADJACENT_TILE";
                adjacent.removeObject();
'@
$s=One $s 'local enemy = this.Tactical.spawnEntity("scripts/entity/tactical/enemies/coop_scoped_departure_thug",12,15-12/2);' @'
                local benchXY=adjacent.SquareCoords;
                local enemy=this.Tactical.spawnEntity("scripts/entity/tactical/enemies/coop_scoped_departure_thug",
                    benchXY.X,benchXY.Y-benchXY.X/2);
                if(enemy==null || testFrom.getDistanceTo(enemy.getTile())!=1)
                    throw "BB_COOP_FOOTWORK_TEST_SETUP_BAD_ADJACENCY";
'@
$x.Text=$s

$x=$files['states\tactical_state']
$s=$x.Text
$tail=if($s.Contains('AllowDirectGear=!raid}')){'AllowDirectGear=!raid}'}else{'AllowSplitMan=!raid}'}
    $s=One $s $tail ($tail.TrimEnd('}')+',AllowHostFootwork=!raid}')
$a='\t\t\t\tstate.Enemies <- enemies;'.Replace('\t',[string][char]9)
$s=One $s $a ($a+[char]10+@'
                foreach(p in roster) if(p.Company=="party_A" && p.Slot==1)
                {
                    local a=p.Actor, skills=a.getSkills();
                    if(!skills.hasSkill("perk.footwork")) skills.add(this.new("scripts/skills/perks/perk_footwork"));
                    if(!skills.hasSkill("actives.footwork")) throw "BB_COOP_FOOTWORK_TEST_STOCK_PERK_REFUSED";
                    state.FootworkQA <- {Actor=a,Done=false,Warned=false};
                }
'@)
$a='\t\t\t\t\t\t\tforeach(skill in ["actives.thrust","actives.chop","actives.slash","actives.stab"])'.Replace('\t',[string][char]9)
$s=One $s $a @'
                            if("FootworkQA" in state && state.Role=="party_A" && state.FootworkQA.Actor==current &&
                               !state.FootworkQA.Done)
                            {
                                local tile=current.getTile(), act="actives.footwork";
                                for(local direction=0;direction<6;++direction)
                                {
                                    if(!tile.hasNextTile(direction))continue;
                                    local dest=tile.getNextTile(direction);
                                    if(dest==null || dest.hasZoneOfControlOtherThan(current.getAlliedFactions()))continue;
                                    local q=controls.query(current,current,1,dest,act);
                                    if(controls.proposal("footwork",q,this.Tactical,this.Const)==null)continue;
                                    this.setActionStateBySkill(current,current.getSkills().getSkillByID(act));
                                    this.executeEntitySkill(current,dest);
                                    if(controls.pending()==null)throw "BB_COOP_FOOTWORK_TEST_STOCK_INPUT_REFUSED";
                                    this.logInfo("BB_COOP_FOOTWORK_TEST_STOCK_UI role=party_A");
                                    sent=true;break;
                                }
                                if(!sent && !state.FootworkQA.Warned)
                                {
                                    state.FootworkQA.Warned=true;
                                    this.logWarning("BB_COOP_FOOTWORK_TEST_NO_LEGAL_TARGET");
                                }
                            }
                            foreach(skill in sent ? [] : ["actives.thrust","actives.chop","actives.slash","actives.stab"])
'@
$a='\t\t\t\t\tif (outcome != null)'.Replace('\t',[string][char]9)
$s=One $s $a (@'
                    if(outcome!=null && outcome.Kind=="footwork")
                    {
                        local a=outcome.Order.Query.Actor, p=outcome.After;
                        if(!("FootworkQA" in state) || state.FootworkQA.Actor!=a || state.FootworkQA.Done ||
                           a.getTile().hasZoneOfControlOtherThan(a.getAlliedFactions()))
                            throw "BB_COOP_FOOTWORK_TEST_STOCK_LEAVE_DID_NOT_SETTLE";
                        state.FootworkQA.Done=true;
                        this.logInfo("BB_COOP_FOOTWORK_TEST_STOCK_RESULT role="+state.Role+
                            " owner="+outcome.Order.Query.Owner+" tile="+p.X+","+p.Y+" ap="+p.AP+
                            " fat="+p.Fat+" hp="+p.HP);
                    }
'@+[char]10+$a)
$s=One $s '&& _action.Kind != "net" && !equipmentSkill)' '&& _action.Kind != "net" && _action.Kind != "footwork" && !equipmentSkill)'
$x.Text=$s

if($GuestActor){
    $x=$files['coop_scoped_player_controls']
    $s=$x.Text
    $s=One $s '        if("AllowHostFootwork" in _ctx && _ctx.AllowHostFootwork)' '        if("AllowGuestFootwork" in _ctx && _ctx.AllowGuestFootwork)'
    $s=One $s 'AllowFootwork="AllowHostFootwork" in ctx && ctx.AllowHostFootwork && row.Company=="party_A",' 'AllowFootwork="AllowGuestFootwork" in ctx && ctx.AllowGuestFootwork && row.Company=="party_B",'
    $x.Text=$s

    $x=$files['coop_scoped_action_channel']
    $a='        if (_order.Kind == "bandage")'
    $x.Text=One $x.Text $a ('        if (_order.Kind=="footwork")return msg+";kind=footwork;x="+x.X+";y="+x.Y+cost;'+[char]10+$a)
    $a='        if (f[7] == "kind=bandage" && f.len() == 10)'
    $x.Text=One $x.Text $a ('        if (f[7]=="kind=footwork" && f.len()==12){kind="footwork";xy=8;skill="actives.footwork";}'+[char]10+$a)

    $x=$files['coop_scoped_battle_driver']
    $a='        this.m.Ctx=_ctx;'
    $b=@'
        if(_ctx.Role=="party_A" && "AllowGuestFootwork" in _ctx && _ctx.AllowGuestFootwork &&
           (!("coopNativeArmScopedExtendedStances" in _root) ||
             _root.coopNativeArmScopedExtendedStances(_ctx.Battle)!="READY"))return false;
        this.m.Ctx=_ctx;
'@
    $x.Text=One $x.Text $a $b

    $x=$files['scenarios\tactical\coop_campaign_battle_qa']
    $a='                local testFrom=this.m.Rows[0].Actor.getTile(), adjacent=null;'
    $b=@'
                local testFrom=null, adjacent=null;
                foreach(row in this.m.Rows)if(row.Company=="party_B" && row.Slot==1)testFrom=row.Actor.getTile();
                if(testFrom==null)throw "BB_COOP_FOOTWORK_GUEST_TEST_NO_OWN_CELL";
'@
    $x.Text=One $x.Text $a $b

    $x=$files['states\tactical_state']
    $s=One $x.Text 'AllowHostFootwork=!raid}' 'AllowGuestFootwork=!raid}'
    $s=One $s 'foreach(p in roster) if(p.Company=="party_A" && p.Slot==1)' 'foreach(p in roster) if(p.Company=="party_B" && p.Slot==1)'
    $s=One $s 'if("FootworkQA" in state && state.Role=="party_A"' 'if("FootworkQA" in state && state.Role=="party_B"'
    $s=One $s 'BB_COOP_FOOTWORK_TEST_STOCK_UI role=party_A' 'BB_COOP_FOOTWORK_TEST_STOCK_UI role=party_B'
    $x.Text=$s
}
if($DryRun){'BB_COOP_FOOTWORK_STOCK_OVERLAY_DRY=PASS';return}
[IO.File]::WriteAllBytes($dst,[IO.File]::ReadAllBytes($f.FullName))
foreach($row in $files.Values){[IO.File]::WriteAllText($row.File.FullName,$row.Text,[Text.UTF8Encoding]::new($false))}
'BB_COOP_FOOTWORK_STOCK_OVERLAY=PASS'
