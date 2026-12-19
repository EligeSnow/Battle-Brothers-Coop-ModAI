[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$DryRun)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^\d{8}-\d{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only an isolated Battle Brothers role may receive this diagnostic'
}
function Plain($n){
    for($i=$n;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
        if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected indomitable diagnostic path'}
    }
}
function One($text,$before,$after){
    $before=$before.Replace([string][char]13,'');$after=$after.Replace([string][char]13,'')
    if([regex]::Matches($text,[regex]::Escape($before)).Count -ne 1){throw 'Exact actor damage seam changed'}
    $text.Replace($before,$after)
}
Plain $r
$src=Get-Item -LiteralPath (Join-Path (Split-Path -Parent $PSScriptRoot) 'vanilla-1.5.0.15\scripts\entity\tactical\actor.nut')
Plain $src
if((Get-FileHash -LiteralPath $src.FullName).Hash -cne 'A5B267E742A7BE049E5F270E3FD9E21A7EAD5F5071658842C40A29EBAD3F6DDB'){
    throw 'Unexpected base actor, not staging'
}
$dst=Join-Path $r.FullName 'scripts\entity\tactical\actor.nut'
if(Test-Path -LiteralPath $dst){throw 'An unrelated actor overlay already exists'}
$dir=Split-Path -Parent $dst
for($n=$dir;!(Test-Path -LiteralPath $n);$n=Split-Path -Parent $n){}
Plain (Get-Item -LiteralPath $n)
$c=[IO.File]::ReadAllText($src.FullName).Replace([string][char]13,'')
$before=@'
		local dmgMult = p.DamageReceivedTotalMult;
'@
$after=@'
        local qaIndomitable=_attacker!=null && !_attacker.isPlayerControlled() &&
            this.isPlayerControlled() && _skill!=null && _skill.getID()=="actives.bash" &&
            this.m.Skills.hasSkill("effects.indomitable");
        local qaPlainRegular=qaIndomitable ? _hitInfo.DamageRegular : 0.0;
        local qaPlainArmor=qaIndomitable ? _hitInfo.DamageArmor : 0.0;
		local dmgMult = p.DamageReceivedTotalMult;
'@
$c=One $c $before $after
$before=@'
		_hitInfo.DamageInflictedHitpoints = damage;
		this.m.Skills.onDamageReceived(_attacker, _hitInfo.DamageInflictedHitpoints, _hitInfo.DamageInflictedArmor);
'@
$after=@'
		_hitInfo.DamageInflictedHitpoints = damage;
        if(qaIndomitable)
        {
            this.logInfo("BB_COOP_INDOMITABLE_DMG role="+this.getroottable().coopNativeLocalPartyId()+
                " multiplier="+dmgMult+" hp="+this.getHitpoints()+" incoming="+qaPlainRegular+","+qaPlainArmor+
                " applied="+_hitInfo.DamageRegular+","+_hitInfo.DamageArmor+" loss="+damage+","+
                _hitInfo.DamageInflictedArmor+" part="+_hitInfo.BodyPart+" reduction="+p.DamageRegularReduction+","+
                p.DamageArmorReduction+" other="+p.DamageReceivedRegularMult+","+p.DamageReceivedArmorMult);
        }
		this.m.Skills.onDamageReceived(_attacker, _hitInfo.DamageInflictedHitpoints, _hitInfo.DamageInflictedArmor);
'@
$c=One $c $before $after
if($DryRun){'BB_COOP_INDOMITABLE_TRACE_DRY=PASS no_write';return}
[IO.Directory]::CreateDirectory($dir)|Out-Null
[IO.File]::WriteAllText($dst,$c,[Text.UTF8Encoding]::new($false))
'BB_COOP_INDOMITABLE_TRACE_STAGE=PASS test_only'