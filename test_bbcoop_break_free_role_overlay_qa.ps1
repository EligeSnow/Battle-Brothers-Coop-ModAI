[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[ValidateSet('HostSuccess','GuestSuccess','GuestMiss')][string]$Case='GuestSuccess',[switch]$DryRun)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
$root=$r.Parent.Parent.Parent.Parent.Parent
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^\d{8}-\d{6}-[AB]-[a-f0-9]{8}$' -or $r.Parent.Parent.Name -cne 'role-qa' -or
   $root.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Break Free bench must be an isolated authored role.'
}
function Plain($f){
    for($i=$f;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
        if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected stock Break Free role'}
    }
}
function One($s,$a,$b){
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw "Break Free bench seam missing: $a"}
    $s.Replace($a,$b)
}
$marker=Get-Item -LiteralPath (Join-Path $root.FullName 'local\coop-campaign-1.5.0.15\scoped-v9-net-ai-preview.marker')
Plain $marker
if([IO.File]::ReadAllText($marker.FullName).Trim() -cne 'BB-COOP-SCOPED-V9-NET-AI-QA-1'){
    throw 'Need the exact installed recipe for stock break-free RNG'
}
$f=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\tactical_state.nut'); Plain $f
$sc=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\scenarios\tactical\coop_campaign_battle_qa.nut'); Plain $sc
$t=[IO.File]::ReadAllText($f.FullName).Replace([string][char]13,'')
$s=[IO.File]::ReadAllText($sc.FullName).Replace([string][char]13,'')
$t=One $t 'AllowHostBow=!raid,AllowHostNet=!raid,AllowGuestNet=!raid,AllowSplitMan=!raid}' @'
AllowHostBow=!raid,AllowHostNet=!raid,AllowGuestNet=!raid,AllowSplitMan=!raid,AllowPlayerBreakFree=!raid}
'@
$t=One $t '				state.Enemies <- enemies;' @'
				state.Enemies <- enemies;
                if(!raid)
                {
                    local a=null, npc=enemies[0].Actor;
                    foreach(row in roster)
                        if(row.Company=="__OWNER__" && row.Slot==1) a=row.Actor;
                    if(a==null || npc==null || npc.getTile().getDistanceTo(a.getTile())>3)
                        throw "BB_COOP_PLAYER_BREAK_FREE_BENCH_TARGET";
                    local inv=npc.getItems(), prior=inv.getItemAtSlot(this.Const.ItemSlot.Offhand),
                        net=this.new("scripts/items/tools/throwing_net");
                    if((prior!=null && !inv.unequip(prior)) || !inv.equip(net))
                        throw "BB_COOP_PLAYER_BREAK_FREE_BENCH_NPC_NET";
                    a.getBaseProperties().MeleeSkill=__MELEE_STAT__;
                    a.getSkills().update();
                    local sk=npc.getSkills().getSkillByID("actives.throw_net"), tile=a.getTile();
                    if(sk==null || !sk.onVerifyTarget(npc.getTile(),tile) || !sk.isUsableOn(tile))
                        throw "BB_COOP_PLAYER_BREAK_FREE_BENCH_NET_REFUSED";
                    // Test input only: real stock NPC net action, on both synchronized scenes.
                    sk.useForFree(tile);
                    if(!a.getSkills().hasSkill("effects.net") || !a.getSkills().hasSkill("actives.break_free") ||
                        !a.getCurrentProperties().IsRooted || inv.getItemAtSlot(this.Const.ItemSlot.Offhand)!=null)
                        throw "BB_COOP_PLAYER_BREAK_FREE_BENCH_NET_NOT_APPLIED";
                    state.BreakBench <- {Actor=a,Done=false};
                    this.logInfo("BB_COOP_PLAYER_BREAK_FREE_STOCK_NET role="+state.Role+" owner=__OWNER__");
                }
'@
$t=One $t '							foreach(skill in ["actives.thrust","actives.chop","actives.slash","actives.stab"])' @'
                            if("BreakBench" in state && current.getID()==state.BreakBench.Actor.getID() && !state.BreakBench.Done)
                            {
                                local skill=current.getSkills().getSkillByID("actives.break_free"),
                                    req=controls.query(current,current,1,own,"actives.break_free");
                                if(skill==null || controls.proposal("stance",req,this.Tactical,this.Const)==null)
                                    throw "BB_COOP_PLAYER_BREAK_FREE_BENCH_BUTTON_REFUSED";
                                this.setActionStateBySkill(current,skill);
                                if(controls.pending()==null) throw "BB_COOP_PLAYER_BREAK_FREE_BENCH_INPUT_REFUSED";
                                sent=true;
                                this.logInfo("BB_COOP_PLAYER_BREAK_FREE_INPUT role="+state.Role+" current_owner=__OWNER__");
                            }
							foreach(skill in sent ? [] : ["actives.thrust","actives.chop","actives.slash","actives.stab"])
