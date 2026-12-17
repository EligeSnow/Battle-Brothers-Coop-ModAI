# Shared stock bandit contracts (source-only)

This testable code is **not wired into the live mod**. Normal personal contracts
stay on their existing independent stock paths. The current policy understands
only ordinary `contract.drive_away_bandits` at a supported bandit site; named
leaders and unrelated contract/event variants must stay on the existing path.

## Integration boundaries

1. While both clients are on the campaign map with no scoped assignment, choose
   a canonical offer shared by both: session, generated offer/revision/nonce,
   stock contract type, employer tile, and target tile plus site kind. A matching
   display title or local game ID is not a match. If there is no corresponding
   stock offer on a player's local world, do not accept or synthesize one.
2. Reserve the existing reliable host document flow and authenticated native
   guest `QV1` lane for the short decision exchange. Demultiplex the proposal
   and decision from siege/tactical traffic. Call local acceptance only from
   each player's explicit choice. Do not equate transport ACK with local
   activation of a stock contract.
3. Before allowing the siege, require a separate readiness confirmation that
   both matching stock contracts are actually active on their own worlds.
   `bindLocalContract` captures the engine object and role-local payment sources,
   not an amount or contract ID supplied by the peer. Keep the existing
   location settlement check; permit a local guest/host match only for the
   corresponding legitimately accepted contract. `bindBattle` requires the
   native assignment for both parties and the matching local site ticket.
4. After the agreed victory and actual retirement of that site on both maps,
   allow the local stock contract update to advance to Return. The optional
   `advanceStockReturn` hook drives that native transition once in a quiet
   world even if the campaign is paused. If the stock contract opens a normal
   after-battle choice, let the player handle it rather than closing it.
5. The local `settle` method invokes only the stock Success1 action. The
   role-specific receipt is marked attempted before any callback, and paid
   only if the expected local amount, active contract, and completion count
   are consistent. An unresolved partial stock callback must not be retried
   automatically. Keep stock world state and receipt in the same save;
   an actual paired runtime/restart test is still required.

There is no distributed shared purse and no synthetic coin credit. A raw
contract vote, proximity, terrain/target agreement, or a stale victory string
cannot independently award anything.

## Tests

From the checkout, run both standalone tests with a compatible Squirrel CLI:

- `src/scripts/coop_shared_bandit_contract_test.nut`
- `src/scripts/coop_shared_bandit_contract_wire_test.nut`

Before shipping: run a real two-client stock fight with two explicit
acceptances, then prove both receive their own stock terms once (including
a guest-led test), each distinct personal contract remains independent,
mismatches and refusal do not start a fight, and a cold load does not pay again.
