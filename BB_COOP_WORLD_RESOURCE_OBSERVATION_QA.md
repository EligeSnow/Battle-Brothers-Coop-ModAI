# Resource-consumption diagnosis in disposable v9 roles

After assembling each generated v9 disposable role, run
test_bbcoop_world_resource_observation_overlay_qa.ps1 -Mod <role mod>.
Use -DryRun to verify the two anchors without writing. Do not stage into an
install, regular campaign, or a release package. The overlay records clock
and gating data around the unmodified stock Assets.update, once at its
existing call site. It does not add a resource update, toggle provisions,
advance virtual time, alter players' economy, or write a save.

With both roles on the map: compare five seconds paused, then unpause as
host, actively walk each party on ordinary terrain and record at least two
game-hour boundaries. Leave the normal clock running to the first later day
past hour 8 (Day 1 starts as already paid). Repeat map steps after closing a
town/event to catch auto-pause and after a confirmed cold resume. Do not rely
on a short static topbar screenshot: food UI may round while raw food changes.

Collect COOP_RESOURCE_QA_FRAME and COOP_RESOURCE_QA_NATIVE_UPDATE for both
roles. Frame records show native session pause, local/auto-pause, cold gate,
speed, virtual clock and stock consumption/provision flags. Native update
records show raw food change, food virtual-time delta, and actual local
wage delta compared to that role's stock roster cost. A raw decrease can
include stale provisions expiring; inspect stable fresh provisions for a
consumption witness. A changed money balance during other effects isn't by
itself a wage witness. A stock profile with no food or no wages cannot
demonstrate the respective debit. Do not synthesize resources or bills.
