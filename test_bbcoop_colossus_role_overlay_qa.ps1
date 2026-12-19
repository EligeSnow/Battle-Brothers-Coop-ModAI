[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$DryRun)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if($r.Name -cne 'mod' -or $r.Parent.Name -cnotmatch '^\d{8}-\d{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Name -cne 'role-qa' -or $r.Parent.Parent.Parent.Name -cne 'coop-campaign-1.5.0.15-build' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$' -or
   $r.Parent.Parent.Parent.Parent.Parent.Parent.FullName -cne 'C:\Games'){
    throw 'Only generated tactical QA roles are supported'
}
function Plain($p){for($v=$p;$v;$v=if($v -is [IO.FileInfo]){$v.Directory}else{$v.Parent}){
    if($v.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected Colossus QA path'}
}}
Plain $r
$files=@{}
function Read($rel){$p=Get-Item -LiteralPath (Join-Path $r.FullName ('scripts\'+$rel));Plain $p;[IO.File]::ReadAllText($p.FullName).Replace([string][char]13,'')}
function One($s,$a,$b){
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw "Missing exact Colossus QA seam: $a"}
    $s.Replace($a,$b)
}
$n='coop_colossus_projection_qa.nut'
$rel='scripts\'+$n
if(Test-Path -LiteralPath (Join-Path $r.FullName $rel)){throw 'Colossus adapter already staged'}
$p=Get-Item -LiteralPath (Join-Path $PSScriptRoot ('src\scripts\'+$n));Plain $p
$files[$rel]=[IO.File]::ReadAllText($p.FullName)
$n='coop_tactical_stock_perks.nut'
$s=Read $n
$files['scripts\'+$n]=One $s '    Allowed=[' ('    Allowed=['+[char]10+'        {Path="scripts/skills/perks/perk_colossus",Id="perk.colossus",Active=null},')
$n='coop_tactical_vitals_projection.nut'
$s=Read $n
$files['scripts\'+$n]=One $s '        bprops.Hitpoints += _entry.hpMax - _actor.getHitpointsMax();' @'
        if(skills.hasSkill("perk.colossus"))
        {
            if(!this.new("scripts/coop_colossus_projection_qa").apply(_actor,_entry)) return null;
        }
        else bprops.Hitpoints += _entry.hpMax - _actor.getHitpointsMax();
'@
$n='states\world_state.nut'
$s=Read $n
$s=One $s '				local captureProbe = rm.captureLocal(roster);' @'
                if(!("CoopColossusGrant" in _root))
                {
                    local owner=_root.coopNativeLocalPartyId(), ar=roster.getAll()[0], skills=ar.getSkills();
                    local host=owner=="party_A", expected=host?85:90, hp=host?59:64;
                    if((owner!="party_A" && owner!="party_B") || skills.hasSkill("perk.colossus"))
                        throw "BB_COOP_COLOSSUS_ALREADY_PRESENT";
                    ar.getBaseProperties().Hitpoints=host?68:72;
                    skills.update();
                    skills.add(this.new("scripts/skills/perks/perk_colossus"));
                    skills.update();
                    ar.setHitpoints(hp);
                    if(ar.getHitpointsMax()!=expected || ar.getHitpoints()!=hp)
                        throw "BB_COOP_COLOSSUS_NATIVE_WORLD_STAT";
                    _root.CoopColossusGrant<-true;
                }
				local captureProbe = rm.captureLocal(roster);
'@
$files['scripts\'+$n]=$s
$n='scenarios\tactical\coop_campaign_battle_qa.nut'
$s=Read $n
$s=One $s '                if (measured == null) throw "campaign-projection-exact-vitals";' @'
                if (measured == null) throw "campaign-projection-exact-vitals";
                if(actor.getSkills().hasSkill("perk.colossus")!=(i==0)) throw "BB_COOP_COLOSSUS_OWNER_MISMATCH";
                if(i==0)
                {
                    local expected=side==0?85:90, hp=side==0?59:64, raw=side==0?68:72;
                    if(actor.getHitpointsMax()!=expected || actor.getHitpoints()!=hp || actor.getBaseProperties().Hitpoints!=raw)
                        throw "BB_COOP_COLOSSUS_DOUBLE_APPLIED";
                    this.logInfo("BB_COOP_COLOSSUS_REPLICA role="+plan.Role+" fighter="+company+":1 hp="+hp+" max="+expected+" raw="+raw);
                }
'@
$s=One $s '        this.Tactical.getTileSquare(12,15).removeObject();' @'
        this.logInfo("BB_COOP_COLOSSUS_CASE_DONE role="+plan.Role+" owners=2");
        this.Tactical.getTileSquare(12,15).removeObject();
'@
$files['scripts\'+$n]=$s
if($DryRun){'BB_COOP_COLOSSUS_BENCH_DRY=PASS no_write';return}
foreach($entry in $files.GetEnumerator()){[IO.File]::WriteAllText((Join-Path $r.FullName $entry.Key),$entry.Value,[Text.UTF8Encoding]::new($false))}
'BB_COOP_COLOSSUS_BENCH_STAGE=PASS test_only'