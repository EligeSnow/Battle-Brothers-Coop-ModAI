// Exact 1.5.0.15 tactical input gate for a future shared encounter.
// The host must bind each spawned player actor and publish each active turn.
// This module never turns a remote actor into AI and never changes vanilla
// action costs, skill resolution, turn order, RNG or combat result ownership.
// An unknown actor cannot receive either local or remote player orders.
this.coop_tactical_ownership <- {
    m = {
        LocalCompany = null,
        RemoteCompany = null,
        BattleId = null,
        ActorOwners = null,
        LastEpoch = "0",
        ActiveActorId = null,
        AdvancePermitEpoch = null,
        AdvancePermitActorId = null
    },

    function validU64( _value )
    {
        if (typeof _value != "string" || _value.len() == 0 || _value.len() > 20 ||
            (_value.len() > 1 && _value[0] == 48)) return false;
        for (local i = 0; i < _value.len(); i = ++i)
        {
            if (_value[i] < 48 || _value[i] > 57) return false;
        }
        if (_value.len() == 20)
        {
            local maxU64 = "18446744073709551615";
            for (local i = 0; i < 20; i = ++i)
            {
                if (_value[i] > maxU64[i]) return false;
                if (_value[i] < maxU64[i]) break;
            }
        }
        return true;
    },

    function compareDecimal( _left, _right )
    {
        if (_left.len() != _right.len()) return _left.len() > _right.len() ? 1 : -1;
        for (local i = 0; i < _left.len(); i = ++i)
        {
            if (_left[i] > _right[i]) return 1;
            if (_left[i] < _right[i]) return -1;
        }
        return 0;
    },

    function configure( _localCompany, _battleId )
    {
        if ((_localCompany != "party_A" && _localCompany != "party_B") ||
            !this.validU64(_battleId) || _battleId == "0") return false;
        if (this.m.LocalCompany != null)
            return this.m.LocalCompany == _localCompany && this.m.BattleId == _battleId;
        this.m.LocalCompany = _localCompany;
        this.m.RemoteCompany = _localCompany == "party_A" ? "party_B" : "party_A";
        this.m.BattleId = _battleId;
        this.m.ActorOwners = {};
        return true;
    },

    function validPlayerActor( _actor )
    {
        return _actor != null && typeof _actor.getID() == "integer" &&
            _actor.getID() > 0 && _actor.isAlive() &&
            _actor.isPlayerControlled();
    },

    function ownerOf( _actorId )
    {
        if (this.m.ActorOwners == null || typeof _actorId != "integer" ||
            _actorId <= 0) return null;
        local key = "" + _actorId;
        return key in this.m.ActorOwners ? this.m.ActorOwners[key] : null;
    },

    function bindActor( _actor, _ownerCompany )
    {
        if (this.m.LocalCompany == null || !this.validPlayerActor(_actor) ||
            (_ownerCompany != "party_A" && _ownerCompany != "party_B")) return false;
        local id = _actor.getID();
        local owner = this.ownerOf(id);
        if (owner != null) return owner == _ownerCompany;
        this.m.ActorOwners["" + id] <- _ownerCompany;
        return true;
    },

    function recordHostTurn( _activeEntity, _epoch )
    {
        if (this.m.LocalCompany == null || _activeEntity == null ||
            typeof _activeEntity.getID() != "integer" || _activeEntity.getID() <= 0 ||
            !this.validU64(_epoch) || _epoch == "0") return false;
        local order = this.compareDecimal(_epoch, this.m.LastEpoch);
        if (order < 0 || (order == 0 && _activeEntity.getID() != this.m.ActiveActorId))
            return false;
        if (order > 0)
        {
            this.m.LastEpoch = _epoch;
            this.m.ActiveActorId = _activeEntity.getID();
            this.m.AdvancePermitEpoch = null;
            this.m.AdvancePermitActorId = null;
        }
        return true;
    },

    function permitAdvance( _activeEntity, _epoch )
    {
        if (_activeEntity == null || typeof _activeEntity.getID() != "integer" ||
            _epoch != this.m.LastEpoch || this.m.ActiveActorId != _activeEntity.getID() ||
            this.m.AdvancePermitEpoch != null) return false;
        this.m.AdvancePermitEpoch = _epoch;
        this.m.AdvancePermitActorId = _activeEntity.getID();
        return true;
    },

    function consumeAdvancePermit( _activeEntity )
    {
        if (_activeEntity == null || this.m.AdvancePermitEpoch != this.m.LastEpoch ||
            this.m.AdvancePermitActorId != _activeEntity.getID()) return false;
        this.m.AdvancePermitEpoch = null;
        this.m.AdvancePermitActorId = null;
        return true;
    },

    function canLocalOrder( _activeEntity, _actor, _epoch )
    {
        return this.m.LocalCompany != null && this.validU64(_epoch) &&
            _epoch == this.m.LastEpoch && this.validPlayerActor(_actor) &&
            _activeEntity != null && _activeEntity.getID() == _actor.getID() &&
            this.m.ActiveActorId == _actor.getID() &&
            this.ownerOf(_actor.getID()) == this.m.LocalCompany;
    },

    function canLocalInput( _activeEntity, _actor )
    {
        return this.m.LastEpoch != "0" &&
            this.canLocalOrder(_activeEntity, _actor, this.m.LastEpoch);
    },

    function isLocalOwner( _actor )
    {
        return this.validPlayerActor(_actor) &&
            this.ownerOf(_actor.getID()) == this.m.LocalCompany;
    },

    function isRemoteOwner( _actor )
    {
        return _actor != null && typeof _actor.getID() == "integer" &&
            _actor.isAlive() &&
            this.ownerOf(_actor.getID()) == this.m.RemoteCompany;
    },

    function canRemoteOrder( _activeEntity, _actor, _epoch )
    {
        return this.m.LocalCompany != null && this.validU64(_epoch) &&
            _epoch == this.m.LastEpoch && this.validPlayerActor(_actor) &&
            _activeEntity != null && _activeEntity.getID() == _actor.getID() &&
            this.m.ActiveActorId == _actor.getID() &&
            this.ownerOf(_actor.getID()) == this.m.RemoteCompany;
    },

    function needsRemoteInput( _activeEntity )
    {
        return this.isRemoteOwner(_activeEntity) &&
            this.m.ActiveActorId == _activeEntity.getID() &&
            this.m.LastEpoch != "0";
    }
};
