[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$GuestAuthor,[switch]$FromWorldGear,[switch]$Reinforced,[switch]$DryRun)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only an isolated generated BB role may receive the net bench.'
}
if($Reinforced -and ($FromWorldGear -or $GuestAuthor)){throw 'Test reinforced stock net independently first'}
if($FromWorldGear){
    $root=$r.Parent.Parent.Parent.Parent.Parent.FullName
    $voucher=Join-Path $root 'local\coop-campaign-1.5.0.15\scoped-v9-stock-ability-preview.marker'
    if(!(Test-Path -LiteralPath $voucher -PathType Leaf)){throw 'Use exact installed stock-ability candidate'}
}
function Plain($p){
    for($i=$p;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
        if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected net bench path'}
    }
}
function One($s,$a,$b){
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw "Missing exact net bench seam: $a"}
    $s.Replace($a,$b)
}
$f=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\tactical_state.nut')
$w=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\world_state.nut')
$scene=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\scenarios\tactical\coop_campaign_battle_qa.nut')
Plain $f; Plain $w; Plain $scene
$all=@('coop_scoped_player_controls.nut','coop_scoped_throw_net_order.nut','coop_scoped_battle_driver.nut',
       'coop_scoped_action_channel.nut','coop_ability_origin.nut','coop_scoped_victory_flow.nut')
