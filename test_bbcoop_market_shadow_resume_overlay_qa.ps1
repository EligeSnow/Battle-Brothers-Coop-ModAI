[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if($r.Name -cne 'mod' -or $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only an isolated QA role can check a cold market receipt.'
}
$world=Join-Path $r.FullName 'scripts\states\world_state.nut'
foreach($p in @($world,(Split-Path -Parent $world),$r.FullName)){
    if((Get-Item -LiteralPath $p).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected market witness path.'}
}
$s=[IO.File]::ReadAllText($world).Replace([string][char]13,'')
$a=@'
		root.CoopPreviewResumed <- true;
'@
$b=@'
		local flags=this.World.Statistics.getFlags();
		if (!flags.has("BBCoopMarketReceiptQA")) throw "COOP_MARKET_COLD_QA_RECEIPT_MISSING";
		local row=flags.get("BBCoopMarketReceiptQA"), audit=this.new("scripts/coop_market_checkpoint_receipt"),
			codec=this.new("scripts/coop_market_item_codec");
		if (!codec.configure(function(path){return this.new(path);}.bindenv(this)))
			throw "COOP_MARKET_COLD_QA_CODEC";
		local receipt=audit.parse(row,codec), shop=null;
		if (receipt==null || receipt.Role!=role || receipt.Seed!=root.coopNativeSessionSeed() ||
			receipt.Trade!="982") throw "COOP_MARKET_COLD_QA_SCOPE";
		foreach(t in this.World.EntityManager.getSettlements())
		{
			if (t==null || t.getTile()==null) continue;
			local q=t.getTile().Coords;
			if (q.X!=receipt.X || q.Y!=receipt.Y) continue;
			if (shop!=null) throw "COOP_MARKET_COLD_QA_DUPLICATE_TOWN";
			shop=t.getBuilding("building.marketplace");
		}
		local assets=this.World.Assets;
		if (shop==null || !audit.verify(row,receipt,shop.getStash(),assets.getStash(),assets.getMoney(),codec))
			throw "COOP_MARKET_COLD_QA_INVENTORY_OR_BALANCE";
		this.logInfo("COOP_MARKET_COLD_CONFIRMED role="+role+" "+row);
		root.CoopPreviewResumed <- true;
'@
$a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw 'Missing cold market witness seam.'}
foreach($name in @('coop_market_checkpoint_receipt.nut','coop_market_item_codec.nut')){
    $src=Join-Path $PSScriptRoot "src\scripts\$name"
    $dst=Join-Path $r.FullName "scripts\$name"
    if((Get-Item -LiteralPath $src).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected market witness source.'}
    [IO.File]::Copy($src,$dst,$false)
}
[IO.File]::WriteAllText($world,$s.Replace($a,$b))
