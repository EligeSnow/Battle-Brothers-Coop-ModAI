// Run one bounded vanilla AI turn on both peers. This is a deterministic
// fixture, and both engines must agree before the following guest turn.
this.coop_campaign_enemy_turn_qa <- {
    m = { Before=null, Witness=null, Revision=null, Received=false,
        Sent=false, Verified=false, Permit=false, Failed=false, Start=null,
        Expected=null, WasDamaged=false },
    function sample( _rows, _enemy, _Head, _Body )
    {
        local body = "", sum = 0, hpSum = 0, armorSum = 0;
        foreach (row in _rows)
        {
            local actor = row.Actor, tile = actor.getTile();
            if (!actor.isAlive() || tile == null) return null;
            local hp = actor.getHitpoints().tointeger();
            local head = actor.getArmor(_Head).tointeger(), armor = actor.getArmor(_Body).tointeger();
            body += ";" + row.Company + ":" + row.Slot + "," + tile.SquareCoords.X + "," +
                tile.SquareCoords.Y + "," + hp + "," + head + "," + armor;
            sum = (sum * 31 + hp*13 + head*17 + armor*19 +
                tile.SquareCoords.X * 5 + tile.SquareCoords.Y) % 65521;
            hpSum += hp;
            armorSum += head + armor;
        }
        local tile = _enemy.getTile();
        if (tile == null || !_enemy.isAlive()) return null;
        return { body=body, sum=sum, hp=hpSum, armor=armorSum,
            ap=_enemy.getActionPoints().tointeger(), fatigue=_enemy.getFatigue().tointeger(),
            x=tile.SquareCoords.X, y=tile.SquareCoords.Y };
    },
    function update( _root, _plan, _active, _enemy, _rows, _turnbar, _Head, _Body,
        _runAI, _seed, _clock, _log, _warn )
    {
        if (!("EnemyHandoff" in _plan) || "HandoffDone" in _plan ||
            _active == null || _enemy == null || this.m.Failed) return;
        try
        {
            local gate = _root.CoopTacticalOwnership;
            if (_active.getID() != _enemy.getID())
            {
                if (!this.m.Permit || gate.m.AdvancePermitEpoch != null ||
                    gate.ownerOf(_active.getID()) != "party_B" ||
                    !gate.recordHostTurn(_active, "3"))
                    throw "enemy-turn-next-owner";
                foreach (row in _rows)
                {
                    if (row.Company == "party_B" && row.Slot == 1 &&
                        row.Actor.getID() == _active.getID())
                    {
                        _plan.HandoffDone <- true;
                        _log("COOP_QA_CAMPAIGN_ENEMY_HANDOFF role=" + _plan.Role + " owner=party_B slot=1 epoch=3");
                        return;
                    }
                }
                throw "enemy-turn-next-slot";
            }
            if (gate.m.LastEpoch != "2" || _active.isPlayerControlled())
                throw "enemy-turn-identity";
            if (this.m.Before == null)
            {
                this.m.Before = this.sample(_rows,_enemy,_Head,_Body);
                if (this.m.Before == null) throw "enemy-turn-before";
                this.m.Start = _clock();
                _seed("BB-QA-VANILLA-ENEMY-ACTION-1");
                _log("COOP_QA_CAMPAIGN_ENEMY_STARTED role=" + _plan.Role + " ap=" + this.m.Before.ap);
            }
            if (_clock() - this.m.Start > 22.0) throw "enemy-turn-timeout";
            if (this.m.Witness == null)
            {
                _runAI();
                local agent = _active.getAIAgent();
                if (agent == null) throw "enemy-turn-no-agent";
                if (!agent.isFinished()) return;
                local actual = this.sample(_rows,_enemy,_Head,_Body);
                if (actual == null) throw "enemy-turn-invalid-aftermath";
                if (actual.ap >= this.m.Before.ap && actual.x == this.m.Before.x && actual.y == this.m.Before.y)
                    throw "enemy-turn-no-actual-action";
                this.m.WasDamaged = actual.hp < this.m.Before.hp || actual.armor < this.m.Before.armor;
                this.m.Expected = "TA1;seed=" + _root.coopNativeSessionSeed() + ";battle=" + _plan.Battle +
                    ";epoch=2;company=party_B;slot=1;nonce=3;kind=ai-receipt;ap=" + actual.ap +
                    ";fat=" + actual.fatigue + ";stamp=" + actual.sum;
                this.m.Witness = "NPSB1;rev=0;TACTICAL_CAMPAIGN_ENEMY1;seed=" +
                    _root.coopNativeSessionSeed() + ";battle=" + _plan.Battle +
                    ";enemy=" + actual.x + "," + actual.y + "," + actual.ap + "," + actual.fatigue +
                    actual.body;
                _log("COOP_QA_CAMPAIGN_ENEMY_ACTION role=" + _plan.Role + " ap=" + this.m.Before.ap +
                    ":" + actual.ap + " hp=" + this.m.Before.hp + ":" + actual.hp + " armor=" +
                    this.m.Before.armor + ":" + actual.armor + " witness=" + this.m.Witness);
            }

            local commit = "NPSB1;rev=0;TACTICAL_ENEMY_ACCEPT1;seed=" + _root.coopNativeSessionSeed() +
                ";battle=" + _plan.Battle + ";epoch=2";
            if (_plan.Role == "party_A")
            {
                if (!this.m.Verified && this.m.Revision == null)
                {
                    local answer = _root.coopNativePublishNpcEntityStream(this.m.Witness);
                    if (answer.slice(0,7) == "QUEUED:") this.m.Revision = answer.slice(7);
                    return;
                }
                if (!this.m.Verified)
                {
                    if (_root.coopNativeNpcEntityStreamAckedRevision() != this.m.Revision) return;
                    local arrived = _root.coopNativeTakeGuestTactical();
                    if (arrived == "UNAVAILABLE") return;
                    if (arrived != this.m.Expected) throw "enemy-turn-guest-aftermath";
                    this.m.Verified = true;
                    this.m.Revision = null;
                    _log("COOP_QA_CAMPAIGN_ENEMY_VERIFIED");
                    return;
                }
                if (!this.m.Received)
                {
                    if (!("CommitRevision" in this.m)) this.m.CommitRevision <- null;
                    if (this.m.CommitRevision == null)
                    {
                        local reply = _root.coopNativePublishNpcEntityStream(commit);
                        if (reply.slice(0,7) == "QUEUED:") this.m.CommitRevision = reply.slice(7);
                        return;
                    }
                    if (_root.coopNativeNpcEntityStreamAckedRevision() != this.m.CommitRevision) return;
                    this.m.Received = true;
                }
            }
            else
            {
                if (!this.m.Verified)
                {
                    local remote = _root.coopNativeNextNpcEntityStream();
                    if (remote == "UNAVAILABLE") return;
                    if (remote != this.m.Witness) throw "enemy-turn-local-aftermath";
                    this.m.Verified = true;
                }
                if (!this.m.Sent)
                {
                    if (_root.coopNativePublishGuestTactical(this.m.Expected) != "QUEUED") return;
                    this.m.Sent = true;
                    _log("COOP_QA_CAMPAIGN_ENEMY_SENT");
                    return;
                }
                if (!this.m.Received)
                {
                    local message = _root.coopNativeNextNpcEntityStream();
                    if (message == "UNAVAILABLE") return;
                    if (message != commit) throw "enemy-turn-host-commit";
                    this.m.Received = true;
                }
            }
            if (!this.m.Permit)
            {
                if (!gate.permitAdvance(_active, "2")) throw "enemy-turn-permit";
                this.m.Permit = true;
            }
            if (gate.m.AdvancePermitEpoch != null) _turnbar.initNextTurn(true);
        }
        catch(e)
        {
            this.m.Failed = true;
            _warn("COOP_QA_CAMPAIGN_TACTICAL_FAILED " + e);
        }
    }
};