$copies=@{}
foreach($name in $all){
    if($FromWorldGear){continue}
    $src=Get-Item -LiteralPath (Join-Path $PSScriptRoot ('src\scripts\'+$name));Plain $src
    $dst=Join-Path $r.FullName ('scripts\'+$name)
    if(Test-Path -LiteralPath $dst){Plain (Get-Item -LiteralPath $dst)}
    $copies[$dst]=[IO.File]::ReadAllBytes($src.FullName)
}
$t=[IO.File]::ReadAllText($f.FullName).Replace([string][char]13,'')
$world=[IO.File]::ReadAllText($w.FullName).Replace([string][char]13,'')
$scenes=[IO.File]::ReadAllText($scene.FullName).Replace([string][char]13,'')
$scenes=One $scenes '(i == 0 ? 9 : 11)' '(i == 0 ? 10 : 11)'
if(!$FromWorldGear){$t=One $t 'Enemies=enemies,AllowRetreat=' 'Enemies=enemies,AllowHostNet=!raid,AllowRetreat='}
$a='				state.Enemies <- enemies;'
$b=@'
				state.Enemies <- enemies;
                local net=function(a) {
                    local inv=a.getItems(), last=inv.getItemAtSlot(this.Const.ItemSlot.Offhand),
                        fresh=this.new("scripts/items/tools/throwing_net");
                    return fresh!=null && (last==null || inv.unequip(last)) && inv.equip(fresh);
                }.bindenv(this);
                foreach(r in roster)
                {
                    if(r.Company!="party_A" || r.Slot!=1) continue;
                    if(!net(r.Actor) || !r.Actor.getSkills().hasSkill("actives.throw_net"))
                        throw "BB_COOP_NET_BENCH_STOCK_GEAR_MISSING";
                    if(state.Role=="party_A")
                    {
                        local stock=this.World.getPlayerRoster().getAll()[0];
                        if(stock.getID()!=r.WorldActorId || stock==r.Actor || !net(stock))
                            throw "BB_COOP_NET_BENCH_NO_WORLD_NET";
                        this.getroottable().CoopNetWorldBench <- stock.getID();
                    }
                    state.NetBench <- {Actor=r.Actor,Done=false};
                }
                if(!("NetBench" in state)) throw "BB_COOP_NET_BENCH_NO_ACTOR";
'@
$t=One $t $a $b
$a='							foreach(skill in ["actives.thrust","actives.chop","actives.slash","actives.stab"])'
$b=@'
                            if(!state.NetBench.Done && current.getID()==state.NetBench.Actor.getID() && state.Role=="party_A")
                            {
                                local id="actives.throw_net", net=current.getSkills().getSkillByID(id), from=current.getTile();
                                foreach(row in state.Enemies)
                                {
                                    if(!row.Actor.isAlive() || !row.Actor.isPlacedOnMap()) continue;
                                    local at=row.Actor.getTile(), req=controls.query(current,current,1,at,id);
                                    if(controls.proposal("net",req,this.Tactical,this.Const)==null)
                                    {
                                        if(!("Explained" in state.NetBench))
                                            this.logWarning("BB_COOP_NET_BENCH_STOCK_TARGET_REFUSED slot="+row.Slot+
                                                " range="+net.isInRange(at)+" available="+net.isUsable()+
                                                " affordable="+net.isAffordable()+" on="+net.isUsableOn(at)+
                                                " verify="+net.onVerifyTarget(from,at)+" discovered="+at.IsDiscovered+
                                                " distance="+from.getDistanceTo(at)+" height="+from.Level+":"+at.Level);
                                        continue;
                                    }
                                    this.setActionStateBySkill(current,net);
                                    this.executeEntitySkill(current,at);
                                    sent=controls.pending()!=null;
                                    if(sent)break;
                                }
                                if(!sent && !("Explained" in state.NetBench)) state.NetBench.Explained<-true;
                            }
							foreach(skill in sent || !state.NetBench.Done ? [] : ["actives.thrust","actives.chop","actives.slash","actives.stab"])
'@
$t=One $t $a $b
$a='					if (outcome != null)'
$b=@'
                    if(outcome!=null && outcome.Kind=="net")
                    {
                        local p=outcome.After;
                        state.NetBench.Done=true;
                        this.logInfo("BB_COOP_NET_BENCH_PASS role="+state.Role+" target="+p.Proof+
                            " ap="+p.AP+" fat="+p.Fat+" spent=1");
                    }
					if (outcome != null)
'@
$t=One $t $a $b
if(!$FromWorldGear){$t=One $t '&& _action.Kind != "reload" && _action.Kind != "stance"' '&& _action.Kind != "reload" && _action.Kind != "net" && _action.Kind != "stance"'}
$a='			this.saveCampaign(stash,stash);'
$b=@'
            local rt=this.getroottable();
            if("CoopNetWorldBench" in rt)
            {
                local f=null;
                foreach(a in this.World.getPlayerRoster().getAll()) if(a.getID()==rt.CoopNetWorldBench) f=a;
                if(f==null || f.getItems().getItemAtSlot(this.Const.ItemSlot.Offhand)!=null)
                    this.logWarning("BB_COOP_NET_BENCH_CAMPAIGN_DEBIT_REFUSED");
                else this.logInfo("BB_COOP_NET_BENCH_CAMPAIGN_DEBIT role=party_A offhand=empty");
                delete rt.CoopNetWorldBench;
            }
			this.saveCampaign(stash,stash);
'@
$world=One $world $a $b
if($FromWorldGear){
    Plain (Get-Item -LiteralPath $voucher)
    $t=One $t 'if(!net(r.Actor) || !r.Actor.getSkills().hasSkill("actives.throw_net"))' @'
                    local nativeNet=r.Actor.getItems().getItemAtSlot(this.Const.ItemSlot.Offhand);
                    if(nativeNet==null || nativeNet.getID()!="tool.throwing_net" ||
                        !r.Actor.getSkills().hasSkill("actives.throw_net"))
'@
    $t=One $t 'if(stock.getID()!=r.WorldActorId || stock==r.Actor || !net(stock))' @'
                        local campaignNet=stock.getItems().getItemAtSlot(this.Const.ItemSlot.Offhand);
                        if(stock.getID()!=r.WorldActorId || stock==r.Actor || campaignNet==null ||
                            campaignNet.getID()!="tool.throwing_net" || campaignNet==nativeNet)
'@
    $t=One $t 'state.NetBench <- {Actor=r.Actor,Done=false};' @'
                    state.NetBench <- {Actor=r.Actor,Done=false};
                    this.logInfo("BB_COOP_NET_BENCH_RESTORED_FROM_WORLD role="+state.Role);
'@
    $world=One $world '				local captureProbe = rm.captureLocal(roster);' @'
                if(_root.coopNativeLocalPartyId()=="party_A" && !("CoopNetWorldGrant" in _root))
                {
                    local actor=roster.getAll()[0], inv=actor.getItems(), off=inv.getItemAtSlot(this.Const.ItemSlot.Offhand);
                    if((off!=null && !inv.unequip(off)) || !inv.equip(this.new("scripts/items/tools/throwing_net")))
                        throw "BB_COOP_NET_BENCH_SOURCE_KIT_REFUSED";
                    _root.CoopNetWorldGrant <- true;
                }
				local captureProbe = rm.captureLocal(roster);
'@
}
if($Reinforced){
    $t=One $t 'scripts/items/tools/throwing_net' 'scripts/items/tools/reinforced_throwing_net'
    $t=One $t 'AllowHostNet=!raid,AllowRetreat=' 'AllowHostNet=!raid,AllowReinforcedNet=!raid,AllowRetreat='
}
if($GuestAuthor){
    $scenes=One $scenes '(i == 3 ? 16 : (i == 2 ? 12 : 13))' '(i == 0 ? 12 : (i == 3 ? 16 : (i == 2 ? 12 : 13)))'
    $scenes=One $scenes '(i == 3 ? 17 : (i == 2 ? 18 : 15-i))' '(i == 0 ? 11 : (i == 3 ? 17 : (i == 2 ? 18 : 15-i)))'
    $scenes=One $scenes 'side == 0 ? 235 : 165;' 'side == 0 ? 235 : 215;'
    if(!$FromWorldGear){
        $t=One $t 'AllowHostNet=!raid,AllowRetreat=' 'AllowHostNet=!raid,AllowGuestNet=!raid,AllowRetreat='
    }
    else {
        $world=One $world 'if(_root.coopNativeLocalPartyId()=="party_A" && !("CoopNetWorldGrant" in _root))' 'if(_root.coopNativeLocalPartyId()=="party_B" && !("CoopNetWorldGrant" in _root))'
    }
    $t=One $t 'r.Company!="party_A" || r.Slot!=1' 'r.Company!="party_B" || r.Slot!=1'
    $t=One $t 'if(state.Role=="party_A")' 'if(state.Role=="party_B")'
    $t=One $t 'state.NetBench.Actor.getID() && state.Role=="party_A"' 'state.NetBench.Actor.getID() && state.Role=="party_B"'
    $world=One $world 'BB_COOP_NET_BENCH_CAMPAIGN_DEBIT role=party_A' 'BB_COOP_NET_BENCH_CAMPAIGN_DEBIT role=party_B'
}
$diagA=@'
			local actor=this.Tactical.TurnSequenceBar.getActiveEntity();
			if (!state.Noted && actor != null)
'@
$diagB=@'
			local actor=this.Tactical.TurnSequenceBar.getActiveEntity();
            if(!state.Noted)
            {
                local qaNow=this.Time.getRealTimeF();
                if(!("QAStartupTraceNext" in state)) state.QAStartupTraceNext <- 0.0;
                if(qaNow>=state.QAStartupTraceNext)
                {
                    state.QAStartupTraceNext=qaNow+5.0;
                    local qaBar=this.Tactical.TurnSequenceBar, qaQueue=qaBar.getCurrentEntities();
                    this.logInfo("BB_COOP_QA_TACTICAL_STARTUP role="+state.Role+
                        " locked="+qaBar.m.IsLocked+" queue="+qaQueue.len()+
                        " first="+(qaQueue.len()==0?"none":qaQueue[0].getID().tostring())+
                        " active="+(actor==null?"null":actor.getID().tostring())+
                        " loading="+this.isInLoadingScreen()+" worldVisible="+this.World.State.isVisible()+
                        " link="+root.coopNativePeerLink());
                }
            }
			if (!state.Noted && actor != null)
'@
$t=One $t $diagA $diagB
if($DryRun){'BB_COOP_NET_BENCH_OVERLAY_DRY=PASS no_write';return}
foreach($dst in $copies.Keys){[IO.File]::WriteAllBytes($dst,$copies[$dst])}
[IO.File]::WriteAllText($f.FullName,$t)
[IO.File]::WriteAllText($w.FullName,$world)
[IO.File]::WriteAllText($scene.FullName,$scenes)
'BB_COOP_NET_BENCH_OVERLAY_STAGE=PASS test_only'
