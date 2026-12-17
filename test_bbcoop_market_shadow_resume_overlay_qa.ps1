[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod,[switch]$VerifyLedger)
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
		if (__VERIFY_LIVE_LEDGER__)
		{
			if(!flags.has("BBCoopMarketUnboughtQA") || !flags.has("BBCoopMarketEscrow1") ||
			   !flags.has("BBCoopMarketCheckpoint1") || !flags.has("BBCoopMarketCounter1"))
				throw "COOP_MARKET_COLD_QA_LEDGER_FLAGS";
			local key=flags.get("BBCoopMarketUnboughtQA"), wire=this.new("scripts/coop_market_live_wire"),
				ledger=this.new("scripts/coop_market_resale"), escrow=this.new("scripts/coop_market_escrow_storage");
			if(key!=receipt.X+","+receipt.Y || !ledger.stableTown(key))
				throw "COOP_MARKET_COLD_QA_LEDGER_TOWN";
			local escrowRows=escrow.parse(receipt.Seed,role,flags.get("BBCoopMarketEscrow1"),wire,ledger);
			if(escrowRows==null) throw "COOP_MARKET_COLD_QA_ESCROW";
			local candidate=this.new("scripts/coop_market_seller_escrow");
			if(!candidate.arm(role,codec) || !candidate.restoreCheckpoint(role,escrowRows,wire,
				function(t){return t==key ? shop.getStash():null;}))
				throw "COOP_MARKET_COLD_QA_ESCROW_RESTORE";
			local waiting="MR1,4,1000,4", own=assets.getStash(), vendor=shop.getStash();
			if(audit.count(own,waiting,codec)!=0 || audit.count(vendor,waiting,codec)!=0)
				throw "COOP_MARKET_COLD_QA_UNSOLD_DUPLICATE";
			if(role=="party_A")
			{
				if(!flags.has("BBCoopMarketLedger1")) throw "COOP_MARKET_COLD_QA_LEDGER";
				local store=this.new("scripts/coop_market_ledger_storage"),
					v=store.parse(receipt.Seed,flags.get("BBCoopMarketLedger1"),wire,ledger);
				if(v==null || !ledger.restoreCheckpoint(receipt.Seed,v,function(b){
					local i=codec.build(b);return i!=null && codec.encode(i)==b;
				})) throw "COOP_MARKET_COLD_QA_LEDGER_RESTORE";
				local listings=ledger.view(receipt.Seed,key);
				if(listings==null || listings.Rows.len()!=1 || listings.Rows[0].ID!="party_A:2" ||
				   listings.Rows[0].Body!=waiting || !(2 in candidate.m.Entries) ||
				   candidate.m.Entries[2].State!="LISTED")
					throw "COOP_MARKET_COLD_QA_UNSOLD_LOST";
			}
			else
			{
				if(flags.has("BBCoopMarketLedger1") || escrowRows.len()!=1 ||
					escrowRows[0].Sale!=1 || escrowRows[0].Status!="SOLD")
					throw "COOP_MARKET_COLD_QA_GUEST_LEDGER";
			}
			this.logInfo("COOP_MARKET_LEDGER_COLD_OK role="+role+" pending="+waiting);
		}
		this.logInfo("COOP_MARKET_COLD_CONFIRMED role="+role+" "+row);
		root.CoopPreviewResumed <- true;
'@
$a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw 'Missing cold market witness seam.'}
$files=@('coop_market_checkpoint_receipt.nut','coop_market_item_codec.nut')
if($VerifyLedger){$files+=@('coop_market_live_wire.nut','coop_market_resale.nut',
    'coop_market_escrow_storage.nut','coop_market_ledger_storage.nut','coop_market_seller_escrow.nut')}
foreach($name in $files){
    $src=Join-Path $PSScriptRoot "src\scripts\$name"
    $dst=Join-Path $r.FullName "scripts\$name"
    if((Get-Item -LiteralPath $src).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected market witness source.'}
    [IO.File]::Copy($src,$dst,$false)
}
[IO.File]::WriteAllText($world,$s.Replace($a,$b.Replace('__VERIFY_LIVE_LEDGER__',$(if($VerifyLedger){'true'}else{'false'}))))
