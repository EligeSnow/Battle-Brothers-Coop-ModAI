[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod,[switch]$VerifyLiveTrophyReceipt,[switch]$VerifyCombinedMarket)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if($r.Name -cne 'mod' -or $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only an isolated QA role can check a cold trophy receipt.'
}
$world=Join-Path $r.FullName 'scripts\states\world_state.nut'
foreach($p in @($world,(Split-Path -Parent $world),$r.FullName)){
    if((Get-Item -LiteralPath $p).Attributes -band [IO.FileAttributes]::ReparsePoint){
        throw 'Redirected trophy witness path.'
    }
}
$s=[IO.File]::ReadAllText($world).Replace([string][char]13,'')
$a=@'
		root.CoopPreviewResumed <- true;
'@
$b=@'
		local witness=this.new("scripts/coop_item_claim_cold_witness");
		local commands=this.new("scripts/coop_item_claim_wire");
		local receipt=witness.check(this.World.Statistics.getFlags(),this.World.Assets.getStash(),
			root.coopNativeSessionSeed(),role,commands);
		if(receipt==null) throw "COOP_TROPHY_COLD_QA_RECEIPT_OR_ITEM";
		if (__VERIFY_LIVE_TROPHY_RECEIPT__)
		{
			local flags=this.World.Statistics.getFlags(), stash=this.World.Assets.getStash(),
				adapter=this.new("scripts/coop_item_trophy_receipt"), profile=this.new("scripts/coop_item_claim_stock_factory"),
				codec=this.new("scripts/coop_item_trophy_split"), board=adapter.fields(receipt.Board,58);
			if(board.len()!=3 || !profile.configureLive(function(path){return this.new(path);}.bindenv(this),this.IO,this.Const,
				function(){return board[0]==root.coopNativeSessionSeed() && root.coopNativeLocalPartyId()==role;}) ||
				!profile.configureCodec(codec) || !adapter.configure(commands,codec,@(a,b,c,d) false,@(a,b) null))
				throw "COOP_TROPHY_COLD_QA_LIVE_CODEC";
			local key=adapter.key(board[0],board[1],role);
			if(key==null || !flags.has(key)) throw "COOP_TROPHY_COLD_QA_LIVE_MISSING";
			local data=adapter.decode(flags.get(key)), frontier=flags.get("BBCoopScopedCheckpointFrontier");
			local parts=adapter.fields(frontier,59);
			if(data==null || data.Board!=receipt.Board || data.Scope.Role!=role || data.Rows.len()!=1 ||
				data.Rows[0].Serial.tostring()!=receipt.Serial || data.Scope.Victory!=flags.get("BBCoopScopedCheckpointVictory") ||
				parts.len()<3 || parts[2]!="seq="+data.Sequence || !adapter.matchCold(data,stash))
				throw "COOP_TROPHY_COLD_QA_LIVE_STASH";
			this.logInfo("COOP_TROPHY_COLD_LIVE_RECEIPT role="+role+" board="+data.Board+
				" seq="+data.Sequence+" serial="+data.Rows[0].Serial+" slot="+data.Rows[0].Slot);
		}
		if (__VERIFY_COMBINED_MARKET__)
		{
			local codec=this.new("scripts/coop_market_item_codec"),
				bought=role=="party_A" ? "MR1,5,17250,-1":"MR1,4,1000,3",
				sold=role=="party_A" ? "MR1,4,1000,3":"MR1,5,17250,-1",
				qty=0;
			if(!codec.configure(function(path){return this.new(path);}.bindenv(this)))
				throw "COOP_AUTHORED_COMBINED_COLD_CODEC";
			foreach(item in this.World.Assets.getStash().getItems())
			{
				if(item==null) continue;
				local body=codec.encode(item);
				if(body==sold) throw "COOP_AUTHORED_COMBINED_COLD_SOLD_ITEM";
				if(body==bought) ++qty;
			}
			if(qty!=1) throw "COOP_AUTHORED_COMBINED_COLD_PURCHASE";
			this.logInfo("COOP_AUTHORED_COMBINED_COLD_MARKET role="+role+" onlyPurchasedItem=1");
		}
		this.logInfo("COOP_TROPHY_COLD_CONFIRMED role="+role+" board="+receipt.Board+" serial="+receipt.Serial);
		root.CoopPreviewResumed <- true;
'@
$a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw 'Missing cold shadow witness seam.'}
$files=@('coop_item_claim_cold_witness.nut','coop_item_claim_wire.nut')
if($VerifyLiveTrophyReceipt){$files+=@('coop_item_trophy_receipt.nut','coop_item_claim_stock_factory.nut','coop_item_trophy_split.nut')}
if($VerifyCombinedMarket){$files+='coop_market_item_codec.nut'}
foreach($name in $files){
    $src=Join-Path $PSScriptRoot "src\scripts\$name"
    $dst=Join-Path $r.FullName "scripts\$name"
    if((Get-Item -LiteralPath $src).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected trophy witness source.'}
    [IO.File]::Copy($src,$dst,$false)
}
[IO.File]::WriteAllText($world,$s.Replace($a,$b.Replace('__VERIFY_LIVE_TROPHY_RECEIPT__',$(if($VerifyLiveTrophyReceipt){'true'}else{'false'})).Replace('__VERIFY_COMBINED_MARKET__',$(if($VerifyCombinedMarket){'true'}else{'false'}))))
