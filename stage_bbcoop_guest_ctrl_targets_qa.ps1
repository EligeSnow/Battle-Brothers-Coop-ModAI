[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$DryRun)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if($r.FullName -cnotmatch '^C:\\Games\\Battle Brothers Co-op GUI regression [a-f0-9]{32}\\local\\coop-campaign-1\.5\.0\.15-build\\role-qa\\[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}\\mod$'){throw 'Not a disposable v9 role'}
if($r.Parent.Name -cnotmatch '-B-'){return}
$f=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\world_state.nut')
for($i=$f;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected guest Ctrl test path'}}
$w=[IO.File]::ReadAllText($f.FullName)
$a='this.coopUpdateLiveWanderers(rootCold);'
$b=@'
this.coopUpdateLiveWanderers(rootCold);
		this.coopQAGuestCtrlTargets(rootCold);
'@
$signature='function coopUpdateLiveWanderers( _root )'
$method=@'
function coopQAGuestCtrlPixel(_target)
	{
		local cam=this.World.getCamera(), pos=_target.getPos(), mode=this.Settings.getVideoMode();
		local origin=cam.screenToWorld(0,0), right=cam.screenToWorld(100,0), down=cam.screenToWorld(0,100);
		local ax=(right.X-origin.X)/100.0, ay=(right.Y-origin.Y)/100.0;
		local bx=(down.X-origin.X)/100.0, by=(down.Y-origin.Y)/100.0, d=ax*by-ay*bx;
		if (d==0) return null;
		local rx=pos.X-origin.X, ry=pos.Y-origin.Y;
		local x=((rx*by-ry*bx)/d).tointeger(), y=((ax*ry-ay*rx)/d).tointeger();
		foreach (dy in [0,-1,1,-2,2,-4,4,-8,8]) foreach (dx in [0,-1,1,-2,2,-4,4,-8,8])
		{
			local xx=x+dx, yy=y+dy, seen=false, conflict=false;
			if (xx<4 || yy<4 || xx>=mode.Width-4 || yy>=mode.Height-4) continue;
			foreach (e in this.World.getAllEntitiesAndOneLocationAtPos(cam.screenToWorld(xx,yy),1.0))
			{
				if(e.getID()==_target.getID()) seen=true;
				else if(e.getID()!=this.getPlayer().getID() && e.isAttackable()) conflict=true;
			}
			if(seen && !conflict) return {X=xx,Y=yy};
		}
		return null;
	}

	function coopQAGuestCtrlTargets(_root)
	{
		if (_root.coopNativeLocalPartyId()!="party_B" || _root.coopNativePeerLink()!="LIVE" ||
			!this.coopLivePreviewWorld(_root) || !this.isVisible() || this.isInLoadingScreen() ||
			this.m.MenuStack.hasBacksteps() || this.World.Contracts.getActiveContract()!=null ||
			this.m.CoopWorldSync==null || this.m.CoopLiveWanderers==null) return;
		if (!("CoopScopedNative" in _root) || _root.CoopScopedNative==null ||
			!("Returned" in _root.CoopScopedNative) || !_root.CoopScopedNative.Returned ||
			!("Checkpoint" in _root.CoopScopedNative) || _root.CoopScopedNative.Checkpoint==null ||
			!_root.CoopScopedNative.Checkpoint.Done) return;
		local now=this.Time.getRealTimeF(), player=this.getPlayer(), w=this.World;
		if (!("CoopQAGuestCtrl" in _root))
			_root.CoopQAGuestCtrl<-{Stage=0,Next=now,Native=null,Start=now};
		local q=_root.CoopQAGuestCtrl;
		if (q.Stage>=3 || now<q.Next) return;
		if (now-q.Start>60.0){q.Stage=3;throw "BB_GUEST_CTRL_TIMEOUT";}
		q.Next=now+0.5;
		local target=null, kind=["other-player","mirrored-neutral","local-neutral"][q.Stage];
		if(q.Stage==0) target=this.m.CoopWorldSync.getRemoteEntity();
		else if(q.Stage==1)
		{
			foreach(id,e in this.m.CoopLiveWanderers.m.Markers)
				if(e!=null && e.isAlive() && e.getObservationFamily()==4){target=e;break;}
		}
		else
		{
			if(q.Native==null)
			{
				local f=null;
				foreach(fr in w.FactionManager.getFactions())
					if(fr!=null && fr.getType()==this.Const.FactionType.NobleHouse && w.FactionManager.isAlliedWithPlayer(fr.getID()))
						{f=fr;break;}
				if(f==null) throw "BB_GUEST_CTRL_NO_ALLIED_FACTION";
				local foot=this.Const.World.Spawn.Troops.Footman, template=[{Cost=40,MovementSpeedMult=1.0,
					VisibilityMult=1.0,VisionMult=1.0,Body="figure_noble_01",Troops=[{Type=foot,Num=2}]}];
				q.Native=f.spawnEntity(player.getTile(),"QA local neutral",false,template,40);
				if(q.Native==null) throw "BB_GUEST_CTRL_LOCAL_FIXTURE_NOT_SPAWNED";
				q.Native.setDiscovered(true);
				q.Native.getController().getBehavior(this.Const.World.AI.Behavior.ID.Attack).setEnabled(false);
				q.Native.stun(20.0);
				q.Next=now+1.5;
				return;
			}
			target=q.Native;
			if(!target.isAlliedWith(player) || !target.isAttackable() || target.isHiddenToPlayer())
				throw "BB_GUEST_CTRL_LOCAL_FIXTURE_NOT_NEUTRAL";
		}
		if(target==null || !target.isAlive() || target.getTile()==null) return;
		local pixel=this.coopQAGuestCtrlPixel(target);
		if(pixel==null) return;
		local was=this.m.IsForcingAttack, p=player.getPos(), money=w.Assets.getMoney(), key={State=1,
			getState=function(){return this.State;},getKey=function(){return 95;},getModifier=function(){return 0;}};
		local mouse={X=pixel.X,Y=pixel.Y,getID=function(){return 1;},getState=function(){return 1;},
			getX=function(){return this.X;},getY=function(){return this.Y;}};
		local attackable=target.isAttackable(), near=player.getDistanceTo(target)<=this.Const.World.CombatSettings.CombatPlayerDistance;
		if(q.Stage==2 && !near) throw "BB_GUEST_CTRL_STOCK_TARGET_NOT_NEAR";
		try
		{
			this.onKeyInput(key);
			if(!this.m.IsForcingAttack) throw "BB_GUEST_CTRL_NATIVE_KEY_NOT_LATCHED";
			this.onMouseInput(mouse);
		}
		catch(e)
		{
			this.m.IsForcingAttack=was;
			throw e;
		}
		this.m.IsForcingAttack=was;
		local preview=this.m.CombatDialog.isVisible() || this.m.CombatDialog.isAnimating();
		local marked=this.m.AutoAttack!=null;
		if(!preview)
		{
			player.setPath(null);
			player.setDestination(null);
		}
		if(q.Stage<2 && (attackable || preview || marked || w.Assets.getMoney()!=money))
			throw "BB_GUEST_CTRL_MIRROR_UNEXPECTED_ACTION";
		this.logInfo("BB_GUEST_CTRL_TARGET role=party_B type="+kind+" id="+target.getID()+" attackable="+
			attackable+" near="+near+" preview="+preview+" autoAttack="+marked);
		++q.Stage;
		q.Next=now+1.0;
	}

	function coopUpdateLiveWanderers( _root )
'@
foreach($seam in @($a,$signature)){
    if([regex]::Matches($w,[regex]::Escape($seam)).Count -ne 1){throw "Missing unique Ctrl QA seam $seam"}
}
$w=$w.Replace($signature,$method).Replace($a,$b)
if(!$DryRun){[IO.File]::WriteAllText($f.FullName,$w)}
'BB_GUEST_CTRL_QA_STAGED dry='+[bool]$DryRun