'@
$t=One $t '					if (outcome != null)' @'
                    if(outcome!=null && outcome.Kind=="stance" && outcome.Order.Query.Skill=="actives.break_free")
                    {
                        local p=outcome.After, q=outcome.Order.Query;
                        if(!("BreakBench" in state) || state.BreakBench.Done || q.Owner!="__OWNER__" ||
                            q.Actor!=state.BreakBench.Actor || (p.Effect=="escaped")!=__EXPECT_PASS__)
                            throw "BB_COOP_PLAYER_BREAK_FREE_BENCH_RESULT";
                        state.BreakBench.Done=true;
                        this.logInfo("BB_COOP_PLAYER_BREAK_FREE_RESULT role="+state.Role+" owner="+q.Owner+" result="+
                            p.Effect+" ap="+p.AP+" fat="+p.Fat+" chance="+p.Chance);
                        if(q.Owner==state.Role)
                        {
                            this.Tactical.TurnSequenceBar.updateEntity(q.Actor.getID());
                            this.Tooltip.reload();
                        }
                    }
					if (outcome != null)
'@
if($Case -clike 'Guest*'){
    $s=One $s '(i == 3 ? 16 : (i == 2 ? 12 : 13))' '(i == 0 ? 12 : (i == 3 ? 16 : (i == 2 ? 12 : 13)))'
    $s=One $s '(i == 3 ? 17 : (i == 2 ? 18 : 15-i))' '(i == 0 ? 11 : (i == 3 ? 17 : (i == 2 ? 18 : 15-i)))'
    $s=One $s '(i == 0 ? 9 : 11)' '(i == 0 ? 11 : 11)'
    $s=One $s 'side == 0 ? 235 : 165;' 'side == 0 ? 235 : 215;'
}
$s=One $s 'this.Tactical.getTileSquare(12,15).removeObject();' '        local benchActor=null;
        foreach(row in this.m.Rows) if(row.Company=="__OWNER__" && row.Slot==1) benchActor=row.Actor;
        if(benchActor==null) throw "BB_COOP_PLAYER_BREAK_FREE_BENCH_NO_TARGET";
        local benchStart=benchActor.getTile(), benchEdge=null;
        for(local direction=0;direction<6;++direction)
        {
            if(!benchStart.hasNextTile(direction)) continue;
            local next=benchStart.getNextTile(direction);
            if(next==null || next.IsOccupiedByActor || this.Math.abs(next.Level-benchStart.Level)>1) continue;
            benchEdge=next;break;
        }
        if(benchEdge==null) throw "BB_COOP_PLAYER_BREAK_FREE_BENCH_NO_ADJACENT_CELL";
        benchEdge.removeObject();'
$s=One $s 'local enemy = this.Tactical.spawnEntity("scripts/entity/tactical/enemies/coop_scoped_departure_thug",12,15-12/2);' '        local benchXY=benchEdge.SquareCoords, enemy=this.Tactical.spawnEntity(
            "scripts/entity/tactical/enemies/coop_scoped_departure_thug",benchXY.X,benchXY.Y-benchXY.X/2);
        if(enemy!=null && benchStart.getDistanceTo(enemy.getTile())!=1)
            throw "BB_COOP_PLAYER_BREAK_FREE_BENCH_WRONG_CONTACT_TILE";'
$s=$s.Replace('__OWNER__',$(if($Case -ceq 'HostSuccess'){'party_A'}else{'party_B'}))
$t=$t.Replace('__OWNER__',$(if($Case -ceq 'HostSuccess'){'party_A'}else{'party_B'})).
      Replace('__MELEE_STAT__',$(if($Case -ceq 'GuestMiss'){'0'}else{'115'})).
      Replace('__EXPECT_PASS__',$(if($Case -ceq 'GuestMiss'){'false'}else{'true'}))
$copies=@{}
foreach($name in @('coop_scoped_break_free_order.nut','coop_scoped_player_controls.nut',
                       'coop_scoped_battle_driver.nut','coop_scoped_action_channel.nut')){
    $src=Get-Item -LiteralPath (Join-Path $PSScriptRoot ('src\scripts\'+$name)); Plain $src
    $dst=Join-Path $r.FullName ('scripts\'+$name)
    if(Test-Path -LiteralPath $dst){Plain (Get-Item -LiteralPath $dst)}
    $copies[$dst]=[IO.File]::ReadAllBytes($src.FullName)
}
if($DryRun){'BB_COOP_PLAYER_BREAK_FREE_BENCH_DRY=PASS no_write';return}
foreach($dst in $copies.Keys){[IO.File]::WriteAllBytes($dst,$copies[$dst])}
[IO.File]::WriteAllText($f.FullName,$t)
[IO.File]::WriteAllText($sc.FullName,$s)
"BB_COOP_PLAYER_BREAK_FREE_BENCH_STAGE=PASS case=$Case"
