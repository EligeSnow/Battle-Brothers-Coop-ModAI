[CmdletBinding()]
param([Parameter(Mandatory)][string]$Stock)
$ErrorActionPreference='Stop'
function Once([string]$value,[string]$a,[string]$b){
    if([regex]::Matches($value,[regex]::Escape($a)).Count -ne 1){throw "Unexpected stock AI seam: $a"}
    $value.Replace($a,$b)
}
$p=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Stock).ProviderPath
if($p.Name -cne 'ai_world_attack.nut' -or ($p.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
   (Get-FileHash -LiteralPath $p.FullName).Hash -cne '6A294073E66C0BFC8E399EEC9047733ACFA003869EA32516B335013683E1659F'){
    throw 'Only the pinned GOG 1.5.0.15 world attack behavior is supported'
}
$s=[IO.File]::ReadAllText($p.FullName).Replace([string][char]13,'')
$s=Once $s 'if (!this.getController().hasKnownOpponent())' @'
local rt=this.getroottable(), guest=null, received=false, canonical=null;
		// Inert unless the authenticated campaign adapter has explicitly
		// installed both the projection provider and defensive contact sink.
		if("CoopGuestDefenseProjection" in rt && "CoopGuestDefenseContact" in rt)
		{
			local f=rt.CoopGuestDefenseProjection(), policy=this.new("scripts/coop_guest_defense_target");
			received=typeof f=="table" && "Marker" in f;
			// Native controller passes its WeakTableRef here. The projection
			// expects exactly the registered world object, as does admission.
			canonical=this.World.getEntityByID(_entity.getID());
			if(received && canonical!=null) guest=policy.inspect(rt,this.World,canonical,f.Marker,f);
		}
		if("CoopGuestDefenseQA" in rt && rt.CoopGuestDefenseQA.Spawn!=null &&
			rt.CoopGuestDefenseQA.Spawn.getID()==_entity.getID() && this.Time.getRealTimeF()>=rt.CoopGuestDefenseQA.ScoreAt)
		{
			rt.CoopGuestDefenseQA.ScoreAt=this.Time.getRealTimeF()+4.0;
			this.logInfo("BB_GUEST_DEFENSE_QA_STOCK_SCORE npc="+_entity.getID()+" candidate="+(guest!=null)+
				" projection="+received+" canonical="+(canonical!=null)+" stockOpponents="+this.getController().hasKnownOpponent());
		}
		if (!this.getController().hasKnownOpponent() && guest==null)
'@
$s=Once $s 'local opponents = this.getController().getKnownOpponents();' @'
local opponents = this.getController().getKnownOpponents();
		if(guest!=null)
		{
			opponents=clone opponents;
			opponents.push({Entity=this.WeakTableRef(guest.Marker),CoopGuest=true});
		}
'@
$s=Once $s 'if (o.Entity.isNull() || !o.Entity.isAlive() || !o.Entity.isAttackable() || !o.Entity.isAttackableByAI() || o.Entity.isLocation() || o.Entity.getStrength() == 0 || o.Entity.getVisibilityMult() == 0)' @'
local coopGuest=guest!=null && "CoopGuest" in o && o.CoopGuest;
			if (o.Entity.isNull() || !o.Entity.isAlive() || (!coopGuest && (!o.Entity.isAttackable() || !o.Entity.isAttackableByAI())) ||
				o.Entity.isLocation() || (!coopGuest && o.Entity.getStrength() == 0) || o.Entity.getVisibilityMult() == 0)
'@
$s=Once $s 'if (!_entity.isAttackableByAI() && !o.Entity.isPlayerControlled())' 'if (!_entity.isAttackableByAI() && !coopGuest && !o.Entity.isPlayerControlled())'
$s=Once $s 'if (o.Entity.isPlayerControlled())' 'if (coopGuest || o.Entity.isPlayerControlled())'
$s=Once $s 'totalEnemyStrength = totalEnemyStrength + o.Entity.getStrength();' @'
local targetStrength=coopGuest?guest.Strength:o.Entity.getStrength();
			totalEnemyStrength = totalEnemyStrength + targetStrength;
'@
$s=Once $s '_entity.getStrength() / o.Entity.getStrength() <= 0.6' '_entity.getStrength() / targetStrength <= 0.6'
$s=Once $s 'score = score * (_entity.getStrength() / o.Entity.getStrength());' 'score = score * (_entity.getStrength() / targetStrength);'
$s=Once $s '_entity.setOrders("Attacking " + this.m.Target.getName());' @'
local remoteTarget="CoopCompanyId" in this.m.Target.m && this.m.Target.m.CoopCompanyId=="party_B";
		local rt=this.getroottable(), canonical=remoteTarget?this.World.getEntityByID(_entity.getID()):null;
		if("CoopGuestDefenseIsHeld" in rt && rt.CoopGuestDefenseIsHeld(this.m.Target)) return true;
		if(remoteTarget)
		{
			local p="CoopGuestDefenseProjection" in rt && "CoopGuestDefenseContact" in rt?
				rt.CoopGuestDefenseProjection():null;
			local policy=this.new("scripts/coop_guest_defense_target");
			if(p==null || !("Marker" in p) || p.Marker==null || p.Marker.getID()!=this.m.Target.getID() ||
				canonical==null || policy.inspect(rt,this.World,canonical,p.Marker,p)==null) return true;
		}
		_entity.setOrders("Attacking " + this.m.Target.getName());
'@
$s=Once $s 'if (this.m.Target.isPlayerControlled())' @'
if(remoteTarget)
			{
				local p=rt.CoopGuestDefenseProjection();
				local policy=this.new("scripts/coop_guest_defense_target");
				if(p!=null && "Marker" in p && p.Marker!=null && p.Marker.getID()==this.m.Target.getID())
				{
					local check=policy.onSelectedContact(rt,this.World,canonical,p.Marker,p);
					if(check!=null) rt.CoopGuestDefenseContact(check);
				}
				// Never fall through to stock local combat or create a battle
				// involving the inert display party as a combatant.
				return true;
			}
			if (this.m.Target.isPlayerControlled())
'@
$s
