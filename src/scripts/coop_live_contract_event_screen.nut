// Authored override; the original event class is loaded from the user's
// game at runtime. No stock source file is copied into the installer.
this.coop_live_contract_event_screen <- this.inherit("scripts/ui/screens/world/world_event_screen", {
    function convertEventToUIData(_event)
    {
        local data=this.world_event_screen.convertEventToUIData(_event), root=this.getroottable();
        return "CoopLiveContractView" in root ?
            root.CoopLiveContractView.render(this,data,_event):data;
    },

    function coopVanillaButton(_id)
    {
        return this.world_event_screen.onButtonPressed(_id);
    },

    function onButtonPressed(_id)
    {
        local root=this.getroottable();
        if(!("CoopLiveContractView" in root)) return this.coopVanillaButton(_id);
        return root.CoopLiveContractView.press(this,_id,this.coopVanillaButton,this.World.Contracts.processInput);
    },

    function onScreenHidden()
    {
        local root=this.getroottable();
        if("CoopLiveContractView" in root) root.CoopLiveContractView.hidden(this);
        return this.world_event_screen.onScreenHidden();
    }
});
