[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod,[switch]$VisibleNotice)
$ErrorActionPreference='Stop'
$r=(Resolve-Path -LiteralPath $Mod).ProviderPath
if((Split-Path -Leaf $r) -cne 'mod' -or (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $r))) -cne 'role-qa'){
    throw 'Only an isolated role-qa mod may receive the native reinforcement test.'
}
foreach($leaf in 'coop_reinforcement_deployment.nut','coop_guest_world_attack.nut'){
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot $leaf) -Destination (Join-Path $r "scripts\$leaf")
}
$wf=Join-Path $r 'scripts\states\world_state.nut'
$tf=Join-Path $r 'scripts\states\tactical_state.nut'
$cf=Join-Path $r 'scripts\scenarios\tactical\coop_campaign_battle_qa.nut'
$w=[IO.File]::ReadAllText($wf).Replace([string][char]13,'')
$t=[IO.File]::ReadAllText($tf).Replace([string][char]13,'')
$c=[IO.File]::ReadAllText($cf).Replace([string][char]13,'')
function Replace-Exact([string]$Text,[string]$Old,[string]$New){
    $Old=$Old.Replace([string][char]13,'');$New=$New.Replace([string][char]13,'')
    if([regex]::Matches($Text,[regex]::Escape($Old)).Count -ne 1){throw "Native reinforcement seam: $Old"}
    $Text.Replace($Old,$New)
}
function Replace-Block([string]$Text,[string]$First,[string]$After,[string]$New){
    $i=$Text.IndexOf($First,[StringComparison]::Ordinal)
    $j=if($i -ge 0){$Text.IndexOf($After,$i+1,[StringComparison]::Ordinal)}else{-1}
    if($i -lt 0 -or $j -le $i){throw "Native reinforcement block: $First"}
    $Text.Substring(0,$i)+$New.Replace([string][char]13,'')+[char]10+$Text.Substring($j)
}
$a='			local choice = this.coopQAAskAboutOpponent(_root,_s,source);'
$b='		catch(e)'
$n=@'
			local codec=this.new("scripts/coop_encounter_snapshot");
			local view=codec.decode(_root.coopNativeEncounterSnapshot());
			if (view == null) return false;
			__MAP_HOLD__
			if (_s.Role == "party_A")
			{
				if (source.Revision == null)
				{
					local answer=_root.coopNativePublishNpcEntityStream(source.Wire);
					if (answer.slice(0,7) == "QUEUED:") source.Revision=answer.slice(7);
					return false;
				}
				if (_root.coopNativeNpcEntityStreamAckedRevision() != source.Revision) return false;
				local xy=source.NPC.getTile().Coords;
				local gate=this.new("scripts/coop_world_combat_admission");
				local q={Encounters=view,Role=_s.Role,AttackerTile=localTile,Opponent=source.NPC,
					ExpectedOpponent=source.HostID,ExpectedX=xy.X,ExpectedY=xy.Y,
					JoinEncounter=null,AlliedConsent=false,EntryAllowed=true,AllyTile=null};
				local checked=gate.check(q);
				local answer=checked.Why == "initial" && !checked.Together
					? _root.coopNativeAdmitVerifiedHostWorldEncounter(source.HostID) : "REJECT";
				if (answer.find("ADMITTED:") != 0 || _root.coopNativeAdmitVerifiedHostWorldEncounter(source.HostID) != "REJECT")
					throw "LIVE_REINFORCE_QA_HOST_ADMISSION";
			}
			else
			{
				if (view.A.Id == "0") return false;
				if (!this.isVisible() || view.A.Opponent != source.HostID || !source.Marker.isAlive())
					throw "LIVE_REINFORCE_QA_WRONG_WORLD_TARGET";
				if (!("JoinIntent" in source))
				{
					source.JoinIntent <- this.new("scripts/coop_guest_world_attack");
					if (!source.JoinIntent.select({Role=_s.Role,Marker=source.Marker,LocalMarkerId=source.Marker.getID(),
						View=view,VerifiedHostile=true,HostOpponent=source.HostID,Reinforce=true},this.Time))
						throw "LIVE_REINFORCE_QA_SELECTION";
				}
				local status=source.JoinIntent.update(_root,this.World,this.Time,this.getPlayer());
				if (status == "expired" || status == "changed") throw "LIVE_REINFORCE_QA_INTENT_"+status;
				if (status != "assigned") return false;
				this.logInfo("COOP_LIVE_REINFORCE_QA_FROM_MAP opponent="+source.HostID);
			}
			source.Done=true;
			return true;
		}
