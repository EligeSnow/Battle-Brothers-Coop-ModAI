# Production stock trophy screen driver (source-only)

New authored files: `src/scripts/coop_item_trophy_screen_driver.nut`, `src/scripts/coop_item_claim_production_ledger.nut`, `src/scripts/coop_item_trophy_screen_driver_test.nut`. Provider/Live Bind/phase/screen gained explicit production initializers while preserving their existing QA callers and test behavior. The driver has no fixture items, synthetic click path, stash add, save flag or disk-confirmation callback.

## Wiring

- In the production lifecycle's injected Driver closure, capture the exact confirmed encounter's root, tactical layer and state. The tactical layer must have the proper stock-derived `coop_item_claim_result_screen` constructor (wired to stock visibility/loot queries). The injected Codec is the *same* configured vetted stock catalogue already used for the real captured loot and authenticated ITL1 proposal on both clients. Commands is the ITC1 codec. Captured passed to host is the exact lifecycle copy, while guest gets null. The driver rechecks host object identities directly against `state.NativeLocationLoot.m.Captured.Items`. The later transport manifest received by either role must exactly equal the previously agreed decision; it cannot substitute a different valid list.
- Stage these authored modules and all tested native adapter dependencies in the production candidate only after production lane/stock display selection explicitly offered. The production bridge needs `coopNativeArmApplicationLane`, `coopNativePublishApplication`, `coopNativeTakeApplication`, and `coopNativeApplicationAcked` with lane `t`; the driver does not fall back to QA names. Stock result-screen class constructor binding and production agreement remain caller responsibilities.
- Example exact closure:

```squirrel
local makeDriver=function(scope, doc, rows, captured, stageExit) {
    local driver=tactical.new("scripts/coop_item_trophy_screen_driver");
    if(!driver.configure(root,tactical,state,{
        Scope=scope,Document=doc,Codec=stockCodec,Commands=itc1,
        Captured=captured,StageExit=stageExit
    })) return null;
    return driver;
};
```

- Driver tick returns WAIT while the native window is initializing, players are choosing or acknowledgements remain. The only paths to Leave are the actual stock result callbacks while bound, and the callback sends the authenticated phase Leave. No native bulk, delete, raw stock exit, or alternate test pickup. Each owner rechecks real free slots and prepares exactly the matched native item; empty/unknown capacity and source mismatch never cause an unconfirmed stash write. The driver's handoff submits the exact phase-authorized object/ordinal/token set to lifecycle stageExit only after both actual Leaves; production provider independently requires both role handoffs, the exact transport ACK, and drained flight. Then READY. Native CEF absence beyond 12 seconds after Bind, link loss, changed encounter/scope, missing capability, malformed or failed handoff returns FROZEN and closes the claim intents. No time limit is applied merely because both players leave a correctly displayed window open. The lifecycle must continue to hold rather than use stock writeOwnerItems after shared failure.
- The separate world lifecycle consumes the one local stageExit ticket and must perform actual write-once stash deposit and durable paired receipt logic. This driver does not open a file, fake an attestation, call saveCampaign or automatically release a frozen tactical board. StageExit in the Squirrel harness is verified preflight only; the journal is never claimed complete.

## Verified / remaining

Run compatible sq.exe with `src/scripts/coop_item_trophy_screen_driver_test.nut`; require BB_LOOT_PROD_SCREEN_DRIVER=PASS. The test drives actual production Squirrel lifecycle, codecs, native transport interface, real Bind/Phase and exact stock screen callbacks against mocked CEF/native functions, with one-item contention, per-role stock ownership, unilateral Leave refusal, both handoffs, missing screen and disconnect. The QA suites still pass. This does not claim the production window was launched on real game clients. End-to-end needs the production native lane build, that exact UI constructor/safe result hook, authenticated decision/production stock profile, and both actual durable world-write adapters with independently verified candidate checkpoints.
