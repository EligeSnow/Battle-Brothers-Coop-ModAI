[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$Witness,[switch]$TacticalNotice,[string]$FixtureRoot)
$ErrorActionPreference='Stop'
function ReplaceOne([string]$value,[string]$a,[string]$b){
    if([regex]::Matches($value,[regex]::Escape($a)).Count -ne 1){throw 'Unexpected global-map HUD seam'}
    return $value.Replace($a,$b)
}
function Plain($p){for($n=$p;$n;$n=if($n -is [IO.FileInfo]){$n.Directory}else{$n.Parent}){
    if($n.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected map overlay path'}
}}
$l=& (Join-Path $PSScriptRoot 'get_bbcoop_layout_qa.ps1')
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
Plain $r
if($FixtureRoot){
    $isolated=Get-Item -LiteralPath (Resolve-Path -LiteralPath $FixtureRoot).ProviderPath
    Plain $isolated
    if(!$Witness -or !$isolated.PSIsContainer -or $isolated.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
        throw 'Only the witness may target an explicit isolated regression build'
    }
    $l=@{Root=$isolated.FullName;Build=(Join-Path $isolated.FullName 'local\coop-campaign-1.5.0.15-build')}
}
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.FullName -cne (Join-Path $l.Build 'role-qa')){throw 'Stage only into generated co-op roles'}
$arc=Get-Item -LiteralPath (Join-Path $l.Root 'data\data_001.dat')
Plain $arc
if((Get-FileHash -LiteralPath $arc.FullName).Hash -cne '1195D363D7A2268C8EB719FEE8CF0976975FEA4054ED8BFFB81B98D3D4B5AE7E'){
    throw 'Unexpected stock UI archive'
}
$canonical='ui/screens/world/modules/world_screen_topbar/world_screen_topbar_assets_module.js'
$world=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\world_state.nut')
Plain $world
$w=[IO.File]::ReadAllText($world.FullName).Replace([string][char]13,'')
$w=ReplaceOne $w 'this.m.WorldScreen.updateAssetsInformation();' @'
local rt=this.getroottable(), badge="";
		if("coopNativeSessionState" in rt && "coopNativeLocalPartyId" in rt)
		{
			local session=rt.coopNativeSessionState(), role=rt.coopNativeLocalPartyId();
			if(role=="party_A" && (session=="HOST_JOINED" || session=="HOST_WAITING")) badge="Host";
			else if(role=="party_B" && (session=="GUEST_JOINED" || session=="GUEST_JOINING")) badge="Guest";
		}
		if(badge=="")
		{
			this.m.WorldScreen.updateAssetsInformation();
		}
		else
		{
			local data=this.UIDataHelper.convertAssetsInformationToUIData();
			data.CoopWorldRole<-badge;
			this.m.WorldScreen.getTopbarDatasourceModule().m.JSHandle.asyncCall("loadAssetsInformation",data);
		}
'@
$zip=[IO.Compression.ZipFile]::OpenRead($arc.FullName)
try{
    $entry=$zip.GetEntry($canonical)
    if($null -eq $entry -or $entry.Length -lt 1000 -or $entry.Length -gt 65536){throw 'No stock map HUD JavaScript'}
    $rd=[IO.StreamReader]::new($entry.Open())
    try{$js=$rd.ReadToEnd().Replace([string][char]13,'')}finally{$rd.Dispose()}
}finally{$zip.Dispose()}
$js=ReplaceOne $js "    this.updateAssetValue(_data, 'Medicine', null, this.mMedicineButton);" @'
    this.updateAssetValue(_data, 'Medicine', null, this.mMedicineButton);
    if (this.mContainer !== null)
    {
        var role = _data.current && _data.current.CoopWorldRole;
        var badge = this.mContainer.children('.coop-world-role-badge');
        if (role !== 'Host' && role !== 'Guest')
        {
            badge.remove();
        }
        else
        {
            if (badge.length === 0)
            {
                badge = $('<div class="asset-container coop-world-role-badge text-font-small font-bold font-bottom-shadow"></div>');
                badge.css({left:'37.0rem',top:'4.0rem',bottom:'auto',height:'1.2rem',margin:'0',
                           width:'7.0rem',lineHeight:'1.2rem',textAlign:'center',
                           pointerEvents:'none',color:'#f5d399'});
                this.mContainer.append(badge);
            }
            if (badge.text() !== role || badge.attr('data-coop-witness') !== role)
            {
                badge.text(role);
                __ROLE_WITNESS__
            }
        }
    }
