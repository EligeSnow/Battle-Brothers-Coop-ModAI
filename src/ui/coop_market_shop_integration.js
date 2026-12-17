/* Hook only the town-shop module; original stock grid and Leave are untouched. */
(function (root) {
    'use strict';
    var Shop = root.WorldTownScreenShopDialogModule, panel = root.BBCoopPartnerGoods;
    if (!Shop || !Shop.prototype || !panel || typeof panel.mount !== 'function') return;
    var p = Shop.prototype, load = p.loadFromData, hide = p.hide, destroy = p.destroyDIV;
    if (p.loadCoopMarketRows || typeof load !== 'function' || typeof hide !== 'function' ||
        typeof destroy !== 'function') return;
    function enter(mod, town) {
        if (!mod.mDialogContainer || !mod.mSQHandle || typeof town !== 'string') return;
        if (!mod.mBBCoopGoods) {
            var footer = mod.mDialogContainer.findDialogFooterContainer(), anchor = footer && footer[0];
            mod.mBBCoopGoods = panel.mount(anchor, function (rev, id) {
                if (!mod.mBBCoopGoods || !mod.mSQHandle) return;
                SQ.call(mod.mSQHandle, 'onCoopMarketPurchase', [rev, id], function (result) {
                    if (result && result.Accepted === false && mod.mBBCoopGoods)
                        mod.mBBCoopGoods.rejectedBeforeRequest(rev, id);
                });
            }, 'ru');
        }
        if (mod.mBBCoopGoods && mod.mBBCoopTown !== town && mod.mBBCoopGoods.enter(town)) mod.mBBCoopTown = town;
    }
    function clear(mod, notify) {
        if (!mod.mBBCoopGoods) return;
        mod.mBBCoopGoods.clear();
        mod.mBBCoopTown = null;
        if (notify && mod.mSQHandle) SQ.call(mod.mSQHandle, 'onCoopMarketPanelClosed', []);
    }
    p.loadFromData = function (data) {
        var result = load.apply(this, arguments);
        if (data && typeof data.CoopMarketTown === 'string') enter(this, data.CoopMarketTown);
        return result;
    };
    p.loadCoopMarketRows = function (snapshot) {
        if (!snapshot || snapshot.Town !== this.mBBCoopTown || !this.mBBCoopGoods) return;
        this.mBBCoopGoods.snapshot(snapshot);
    };
    p.hide = function () {
        clear(this, true);
        return hide.apply(this, arguments);
    };
    p.destroyDIV = function () {
        clear(this, true);
        if (this.mBBCoopGoods) this.mBBCoopGoods.dispose();
        this.mBBCoopGoods = null;
        return destroy.apply(this, arguments);
    };
}(this));
