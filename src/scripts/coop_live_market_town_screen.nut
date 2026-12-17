// Inherit the town screen and substitute exactly one locally owned module.
this.coop_live_market_town_screen <- this.inherit("scripts/ui/screens/world/world_town_screen", {
    function new(_path)
    {
        return ::new(_path=="scripts/ui/screens/world/modules/world_town_screen/town_shop_dialog_module" ?
            "scripts/coop_live_market_shop_screen":_path);
    }
});
