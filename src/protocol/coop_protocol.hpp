#pragma once

#include <cstdint>
#include <string>
#include <unordered_map>
#include <vector>

namespace bbcoop::protocol {

enum class PartyId : std::uint8_t { A = 0, B = 1 };
enum class CompanyRole : std::uint8_t { Scout, Quartermaster, Negotiator, Tactician };
enum class AssetKind : std::int32_t { Money = 0, Ammo = 1, ArmorParts = 2, Medicine = 3 };
enum class EventKind : std::uint8_t {
    MoveCompany,
    SpendGold,
    ChangeRole,
    BattleOrder,
    TransferGold,
    AdvanceWorld,
    BeginBattle,
    EndBattle,
    SyncCompanyAsset,
    SpendResource,
    TransferResource,
    HireBrother,
    DismissBrother,
    OfferContract,
    AcceptContract,
    FinishContract,
    CloseContractOffer,
    SetActiveBrother,
    ReportCompanyStatus,
    SetWorldReady,
    SetWorldPaused,
};

struct Brother {
    std::uint32_t id{};
    PartyId owner{PartyId::A};
    std::string name;
    int hitpoints{100};
    int actionPoints{9};
};

struct Company {
    PartyId id{PartyId::A};
    std::string name;
    std::int64_t gold{0};
    std::int32_t renown{0};
    std::int32_t worldX{0};
    std::int32_t worldY{0};
    CompanyRole role{CompanyRole::Scout};
    std::vector<Brother> brothers;
    bool hasWorldPosition{false};
    std::int64_t ammo{0};
    std::int64_t armorParts{0};
    std::int64_t medicine{0};
    std::uint32_t activeContractId{0};
    // Observed vanilla assets from this company's own client. This report
    // is informational until gameplay actions are fully host-authoritative.
    bool hasStatusReport{false};
    std::uint64_t statusRevision{0};
    std::uint64_t reportedMoney{0};
    std::uint32_t food{0};
    std::uint32_t reportedAmmo{0};
    std::uint32_t reportedParts{0};
    std::uint32_t reportedMedicine{0};
    std::uint32_t reportedBrothers{0};
};

struct ContractOffer {
    std::uint32_t id{0};
    bool joint{false};
    std::uint8_t acceptedMask{0};
    std::uint8_t finishedMask{0};
};

struct World {
    std::uint64_t seed{0};
    std::uint64_t tick{0};
    bool battleActive{false};
    std::vector<ContractOffer> contractOffers;
    std::uint32_t activeBrotherId{0};
    PartyId activeBrotherOwner{PartyId::A};
    std::uint8_t readyMask{0};
    bool paused{false};
};

struct Event {
    EventKind kind{EventKind::MoveCompany};
    PartyId actor{PartyId::A};
    PartyId target{PartyId::A};
    // A numeric subject ID: brother for roster/battle events, contract for
    // contract events. Host-assigned IDs must map to exact game objects.
    std::uint32_t brotherId{0};
    // AssetKind for resource events; existing movement events use x as X.
    std::int32_t x{0};
    std::int32_t y{0};
    std::int64_t amount{0};
    CompanyRole role{CompanyRole::Scout};
    // ReportCompanyStatus extends the 24-byte event with these two fields.
    std::uint32_t reportMedicine{0};
    std::uint32_t reportBrothers{0};
};

class Session {
public:
    explicit Session(std::uint64_t seed);

    const World& world() const noexcept { return world_; }
    const Company& company(PartyId id) const noexcept;
    bool apply(const Event& event, std::string& reason);

private:
    Company& company(PartyId id) noexcept;
    Brother* brother(PartyId owner, std::uint32_t id) noexcept;
    const Brother* brother(PartyId owner, std::uint32_t id) const noexcept;
    bool ownsOnlyActor(const Event& event, std::string& reason) const;

    World world_;
    Company companies_[2];
};

} // namespace bbcoop::protocol
