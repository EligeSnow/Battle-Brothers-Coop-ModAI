param([Parameter(Mandatory=$true)][string]$World)
$ErrorActionPreference='Stop'
$s=[IO.File]::ReadAllText($World).Replace(([string][char]13+[char]10),[string][char]10)
function Replace-Unique([string]$from,[string]$to) {
    $from=$from.Replace(([string][char]13+[char]10),[string][char]10)
    $to=$to.Replace(([string][char]13+[char]10),[string][char]10)
    if ([regex]::Matches($script:s,[regex]::Escape($from)).Count -ne 1) {throw 'Expected market QA seam not found'}
    $script:s=$script:s.Replace($from,$to)
}
$a=@'
	function coopQABootstrapSaveRoster( _s )
'@
$b=@'
	function coopQAGuestMarketPurchase()
	{
		local shop = null, town = null;
		foreach (candidate in this.World.EntityManager.getSettlements())
		{
			if (candidate == null || candidate.getID() <= 0) continue;
			local market = candidate.getBuilding("building.marketplace");
			if (market != null)
			{
				town = candidate;
				shop = market;
				break;
			}
		}
		if (town == null || shop == null || this.m.LastEnteredTown != null)
			throw "guest-market-unavailable";
		town.updateShop(true);
		local stock = shop.getStash(), stash = this.World.Assets.getStash();
		if (stock == null || stash == null || !stash.hasEmptySlot())
			throw "guest-market-unavailable-stash";
		local before = this.World.Assets.getMoney();
		this.setLastEnteredTown(town);
		local screen = this.getTownScreen().getShopDialogModule();
		screen.setShop(shop);
		try
		{
			local item = null, index = null;
			foreach (i, candidate in stock.getItems())
			{
				if (candidate == null || !candidate.isItemType(this.Const.Items.ItemType.TradeGood) ||
					candidate.getBuyPrice() <= 0 || candidate.getBuyPrice() >= before - 500) continue;
				item = candidate;
				index = i;
				break;
			}
			if (item == null)
			{
				item = this.new("scripts/items/trade/furs_item");
				if (!stock.add(item) || item.getBuyPrice() <= 0 || item.getBuyPrice() >= before - 500)
					throw "guest-market-no-affordable-trade-good";
				foreach (i, candidate in stock.getItems())
					if (candidate == item) { index = i; break; }
				if (index == null) throw "guest-market-fixture-stock-index";
				this.logInfo("COOP_QA_CAMPAIGN_MARKET_FIXTURE_STOCK role=party_B item=" + item.getID());
			}
			local typeID = item.getID();
			local price = item.getBuyPrice();
			local order = ["world-town-screen-shop-dialog-module.shop", "world-town-screen-shop-dialog-module.stash"];
			local count = 0;
			foreach (held in stash.getItems())
				if (held != null && held.getID() == typeID) count++;
			local stockBefore = stock.getNumberOfFilledSlots();
			local answer = screen.onSwapItem([index,order[0],null,order[1]]);
			local after = this.World.Assets.getMoney();
			local heldCount = 0;
			local same = false;
			foreach (held in stash.getItems())
			{
				if (held != null && held.getID() == typeID) heldCount++;
				if (held == item) same = true;
			}
			if (answer == null || answer.Result != 0 || after != before-price ||
				heldCount != count + 1 || !same || stock.getNumberOfFilledSlots() != stockBefore-1)
				throw "guest-market-transaction";
			local flags = this.World.Statistics.getFlags();
			flags.set("BBQAMarketGood",typeID);
			flags.set("BBQAMarketGoodCount",heldCount);
			this.logInfo("COOP_QA_CAMPAIGN_MARKET_PURCHASE role=party_B town=" + town.getID() +
				" item=" + typeID + " before=" + before + " price=" + price + " after=" + after +
				" stash=" + count + ":" + heldCount);
		}
		catch(e)
		{
			screen.setShop(null);
			this.m.LastEnteredTown = null;
			throw e;
		}
		screen.setShop(null);
		this.m.LastEnteredTown = null;
	}

	function coopQABootstrapSaveRoster( _s )
'@
Replace-Unique $a $b
$a=@'
				if (money != s.BaseMoney + 97) throw "bootstrap-guest-private-assets-failed";
'@
$b=@'
				if (money != s.BaseMoney + 97) throw "bootstrap-guest-private-assets-failed";
				this.coopQAGuestMarketPurchase();
'@
Replace-Unique $a $b
[IO.File]::WriteAllText($World,$s)
