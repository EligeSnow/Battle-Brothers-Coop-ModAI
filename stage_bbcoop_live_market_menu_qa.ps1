[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod,[Parameter(Mandatory=$true)][string]$StockShop,[switch]$Exercise,[switch]$LedgerShadow)
$ErrorActionPreference='Stop'
if($LedgerShadow -and !$Exercise){throw 'Market shadow requires the real menu exercise.'}
function Checked([string]$Path) {
    $file=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Path).ProviderPath
    for($i=$file;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
        if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected market UI path.'}
    }
    $file
}
$r=Checked $Mod
$fixture=$r.Parent.Parent.Parent.Parent.Parent
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Name -cne 'role-qa' -or
   $fixture.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only an isolated generated BB role can stage this market preview.'
}
$input=Checked $StockShop
if($input.PSIsContainer -or $input.Length -gt 40KB -or
   (Get-FileHash -LiteralPath $input.FullName).Hash -cne '119B94BA221599DAFA2FCC3761545F174CF275FEA969BE3B557521EA27101563'){
    throw 'Unexpected pinned stock market script.'
}
$arc=Checked (Join-Path $fixture.FullName 'data\data_001.dat')
$world=Checked (Join-Path $r.FullName 'scripts\states\world_state.nut')
$shop=Join-Path $r.FullName 'scripts\ui\screens\world\modules\world_town_screen\town_shop_dialog_module.nut'
$jsBase='ui/screens/world/modules/world_town_screen/world_town_screen_shop_dialog_module'
$js=Join-Path $r.FullName ($jsBase.Replace('/','\')+'.js')
$css=Join-Path $r.FullName ($jsBase.Replace('/','\')+'.css')
foreach($target in @($shop,$js,$css)){if(Test-Path -LiteralPath $target){throw 'Existing stock market override.'}}
function Swap([string]$s,[string]$a,[string]$b){
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw 'Unexpected exact market UI seam.'}
    return $s.Replace($a,$b)
}
$e=[IO.File]::ReadAllText($input.FullName).Replace([string][char]13,'')
$a=@'
	function queryShopInformation()
	{
		local result = {
'@
$b=@'
	function queryShopInformation()
	{
		local result=this.coopStockShopInformation();
		local root=this.getroottable();
		if ("CoopLiveMarketRuntime" in root)
		{
			local key=root.CoopLiveMarketRuntime.opened(this);
			if(key!=null) result.CoopMarketTown <- key;
		}
		return result;
	}

	function coopStockShopInformation()
	{
		local result = {
'@
$e=Swap $e $a $b
$a=@'
	function onSwapItem( _data )
	{
'@
$b=@'
	function onCoopMarketPurchase( _args )
	{
		local root=this.getroottable();
		if (!("CoopLiveMarketRuntime" in root) || typeof _args!="array" || _args.len()!=2)
			return {Accepted=false};
		return {Accepted=root.CoopLiveMarketRuntime.request(this,_args[0],_args[1])};
	}

	function onCoopMarketPanelClosed()
	{
		local root=this.getroottable();
		if ("CoopLiveMarketRuntime" in root) root.CoopLiveMarketRuntime.closed(this);
	}

	function onSwapItem( _data )
	{
		local root=this.getroottable();
		if (!("CoopLiveMarketRuntime" in root)) return this.coopStockShopSwap(_data);
		local market=root.CoopLiveMarketRuntime,pin=market.scope();
		if(pin==null || pin.Screen!=this) return this.coopStockShopSwap(_data);
		local observer=this.new("scripts/coop_market_sale_observer"), scope=function(screen){
			local q=market.scope();
			return q==null || q.Screen!=screen ? null:{Town=q.ID,Stock=q.Shop.getStash()};
		};
		local shared=false, self=this, codec=market.m.Codec;
		if(!observer.attach(this,scope,function(item){return codec.encode(item);},
			function(t,stock,item,body){shared=market.observed(self,stock,item,body);}))
			return this.coopStockShopSwap(_data);
		local reply=observer.invoke(_data,this.Stash,
			function(){return this.World.Assets.getMoney();}.bindenv(this),
			function(args){return this.coopStockShopSwap(args);}.bindenv(this));
		if(shared && reply!=null && "Shop" in reply)
		{
			reply.Shop=[];
			this.UIDataHelper.convertItemsToUIData(this.m.Shop.getStash().getItems(),reply.Shop,this.Const.UI.ItemOwner.Shop);
		}
		return reply;
	}

	function coopStockShopSwap( _data )
	{
'@
$e=Swap $e $a $b
$w=[IO.File]::ReadAllText($world.FullName).Replace([string][char]13,'')
$a=@'
		this.coopUpdateMapClockAndCompany(rootCold);
'@
$b=@'
		this.coopUpdateMapClockAndCompany(rootCold);
		if (this.coopLivePreviewWorld(rootCold) && rootCold.coopNativeWorldPhase()=="WORLD" &&
			rootCold.coopNativePeerLink()=="LIVE" && "coopNativeArmApplicationLane" in rootCold)
		{
			if (!("CoopLiveApplicationMux" in rootCold))
			{
				local mux=this.new("scripts/coop_live_application_mux");
				if(mux.configure(rootCold)) rootCold.CoopLiveApplicationMux <- mux;
			}
			if (!("CoopLiveMarketRuntime" in rootCold) && "CoopLiveApplicationMux" in rootCold &&
				rootCold.CoopLiveApplicationMux.ready())
			{
				local m=this.new("scripts/coop_market_live_runtime");
				if(m.start(rootCold,this.World,rootCold.CoopLiveApplicationMux))
				{
					rootCold.CoopLiveMarketRuntime <- m;
					this.logInfo("COOP_LIVE_MARKET_MENU_READY role="+rootCold.coopNativeLocalPartyId());
				}
			}
		}
		if ("CoopLiveMarketRuntime" in rootCold && this.isVisible() && !this.isInLoadingScreen())
			rootCold.CoopLiveMarketRuntime.tick();
'@
$w=Swap $w $a $b
$modules=@('coop_live_application_mux.nut','coop_market_live_runtime.nut','coop_market_live_wire.nut',
    'coop_market_item_codec.nut','coop_market_seller_escrow.nut','coop_market_sale_observer.nut',
    'coop_market_resale.nut','coop_market_live_view.nut','coop_market_live_host.nut','coop_market_live_guest.nut',
    'coop_market_native_purchase.nut','coop_market_ledger_storage.nut','coop_market_escrow_storage.nut')
if($Exercise){
    $modules+='coop_market_menu_live_probe.nut'
    $tick='rootCold.CoopLiveMarketRuntime.tick();'
    $driverText=@'
rootCold.CoopLiveMarketRuntime.tick();
		if ("CoopLiveMarketRuntime" in rootCold && "CoopScopedNative" in rootCold &&
			rootCold.CoopScopedNative!=null && "Checkpoint" in rootCold.CoopScopedNative &&
			rootCold.CoopScopedNative.Checkpoint.Done && this.isVisible() && !this.isInLoadingScreen())
		{
			if(!("CoopLiveMarketMenuProbe" in rootCold))
			{
				local p=this.new("scripts/coop_market_menu_live_probe");
				if(!p.start(this.World,__MARKET_LEDGER_SHADOW__)) throw "COOP_LIVE_MARKET_MENU_QA_NO_TOWN";
				rootCold.CoopLiveMarketMenuProbe <- p;
			}
			rootCold.CoopLiveMarketMenuProbe.tick(rootCold,this);
		}
'@
    $w=Swap $w $tick ($driverText.Replace('__MARKET_LEDGER_SHADOW__',$(if($LedgerShadow){'true'}else{'false'})))
    if($LedgerShadow){$modules+='coop_market_checkpoint_receipt.nut'}
}
$copy=@()
foreach($name in $modules){
    $from=Checked (Join-Path $PSScriptRoot "src\scripts\$name")
    $to=Join-Path $r.FullName "scripts\$name"
    if(Test-Path -LiteralPath $to){
        $existing=Checked $to
        if((Get-FileHash -LiteralPath $from.FullName).Hash -cne (Get-FileHash -LiteralPath $existing.FullName).Hash){
            throw 'Generated role already has a differing market module.'
        }
    }else{
        $copy+=@{From=$from.FullName;To=$to}
    }
}
$zip=[IO.Compression.ZipFile]::OpenRead($arc.FullName)
function ReadStock([string]$Extension,[string]$Hash) {
    $entry=$zip.GetEntry($jsBase+'.'+$Extension)
    if(!$entry -or $entry.Length -lt 100 -or $entry.Length -gt 100KB){throw 'Missing exact pinned shop UI.'}
    $s=$entry.Open()
    try {
        $contents=[IO.MemoryStream]::new()
        try {
            $s.CopyTo($contents)
            $bytes=$contents.ToArray()
            if([Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($bytes)) -cne $Hash){
                throw 'Differing stock shop UI.'
            }
            return [Text.Encoding]::UTF8.GetString($bytes).TrimStart([char]0xFEFF)
        }finally{$contents.Dispose()}
    }finally{$s.Dispose()}
}
try{
    $originalJs=ReadStock 'js' '9E62F06AB7CE76A47EF246C3A0851F1BE3115C8E1C8BB82073264D457A05BC54'
    $originalCss=ReadStock 'css' '1E76093B947FF31DB85F0D93070F451BB8489B0F800E6D1ED43F6FC4786711B2'
}finally{$zip.Dispose()}
$extraJs=foreach($name in 'coop_market_partner_goods.js','coop_market_shop_integration.js'){
    [IO.File]::ReadAllText((Checked (Join-Path $PSScriptRoot "src\ui\$name")).FullName)
}
$extraCss=[IO.File]::ReadAllText((Checked (Join-Path $PSScriptRoot 'src\ui\coop_market_partner_goods.css')).FullName)
foreach($parent in @((Split-Path -Parent $shop),(Split-Path -Parent $js))){
    if(!(Test-Path -LiteralPath $parent)){[IO.Directory]::CreateDirectory($parent)|Out-Null}
    if((Checked $parent).FullName -cne $parent){throw 'Unexpected market output directory.'}
}
foreach($item in $copy){[IO.File]::Copy($item.From,$item.To,$false)}
[IO.File]::WriteAllText($js,[string]::Join([Environment]::NewLine,@($originalJs)+$extraJs))
[IO.File]::WriteAllText($css,$originalCss+[Environment]::NewLine+$extraCss)
[IO.File]::WriteAllText($shop,$e)
[IO.File]::WriteAllText($world.FullName,$w)
'BB_COOP_LIVE_MARKET_MENU_STAGE=PASS pinned_stock_ui'
