#pragma once

#include "coop_host.hpp"
#include "world_encounter_request.hpp"
#include "scoped_victory.hpp"
#include "application_lane.hpp"

#include <array>
#include <chrono>
#include <cstdint>
#include <deque>
#include <memory>
#include <optional>
#include <string>
#include <string_view>

namespace bbcoop::session {

enum class PollResult { NoPacket, Handled, Error };

enum class PeerLink { Disabled, Connecting, Live, Lost };

// Wire observations only. Equality does not prove that the game is paused,
// UI is quiescent, or that a delivered script command was applied successfully.
struct CheckpointTransportStamp {
    std::uint64_t seed{};
    std::uint64_t snapshotSequence{};
    std::uint64_t worldTick{};
    std::array<std::uint64_t, transport::kCheckpointWorldDataKindCount> hostWorldData{};
    std::uint64_t guestRoster{};
    std::uint64_t guestCommand{};
    bool operator==(const CheckpointTransportStamp&) const = default;
};

class PeerPulse {
public:
    using Clock = std::chrono::steady_clock;
    void enable(std::chrono::milliseconds silence) {
        timeout_ = silence;
    }
    bool enabled() const noexcept { return timeout_.count() > 0; }
    void connected() noexcept {
        receivedAt_ = Clock::now();
    }
    PeerLink state() const noexcept {
        if (!enabled()) return PeerLink::Disabled;
        if (receivedAt_ == Clock::time_point{}) return PeerLink::Connecting;
        return Clock::now() - receivedAt_ >= timeout_ ? PeerLink::Lost : PeerLink::Live;
    }
    bool due() const noexcept {
        return enabled() && Clock::now() - sentAt_ >= std::chrono::milliseconds(250);
    }
    std::uint64_t next() const noexcept { return sent_ + 1; }
    void sent() noexcept { ++sent_; sentAt_ = Clock::now(); }
    void receive(std::uint64_t sequence) noexcept {
        if (enabled() && sequence > received_) {
            received_ = sequence;
            receivedAt_ = Clock::now();
        }
    }

private:
    std::chrono::milliseconds timeout_{0};
    Clock::time_point receivedAt_{}, sentAt_{};
    std::uint64_t received_{0}, sent_{0};
};


// Host A owns the shared world model. Network IO is explicit: call poll(0)
// from a frame or a worker thread. Only guest B is accepted on the wire.
class HostSession {
public:
    bool open(std::uint16_t port, std::uint64_t seed, std::string secret,
              bool allowLan, std::string& reason);
    bool open(std::uint16_t port, std::uint64_t seed, std::string secret,
              bool allowLan, std::string& reason, std::string_view bindIPv4, std::string_view peerIPv4 = {});
    PollResult poll(int timeoutMilliseconds, std::string& reason);
    void enablePeerWatch(std::chrono::milliseconds timeout) { pulse_.enable(timeout); }
    PeerLink peerLink() const noexcept { return pulse_.state(); }
    bool publishHostEvent(std::uint64_t requestSequence, const protocol::Event& event,
                          std::string& reason);
    bool publishWorldData(transport::WorldDataKind kind, std::string text,
                          std::string& reason);
    const transport::WorldDataDocument& worldData(transport::WorldDataKind kind) const;
    std::uint64_t worldDataAckedRevision(transport::WorldDataKind kind) const;
    const transport::WorldDataDocument& guestRoster() const noexcept {
        return guestRosterDocument_;
    }
    // Reads a delivered, authenticated guest request once. Delivery ACK is
    // not game acceptance; caller validates ownership/epoch before applying.
    bool takeGuestTactical(std::string& text);
    // The scenario opts in once it has an independent retreat consumer.
    void enableRetreatInbox() noexcept { retreatInboxEnabled_ = true; }
    bool armScopedBandage(std::uint64_t battle);
    bool armScopedThrowNet(std::uint64_t battle);
    bool armScopedExtendedStances(std::uint64_t battle);
    bool takeGuestRetreat(std::string& text);
    // A received intent is only an observation; the host still verifies the
    // actual hostile party, consent and both positions before admission.
    void enableWorldEncounterInbox() noexcept { worldEncounterInboxEnabled_ = true; }
    bool takeGuestWorldEncounter(WorldEncounterRequest& request);
    // Applies only the latest, bounded, already-delivered intent. The caller
    // has independently verified the live hostile party and joint consent.
    std::optional<std::uint64_t> admitVerifiedGuestWorldEncounter(
        const WorldEncounterRequest& request, bool consentingAllyNearby);
    bool dismissGuestWorldEncounter(const WorldEncounterRequest& request) noexcept;
    // The host supplies the checked reinforcement edge at a safe tactical boundary.
    bool admitVerifiedGuestReinforcement(const WorldEncounterRequest& request, CombatEdge verifiedEdge);
    // Called by the local native host adapter after it resolves the actual
    // hostile and nearby host position. Does not enlist the guest.
    std::optional<std::uint64_t> admitVerifiedHostWorldEncounter(std::uint32_t opponent);
    // Only the host stock-AI callback may call this, after its guest adapter
    // has matched the arrival proof. This is not a guest click or invitation.
    std::optional<std::uint64_t> admitVerifiedGuestDefense(
        std::uint32_t opponent, std::uint64_t observedSnapshot, std::int32_t bx, std::int32_t by);
    bool claimUnstartedHostWorldEncounter(std::uint64_t id, std::uint32_t opponent);
    bool abortUnstartedHostWorldEncounter(std::uint64_t id, std::uint32_t opponent);
    bool completeClaimedHostWorldEncounter(std::uint64_t id, std::uint32_t opponent);
    // Merely observes an exact active host-only claim; no save or transport mutation.
    std::string hostSoloWitness(std::string_view witness) const;
    void enableScopedVictoryInbox() noexcept { scopedVictoryInboxEnabled_ = true; }
    bool takeGuestScopedVictory(ScopedVictory& victory);
    // Caller has verified that its local native tactical outcome has the
    // same scope, opponent, final epoch and roster digest.
    bool settleVerifiedGuestVictory(const ScopedVictory& victory);
    void enableApplicationLane() noexcept { applicationEnabled_ = true; }
    std::optional<std::uint64_t> publishApplication(ApplicationChannel channel, std::string_view text) {
        return applicationEnabled_ && clientJoined_ && peerLink() != PeerLink::Lost
            ? application_.publish(channel, text) : std::nullopt;
    }
    std::optional<std::string> takeApplication(ApplicationChannel channel) {
        auto body = applicationEnabled_ && peerLink() != PeerLink::Lost ? application_.take(channel) : std::nullopt;
        return body;
    }
    std::uint64_t applicationAcked(ApplicationChannel channel) const noexcept {
        return application_.acked(channel);
    }
    bool clientJoined() const noexcept { return clientJoined_; }
    std::uint16_t port() const noexcept { return socket_.port(); }
    transport::WorldMapSnapshot snapshot() const;
    // Host-local adapter only. Caller verifies native encounter evidence.
    // Accepted changes update the next authenticated snapshot.
    bool admitVerifiedEncounter(std::uint64_t id, std::uint32_t opponent,
                                protocol::PartyId starter, bool consentingAllyNearby);
    bool settleVerifiedEncounter(std::uint64_t id, protocol::PartyId reporter);
    bool reinforceAtVerifiedBoundary(std::uint64_t id, protocol::PartyId joining, CombatEdge edge);
    bool withdrawVerifiedCompany(std::uint64_t id, protocol::PartyId withdrawing);
    std::uint64_t snapshotSequence() const noexcept { return snapshotSequence_; }
    std::optional<CheckpointTransportStamp> checkpointTransportStamp() const;
    const protocol::Session& state() const { return host_->state(); }

private:
    void markScopedSnapshotChanged() noexcept;
    bool handleHello(const transport::Frame& frame, const transport::Endpoint& source,
                     std::string& reason);
    bool sendSnapshot(std::string& reason);
    bool sendNextWorldDataChunk(std::string& reason);

