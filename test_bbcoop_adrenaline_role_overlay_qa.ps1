[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$DryRun)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
& (Join-Path $PSScriptRoot 'stage_bbcoop_weapon_perk_expansion_role_qa.ps1') -Mod $r.FullName -Adrenaline -DryRun
function One($s,$a,$b){
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw "Missing exact adrenaline bench seam: $a"}
    $s.Replace($a,$b)
}
function Node($relative){
    $f=Get-Item -LiteralPath (Join-Path $r.FullName $relative)
    for($n=$f;$n;$n=if($n -is [IO.FileInfo]){$n.Directory}else{$n.Parent}){
        if($n.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected adrenaline bench path'}
    }
    $f
}
function Text($f){[IO.File]::ReadAllText($f.FullName).Replace([string][char]13,'')}
$battle=Node 'scripts\states\tactical_state.nut'
$campaign=Node 'scripts\states\world_state.nut'
$scene=Node 'scripts\scenarios\tactical\coop_campaign_battle_qa.nut'
$w=Text $campaign
$w=One $w '				local captureProbe = rm.captureLocal(roster);' @'
                if(_root.coopNativeLocalPartyId()=="party_A" && !("CoopAdrenalineWorldGrant" in _root))
                {
                    local ar=roster.getAll()[0], skills=ar.getSkills();
                    if(!skills.hasSkill("perk.adrenaline"))
                        skills.add(this.new("scripts/skills/perks/perk_adrenalin"));
                    if(!skills.hasSkill("actives.adrenaline")) throw "BB_COOP_ADRENALINE_CAMPAIGN_GRANT_REFUSED";
                    _root.CoopAdrenalineWorldGrant<-true;
                }
				local captureProbe = rm.captureLocal(roster);
'@
$s=Text $scene
$s=One $s 'if (i == 0) actor.getBaseProperties().Initiative = side == 0 ? 235 : 165;' @'
if (i == 0) actor.getBaseProperties().Initiative = side == 0 ? 50 : 165;
            if (i == 1 && side == 0) actor.getBaseProperties().Initiative = 235;
'@
$t=Text $battle
$t=One $t '				state.Enemies <- enemies;' @'
				state.Enemies <- enemies;
                state.AdrenalineBench <- null;
                foreach(r in roster)
                {
                    if(r.Company!="party_A" || r.Slot!=1) continue;
                    local actor=r.Actor,s=actor.getSkills();
                    if(state.AdrenalineBench!=null || !s.hasSkill("perk.adrenaline") || !s.hasSkill("actives.adrenaline"))
                        throw "BB_COOP_ADRENALINE_CAMPAIGN_PERK_NOT_RECONSTRUCTED";
                    state.AdrenalineBench={Actor=actor,Round=0,Applied=false,Next=false,InitialFirst=null};
                    this.logInfo("BB_COOP_ADRENALINE_CAMPAIGN_PERK role="+state.Role);
                }
                if(state.AdrenalineBench==null) throw "BB_COOP_ADRENALINE_NO_HOST_FIGHTER";
'@
$t=One $t '					local current=this.Tactical.TurnSequenceBar.getActiveEntity();' @'
					local current=this.Tactical.TurnSequenceBar.getActiveEntity();
                    local adrenaline=state.AdrenalineBench, turnbar=this.Tactical.TurnSequenceBar;
                    if(adrenaline.InitialFirst==null && current!=null && current.isTurnStarted())
                        adrenaline.InitialFirst=current.getID();
                    if(adrenaline.Applied && !adrenaline.Next && current!=null && current.isTurnStarted() &&
                       turnbar.getCurrentRound()>adrenaline.Round)
                    {
                        local entities=turnbar.getCurrentEntities();
                        if(turnbar.getCurrentRound()!=adrenaline.Round+1 || current!=adrenaline.Actor ||
                           entities.len()==0 || entities[0].getID()!=adrenaline.Actor.getID() ||
                           current.getSkills().hasSkill("effects.adrenaline") ||
                           current.getCurrentProperties().InitiativeForTurnOrderAdditional!=adrenaline.Prior)
                            throw "BB_COOP_ADRENALINE_STOCK_ROUND_OR_EXPIRY_FAILED";
                        adrenaline.Next=true;
                        this.logInfo("BB_COOP_ADRENALINE_STOCK_ROUND role="+state.Role+" round="+turnbar.getCurrentRound()+
                            " first=party_A:1 expired=1 ap="+current.getActionPoints()+" fat="+current.getFatigue());
                    }
'@
$t=One $t '							foreach(skill in ["actives.thrust","actives.chop","actives.slash","actives.stab"])' @'
                            if(!adrenaline.Next)
                            {
                                if(current==adrenaline.Actor && !adrenaline.Applied)
                                {
                                    local id="actives.adrenaline", request=controls.query(current,current,1,own,id);
                                    if(controls.proposal("stance",request,this.Tactical,this.Const)==null)
                                        throw "BB_COOP_ADRENALINE_STOCK_READY_REFUSED";
                                    this.setActionStateBySkill(current,current.getSkills().getSkillByID(id));
                                    if(controls.pending()==null) throw "BB_COOP_ADRENALINE_STOCK_INPUT_REFUSED";
                                    this.logInfo("BB_COOP_ADRENALINE_STOCK_INPUT role="+state.Role);
                                }
                                else this.Tactical.TurnSequenceBar.onNextTurnButtonPressed();
                                sent=true;
                            }
							foreach(skill in sent ? [] : ["actives.thrust","actives.chop","actives.slash","actives.stab"])
'@
$t=One $t '					if (outcome != null)' @'
                    if(outcome!=null && outcome.Kind=="stance" && outcome.Order.Query.Skill=="actives.adrenaline")
                    {
                        local p=outcome.Order.Before;
                        if(adrenaline.Applied || p.Actor!=adrenaline.Actor || turnbar.getActiveEntity()!=p.Actor ||
                           adrenaline.InitialFirst==null || adrenaline.InitialFirst==p.Actor.getID())
                            throw "BB_COOP_ADRENALINE_CANNOT_PROVE_PRIORITY";
                        adrenaline.Applied=true;
                        adrenaline.Round=turnbar.getCurrentRound();
                        adrenaline.Prior<-p.Initiative.Prior;
                        this.logInfo("BB_COOP_ADRENALINE_STOCK_APPLIED role="+state.Role+" round="+adrenaline.Round+
                            " ap="+outcome.After.AP+" fat="+outcome.After.Fat+" "+outcome.After.Effect);
                    }
					if (outcome != null)
'@
if($DryRun){'BB_COOP_ADRENALINE_BENCH_DRY=PASS no_write';return}
[IO.File]::WriteAllText($campaign.FullName,$w)
[IO.File]::WriteAllText($scene.FullName,$s)
[IO.File]::WriteAllText($battle.FullName,$t)
& (Join-Path $PSScriptRoot 'stage_bbcoop_weapon_perk_expansion_role_qa.ps1') -Mod $r.FullName -Adrenaline
'BB_COOP_ADRENALINE_BENCH_STAGE=PASS test_only'