'@
$proof=if($Witness){
@'
                if (badge.is(':visible') && this.mEventListener && this.mEventListener.mSQHandle !== null)
                {
                    badge.attr('data-coop-witness',role);
                    window.CoopNoticeWitnessHandle = this.mEventListener.mSQHandle;
                    SQ.call(this.mEventListener.mSQHandle, role === 'Host' ? 'onCoopHostBadgeDrawn' : 'onCoopGuestBadgeDrawn');
                }
'@
}else{"badge.attr('data-coop-witness',role);"}
$js=$js.Replace('__ROLE_WITNESS__',$proof)
if($Witness){
    $w=ReplaceOne $w 'this.new("scripts/ui/screens/world/world_screen")' 'this.new("scripts/coop_world_role_badge_qa")'
    $worldWitness=@'
this.coop_world_role_badge_qa <- this.inherit("scripts/ui/screens/world/world_screen", {
    function onCoopHostBadgeDrawn(){ this.logInfo("COOP_WORLD_ROLE_HUD_DRAWN Host"); },
    function onCoopGuestBadgeDrawn(){ this.logInfo("COOP_WORLD_ROLE_HUD_DRAWN Guest"); },
    function onCoopReinforcementNoticeDrawn(){ this.logInfo("COOP_BATTLE_NOTICE_DRAWN reinforce"); },
    function onCoopWithdrawalNoticeDrawn(){ this.logInfo("COOP_BATTLE_NOTICE_DRAWN withdraw"); }
});
'@
    [IO.File]::WriteAllText((Join-Path $r.FullName 'scripts\coop_world_role_badge_qa.nut'),$worldWitness)
    $w=ReplaceOne $w 'data.CoopWorldRole<-badge;' @'
data.CoopWorldRole<-badge;
			if(!("CoopMapRoleHudWitness" in rt))
			{
				rt.CoopMapRoleHudWitness<-badge;
				this.logInfo("COOP_WORLD_ROLE_HUD_DATA "+badge);
			}
'@
}
if($TacticalNotice){
    $target='ui/screens/tactical/tactical_screen.js'
    $p=Join-Path $r.FullName $target
    if(Test-Path -LiteralPath $p){throw 'Unexpected staged tactical screen JavaScript'}
    $zip=[IO.Compression.ZipFile]::OpenRead($arc.FullName)
    try{
        $entry=$zip.GetEntry($target)
        if($null -eq $entry -or $entry.Length -lt 1000 -or $entry.Length -gt 131072){throw 'No stock tactical UI'}
        $rd=[IO.StreamReader]::new($entry.Open())
        try{$tactical=$rd.ReadToEnd().Replace([string][char]13,'')}finally{$rd.Dispose()}
    }finally{$zip.Dispose()}
    $note=@'
TacticalScreen.prototype.coopFlashNotice = function(kind)
{
    if (!this.mContainer || (kind !== 'reinforce' && kind !== 'withdraw')) { return; }
    var box = $('<div class="coop-battle-notice text-font-medium font-bold font-bottom-shadow"></div>');
    this.mContainer.children('.coop-battle-notice').remove();
    box.css({position:'absolute',top:'9rem',left:'0',right:'0',margin:'0 auto',
             width:'60%',textAlign:'center',padding:'0.7rem 0',zIndex:'9',
             background:'rgba(22,16,10,0.88)',color:'#ffdd9b',pointerEvents:'none'});
    box.text(kind === 'reinforce' ? 'Союзный отряд вступил в бой' : 'Союзный отряд отступил');
    this.mContainer.append(box);
    __BATTLE_WITNESS__
    window.setTimeout(function(){box.remove();},8000);
};
'@
    $signal=if($Witness){
        'window.setTimeout(function(){if(box.is(":visible") && window.CoopNoticeWitnessHandle) SQ.call(window.CoopNoticeWitnessHandle,kind === "reinforce" ? "onCoopReinforcementNoticeDrawn" : "onCoopWithdrawalNoticeDrawn");},250);'
    }else{''}
    $hook='TacticalScreen.prototype.createDIV = function (_parentDiv)'
    $tactical=ReplaceOne $tactical $hook ($note.Replace('__BATTLE_WITNESS__',$signal)+[char]10+$hook)
    $d=[IO.Directory]::CreateDirectory((Split-Path -Parent $p))
    Plain $d
    [IO.File]::WriteAllText($p,$tactical,[Text.UTF8Encoding]::new($false))
}
$out=Join-Path $r.FullName $canonical
if(Test-Path -LiteralPath $out){throw 'Unexpected pre-existing map HUD JavaScript'}
$parent=[IO.Directory]::CreateDirectory((Split-Path -Parent $out))
Plain $parent
[IO.File]::WriteAllText($out,$js,[Text.UTF8Encoding]::new($false))
[IO.File]::WriteAllText($world.FullName,$w,[Text.UTF8Encoding]::new($false))
'BB_COOP_WORLD_ROLE_HUD_STAGE=PASS'
