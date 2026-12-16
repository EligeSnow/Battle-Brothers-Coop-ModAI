#include "coop_protocol.hpp"

#include <algorithm>
#include <limits>

namespace bbcoop::protocol {
namespace {
std::size_t index(PartyId id) { return id == PartyId::A ? 0u : 1u; }
bool isValidRole(CompanyRole role) {
    return role == CompanyRole::Scout || role == CompanyRole::Quartermaster ||
           role == CompanyRole::Negotiator || role == CompanyRole::Tactician;
}
std::int64_t* assetAmount(Company& company, AssetKind kind) {
    switch (kind) {
    case AssetKind::Money: return &company.gold;
    case AssetKind::Ammo: return &company.ammo;
    case AssetKind::ArmorParts: return &company.armorParts;
    case AssetKind::Medicine: return &company.medicine;
    }
    return nullptr;
}
std::uint8_t partyMask(PartyId id) {
    return id == PartyId::A ? 1u : 2u;
}
}

Session::Session(std::uint64_t seed) : world_{seed, 0, false} {
    companies_[0] = Company{PartyId::A, "Company A", 1000, 0, 0, 0, CompanyRole::Scout, {}};
    companies_[1] = Company{PartyId::B, "Company B", 1000, 0, 1, 0, CompanyRole::Quartermaster, {}};
    companies_[0].brothers.push_back(Brother{100, PartyId::A, "A-1"});
    companies_[1].brothers.push_back(Brother{200, PartyId::B, "B-1"});
}

const Company& Session::company(PartyId id) const noexcept { return companies_[index(id)]; }
Company& Session::company(PartyId id) noexcept { return companies_[index(id)]; }

Brother* Session::brother(PartyId owner, std::uint32_t id) noexcept {
    auto& roster = company(owner).brothers;
    auto it = std::find_if(roster.begin(), roster.end(), [id](const Brother& value) {
        return value.id == id;
    });
    return it == roster.end() ? nullptr : &*it;
}

const Brother* Session::brother(PartyId owner, std::uint32_t id) const noexcept {
    const auto& roster = company(owner).brothers;
    auto it = std::find_if(roster.begin(), roster.end(), [id](const Brother& value) {
        return value.id == id;
    });
    return it == roster.end() ? nullptr : &*it;
}

bool Session::ownsOnlyActor(const Event& event, std::string& reason) const {
    if (event.actor != event.target) {
        reason = "private company event cannot target the other company";
        return false;
    }
    return true;
}

bool Session::apply(const Event& event, std::string& reason) {
    reason.clear();
    if ((event.actor != PartyId::A && event.actor != PartyId::B) ||
        (event.target != PartyId::A && event.target != PartyId::B)) {
        reason = "invalid company identity";
        return false;
    }
    auto& actor = company(event.actor);
    switch (event.kind) {
    case EventKind::SetWorldReady:
        if (!ownsOnlyActor(event, reason) || event.amount != 1) {
            if (reason.empty()) reason = "invalid world readiness event";
            return false;
        }
        world_.readyMask |= partyMask(event.actor);
        return true;

    case EventKind::ReportCompanyStatus: {
        if (!ownsOnlyActor(event, reason)) return false;
        if (event.amount < 0 || event.amount > 1000000000 ||
            event.x < 0 || event.x > 1000000 ||
            event.y < 0 || event.y > 1000000 ||
            event.brotherId > 1000000 || event.reportMedicine > 1000000 ||
            event.reportBrothers > 64) {
            reason = "invalid company status report";
            return false;
        }
        if (!actor.hasStatusReport || actor.reportedMoney != static_cast<std::uint64_t>(event.amount) ||
            actor.food != static_cast<std::uint32_t>(event.x) ||
            actor.reportedAmmo != static_cast<std::uint32_t>(event.y) ||
            actor.reportedParts != event.brotherId ||
            actor.reportedMedicine != event.reportMedicine ||
            actor.reportedBrothers != event.reportBrothers) {
            actor.reportedMoney = static_cast<std::uint64_t>(event.amount);
            actor.food = static_cast<std::uint32_t>(event.x);
            actor.reportedAmmo = static_cast<std::uint32_t>(event.y);
            actor.reportedParts = event.brotherId;
            actor.reportedMedicine = event.reportMedicine;
            actor.reportedBrothers = event.reportBrothers;
            actor.hasStatusReport = true;
            ++actor.statusRevision;
        }
        return true;
    }

    case EventKind::MoveCompany:
        if (!ownsOnlyActor(event, reason)) return false;
        actor.worldX = event.x;
        actor.worldY = event.y;
        actor.hasWorldPosition = true;
        return true;

    case EventKind::SpendGold:
        if (!ownsOnlyActor(event, reason)) return false;
        if (event.amount < 0 || actor.gold < event.amount) {
            reason = "insufficient private company gold";
            return false;
        }
        actor.gold -= event.amount;
        return true;

    case EventKind::ChangeRole:
        if (!ownsOnlyActor(event, reason)) return false;
        if (!isValidRole(event.role)) {
            reason = "invalid company role";
            return false;
        }
        actor.role = event.role;
        return true;

    case EventKind::BattleOrder:
        if (!world_.battleActive) {
            reason = "battle order outside an active encounter";
            return false;
        }
        if (event.target != event.actor || brother(event.actor, event.brotherId) == nullptr) {
            reason = "battle order is not owned by the acting company";
            return false;
        }
        if (world_.activeBrotherId != 0 &&
            (world_.activeBrotherId != event.brotherId ||
             world_.activeBrotherOwner != event.actor)) {
            reason = "battle order is not for the active brother";
            return false;
        }
        return true;

    case EventKind::TransferGold:
        if (event.actor == event.target || event.amount <= 0 || actor.gold < event.amount ||
            company(event.target).gold > std::numeric_limits<std::int64_t>::max() - event.amount) {
            reason = "invalid or unaffordable explicit company transfer";
            return false;
        }
        actor.gold -= event.amount;
        company(event.target).gold += event.amount;
        return true;

    case EventKind::SetWorldPaused:
        if (event.actor != PartyId::A || event.target != PartyId::A ||
            (event.amount != 0 && event.amount != 1) ||
            event.brotherId != 0 || event.x != 0 || event.y != 0) {
            reason = "only the host may set a valid authoritative pause state";
            return false;
        }
        world_.paused = event.amount == 1;
        return true;

    case EventKind::AdvanceWorld:
        if (event.actor != PartyId::A || event.target != PartyId::A) {
            reason = "only the host company may advance the authoritative world clock";
            return false;
        }
        if (event.amount <= 0 || event.amount > 24) {
            reason = "world advance must be between 1 and 24 hours";
            return false;
        }
        if (world_.battleActive) {
            reason = "world clock cannot advance during a battle";
            return false;
        }
        if (world_.paused) {
            reason = "world clock cannot advance while paused";
            return false;
        }
        if (world_.tick > std::numeric_limits<std::uint64_t>::max() - static_cast<std::uint64_t>(event.amount)) {
            reason = "world clock exhausted";
            return false;
        }
        world_.tick += static_cast<std::uint64_t>(event.amount);
        return true;

    case EventKind::BeginBattle:
        if (event.actor != PartyId::A || event.target != PartyId::A || world_.battleActive) {
            reason = "only the host may begin a battle when none is active";
            return false;
        }
        world_.battleActive = true;
        world_.activeBrotherId = 0;
        return true;

    case EventKind::EndBattle:
        if (event.actor != PartyId::A || event.target != PartyId::A || !world_.battleActive) {
            reason = "only the host may end an active battle";
            return false;
        }
        world_.battleActive = false;
        world_.activeBrotherId = 0;
        return true;

    case EventKind::SyncCompanyAsset: {
        if (event.actor != PartyId::A || event.amount < 0) {
            reason = "only the host may synchronize a nonnegative company asset";
            return false;
        }
        auto* value = assetAmount(company(event.target), static_cast<AssetKind>(event.x));
        if (value == nullptr) {
            reason = "invalid company asset kind";
            return false;
        }
        *value = event.amount;
        return true;
    }

    case EventKind::SpendResource: {
        if (!ownsOnlyActor(event, reason)) return false;
        auto* value = assetAmount(actor, static_cast<AssetKind>(event.x));
        if (value == nullptr || event.x == static_cast<std::int32_t>(AssetKind::Money) ||
            event.amount <= 0 || *value < event.amount) {
            reason = "invalid or unaffordable private resource spend";
            return false;
        }
        *value -= event.amount;
        return true;
    }

    case EventKind::TransferResource: {
        auto* source = assetAmount(actor, static_cast<AssetKind>(event.x));
        auto* destination = assetAmount(company(event.target), static_cast<AssetKind>(event.x));
        if (event.actor == event.target || source == nullptr || destination == nullptr ||
            event.x == static_cast<std::int32_t>(AssetKind::Money) ||
            event.amount <= 0 || *source < event.amount ||
            *destination > std::numeric_limits<std::int64_t>::max() - event.amount) {
            reason = "invalid or unaffordable explicit resource transfer";
            return false;
        }
        *source -= event.amount;
        *destination += event.amount;
        return true;
    }

    case EventKind::HireBrother: {
        if (!ownsOnlyActor(event, reason)) return false;
        if (world_.battleActive || event.brotherId == 0 || event.amount < 0 ||
            actor.gold < event.amount || actor.brothers.size() >= 64 ||
            brother(PartyId::A, event.brotherId) != nullptr ||
            brother(PartyId::B, event.brotherId) != nullptr) {
            reason = "invalid private roster hire";
            return false;
        }
        actor.gold -= event.amount;
        actor.brothers.push_back(Brother{event.brotherId, event.actor,
                                         "Brother " + std::to_string(event.brotherId)});
        return true;
    }

    case EventKind::DismissBrother: {
        if (!ownsOnlyActor(event, reason)) return false;
        auto it = std::find_if(actor.brothers.begin(), actor.brothers.end(),
                               [&](const Brother& value) { return value.id == event.brotherId; });
        if (world_.battleActive || it == actor.brothers.end() || actor.brothers.size() <= 1) {
            reason = "invalid private roster dismissal";
            return false;
        }
        actor.brothers.erase(it);
        return true;
    }

    case EventKind::OfferContract: {
        const auto it = std::find_if(world_.contractOffers.begin(), world_.contractOffers.end(),
                                     [&](const ContractOffer& offer) {
                                         return offer.id == event.brotherId;
                                     });
        if (event.actor != PartyId::A || event.target != PartyId::A ||
            event.brotherId == 0 || (event.amount != 0 && event.amount != 1) ||
            it != world_.contractOffers.end() || world_.contractOffers.size() >= 256) {
            reason = "invalid host contract offer";
            return false;
        }
        world_.contractOffers.push_back(ContractOffer{event.brotherId, event.amount == 1});
        return true;
    }

    case EventKind::AcceptContract: {
        if (!ownsOnlyActor(event, reason)) return false;
        auto it = std::find_if(world_.contractOffers.begin(), world_.contractOffers.end(),
                               [&](const ContractOffer& offer) {
                                   return offer.id == event.brotherId;
                               });
        const auto ownMask = partyMask(event.actor);
        const auto otherMask = partyMask(event.actor == PartyId::A ? PartyId::B : PartyId::A);
        if (world_.battleActive || actor.activeContractId != 0 ||
            it == world_.contractOffers.end() || (it->acceptedMask & ownMask) != 0 ||
            (!it->joint && (it->acceptedMask & otherMask) != 0)) {
            reason = "contract is not available to this company";
            return false;
        }
        actor.activeContractId = event.brotherId;
        it->acceptedMask |= ownMask;
        return true;
    }

    case EventKind::FinishContract: {
        auto it = std::find_if(world_.contractOffers.begin(), world_.contractOffers.end(),
                               [&](const ContractOffer& offer) {
                                   return offer.id == event.brotherId;
                               });
        if (event.actor != PartyId::A || it == world_.contractOffers.end() ||
            company(event.target).activeContractId != event.brotherId) {
            reason = "only the host may finish an active company contract";
            return false;
        }
        company(event.target).activeContractId = 0;
        it->finishedMask |= partyMask(event.target);
        if (!it->joint || it->finishedMask == 3) world_.contractOffers.erase(it);
        return true;
    }

    case EventKind::CloseContractOffer: {
        auto it = std::find_if(world_.contractOffers.begin(), world_.contractOffers.end(),
                               [&](const ContractOffer& offer) {
                                   return offer.id == event.brotherId;
                               });
        if (event.actor != PartyId::A || event.target != PartyId::A ||
            it == world_.contractOffers.end() ||
            company(PartyId::A).activeContractId == event.brotherId ||
            company(PartyId::B).activeContractId == event.brotherId) {
            reason = "host cannot close an active contract offer";
            return false;
        }
        world_.contractOffers.erase(it);
        return true;
    }

    case EventKind::SetActiveBrother:
        if (event.actor != PartyId::A || !world_.battleActive ||
            brother(event.target, event.brotherId) == nullptr) {
            reason = "only the host may select a registered active brother";
            return false;
        }
        world_.activeBrotherId = event.brotherId;
        world_.activeBrotherOwner = event.target;
        return true;
    }
    reason = "unknown event";
    return false;
}

} // namespace bbcoop::protocol