'@
$hold=if($VisibleNotice){
@"
if (!("CoopMapShowAt" in source)) source.CoopMapShowAt <- this.Time.getRealTimeF();
			if (this.Time.getRealTimeF()-source.CoopMapShowAt < 8.0) return false;
"@
}else{''}
$w=Replace-Block $w $a $b ($n.Replace('__MAP_HOLD__',$hold))
$a=@'
		if (view == null || view.B.Id == "0") return; // wait for signed assignment
		if (view.A.Id != view.B.Id || view.A.Entry != 1 || view.B.Entry != 0 ||
			view.A.Authority != "party_B" || view.B.Authority != "party_B" ||
			view.A.Opponent != src.HostID || view.B.Opponent != src.HostID)
			throw "DYNAMIC_QA_SCOPE_MISMATCH";
'@
$b=@'
		if (view == null || view.A.Id == "0" || (_s.Role == "party_B" && view.B.Id == "0")) return;
		if (view.A.Opponent != src.HostID || view.A.Authority != "party_A" ||
			(_s.Role == "party_B" && (view.B.Id != view.A.Id || view.B.Entry != 2 ||
				view.B.Opponent != src.HostID))) throw "LIVE_REINFORCE_QA_SCOPE";
'@
$w=Replace-Exact $w $a $b
$w=Replace-Exact $w 'Encounter=view.B.Id, Opponent=src.HostID, Noted=false' 'Encounter=view.A.Id, Opponent=src.HostID, Noted=false, Source=src'
$c=Replace-Exact $c 'for (local side = 0; side < 2; side = ++side)' 'for (local side = 0; side < 1; side = ++side)'
$a='    function generate()'
$n=@'
    function addGuestAtVerifiedEdge( _layout, _turns )
    {
        if (_layout == null || _layout.Placements.len() != 4 || this.m.Rows.len() != 3) return false;
        local kit=this.new("scripts/coop_tactical_starter_kit");
        if (!kit.configure()) return false;
        foreach (where in _layout.Placements)
        {
            local row=this.m.Plan.B[where.Slot-1], x=where.X, y=where.Y;
            local actor=this.Tactical.spawnEntity("scripts/entity/tactical/player",x,y-x/2);
            actor.setFaction(this.Const.Faction.Player);
            actor.setScenarioValues();
            actor.setName(row.name);
            local worn=kit.apply(actor,row.items);
            local projection=this.new("scripts/coop_tactical_vitals_projection");
            if (worn == null || projection.apply(actor,row) == null || !actor.isPlacedOnMap() ||
                actor.getTile().ID != where.Tile) return false;
            if (_turns.findEntityByID(_turns.m.AllEntities,actor.getID()) == null) _turns.addEntity(actor);
            if (_turns.findEntityByID(_turns.m.AllEntities,actor.getID()) == null) return false;
            this.m.Rows.push({Company="party_B",Slot=where.Slot,NameHex=row.nameHex,WorldActorId=row.id,Kit=worn,Actor=actor});
        }
        return this.m.Rows.len() == 7;
    },

    function generate()
