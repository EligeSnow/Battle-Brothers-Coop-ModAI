[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if($r.Name -cne 'mod' -or $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only an isolated QA role can check market persistence.'
}
$name='coop_market_checkpoint_receipt.nut'
$src=Join-Path $PSScriptRoot "src\scripts\$name"
$f=Join-Path $r.FullName 'scripts\states\world_state.nut'
$to=Join-Path $r.FullName "scripts\$name"
foreach($p in @($r.FullName,(Split-Path -Parent $f),(Split-Path -Parent $to),$f,$src)){
    if((Get-Item -LiteralPath $p).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected market save QA path.'}
}
$s=[IO.File]::ReadAllText($f).Replace([string][char]13,'')
$a=@'
		rootCold.CoopMarketStockProbe.update(rootCold,this);
'@
$b=@'
		rootCold.CoopMarketStockProbe.update(rootCold,this);
		if (rootCold.CoopMarketStockProbe.m.Done && !("CoopMarketShadowQA" in rootCold) &&
			rootCold.coopNativeWorldPhase()=="WORLD" && rootCold.coopNativePeerLink()=="LIVE" &&
			this.isVisible() && !this.isInLoadingScreen() && !this.getMenuStack().hasBacksteps())
		{
			// This is a separate save observer, not distributed checkout.
			// The external runner requires both checkout proofs and both files.
			local p=rootCold.CoopMarketStockProbe.m, role=rootCold.coopNativeLocalPartyId(),
				s=role=="party_A" ? "A" : "B";
			if (p.Held==null || (role!="party_A" && role!="party_B"))
				throw "MARKET_VISIBILITY_QA_SHADOW_SCOPE";
			local market=p.Held.Market;
			local assets=this.World.Assets, stock=market.Shop.getStash(), player=assets.getStash();
			local buyer=p.Seller=="party_A" ? "party_B" : "party_A", gold=assets.getMoney();
			if (!p.Share || !p.AppQA || p.Held==null || role!=buyer && !p.Removed ||
				role==buyer && !p.Purchased || gold!=gold.tointeger())
				throw "MARKET_VISIBILITY_QA_SHADOW_PRECONDITION";
			local doc={Seed=rootCold.coopNativeSessionSeed(),Trade="982",X=market.X,Y=market.Y,
				Role=role,Buyer=buyer,Item=p.Kind.Body,Gold=gold.tointeger()};
			local audit=this.new("scripts/coop_market_checkpoint_receipt"), row=audit.text(doc,p.Codec);
			if (row==null || !audit.verify(row,doc,stock,player,gold,p.Codec))
				throw "MARKET_VISIBILITY_QA_SHADOW_INVENTORY";
			local flags=this.World.Statistics.getFlags();
			flags.set("BBCoopMarketReceiptQA",row);
			rootCold.CoopMarketShadowQA <- row;
			local stem="bbcoop_qa_campaign_journey_"+s+"_market_qa";
			this.saveCampaign(stem,stem);
			this.logInfo("COOP_MARKET_QA_SHADOW_WRITTEN role="+role+" "+row);
		}
'@
$a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw 'Missing exact market checkout seam.'}
[IO.File]::Copy($src,$to,$false)
[IO.File]::WriteAllText($f,$s.Replace($a,$b))
'BB_COOP_MARKET_SHADOW_QA_STAGE=PASS guarded_market_observer'
