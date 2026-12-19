[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$BreakSeedOnGuest,[switch]$DryRun)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^\d{8}-\d{6}-[AB]-[a-f0-9]{8}$' -or $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'The stock AI skill RNG proof may stage only an isolated generated role.'
}
function Plain($f){
    for($i=$f;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
        if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected AI rhythm fixture'}
    }
}
Plain $r
$src=Get-Item -LiteralPath (Join-Path (Split-Path -Parent $PSScriptRoot) 'vanilla-1.5.0.15\scripts\skills\skill.nut')
Plain $src
if((Get-FileHash -LiteralPath $src.FullName).Hash -cne '251EBF71775061D84AADCC445F36C4FC3EEF2447C88F638EE4FC76C9A1CC96D9'){
    throw 'Wrong pinned original base skill script'
}
$stockTo=Join-Path $r.FullName 'scripts\skills\skill.nut'
$timingPacked=Test-Path -LiteralPath $stockTo
if($timingPacked){
    $installedSkill=Get-Item -LiteralPath $stockTo
    Plain $installedSkill
    if($installedSkill.PSIsContainer -or (Get-FileHash -LiteralPath $stockTo).Hash -cne
        'B77157E8104724A17390062C9363990D5393FAE601023E608C2FA0F1C9C73914'){
        throw 'AI rhythm test refuses an unrecognized stock-skill overlay'
    }
}
$dir=Split-Path -Parent $stockTo
if(Test-Path -LiteralPath $dir){Plain (Get-Item -LiteralPath $dir)}
$code=[IO.File]::ReadAllText($src.FullName).Replace([string][char]13,'')
$before='		return this.onUse(user, _targetTile);'
if($timingPacked){
    $code=[IO.File]::ReadAllText($stockTo).Replace([string][char]13,'')
    $before=@"
        local coop=this.getroottable();
        if("CoopStableStockAiWindow" in coop)
            coop.CoopStableStockAiWindow.take(user,this,_targetTile,_forFree);
        return this.onUse(user, _targetTile);
"@.Replace([string][char]13,'')
}
$after=@'
        local coop=this.getroottable();
        if("CoopStableStockAiWindow" in coop)
        {
            local window=coop.CoopStableStockAiWindow;
            if(__JITTER__ && window.m.Role=="party_B" && user.getID()==window.m.Actor.getID() &&
                this.getID()=="actives.bash")
            {
                this.Math.rand(1,100);
                this.logInfo("BB_COOP_STOCK_AI_ACTION_TEST_JITTER role=party_B epoch="+window.m.Epoch);
            }
            window.take(user,this,_targetTile,_forFree);
        }
        return this.onUse(user, _targetTile);
'@.Replace([string][char]13,'').Replace('__JITTER__',$(if($BreakSeedOnGuest){'true'}else{'false'}))
if([regex]::Matches($code,[regex]::Escape($before)).Count -ne 1){throw 'Pinned stock skill-use seam changed'}
# Read-only diagnostic at the real hit and damage seams; does not add rolls.
function AddAiDamageTrace([string]$script,[string]$needle,[string]$insert) {
    $needle=$needle.Replace([string][char]13,'')
    $insert=$insert.Replace([string][char]13,'')
    if([regex]::Matches($script,[regex]::Escape($needle)).Count -ne 1){
        throw 'Pinned stock AI damage trace seam changed'
    }
    return $script.Replace($needle,$insert)
}
$hitNeedle=@"
		if (isHit)
		{
			this.getContainer().setBusy(true);
"@
$hitInsert=@'
        local coopTrace=this.getroottable();
        if("CoopStableStockAiWindow" in coopTrace && this.getID()=="actives.bash" &&
            _user.getID()==coopTrace.CoopStableStockAiWindow.m.Actor.getID() &&
            _targetEntity.getHitpoints()<=20)
        {
            this.logInfo("BB_COOP_BASH_ROLL epoch="+coopTrace.CoopStableStockAiWindow.m.Epoch+
                " hp="+_targetEntity.getHitpoints()+" toHit="+toHit+" roll="+r+" hit="+isHit);
        }
		if (isHit)
		{
			this.getContainer().setBusy(true);
'@
$damageNeedle='		_info.TargetEntity.onDamageReceived(_info.User, _info.Skill, hitInfo);'
$damageInsert=@'
        local coopDamage=this.getroottable();
        local traceBash="CoopStableStockAiWindow" in coopDamage &&
            _info.Skill.getID()=="actives.bash" &&
            _info.User.getID()==coopDamage.CoopStableStockAiWindow.m.Actor.getID() &&
            _info.TargetEntity.getHitpoints()<=20;
		_info.TargetEntity.onDamageReceived(_info.User, _info.Skill, hitInfo);
        if(traceBash)
            this.logInfo("BB_COOP_BASH_DAMAGE epoch="+coopDamage.CoopStableStockAiWindow.m.Epoch+
                " partRoll="+partHit+" part="+bodyPart+" regular="+hitInfo.DamageRegular+
                " armor="+hitInfo.DamageArmor+" direct="+hitInfo.DamageDirect+
                " inflicted="+hitInfo.DamageInflictedHitpoints+","+hitInfo.DamageInflictedArmor);
'@
$code=AddAiDamageTrace $code $hitNeedle $hitInsert
$code=AddAiDamageTrace $code $damageNeedle $damageInsert
$conf=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\config\coop_qa_autostart.nut');Plain $conf
$enable='this.getroottable().CoopStableStockAiEnabled <- true;'
$flags=[IO.File]::ReadAllText($conf.FullName)
$hasFlag=[regex]::Matches($flags,'\bCoopStableStockAiEnabled\b').Count
if(($timingPacked -and ($hasFlag -ne 1 -or !$flags.Contains($enable))) -or (!$timingPacked -and $hasFlag -ne 0)){
    throw 'AI rhythm flag does not match the reviewed role'
}
$copies=@{}
foreach($name in 'coop_scoped_ai_turn.nut','coop_scoped_ai_rhythm.nut'){
    $file=Get-Item -LiteralPath (Join-Path $PSScriptRoot "src\scripts\$name"); Plain $file
    $to=Join-Path $r.FullName "scripts\$name"
    if(Test-Path -LiteralPath $to){Plain (Get-Item -LiteralPath $to)}
    $copies[$to]=[IO.File]::ReadAllBytes($file.FullName)
}
if($DryRun){'BB_COOP_STOCK_AI_RHYTHM_DRY=PASS no_write';return}
[IO.Directory]::CreateDirectory($dir)|Out-Null
[IO.File]::WriteAllText($stockTo,$code.Replace($before,$after))
if(!$timingPacked){[IO.File]::AppendAllText($conf.FullName,[Environment]::NewLine+$enable+[Environment]::NewLine)}
foreach($to in $copies.Keys){[IO.File]::WriteAllBytes($to,$copies[$to])}
'BB_COOP_STOCK_AI_RHYTHM_STAGE=PASS test_only'
