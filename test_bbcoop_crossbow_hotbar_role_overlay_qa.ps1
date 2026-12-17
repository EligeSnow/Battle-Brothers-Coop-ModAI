[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only an existing isolated generated BB role is permitted.'
}
$f=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\tactical_state.nut')
for($n=$f;$n;$n=if($n -is [IO.FileInfo]){$n.Directory}else{$n.Parent}){
    if($n.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected BB test path.'}
}
$s=[IO.File]::ReadAllText($f.FullName).Replace([string][char]13,'')
$a=@'
		this.Tactical.TurnSequenceBar.updateEntity(_action.Order.Query.Actor.getID());
		this.logInfo("COOP_PREVIEW_KIT_COMMITTED kind="+_action.Kind+" owner="+_action.Order.Query.Owner);
'@
$b=@'
		this.Tactical.TurnSequenceBar.updateEntity(_action.Order.Query.Actor.getID());
		if (skill == "actives.shoot_bolt" || _action.Kind == "reload")
		{
			local actor=_action.Order.Query.Actor, bar=this.Tactical.TurnSequenceBar;
			local shot=skill == "actives.shoot_bolt";
			local weapon=actor.getItems().getItemAtSlot(this.Const.ItemSlot.Mainhand);
			local skills=bar.convertEntitySkillsToUIData(actor), fire=null, reload=null;
			foreach (row in skills)
			{
				if (row.id == "actives.shoot_bolt") fire=row;
				if (row.id == "actives.reload_bolt") reload=row;
			}
			local role=this.getroottable().coopNativeLocalPartyId(), owner=_action.Order.Query.Owner;
			local nativeFire=actor.getSkills().getSkillByID("actives.shoot_bolt");
			local nativeReload=actor.getSkills().getSkillByID("actives.reload_bolt");
			if (weapon == null || weapon.isLoaded() == shot || nativeFire == null ||
				(shot && (nativeFire.isUsable() || nativeReload == null)) || (!shot && nativeReload != null))
				throw "BB_COOP_CROSSBOW_NATIVE_STATE_MISMATCH";
			if (role == owner)
			{
				if (fire == null || (shot && (fire.isUsable || reload == null)) || (!shot && reload != null))
					throw "BB_COOP_CROSSBOW_NATIVE_HOTBAR_MISMATCH";
			}
			else if (skills.len() != 0) throw "BB_COOP_CROSSBOW_NATIVE_OWNERSHIP_MISMATCH";
			this.logInfo("BB_COOP_CROSSBOW_NATIVE_HOTBAR role="+role+
				" owner="+owner+" shot="+(shot ? 1 : 0)+" loaded="+(weapon.isLoaded() ? 1 : 0)+
				" localUI="+(role == owner ? 1 : 0)+" usable="+(fire != null && fire.isUsable ? 1 : 0)+
				" reload="+(reload == null ? 0 : 1)+" nativeReload="+(nativeReload == null ? 0 : 1));
		}
		this.logInfo("COOP_PREVIEW_KIT_COMMITTED kind="+_action.Kind+" owner="+_action.Order.Query.Owner);
'@
$a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
if($s.Contains('BB_COOP_CROSSBOW_NATIVE_HOTBAR') -or
   [regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){
    throw 'Missing or duplicate native crossbow hotbar regression seam.'
}
$s=$s.Replace($a,$b)
[IO.File]::WriteAllText($f.FullName,$s)
'BB_COOP_CROSSBOW_HOTBAR_ROLE_STAGE=PASS native_skills_projection'
