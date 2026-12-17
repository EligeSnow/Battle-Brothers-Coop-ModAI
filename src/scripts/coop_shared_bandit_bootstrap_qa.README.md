# Disposable shared stock bootstrap

Install only in disposable generated QA roles with the acceptance, wire,
event overlay and application provider scripts already staged. Kick off when
both rooms report LIVE, WORLD and no scoped encounter; pass the same
host-coordinated canonical proposal (Seed, Offer, Revision, Nonce, Objective,
Key), local World and opt-in QA marker BB-COOP-SHARED-STOCK-BOOTSTRAP-QA-1.
Do not reset or generate offers: findOffer returns only one naturally
generated open offer matching that objective. An unstarted offer predicts its
target via the same nearest brigand site query as stock start and requires a
second match against the actual stock Destination once opened.

Schedule tick from world QA after input and GUI visibility update. The
fixture can move only its disposable local company to the offer town. It uses
town screen onContractClicked then EventScreen onButtonPressed through stock
negotiation, compares actual destination at Overview and waits for exact
authenticated dual PREP and own native delivery ACK. It then invokes the QA
shared button explicitly through the event overlay, using the original
manager processInput(0), not a direct state change. Wait for both roles'
COOP_SHARED_STOCK_BOOTSTRAP_RUNNING and COOP_SHARED_STOCK_BOOTSTRAP_READY
for the same key. Require your external timeout (e.g. 45 seconds) plus
COOP_SHARED_STOCK_BOOTSTRAP_REFUSED handling; if one client has no matching
offer, record that attempt as a fixture skip and discard both role worlds.
If an offer expires, do not fabricate one. This fixture has no raid,
settlement, game install or visible JS verification.
