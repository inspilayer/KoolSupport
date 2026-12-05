# KoolSupport — canonical engineering handoff

**Repository:** https://github.com/inspilayer/KoolSupport  
**Updated:** 2026-12-04  
**Current manual candidate:** 1.2.0-rc.20 (Performance Instrumentation). Product owner uses manually uploaded CurseForge ZIPs. Do not automatically publish.

## Start every new chat here
Read this document from current main, root AGENTS.md, docs/STABILIZATION.md, docs/RELEASE-CHECKLIST.md and relevant source. Verify latest refs, PRs, actual manifest and ZIP. Do not treat old README/architecture/roadmap/CI assumptions as current. Historical 1.0 handoff is preserved at commit 10dc9ec1ff822b61ce41f340a67aee98484181a7. Update this exact path in each substantive change.

**New chat prompt:**
> Act as principal engineer for KoolSupport. Read main: docs/CHAT-TRANSITION.md, AGENTS.md, docs/STABILIZATION.md and docs/RELEASE-CHECKLIST.md in inspilayer/KoolSupport. Verify the current candidate/source and PRs, retrieve the exact current source ZIP if main is stale, then resume the first incomplete stabilization task. Preserve saved data, private sync, native macro ownership and Blizzard secure/secret-value restrictions. Keep these documents updated and provide a complete tested manual CurseForge ZIP; never publish without approval.

## Critical source checkpoint
GitHub main at inspection was 10dc9ec1ff822b61ce41f340a67aee98484181a7, manifest addons/KoolSupport/KoolSupport.toc 1.0.0, nine modules. Open PRs included old 1.1.0-rc.1 Combat Text and older UI/Guilty Forever work. Do not merge stale PRs blindly. The manual ZIP series is newer. Source version drift is a P0 reconciliation blocker, not a reason to rewrite against main.

Latest exact installable source artifact (all Lua included):
- KoolSupport-v1.2.0-rc.20-Performance-Instrumentation.zip
- SHA-256: 23d8876af3bb0e548b6b1ed61d105278dd670481144b6e8f1c3fe071bf31cc49
- Prior rollback: KoolSupport-v1.2.0-rc.19-Target-Only-DIES.zip.
- Retrieve by exact filename from ChatGPT Library (generated artifact, search/list Library and materialize raw archive), or request the ZIP if unavailable. Verify checksum, then extract KoolSupport/ and use as source. Never fabricate or assume it is present. Local sandbox paths do not persist across chats. The full current source is not yet in the legacy repo tree; connector cannot push local archive directly. Reconcile on a dedicated branch preserving original history, compare full manifest and modules, modernize packaging/tests, review/merge only after validation. User may also upload the source ZIP to a dedicated repo baseline path if Library recovery fails. Do not promote 1.0.0 code by bumping version.

## Current architecture and state
Single KoolSupport/ folder, one TOC Interface 16001; 15 registered modules, 74 Lua files in rc.20. Core registration, shared UI and module ownership; optional modules logically separate, loaded via TOC. Per-character KoolSupportDB; account-wide KSVaultDB and KSAfflictionsTrackerDB. Macros/support sessions player-triggered; stealth energy/combo bars and Afflictions secret-aware; target-only centered DIES default (rc.19). Threat, Combat Text Studio, Camera, quest checker, attunements, sleeping bag, Guilty Forever and Campfire Chat. KS Vault scans local character; read-only caches for offline alts. Big Bag and Big Book native-style resizable windows. Professions recipe scanner retains readable learned recipes (rc.18). Private Sync (rc.15 onward) authenticated character whispers, same pairing code on both licenses, secondary alts introduce themselves to main anchor even with Battle.net Appear Offline; compatible faction/whisper transport necessary. rc.17 activity-triggered updates and retry backoff. No protocol changes in rc.20. Never print pairing code or inventory payload.

## rc.20 implemented
Perf.lua last in TOC, version in Core/TOC updated; UI.lua page allocation count; Modules/KSCombatText/Render.lua exposes owned ticker for temporary profiling; Modules/KSVault/Sync.lua aggregate snapshot/message counters. /ksperf start | stop | report | native | reset. No new polling; wrappers installed only on explicit start and restored on stop outside combat. Counts selected methods, not all events. Native metrics guarded. See STABILIZATION.md. Offline 74 Lua compile, TOC path/ZIP checks and focused mock test passed. Full regression, real Forever performance, UI/secret behavior and live client tests pending. Do not claim improvements yet. Next: obtain baseline profiling and reconcile source, then rc.21 P0 frame reuse and dormant modules/animation. Keep manual ZIP distribution and cache compatibility.
