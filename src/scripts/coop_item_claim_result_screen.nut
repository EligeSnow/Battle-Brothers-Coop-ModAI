// This screen is substituted only by the opt-in v9 QA role overlay.
this.coop_item_claim_result_screen <- this.inherit("scripts/ui/screens/tactical/tactical_combat_result_screen", {
    m={ CoopClaimScreen=null },
    function bindSharedTrophies(_adapter,_nativeLoot)
    {
        if (_adapter==null || !_adapter.m.Open || _adapter.m.Closed || this.isVisible() ||
            this.m.CoopClaimScreen!=null || _adapter.m.List!=_nativeLoot)
            return false;
        this.m.CoopClaimScreen=_adapter;
        return true;
    },

    function onQueryStatistics()
    {
        if(this.m.CoopClaimScreen==null) return this.tactical_combat_result_screen.onQueryStatistics();
        // The extra view does not run gatherBrothers, alter battle statistics,
        // or invoke the stock achievement-granting conversion.
        return [];
    },

    function onSwapItem(_data)
    {
        local a=this.m.CoopClaimScreen;
        if (a==null) return this.tactical_combat_result_screen.onSwapItem(_data);
        local result=a.swap(_data,this.Stash);
        if (result=="FULL") return this.Const.UI.convertErrorToUIData(this.Const.UI.Error.NotEnoughStashSpace);
        return {
            stash=this.UIDataHelper.convertStashToUIData(true),
            foundLoot=this.UIDataHelper.convertCombatResultLootToUIData()
        };
    },

    function onLootAllItemsButtonPressed()
    {
        if (this.m.CoopClaimScreen==null) return this.tactical_combat_result_screen.onLootAllItemsButtonPressed();
        // The stock bulk callback never owns a shared item.
        return {};
    },

    function onDestroyItem(_data)
    {
        if (this.m.CoopClaimScreen==null) return this.tactical_combat_result_screen.onDestroyItem(_data);
        return {};
    },

    function onLeaveButtonPressed()
    {
        if (this.m.CoopClaimScreen==null) this.tactical_combat_result_screen.onLeaveButtonPressed();
        else this.m.CoopClaimScreen.requestLeave();
    },

    function syncSharedTrophies(_snapshot,_final=null)
    {
        local a=this.m.CoopClaimScreen;
        if (a==null) return false;
        local changed=a.showSnapshot(_snapshot);
        local resolved=_final!=null && a.hostFinal(_final);
        if (changed || resolved) this.loadItemLists();
        return changed || resolved;
    }
});
