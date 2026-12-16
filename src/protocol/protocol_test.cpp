#include "coop_protocol.hpp"

#include <cassert>
#include <iostream>

using namespace bbcoop::protocol;

int main() {
    Session session(0x15A0BEEF);
    std::string reason;
    const auto view = [&session](PartyId id) -> const Company& {
        return static_cast<const Session&>(session).company(id);
    };

    assert(view(PartyId::A).gold == 1000);
    assert(view(PartyId::B).gold == 1000);

    assert(session.apply(Event{EventKind::MoveCompany, PartyId::B, PartyId::B, 0, 7, 4}, reason));
    assert(view(PartyId::B).worldX == 7);
    assert(view(PartyId::A).worldX == 0);

    assert(!session.apply(Event{EventKind::SpendGold, PartyId::A, PartyId::B, 0, 0, 0, 50}, reason));
    assert(reason == "private company event cannot target the other company");

    assert(session.apply(Event{EventKind::TransferGold, PartyId::A, PartyId::B, 0, 0, 0, 125}, reason));
    assert(view(PartyId::A).gold == 875);
    assert(view(PartyId::B).gold == 1125);

    Event status{};
    status.kind = EventKind::ReportCompanyStatus;
    status.actor = PartyId::B;
    status.target = PartyId::B;
    status.amount = 925;
    status.x = 18;
    status.y = 25;
    status.brotherId = 12;
    status.reportMedicine = 9;
    status.reportBrothers = 3;
    assert(session.apply(status, reason));
    assert(view(PartyId::B).hasStatusReport && view(PartyId::B).statusRevision == 1);
    assert(view(PartyId::B).reportedMoney == 925 && view(PartyId::B).food == 18);
    assert(view(PartyId::B).reportedBrothers == 3 && view(PartyId::B).gold == 1125);
    assert(session.apply(status, reason) && view(PartyId::B).statusRevision == 1);
    status.target = PartyId::A;
    assert(!session.apply(status, reason));

    Event ready{};
    ready.kind = EventKind::SetWorldReady;
    ready.actor = PartyId::A;
    ready.target = PartyId::A;
    ready.amount = 1;
    assert(session.apply(ready, reason));
    assert(session.world().readyMask == 1);
    ready.actor = PartyId::B;
    ready.target = PartyId::B;
    assert(session.apply(ready, reason));
    assert(session.world().readyMask == 3);
    ready.amount = 0;
    assert(!session.apply(ready, reason));
    status.target = PartyId::B;
    status.reportBrothers = 65;
    assert(!session.apply(status, reason));

    Event syncAmmo{};
    syncAmmo.kind = EventKind::SyncCompanyAsset;
    syncAmmo.actor = PartyId::A;
    syncAmmo.target = PartyId::B;
    syncAmmo.x = static_cast<std::int32_t>(AssetKind::Ammo);
    syncAmmo.amount = 30;
    assert(session.apply(syncAmmo, reason));
    assert(view(PartyId::A).ammo == 0 && view(PartyId::B).ammo == 30);
    syncAmmo.actor = PartyId::B;
    syncAmmo.target = PartyId::A;
    assert(!session.apply(syncAmmo, reason));
    assert(view(PartyId::A).ammo == 0);

    Event spendAmmo{};
    spendAmmo.kind = EventKind::SpendResource;
    spendAmmo.actor = PartyId::B;
    spendAmmo.target = PartyId::B;
    spendAmmo.x = static_cast<std::int32_t>(AssetKind::Ammo);
    spendAmmo.amount = 12;
    assert(session.apply(spendAmmo, reason));
    assert(view(PartyId::B).ammo == 18);
    spendAmmo.target = PartyId::A;
    assert(!session.apply(spendAmmo, reason));
    assert(view(PartyId::A).ammo == 0 && view(PartyId::B).ammo == 18);

    Event transferAmmo = spendAmmo;
    transferAmmo.kind = EventKind::TransferResource;
    transferAmmo.amount = 5;
    assert(session.apply(transferAmmo, reason));
    assert(view(PartyId::A).ammo == 5 && view(PartyId::B).ammo == 13);
    transferAmmo.amount = 100;
    assert(!session.apply(transferAmmo, reason));
    assert(view(PartyId::A).ammo == 5 && view(PartyId::B).ammo == 13);

    Event hire{};
    hire.kind = EventKind::HireBrother;
    hire.actor = PartyId::B;
    hire.target = PartyId::B;
    hire.brotherId = 201;
    hire.amount = 100;
    assert(session.apply(hire, reason));
    assert(view(PartyId::B).gold == 1025 && view(PartyId::B).brothers.size() == 2);
    hire.actor = PartyId::A;
    hire.target = PartyId::A;
    assert(!session.apply(hire, reason)); // IDs are unique across both rosters.
    assert(view(PartyId::A).brothers.size() == 1);
    Event dismiss{};
    dismiss.kind = EventKind::DismissBrother;
    dismiss.actor = PartyId::A;
    dismiss.target = PartyId::A;
    dismiss.brotherId = 201;
    assert(!session.apply(dismiss, reason));
    dismiss.actor = PartyId::B;
    dismiss.target = PartyId::B;
    dismiss.brotherId = 200;
    assert(session.apply(dismiss, reason));
    assert(view(PartyId::B).brothers.size() == 1 && view(PartyId::B).brothers[0].id == 201);
    dismiss.brotherId = 201;
    assert(!session.apply(dismiss, reason)); // A company cannot dismiss its last man.

    Event offer{};
    offer.kind = EventKind::OfferContract;
    offer.actor = PartyId::A;
    offer.target = PartyId::A;
    offer.brotherId = 77;
    assert(session.apply(offer, reason));
    Event accept{};
    accept.kind = EventKind::AcceptContract;
    accept.actor = PartyId::B;
    accept.target = PartyId::B;
    accept.brotherId = 77;
    assert(session.apply(accept, reason));
    accept.actor = PartyId::A;
    accept.target = PartyId::A;
    assert(!session.apply(accept, reason)); // Exclusive contract is owned by B.
    Event finish{};
    finish.kind = EventKind::FinishContract;
    finish.actor = PartyId::A;
    finish.target = PartyId::B;
    finish.brotherId = 77;
    assert(session.apply(finish, reason));
    assert(view(PartyId::B).activeContractId == 0 && session.world().contractOffers.empty());

    offer.brotherId = 78;
    offer.amount = 1; // Explicit joint contract.
    assert(session.apply(offer, reason));
    accept.actor = PartyId::A;
    accept.target = PartyId::A;
    accept.brotherId = 78;
    assert(session.apply(accept, reason));
    accept.actor = PartyId::B;
    accept.target = PartyId::B;
    assert(session.apply(accept, reason));
    finish.target = PartyId::A;
    finish.brotherId = 78;
    assert(session.apply(finish, reason));
    assert(session.world().contractOffers.size() == 1);
    finish.target = PartyId::B;
    assert(session.apply(finish, reason));
    assert(session.world().contractOffers.empty());

    assert(session.apply(Event{EventKind::AdvanceWorld, PartyId::A, PartyId::A, 0, 0, 0, 3}, reason));
    assert(session.world().tick == 3); // Only the host's AdvanceWorld event changes world time.

    Event beginBattle{};
    beginBattle.kind = EventKind::BeginBattle;
    beginBattle.actor = PartyId::A;
    beginBattle.target = PartyId::A;
    assert(session.apply(beginBattle, reason));
    assert(session.world().battleActive);
    assert(!session.apply(Event{EventKind::AdvanceWorld, PartyId::A, PartyId::A, 0, 0, 0, 1}, reason));
    assert(!session.apply(Event{EventKind::AdvanceWorld, PartyId::B, PartyId::A, 0, 0, 0, 1}, reason));
    assert(session.world().tick == 3);

    Event order{};
    order.kind = EventKind::BattleOrder;
    order.actor = PartyId::B;
    order.target = PartyId::B;
    order.brotherId = 201;
    assert(session.apply(order, reason));
    order.brotherId = 100;
    assert(!session.apply(order, reason));
    assert(reason == "battle order is not owned by the acting company");

    Event active{};
    active.kind = EventKind::SetActiveBrother;
    active.actor = PartyId::A;
    active.target = PartyId::A;
    active.brotherId = 100;
    assert(session.apply(active, reason));
    order.brotherId = 201;
    assert(!session.apply(order, reason));
    assert(reason == "battle order is not for the active brother");
    order.actor = PartyId::A;
    order.target = PartyId::A;
    order.brotherId = 100;
    assert(session.apply(order, reason));
    active.target = PartyId::B;
    active.brotherId = 201;
    assert(session.apply(active, reason));
    order.actor = PartyId::B;
    order.target = PartyId::B;
    order.brotherId = 201;
    assert(session.apply(order, reason));

    Event endBattle{};
    endBattle.kind = EventKind::EndBattle;
    endBattle.actor = PartyId::A;
    endBattle.target = PartyId::A;
    assert(session.apply(endBattle, reason));
    assert(!session.world().battleActive);
    order.brotherId = 201;
    assert(!session.apply(order, reason));
    assert(reason == "battle order outside an active encounter");

    // Pausing is an explicit host command, not a local UI side effect.
    Session pauseTrial(123);
    const auto setPause = [&](PartyId actor, PartyId target, int state) {
        return pauseTrial.apply(Event{EventKind::SetWorldPaused, actor, target, 0, 0, 0, state}, reason);
    };
    const Event advance{EventKind::AdvanceWorld, PartyId::A, PartyId::A, 0, 0, 0, 1};
    assert(!pauseTrial.world().paused);
    assert(!setPause(PartyId::B, PartyId::B, 1));
    assert(!setPause(PartyId::B, PartyId::A, 1));
    assert(!setPause(PartyId::A, PartyId::B, 1));
    assert(!setPause(PartyId::A, PartyId::A, 2));
    assert(!pauseTrial.world().paused);
    assert(setPause(PartyId::A, PartyId::A, 1));
    assert(setPause(PartyId::A, PartyId::A, 1) && pauseTrial.world().paused);
    assert(!setPause(PartyId::B, PartyId::A, 0));
    assert(!pauseTrial.apply(advance, reason) && pauseTrial.world().tick == 0);
    assert(setPause(PartyId::A, PartyId::A, 0) && !pauseTrial.world().paused);
    assert(pauseTrial.apply(advance, reason) && pauseTrial.world().tick == 1);

    std::cout << "two-company protocol checks passed\n";
    return 0;
}
