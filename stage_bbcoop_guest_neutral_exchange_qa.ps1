[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$DryRun,[switch]$PreviewCancel,[ValidateSet("Accept","Decline","Enter","Move","StockMove","ReturnRout","ReturnVictory","ReturnReenter","PlayerEdge","GuestCompanyEdge","GuestCompanyContinue","BothCompaniesWithdraw")][string]$ConsentCase)
$ErrorActionPreference='Stop'
if($ConsentCase -and $PreviewCancel){throw 'Consent pilot and preview cancellation must stay separate'}
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if($r.FullName -cnotmatch '^C:\\Games\\Battle Brothers Co-op GUI regression [a-f0-9]{32}\\local\\coop-campaign-1\.5\.0\.15-build\\role-qa\\[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}\\mod$'){throw 'Not a two-role isolated v9 test'}
function Plain($p){for($i=$p;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected guest Ctrl test path'}}}
$f=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\world_state.nut')
$dll=Get-Item -LiteralPath (Join-Path $r.Parent.FullName 'bb-coop-bridge.dll')
$buildFolder=if($ConsentCase -eq 'BothCompaniesWithdraw'){'host-withdrawal-continuation-network-qa'}elseif($ConsentCase){'guest-neutral-consent-transport-qa'}else{'guest-neutral-channel-qa'}
$source=Get-Item -LiteralPath (Join-Path (Split-Path -Parent $PSScriptRoot) ("coop-campaign-1.5.0.15-build\$buildFolder\Release\bb-coop-bridge.dll"))
$module=Get-Item -LiteralPath (Join-Path $PSScriptRoot 'src\scripts\coop_guest_neutral_nomination.nut')
foreach($o in $f,$dll,$source,$module){Plain $o}
$sha=if($ConsentCase -eq 'BothCompaniesWithdraw'){'A91B39CA29361A13975E5000C19729345F5E0EC64A2CD1163C3F051A95DFFE15'}elseif($ConsentCase){'CB354CA499A7D6F6047D0A1FE5E2CBC14CC3D7B516F9B9C63F0105FD5D8518FD'}else{'6BE59BA4E2DC34ACD70F89522B0091FA5FB94114DCA5562BBE0D4319F20739AB'}
if((Get-FileHash -LiteralPath $source.FullName).Hash -cne $sha){throw 'Not the tested native channel binary'}
$roleBuild=(Join-Path $r.Parent.Parent.Parent.FullName 'bb-coop-bridge.dll')
if((Get-FileHash -LiteralPath $dll.FullName).Hash -cne (Get-FileHash -LiteralPath $roleBuild).Hash){throw 'Generated role already has a differing bridge'}
$moduleTarget=Join-Path $r.FullName 'scripts\coop_guest_neutral_nomination.nut'
if(Test-Path -LiteralPath $moduleTarget){throw 'Nomination already staged'}
$w=[IO.File]::ReadAllText($f.FullName).Replace([string][char]13,'')
function Change($a,$b){
 $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
 if([regex]::Matches($script:w,[regex]::Escape($a)).Count -ne 1){throw "Missing exact live QA seam: $a"}
 $script:w=$script:w.Replace($a,$b)
}
Change 'this.coopUpdateLiveWanderers(rootCold);' @'
this.coopUpdateLiveWanderers(rootCold);
		this.coopQAGuestNeutralExchange(rootCold);
'@
Change 'function coopUpdateLiveWanderers( _root )' @'
function coopQAGuestNeutralExchange(_root)
	{
		local root=this.getroottable();
		if ("CoopQAGuestNeutralPreview" in root && root.CoopQAGuestNeutralPreview!=null)
		{
			local p=root.CoopQAGuestNeutralPreview;
			local now=this.Time.getRealTimeF();
			if (p.Phase==0 && this.m.CombatDialog.isVisible() && !this.m.CombatDialog.isAnimating())
			{
				this.logInfo("BB_GUEST_CTRL_QA_COMBAT_PREVIEW_VISIBLE id="+p.Id);
				p.Phase=1;
				this.combat_dialog_module_onCancelPressed();
			}
			else if (p.Phase==1 && !this.m.CombatDialog.isVisible() && !this.m.CombatDialog.isAnimating())
			{
				local state=this.new("scripts/coop_encounter_snapshot").decode(root.coopNativeEncounterSnapshot());
				if(state==null || state.A.Id!="0" || state.B.Id!="0" || p.Faction.getPlayerRelation()!=p.Relation ||
					root.coopNativeWorldPhase()!="WORLD" || this.m.CombatProperties!=null)
					throw "BB_GUEST_CTRL_QA_CANCEL_CHANGED_STATE";
				root.CoopQAGuestNeutralPreview=null;
				this.logInfo("BB_GUEST_CTRL_QA_COMBAT_PREVIEW_CANCELLED id="+p.Id+" relationUnchanged=true noEncounter=true");
			}
			else if(now-p.At>12.0) throw "BB_GUEST_CTRL_QA_COMBAT_PREVIEW_TIMEOUT";
			return;
		}
		if (!("CoopScopedNative" in _root) || _root.CoopScopedNative==null ||
			!("Returned" in _root.CoopScopedNative) || !_root.CoopScopedNative.Returned ||
			!("Checkpoint" in _root.CoopScopedNative) || _root.CoopScopedNative.Checkpoint==null ||
			!_root.CoopScopedNative.Checkpoint.Done || this.m.CoopLiveWanderers==null ||
			!("CoopLiveApplicationMux" in _root) || !_root.CoopLiveApplicationMux.ready()) return;
		if (!("CoopQAGuestNeutralExchange" in _root))
			_root.CoopQAGuestNeutralExchange <- this.new("scripts/coop_guest_neutral_nomination");
		local q=_root.CoopQAGuestNeutralExchange, now=this.Time.getRealTimeF(), w=this.World;
		if (_root.coopNativeLocalPartyId()=="party_A" &&
			q.poll(_root,this,w,this.m.CoopLiveWanderers,now,true))
		{
			// Paired QA stops at candidate receipt. No launch, relation, or world edits.
			local found=q.take(_root,this,w,this.m.CoopLiveWanderers,now,true);
			if (found==null) throw "BB_GUEST_CTRL_QA_NOMINATION_DROPPED_BEFORE_RECEIPT";
			this.logInfo("BB_GUEST_CTRL_QA_HOST_RECEIVED id="+found.NPC.getID()+
				" tile="+found.Tile.Coords.X+","+found.Tile.Coords.Y+" seq="+found.Sequence);
			if (__PREVIEW_CANCEL__)
			{
				local n=found.NPC, fid=n.getFaction(), faction=w.FactionManager.getFaction(fid);
				local source=n.getTroops(), entities=[];
				if(faction==null || fid<=0 || fid>=32 || typeof source!="array" ||
					source.len()<1 || source.len()>24 || this.m.CombatProperties!=null)
					throw "BB_GUEST_CTRL_QA_UNSAFE_PREVIEW_INPUT";
				foreach(t in source)
				{
					if(typeof t!="table" || !("ID" in t) || t.ID<0 || t.ID>=this.Const.EntityType.len() ||
						!("Variant" in t) || ("Callback" in t && t.Callback!=null))
						throw "BB_GUEST_CTRL_QA_INVALID_PREVIEW_TROOP";
					local item=clone t;
					if ("Faction" in item) item.Faction=fid; else item.Faction<-fid;
					entities.push(item);
				}
				local native=this.Const.Tactical.CombatInfo.getClone();
				native.Entities=entities;
				native.AllyBanners=[w.Assets.getBanner()];
				native.EnemyBanners=[n.getBanner()];
				native.TemporaryEnemies=[fid];
				native.Tile=found.Tile;
				_root.CoopQAGuestNeutralPreview <- {Id=n.getID(),Faction=faction,Relation=faction.getPlayerRelation(),
					Encounter=_root.coopNativeEncounterSnapshot(),Phase=0,At=now};
				this.m.CombatProperties=native;
				this.showCombatDialog(true,true,false,native,found.Tile.Pos);
			}
		}
	}

	function coopUpdateLiveWanderers( _root )
'@
$a='if (!isEscorting && entity.isAttackable() && entity.getVisibilityMult() != 0 && !entity.isHiddenToPlayer() && (!entity.isAlliedWith(this.m.Player) || forceAttack))'
$b=@'
local root=this.getroottable();
							if (forceAttack && !isEscorting && "CoopQAGuestNeutralExchange" in root &&
								root.CoopQAGuestNeutralExchange.send(root,this,this.World,this.m.CoopLiveWanderers,_mouse,entity,true))
							{
								this.logInfo("BB_GUEST_CTRL_QA_GUEST_QUEUED "+root.CoopQAGuestNeutralExchange.m.LastSent.Wire);
								return true;
							}
							__STOCK_CONDITION__
'@
Change $a ($b.Replace('__STOCK_CONDITION__',$a))
$w=$w.Replace('__PREVIEW_CANCEL__',$(if($PreviewCancel){'true'}else{'false'}))
if($PreviewCancel){
 $anchor='function combat_dialog_module_onEngagePressed()'
 $guard=@"
function combat_dialog_module_onEngagePressed()
	{
		local root=this.getroottable();
		if ("CoopQAGuestNeutralPreview" in root && root.CoopQAGuestNeutralPreview!=null) return;
"@
 Change ($anchor+"`n`t{") $guard
}
if($ConsentCase){
 $required=@('coop_guest_neutral_world_pilot.nut','coop_guest_neutral_inbox.nut','coop_world_plan_inbox.nut',
    'coop_guest_neutral_roster_pair.nut','coop_guest_neutral_exchange.nut','coop_guest_neutral_field_offer.nut',
    'coop_guest_neutral_admission.nut','coop_guest_neutral_reservation.nut','coop_guest_neutral_consent_wire.nut',
    'coop_neutral_field_scene_plan.nut')
 $files=foreach($leaf in $required){
   $from=Get-Item -LiteralPath (Join-Path $PSScriptRoot "src\scripts\$leaf")
   Plain $from
   $to=Join-Path $r.FullName "scripts\$leaf"
   if(Test-Path -LiteralPath $to){throw "Duplicate pilot overlay module: $leaf"}
   @{From=$from.FullName;To=$to}
 }
 $anchor='local q=_root.CoopQAGuestNeutralExchange, now=this.Time.getRealTimeF(), w=this.World;'
 $pilot=$anchor+[Environment]::NewLine+'        this.coopQAGuestNeutralConsent(_root,q,now);'+[Environment]::NewLine+'        return;'
 Change $anchor $pilot
 if($r.Parent.Name -cmatch '-B-'){
   # If the shared reader is installed, an inactive world means no read, never a direct fallback.
   Change 'local doc=_root.coopNativeNextNpcEntityStream();' 'local doc="CoopWorldPlanInbox" in _root ? _root.CoopWorldPlanInbox.take(_root,"LOCATION_PLAN1",this.Time.getRealTimeF()) : _root.coopNativeNextNpcEntityStream();'
   Change 'local message = root.coopNativeNextNpcEntityStream();' 'local message = "CoopWorldPlanInbox" in root ? root.CoopWorldPlanInbox.take(root,"NPC_STREAM",this.Time.getRealTimeF()) : root.coopNativeNextNpcEntityStream();'
 }
 if($r.Parent.Name -cmatch '-B-'){
   $ctrlAnchor='if (q.Stage>=3 || now<q.Next) return;'
   Change $ctrlAnchor 'if (q.Stage>=2 || now<q.Next) return;'
 }
 $inject='function coopQAGuestNeutralConsent(root,nom,now)
	{
		if(!("CoopQAGuestNeutralPilot" in root))
		{
			local pilot=this.new("scripts/coop_guest_neutral_world_pilot");
			if(!pilot.configure(root,nom,this.Const.World.Spawn.Troops,true))
				throw "BB_GUEST_CTRL_QA_CONSENT_CONFIG_FAILED";
			root.CoopQAGuestNeutralPilot<-pilot;
			if(root.coopNativeLocalPartyId()=="party_B")
			{
				if("CoopWorldPlanInbox" in root) throw "BB_GUEST_CTRL_QA_DUPLICATE_WORLD_READER";
				root.CoopWorldPlanInbox<-pilot.m.Plans;
			}
			this.logInfo("BB_GUEST_CTRL_QA_CONSENT_ARMED role="+root.coopNativeLocalPartyId());
		}
		local qa=root.CoopQAGuestNeutralPilot, role=root.coopNativeLocalPartyId();
		if("CoopQAGuestNeutralStockDialog" in root && root.CoopQAGuestNeutralStockDialog!=null)
		{
			local d=root.CoopQAGuestNeutralStockDialog;
			if(now-d.At>5.0) throw "BB_GUEST_CTRL_QA_STOCK_DIALOG_NOT_SHOWN";
			if(this.DialogScreen.isVisible() && !this.DialogScreen.isAnimating())
			{
				this.logInfo("BB_GUEST_CTRL_QA_STOCK_DIALOG_VISIBLE role="+role+" serial="+d.Serial);
				root.CoopQAGuestNeutralStockDialog=null;
				if(role=="party_A" || __GUEST_ACCEPT__) d.Yes(); else d.No();
				this.onDialogHidden();
			}
			return;
		}
		local promptReady=!this.isInLoadingScreen() && !this.m.MenuStack.hasBacksteps() &&
			!this.DialogScreen.isVisible() && !this.DialogScreen.isAnimating();
		local report=function(msg){this.logInfo(msg);}.bindenv(this);
		local e=qa.tick(this,this.World,this.m.CoopLiveWanderers,now,promptReady,report);
		if(e==null) return;
		this.logInfo("BB_GUEST_CTRL_QA_CONSENT_STEP role="+role+" serial="+e.Serial+" opponent="+e.Opponent+" status="+e.Status);
		if(e.Status=="dialog")
		{
			local serial=e.Serial;
			local yes=function(){
				if(!qa.answer(serial,true,this.Time.getRealTimeF())) throw "BB_GUEST_CTRL_QA_STOCK_YES_REFUSED";
			}.bindenv(this);
			local no=function(){
				if(!qa.answer(serial,false,this.Time.getRealTimeF())) throw "BB_GUEST_CTRL_QA_STOCK_NO_REFUSED";
			}.bindenv(this);
			local d={Serial=serial,At=now,Yes=yes,No=no};
			if("CoopQAGuestNeutralStockDialog" in root) root.CoopQAGuestNeutralStockDialog=d;
			else root.CoopQAGuestNeutralStockDialog<-d;
			this.showDialogPopup("Co-op neutral patrol", "Confirm attack against "+e.Troops+" patrol members?",yes,no);
		}
		else if(e.Status=="admitted")
		{
			this.logInfo("BB_GUEST_CTRL_QA_CONSENT_ADMITTED role="+role+" id="+e.Encounter+" opponent="+e.Opponent);
			if(this.m.CombatProperties!=null) throw "BB_GUEST_CTRL_QA_UNEXPECTED_LOCAL_BATTLE";
		}
		else if(e.Status=="declined")
		{
			local view=this.new("scripts/coop_encounter_snapshot").decode(root.coopNativeEncounterSnapshot());
			if(view==null || view.A.Id!="0" || view.B.Id!="0" || this.m.CombatProperties!=null)
				throw "BB_GUEST_CTRL_QA_DECLINED_OPENED_BATTLE";
			this.logInfo("BB_GUEST_CTRL_QA_CONSENT_DECLINED role="+role+" noEncounter=true");
		}
	}

	function coopUpdateLiveWanderers( _root )'
 $inject=$inject.Replace('__GUEST_ACCEPT__',$(if($ConsentCase -in @('Accept','Enter','Move','StockMove','ReturnRout','ReturnVictory','ReturnReenter','PlayerEdge','GuestCompanyEdge','GuestCompanyContinue','BothCompaniesWithdraw')){'true'}else{'false'}))
 Change 'function coopUpdateLiveWanderers( _root )' $inject
}
if(!$DryRun){
 foreach($file in $files){[IO.File]::Copy($file.From,$file.To,$false)}
 [IO.File]::Copy($source.FullName,$dll.FullName,$true)
 [IO.File]::Copy($module.FullName,$moduleTarget,$false)
 [IO.File]::WriteAllText($f.FullName,$w)
 if($ConsentCase -in @('Enter','Move','StockMove','ReturnRout','ReturnVictory','ReturnReenter','PlayerEdge','GuestCompanyEdge','GuestCompanyContinue','BothCompaniesWithdraw')){
     & (Join-Path $PSScriptRoot 'stage_bbcoop_guest_neutral_field_entry_qa.ps1') -Mod $r.FullName -MoveProbe:($ConsentCase -ne 'Enter') -StockInitiative:($ConsentCase -in @('StockMove','ReturnRout','ReturnVictory','ReturnReenter')) -ReturnRout:($ConsentCase -eq 'ReturnRout') -ReturnVictory:($ConsentCase -eq 'ReturnVictory') -ReturnReenter:($ConsentCase -eq 'ReturnReenter') -PlayerEdge:($ConsentCase -eq 'PlayerEdge') -GuestCompanyEdge:($ConsentCase -eq 'GuestCompanyEdge') -GuestCompanyContinue:($ConsentCase -eq 'GuestCompanyContinue') -BothCompaniesWithdraw:($ConsentCase -eq 'BothCompaniesWithdraw')
 }
}
'BB_GUEST_CTRL_QA_EXCHANGE_STAGE=PASS dry='+[bool]$DryRun
