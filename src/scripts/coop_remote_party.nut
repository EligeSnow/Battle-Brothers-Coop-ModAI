// Inert world-map representation of the OTHER company on this client.
// Each client keeps its own vanilla player_party, roster and Assets.
//
// This entity must be removed before vanilla World.save until custom save/load
// ownership is implemented and tested. Serialization fails closed if missed.
this.coop_remote_party <- this.inherit("scripts/entity/world/party", {
    m = {
        CoopCompanyId = null,
        LastRemoteSequence = "0"
    },

    function create()
    {
        // party.create() creates an autonomous world AI for non-player parties.
        // The remote company moves only when an ordered host snapshot arrives.
        this.world_entity.create();
        this.m.IsPlayer = false;
        this.m.Controller = null;
        this.m.IsAttackable = false;
        this.m.IsAttackableByAI = false;
        this.m.IsDestructible = false;
        this.m.IsLeavingFootprints = false;
        this.m.IsUsingGlobalVision = false;
        this.m.IsDroppingLoot = false;
        this.m.Troops = [];
        this.m.Name = "Remote company";
        this.m.Description = "Another player's company";
    },

    function onInit()
    {
        this.party.onInit();
        // Faction 0 is allied for display, but excluded from vanilla combat.
        this.setFaction(this.Const.Faction.None);
        this.getSprite("base").setBrush("world_base_01");
        this.getSprite("banner").setBrush("banner_noble_11");
        this.getSprite("body").setBrush("figure_player_01");
        this.setShowName(true);
    },

    function onUpdate()
    {
        // Never call player_party.onUpdate(): it overwrites global player
        // position/vision. Never call party.onUpdate(): it moves using AI/path.
        this.world_entity.onUpdate();
    },

    function bindRemoteCompany( _id, _localId )
    {
        if ((_id != "party_A" && _id != "party_B") ||
            (_localId != "party_A" && _localId != "party_B") || _id == _localId)
        {
            return false;
        }
        if (this.m.CoopCompanyId != null)
        {
            return this.m.CoopCompanyId == _id;
        }
        this.m.CoopCompanyId = _id;
        return true;
    },

    function isNewRemoteSequence( _sequence )
    {
        if (typeof _sequence == "integer") _sequence = "" + _sequence;
        if (typeof _sequence != "string" || _sequence.len() == 0 || _sequence.len() > 20 ||
            (_sequence.len() > 1 && _sequence[0] == 48)) return false;
        for (local i = 0; i < _sequence.len(); i = ++i)
        {
            local c = _sequence[i];
            if (c < 48 || c > 57) return false;
        }
        local maxU64 = "18446744073709551615";
        if (_sequence.len() == 20)
        {
            for (local i = 0; i < 20; i = ++i)
            {
                if (_sequence[i] > maxU64[i]) return false;
                if (_sequence[i] < maxU64[i]) break;
            }
        }
        local last = this.m.LastRemoteSequence;
        if (_sequence.len() != last.len()) return _sequence.len() > last.len();
        for (local i = 0; i < _sequence.len(); i = ++i)
        {
            if (_sequence[i] > last[i]) return true;
            if (_sequence[i] < last[i]) return false;
        }
        return false;
    },

    function applyRemotePosition( _id, _sequence, _x, _y )
    {
        if (this.m.CoopCompanyId == null || _id != this.m.CoopCompanyId ||
            !this.isNewRemoteSequence(_sequence) ||
            (typeof _x != "integer" && typeof _x != "float") ||
            (typeof _y != "integer" && typeof _y != "float") ||
            !(_x > -1000000 && _x < 1000000 && _y > -1000000 && _y < 1000000))
        {
            return false;
        }

        local position = this.createVec(_x, _y);
        local tile = this.World.worldToTile(position);
        if (!this.World.isValidTile(tile.X, tile.Y))
        {
            return false;
        }

        // The native host must validate travel speed and ownership before
        // forwarding this ordered position to the rendering client.
        this.setPos(position);
        this.m.LastRemoteSequence = "" + _sequence;
        return true;
    },

    function onSerialize( _out )
    {
        // A vanilla save would not contain the guest's roster or ownership.
        // Fail before writing this entity's bytes instead of silently emitting
        // a loadable but false representation of the shared campaign.
        throw "COOP_REMOTE_PARTY_SAVE_UNSUPPORTED";
    }
});