    struct OutgoingWorldData {
        transport::WorldDataDocument document;
        std::uint64_t ackedRevision{0};
        std::uint16_t nextChunk{0};
        std::chrono::steady_clock::time_point lastCompleteSend{};
    };

    transport::UdpPeer socket_;
    std::unique_ptr<HostAuthority> host_;
    std::string secret_;
    transport::Endpoint clientEndpoint_{}; std::uint32_t permittedPeerIPv4_{0};
    PeerPulse pulse_{};
    std::array<std::uint8_t, 16> clientNonce_{};
    std::array<std::uint8_t, 16> hostNonce_{};
    std::array<std::uint8_t, 32> sessionKey_{};
    std::uint64_t snapshotSequence_{1};
    std::uint64_t lastAppliedARequest_{0};
    std::uint64_t lastAppliedBRequest_{0};
    std::chrono::steady_clock::time_point lastSnapshotSent_{};
    OutgoingWorldData outboundWorldData_[transport::kWorldDataKindCount];
    transport::WorldDataReassembler guestRosterIncoming_;
    transport::WorldDataDocument guestRosterDocument_;
    transport::WorldDataDocument guestTacticalDocument_;
    bool guestTacticalPending_{false};
    bool retreatInboxEnabled_{false};
    std::uint64_t bandageEncounter_{0};
    std::uint64_t throwNetEncounter_{0};
    std::uint64_t extendedStanceEncounter_{0};
    bool worldEncounterInboxEnabled_{false};
    bool scopedVictoryInboxEnabled_{false};
    std::optional<ScopedVictory> pendingScopedVictory_;
    struct HostWorldLaunchLease { std::uint64_t id; std::uint32_t opponent; };
    std::optional<HostWorldLaunchLease> unstartedHostWorldEncounter_;
    std::optional<HostWorldLaunchLease> startedHostWorldEncounter_;
    std::optional<WorldEncounterRequest> pendingWorldEncounter_;
    std::chrono::steady_clock::time_point worldEncounterReceivedAt_{};
    std::uint8_t nextWorldDataKind_{0};
    ApplicationLane application_{ApplicationSide::Host};
    bool applicationEnabled_{false};
    bool clientJoined_{false};
};

// Guest B keeps the latest host snapshot and never mutates host state locally.
class GuestSession {
public:
    bool open(std::uint16_t localPort, std::string_view hostIPv4,
              std::uint16_t hostPort, std::uint64_t seed,
              std::string secret, std::string& reason);
    bool open(std::uint16_t localPort, std::string_view hostIPv4, std::uint16_t hostPort,
              std::uint64_t seed, std::string secret, std::string& reason, std::string_view bindIPv4);
    void enablePeerWatch(std::chrono::milliseconds timeout) { pulse_.enable(timeout); }
    PeerLink peerLink() const noexcept { return pulse_.state(); }
    bool retryJoin(std::string& reason);
    PollResult poll(int timeoutMilliseconds, std::string& reason);
    bool sendEvent(std::uint64_t requestSequence, const protocol::Event& event,
                   std::string& reason);
    bool publishGuestRoster(std::string text, std::string& reason);
    const transport::WorldDataDocument& guestRoster() const noexcept {
        return guestRosterOutgoing_.document;
    }
    std::uint64_t guestRosterAckedRevision() const noexcept {
        return guestRosterOutgoing_.ackedRevision;
    }
    bool publishGuestTactical(std::string text, std::string& reason);
    bool publishGuestWorldEncounter(const WorldEncounterRequest& request, std::string& reason);
    bool publishGuestScopedVictory(const ScopedVictory& victory, std::string& reason);
    std::uint64_t guestTacticalAckedRevision() const noexcept {
        return guestTacticalAckedRevision_;
    }
    void enableApplicationLane() noexcept { applicationEnabled_ = true; }
    std::optional<std::uint64_t> publishApplication(ApplicationChannel channel, std::string_view text) {
        return applicationEnabled_ && joined_ && peerLink() != PeerLink::Lost
            ? application_.publish(channel, text) : std::nullopt;
    }
    std::optional<std::string> takeApplication(ApplicationChannel channel) {
        auto body = applicationEnabled_ && peerLink() != PeerLink::Lost ? application_.take(channel) : std::nullopt;
        return body;
    }
    std::uint64_t applicationAcked(ApplicationChannel channel) const noexcept {
        return application_.acked(channel);
    }
    bool joined() const noexcept { return joined_; }
    std::uint16_t port() const noexcept { return socket_.port(); }
    transport::WorldMapSnapshot snapshot() const noexcept { return snapshot_; }
    std::uint64_t snapshotSequence() const noexcept { return snapshotSequence_; }
    std::optional<CheckpointTransportStamp> checkpointTransportStamp() const;
    std::uint64_t lastAcknowledgedRequest() const noexcept { return lastAckRequest_; }
    std::uint64_t lastRejectedRequest() const noexcept { return lastRejectRequest_; }
    const std::string& lastRejectReason() const noexcept { return lastRejectReason_; }
    const transport::WorldDataDocument& worldData(transport::WorldDataKind kind) const {
        return worldData_.document(kind);
    }
    bool popNpcEntityStream(std::string& text);

private:
    bool sendNextGuestRosterChunk(std::string& reason);
    bool sendGuestTactical(std::string& reason);
    struct OutgoingGuestRoster {
        transport::WorldDataDocument document;
        std::uint64_t ackedRevision{0};
        std::uint16_t nextChunk{0};
        std::chrono::steady_clock::time_point lastCompleteSend{};
    };
    transport::UdpPeer socket_;
    transport::Endpoint hostEndpoint_{};
    PeerPulse pulse_{};
    std::string secret_;
    std::uint64_t seed_{0};
    std::array<std::uint8_t, 16> clientNonce_{};
    std::array<std::uint8_t, 16> hostNonce_{};
    std::array<std::uint8_t, 32> sessionKey_{};
    transport::WorldMapSnapshot snapshot_{};
    std::uint64_t snapshotSequence_{0};
    std::uint64_t lastServerReplySequence_{0};
    std::uint64_t lastAckRequest_{0};
    std::uint64_t lastRejectRequest_{0};
    std::string lastRejectReason_;
    transport::WorldDataReassembler worldData_;
    std::deque<transport::WorldDataDocument> npcEntityStreamQueue_;
    std::size_t npcEntityStreamQueueBytes_{0};
    std::uint64_t npcEntityStreamLastQueuedRevision_{0};
    OutgoingGuestRoster guestRosterOutgoing_;
    transport::WorldDataDocument guestTacticalOutgoing_;
    std::uint64_t guestTacticalAckedRevision_{0};
    std::chrono::steady_clock::time_point lastGuestTacticalSent_{};
    ApplicationLane application_{ApplicationSide::Guest};
    bool applicationEnabled_{false};
    bool joined_{false};
};

} // namespace bbcoop::session
