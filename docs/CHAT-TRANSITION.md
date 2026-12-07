# KoolSupport — canonical engineering handoff

**Repository:** https://github.com/inspilayer/KoolSupport  
**Updated:** 2026-12-07  
**Current manual candidate:** 1.2.0-rc.21 (Runtime Efficiency; local ZIP; repo mirror pending). Product owner uses manually uploaded CurseForge ZIPs. Do not automatically publish.

## Start every new chat here
Read this document from current main, root AGENTS.md, docs/STABILIZATION.md, docs/RELEASE-CHECKLIST.md and relevant source. Verify latest refs, PRs, actual manifest and ZIP. Do not treat old README/architecture/roadmap/CI assumptions as current. Historical 1.0 handoff is preserved at commit 10dc9ec1ff822b61ce41f340a67aee98484181a7. Update this exact path in each substantive change.

**New chat prompt:**
> Act as principal engineer for KoolSupport. Read main: docs/CHAT-TRANSITION.md, AGENTS.md, docs/STABILIZATION.md and docs/RELEASE-CHECKLIST.md in inspilayer/KoolSupport. Verify the current candidate/source and PRs, verify the latest manual candidate checkpoint below and reconcile any source drift before coding, then resume the first incomplete stabilization task. Preserve saved data, private sync, native macro ownership and Blizzard secure/secret-value restrictions. Keep these documents updated and provide a complete tested manual CurseForge ZIP; never publish without approval.

## Critical source checkpoint
GitHub main at inspection was 10dc9ec1ff822b61ce41f340a67aee98484181a7, manifest addons/KoolSupport/KoolSupport.toc 1.0.0, nine modules. Open PRs included old 1.1.0-rc.1 Combat Text and older UI/Guilty Forever work. Do not merge stale PRs blindly. The manual ZIP series is newer. Source version drift is a P0 reconciliation blocker, not a reason to rewrite against main.

Prior verified repository source artifact (rc.20; do not confuse with latest manual rc.21):
- KoolSupport-v1.2.0-rc.20-Performance-Instrumentation.zip
- SHA-256: 23d8876af3bb0e548b6b1ed61d105278dd670481144b6e8f1c3fe071bf31cc49
- Prior rollback: KoolSupport-v1.2.0-rc.19-Target-Only-DIES.zip.
- **Canonical current source:** `manual-candidate/KoolSupport/` (exact 79 files, including 74 Lua files; Git tree `88ebe6a6dc0b7a426509cbc480f86d6b9f29f0d9` for `manual-candidate/`). Verified against the local source tree.
- **Exact archive:** `baselines/KoolSupport-v1.2.0-rc.20-Performance-Instrumentation.zip` (Git blob `72ab4374a0e510d4af232b7a56a953e4d31a0564`). Download from GitHub or recover exact name from ChatGPT Library; verify SHA-256 before using. No need to rely on previous chats.
- The legacy addons/ tree and packaging CI still target 1.0.0. Both new baseline paths are excluded from legacy packaging. Reconcile the normal source/packaging layout on a dedicated branch, preserve history, modernize tests, and validate before any release. For rc.21 build from manual-candidate, never bump 1.0.0 into 1.2. Do not publish legacy packages.

## Current architecture and state
Single KoolSupport/ folder, one TOC Interface 16001; 15 registered modules, 74 Lua files in rc.20. Core registration, shared UI and module ownership; optional modules logically separate, loaded via TOC. Per-character KoolSupportDB; account-wide KSVaultDB and KSAfflictionsTrackerDB. Macros/support sessions player-triggered; stealth energy/combo bars and Afflictions secret-aware; target-only centered DIES default (rc.19). Threat, Combat Text Studio, Camera, quest checker, attunements, sleeping bag, Guilty Forever and Campfire Chat. KS Vault scans local character; read-only caches for offline alts. Big Bag and Big Book native-style resizable windows. Professions recipe scanner retains readable learned recipes (rc.18). Private Sync (rc.15 onward) authenticated character whispers, same pairing code on both licenses, secondary alts introduce themselves to main anchor even with Battle.net Appear Offline; compatible faction/whisper transport necessary. rc.17 activity-triggered updates and retry backoff. No protocol changes in rc.20. Never print pairing code or inventory payload.

## rc.20 implemented
Perf.lua last in TOC, version in Core/TOC updated; UI.lua page allocation count; Modules/KSCombatText/Render.lua exposes owned ticker for temporary profiling; Modules/KSVault/Sync.lua aggregate snapshot/message counters. /ksperf start | stop | report | native | reset. No new polling; wrappers installed only on explicit start and restored on stop outside combat. Counts selected methods, not all events. Native metrics guarded. See STABILIZATION.md. Offline 74 Lua compile, TOC path/ZIP checks and focused mock test passed. Full regression, real Forever performance, UI/secret behavior and live client tests pending. Do not claim improvements yet. Next: obtain baseline profiling and reconcile legacy packaging/test paths, then rc.21 P0 frame reuse and dormant modules/animation. Keep manual ZIP distribution and cache compatibility.