'@
$c=Replace-Exact $c $a $n
$a='		if (this.m.Scenario != null && "CoopScopedNative" in root)'
$b='		local isCampaignQA = this.m.Scenario != null && "CoopQACampaignEncounter" in root;'
$n=@'
		if (this.m.Scenario != null && "CoopScopedNative" in root)
		{
			local state=root.CoopScopedNative, turns=this.Tactical.TurnSequenceBar;
			local actor=turns.getActiveEntity(), scene=this.m.Scenario, rows=scene.getQARows(), foe=scene.getQAEnemy();
			this.setInputLocked(true);
			if (actor != null && !state.Noted)
			{
				if (this.World.State.isVisible() || rows.len() != 3 || actor != rows[0].Actor ||
					foe == null || !foe.isAlive() || this.Tactical.getNavigator().isTravelling(actor))
					throw "LIVE_REINFORCE_QA_UNSAFE_OPENING";
				local codec=this.new("scripts/coop_encounter_snapshot"), view=codec.decode(root.coopNativeEncounterSnapshot());
				if (view == null || view.A.Id != state.Encounter || view.A.Opponent != state.Opponent) return;
				if (state.Role == "party_A" && view.B.Id == "0")
				{
					if (!("Alone" in state))
					{
						state.Alone <- true;
						this.logInfo("COOP_LIVE_REINFORCE_QA_HOST_ACTIVE opponent="+view.A.Opponent);
					}
					local intent=root.coopNativeTakeGuestWorldEncounter();
					if (intent == "UNAVAILABLE") return;
					local world=codec.pieces(root.coopNativeWorldSnapshot(),59), f=codec.pieces(intent,59);
					local bpos=world.len() == 6 && world[4].find("B=") == 0
						? this.new("scripts/coop_world_sync").parsePair(world[4].slice(2)) : null;
					local enemy=state.Source.NPC, xy=enemy.getTile().Coords;
					if (bpos == null || f.len() != 8 || f[3] != "opponent="+state.Opponent ||
						f[4] != "x="+xy.X || f[5] != "y="+xy.Y || f[6] != "join="+state.Encounter)
						throw "LIVE_REINFORCE_QA_SIGNED_TARGET";
					local q={Encounters=view,Role="party_B",AttackerTile=this.World.getTile(bpos.X,bpos.Y),Opponent=enemy,
						ExpectedOpponent=state.Opponent,ExpectedX=xy.X,ExpectedY=xy.Y,
						JoinEncounter=state.Encounter,AlliedConsent=true,EntryAllowed=true,AllyTile=null};
					local inspect=this.new("scripts/coop_world_combat_admission").check(q);
					local dx=bpos.X-xy.X, dy=bpos.Y-xy.Y, ax=dx<0?-dx:dx, ay=dy<0?-dy:dy;
					local edge=dx != 0 && ax >= ay ? (dx < 0 ? "west" : "east") : (dy < 0 ? "north" : "south");
					if (inspect.Why != "reinforcement" ||
						root.coopNativeDecideGuestWorldEncounter("reinforce-"+edge+"|"+intent) != "REINFORCED:"+state.Encounter)
						throw "LIVE_REINFORCE_QA_DECISION_"+inspect.Why;
					return;
				}
				if (view.B.Id != view.A.Id || view.B.Opponent != view.A.Opponent || view.B.Entry != 2 ||
					view.B.Authority != "party_A") throw "LIVE_REINFORCE_QA_SCOPE_AFTER";
				local before=""+actor.getTile().ID+","+actor.getHitpoints()+","+foe.getHitpoints()+","+actor.getActionPoints();
				local planner=this.new("scripts/coop_reinforcement_deployment");
				local layout=planner.plan({Assignment=state.Encounter,ActiveEncounter=state.Encounter,Epoch="1",
					Company="party_B",Edge=view.B.Edge,Slots=[1,2,3,4],SafeBoundary=true,Arena=false,Completed=false,AlreadyPresent=false},
					this.Tactical,this.Const);
				if (layout == null || !scene.addGuestAtVerifiedEdge(layout,turns)) throw "LIVE_REINFORCE_QA_DEPLOY";
				local after=""+actor.getTile().ID+","+actor.getHitpoints()+","+foe.getHitpoints()+","+actor.getActionPoints();
				if (before != after || actor != turns.getActiveEntity() || rows.len() != 7)
					throw "LIVE_REINFORCE_QA_EXISTING_STATE";
				if(state.Role=="party_A")
				{
					this.Tactical.EventLog.log("Союзный отряд вступил в бой.");
					__VISIBLE_NOTICE__
					this.logInfo("COOP_LIVE_REINFORCE_QA_NOTICE role="+state.Role+" encounter="+state.Encounter);
				}
				state.Noted=true;
				this.logInfo("COOP_LIVE_REINFORCE_QA_DEPLOYED role="+state.Role+" opponent="+state.Opponent+" "+layout.Receipt);
			}
			this.setInputLocked(true);
			this.Tactical.CameraDirector.update();
			this.Tactical.getCamera().update();
			this.Tactical.update();
			this.updateScene();
			return;
		}
'@
$banner=if($VisibleNotice){'this.m.TacticalScreen.m.JSHandle.asyncCall("coopFlashNotice","reinforce");'}else{''}
$t=Replace-Block $t $a $b ($n.Replace('__VISIBLE_NOTICE__',$banner))
[IO.File]::WriteAllText($wf,$w)
[IO.File]::WriteAllText($tf,$t)
[IO.File]::WriteAllText($cf,$c)
