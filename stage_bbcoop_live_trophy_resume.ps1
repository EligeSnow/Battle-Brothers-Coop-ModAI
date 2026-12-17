[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
function Checked([string]$Path) {
    $f=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Path).ProviderPath
    for($i=$f;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
        if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected trophy resume path.'}
    }
    $f
}
$layout=& (Join-Path $PSScriptRoot 'get_bbcoop_layout_qa.ps1')
$r=Checked $Mod
$marker=Checked (Join-Path $PSScriptRoot 'scoped-v9-live.marker')
if($marker.PSIsContainer -or [IO.File]::ReadAllText($marker.FullName).Trim() -cne 'BB-COOP-SCOPED-V9-LIVE-MENUS-1' -or
   !$r.PSIsContainer -or $r.Name -cne 'mod' -or $r.Parent.Parent.FullName -cne (Join-Path $layout.Build 'role-qa') -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$'){throw 'Only a generated v9 resume role may verify trophies.'}
$w=Checked (Join-Path $r.FullName 'scripts\states\world_state.nut')
$s=[IO.File]::ReadAllText($w.FullName).Replace([string][char]13,'')
$a='root.CoopPreviewResumed <- true;'
$b=@'
if(!flags.has("BBCoopV9LatestTrophyReceipt")) throw "COOP_V9_COLD_TROPHY_FRONTIER_MISSING";
		local key=flags.get("BBCoopV9LatestTrophyReceipt"), codec=this.new("scripts/coop_item_trophy_split"),
			profile=this.new("scripts/coop_item_claim_stock_factory"), commands=this.new("scripts/coop_item_claim_wire"),
			adapter=this.new("scripts/coop_item_trophy_receipt");
		if(typeof key!="string") throw "COOP_V9_COLD_TROPHY_MARKER_INVALID";
		if(key!="NONE")
		{
			if(!profile.configureLive(function(path){return this.new(path);}.bindenv(this),this.IO,this.Const,
				function(){return root.coopNativeLocalPartyId()==role && root.coopNativePeerLink()=="LIVE";}) ||
				!profile.configureCodec(codec) || !adapter.configure(commands,codec,@(a,b,c,d) false,@(a,b) null) ||
				!flags.has(key)) throw "COOP_V9_COLD_TROPHY_UNREADABLE";
			local data=adapter.decode(flags.get(key)), parts=adapter.fields(stored,59);
			if(data==null || data.Scope.Seed!=root.coopNativeSessionSeed() || data.Scope.Role!=role ||
				adapter.key(data.Scope.Seed,data.Scope.Battle,role)!=key ||
				data.Scope.Victory!=completion || parts.len()<3 || parts[2]!="seq="+data.Sequence ||
				!adapter.matchCold(data,this.World.Assets.getStash()))
				throw "COOP_V9_COLD_TROPHY_STASH_MISMATCH";
			this.logInfo("COOP_V9_COLD_TROPHY_SLOT_MATCH role="+role);
		}
		root.CoopPreviewResumed <- true;
'@
$b=$b.Replace([string][char]13,'')
if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw 'Missing the verified cold checkpoint seam.'}
foreach($name in @('coop_item_trophy_receipt.nut','coop_item_claim_stock_factory.nut','coop_item_claim_wire.nut','coop_item_trophy_split.nut')){
    $from=Checked (Join-Path $PSScriptRoot "src\scripts\$name")
    $to=Join-Path $r.FullName "scripts\$name"
    if(Test-Path -LiteralPath $to){
        $other=Checked $to
        if((Get-FileHash -LiteralPath $from.FullName).Hash -cne (Get-FileHash -LiteralPath $other.FullName).Hash){
            throw 'Unexpected trophy resume module.'
        }
    }else{[IO.File]::Copy($from.FullName,$to,$false)}
}
[IO.File]::WriteAllText($w.FullName,$s.Replace($a,$b))
'BB_COOP_V9_TROPHY_RESUME_STAGE=PASS guarded_stash_readback'