## Reproducible candidate checks
Run `python3 scripts/check_manual_candidate.py` with Lua 5.4 or texlua installed. It verifies manifest version, handoff SHA-256, byte-for-byte source/ZIP parity, manifest entries, all Lua syntax, and `tests/manual-candidate/test_perf.lua`. CI job `manual-candidate` runs this separately from legacy jobs. Keep source and corresponding archive synchronized in each candidate PR. Local check passed for rc.20; live client baseline is still pending. Legacy release workflows remain separate and must not be used to publish this candidate.

## Current checkpoint — 2026-12-07, rc.21 Runtime Efficiency

**Latest locally built manual candidate:** `KoolSupport-v1.2.0-rc.21-Runtime-Efficiency.zip`, SHA-256 `571910f651ba759deb98c55b6f61e4f89fdc290a6de3ad940e6b9af91bf81385`, 79 files (74 Lua). **Not yet mirrored in GitHub**; repository source and archive remain at verified rc.20. Do not build a new candidate from rc.20 and lose these changes. Retrieve exact rc.21 by filename from ChatGPT Library, verify checksum and extract, or use the companion `KoolSupport-rc21-repo-import.py` in the current conversation (reconstructs exact source/archive and test in a local clone; no push/publish). If unavailable, ask the owner for the exact ZIP rather than silently reverting. Reconcile on a focused branch; update the manual candidate CI to run `tests/manual-candidate/test_runtime21.lua` and update archive verification. The legacy 1.0 source/CI remain isolated.

**AV baseline (rc.20; 329.8s, user screenshot):** Stealth 39,405 calls / 1,634.64ms; Threat 9,985 / 2,327.95ms; Afflictions 5,598 / 2,209.34ms; Combat Text OnUpdate 25,020 / 1,832.06ms; Sync 1,053 / 30.57ms; Vault Scan 18 / 62.97ms. Native recent 0.099475ms, session 0.1798117ms, peak 15.1358ms, over-5ms counter 157, memory 4.2636MB. Native metrics include other session activity; inclusive timings must not be summed. No post-optimization live evidence yet.

**rc.21 implementation (14 changed source files):**
- Stealth: relevant unit events only, 50ms dirty batching, 150ms no-event fallback, immediate target change; unregister active subscriptions/hide driver on disabled/unsupported class. Player-only power subscriptions where supported. No secret value comparison.
- Threat: 50ms dirty nameplate batching, targeted health/flags/faction updates, full reconciliation for global events or unresolved tokens, immediate removal, disabled event cleanup. `Threat.PaintPlate` added to opt-in profiler; it is nested inside `RefreshAll`.
- Afflictions: target/focus/selected nameplate event filtering, 50ms coalesced repaint, immediate identity invalidation, existing 0.5s tracker repaint preserved; disable/unregister vendored tracker and reset ephemeral casts only (learned ticks retained). DIES math/default unchanged.
- Combat Text: hide animation ticker when no active text or preview; wake on Queue/Preview, reuse visible/order and collision scratch; native mode/disabled unregister Studio combat feeds. Preserve native visibility behavior and secret-safe rendering.
- UI: cache Home, FAQ, Modules, XP Reminder, Launch Checks, Afflictions, Threat, Stealth with refresh contracts; data-heavy or unconverted pages still allocate. Module Manager uses neutral buttons with live status labels.
- Profiler: preserve up to five local per-character aggregate reports on stop or normal PLAYER_LOGOUT (including /reload). `/ksperf last [1-5]`, `/ksperf history`. No extra timer or external telemetry. WoW commits SavedVariables on normal exit; forced kill/crash can still lose current recording. Native snapshot only outside combat. Existing reset does not delete saved history.
- Vault and Private Sync unchanged; no new gameplay modules.

**Actual offline validation:** 74/74 Lua syntax via texlua; 71 focused mocked assertions in `KoolSupport-rc21-runtime-tests.lua` (Stealth bursts/fallback/disabled/unsupported; Threat dirty/global/remove/disable; Afflictions event filter/vendor lifecycle; Combat Text queue/preview expiry and mode/disable; report history, nil returns; 150 repeated visits across five warmed pages without new mock frames; module toggle refresh); 79-file archive exact source parity and TOC path/ZIP integrity. Not full gameplay regression or live performance certification; rc.21 GitHub source CI not run until import.

**Next:** import exact rc.21; run candidate CI; install on both clients and collect another comparable AV run with same module settings; validate visual updates and history. Goal is ~50% lower comparable native combat CPU, not a claim. Owner has explicitly requested Controller Support Lite after rc.21; see [CONTROLLER-SUPPORT-LITE.md](CONTROLLER-SUPPORT-LITE.md). Treat this as a small, separate optional feature branch/candidate, not part of the runtime release. Reconcile source first; no automatic release. Continue rc.22/23/24 stabilization after the controller scope is agreed/implemented; keep quality gates.
