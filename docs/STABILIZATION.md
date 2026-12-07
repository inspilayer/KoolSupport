# KoolSupport 1.2 stabilization plan — 2026-12-04

Inspired by the original [Tips for New Vibe Coders post](https://www.reddit.com/r/wowaddons/s/GnFjeooXaC); ignore comment thread. Scope freeze except the owner's explicit request for a separate Controller Support Lite candidate after rc.21. User is product owner; engineer owns implementation, profiling, regression tests and packaging.

## Status
- [x] rc.20 opt-in instrumentation implemented in manual install ZIP (74 Lua files compile; mock profiling test passes; TOC paths and ZIP integrity checked).
- [x] rc.20 live AV baseline recorded (329.8 seconds; see handoff).
- [ ] Comparable rc.21 live validation; do not claim a speedup or promote stable without evidence.
- [x] Mirror exact rc.20 ZIP and extracted source in GitHub, verified against local Git blob/tree hashes.
- [ ] Reconcile legacy packaging/CI paths with current `manual-candidate/KoolSupport/` source. Before any source PR, confirm baseline and use a non-destructive branch. See CHAT-TRANSITION.
- [x] rc.21 runtime efficiency implemented and locally packaged: event batching, dormant combat work, scratch buffers, eight cached pages, saved profiler history. 71 mocked assertions; live validation pending; exact source and archive mirrored.
- [x] Mirror exact rc.21 candidate and runtime test; verified Git tree/blob hashes.
- [ ] Certify rc.21 in client; finish refresh contracts for remaining dynamic pages where appropriate.
- [ ] Controller Support Lite (owner-requested separate feature): see [scope](CONTROLLER-SUPPORT-LITE.md).
- [ ] rc.22 Vault/Sync efficiency: category-specific event-driven scans, coalescing; cache serialization by changed character, profile large snapshots and incremental sync. No changes to trust, wire format or cache semantics unless separately justified and tested.
- [ ] rc.23 native UI cleanup: simplified defaults, advanced settings separate, native widgets/fonts, Big Bag/Big Book workflows, private sync setup. No removal of existing functionality.
- [ ] rc.24 regression certification: fresh and upgraded installs, all module toggles, two-license private sync including alt swaps, learned recipes, bag/bank/mail/gear, native macros, combat/secret restrictions, frame and CPU regression.
- [ ] 1.2.0 stable: owner signoff and manual CurseForge ZIP; no automatic release/tag.

## rc.20 benchmark
Install same rc.20 on both clients; retain WTF. For each scenario, run /ksperf native outside combat, /ksperf start, execute scenario, /ksperf stop outside combat, /ksperf report, /ksperf native. Start resets the session counters. Report lists inclusive call time (ms), mean, peak and >=5ms calls; nested totals must NOT be added. Native profiler metric units/availability are client-dependent. Wrapper sampling adds overhead; native-only runs with profiler stopped are the reference. No new timer or persistent telemetry. /ksperf reset clears stopped counters. No names/payloads/keys printed.

Scenarios: 60s idle in town, 60s combat or comparable dungeon section (start/stop outside combat), 30 settings page changes, open/search/scroll/resize Big Bag and Big Book, scan bank/mail/professions, private sync on two clients incl new alt + peer offline. Record hardware/FPS, module selections, local/linked roster sizes, scenario duration, memory before/after, native recent/session average and peak, count >5ms, custom rows and pool sizes. Use same setup before/after. Memory can reflect caches or GC, not necessarily leaks.

Proposed targets, NOT measured: idle <0.05ms/frame, normal combat <0.20ms/frame, routine >5ms frames zero, disabled modules effectively dormant, stable page allocations after warmup, no inventory scan or transfer during combat, no repeated offline whisper spam. Use native measurements to validate; no arbitrary memory cap for cached inventories.

## rc.20 scope / limits
Perf.lua loaded last. Start installs temporary wrappers of selected public methods and CombatText's addon-owned OnUpdate; stop restores matching originals, preserves return arity/nils. Counts page pane creations and serialization bytes and accepted/rejected calls reaching the normal sync API; counts are not total WoW frames, successful delivery, or all private-handshake/early-rejected messages. Reports frame pool sizes. No profiling of every event/local callback, including vendor tracker internals. Native profiler / memory may be unavailable; explicit commands fail gracefully for missing APIs. Need live testing of script hooking, overhead and API behavior. No runtime optimization in rc.20.

Automated candidate gate: `python3 scripts/check_manual_candidate.py` (also CI `manual-candidate`). It checks exact archive/source parity, recorded checksum, TOC/version, Lua syntax and focused profiler regression. No publishing.

See the current rc.21 checkpoint in CHAT-TRANSITION.md for measured AV baseline, exact ZIP checksum, changes and unresolved import/validation gates.
