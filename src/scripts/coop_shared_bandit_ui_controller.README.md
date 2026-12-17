# Shared stock contract UI controller (source only, not enabled by release)

Production uses an explicit true release opt-in and an authenticated
transport adapter. Use one controller per role and one exclusive invitation
attempt per session. Attach(runtime, World, transport, enabled) needs:
- activationEndpoint(runtime): a provider-compatible facade whose logical
  activation channel is peer-authenticated and reliable/ordered, with
  status/session/scope methods bound to the same runtime. Legacy provider
  method names include QA and its open handshake passes a historical marker;
  implement that handshake as production capability/endpoint validation in
  the facade, not by arming a test feature or exposing the marker in UI.
- publishOffer(document) returns true only after the control message is
  queued. takeOffer returns only authenticated host control messages and
  does not consume CAB1 provider traffic. Both channels are exclusive.
- freshOffer() allocates non-repeating Offer/Revision/Nonce within session.
  rememberInvitation(parsed) rejects repeated/stale host advertisements even
  after reset. retireAttempt(proposal) proves session-scoped queues are
  retired before another attempt is made. Do not retain across a new session.

Real UI:
1. Show an Invite action only at the host's supported stock Overview and call
   inviteFromUI from its actual click. Call tick outside render. Advertisement
   does not commit the local contract.
2. Guest prompt can read the validated proposal after CHOOSE; carry only its
   canonical objective, never the host engine IDs. Guest visits normal
   employer and elects to match the currently visible stock Overview via
   selectGuestOfferFromUI. Refresh existing event presentation after either
   local action, without re-running stock negotiation.
3. render decorates only the chosen exact stock Overview. route callback to
   buttonFromUI preserving original screen and manager functions. Hide and
   disconnect invalidate the button. A player can decline through close or
   take the normal stock path. Already accepted stock contracts stay personal;
   closing the invitation never undoes their advance or mutates their target.
4. Location coordinator calls mayAdmit(expectedObjective) immediately before
   its synchronous authoritative transition; only once successfully admitted
   call admitted() for the bound policy. The caller owns transition and
   confirmed settlement. Afterwards reset only when terminal/retired.

Verification is standalone controller, event overlay, and activation-provider
simulation only. No injected game menu, JS rendering, production C++ facade,
transport channel allocation, release manifest, two-PC runtime or late-cancel
atomicity were added or verified here.
