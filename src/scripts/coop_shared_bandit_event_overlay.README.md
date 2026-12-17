# Dry vanilla EventScreen integration seam

Injectable module only. No official scripts edited, launcher/overlay runner
or game calls changed; no claim that the engine JS button layout accepts the
extra button until a disposable game run proves it.

1. In v9-generated EventScreen decoration, call original
   convertEventToUIData, then overlay.decorate(screen,data,event,proposal,
   localizedLabel). Proposal is a coordinator-owned record containing only
   Runtime, World, Policy, Adapter, Contract and Frontier; it must already
   identify a matched canonical, accepted-for-display candidate. No proposal
   (or invalid target, wrong screen, personal/active contract) means stock UI.
2. On native onButtonPressed entry pass the real original screen and manager
   methods into overlay.dispatch. The appended ID is fresh per render and
   never used by any vanilla world hotkey. Stock buttons stay on their original
   path. The special route consumes the ID and relays exactly one native
   Contracts.processInput(0), only while the matching Overview is still
   on-screen with fresh active room scope. Never call this route from network
   input. Invalidate on hide/destroy/session switch (next decoration already
   invalidates the previous render).
3. Publish Adapter.m.LocalChoice only after the actual callback created the
   matching stock Running contract. Keep original results and callbacks; UI
   selection is not evidence that the peer's stock activation ran.
4. Integration still requires verified JS support for arbitrary button IDs,
   explicit protocol demux, paired, authenticated post-activation readiness,
   renderer/keyboard regression, and separately verified raid settlement.
