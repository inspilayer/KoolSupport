# Release checklist — mandatory for KoolSupport
For each candidate, update CHAT-TRANSITION.md with exact artifact name, checksum, source baseline, changed files, validation evidence and open blockers.

## Source and offline gate
- [ ] Verify repository branch, source version, manifest and current manual ZIP; use verified `manual-candidate/KoolSupport/` source and `baselines/` archive until legacy packaging paths are reconciled.
- [ ] Review diff, module boundaries, licensing and secret/protected API behavior.
- [ ] All Lua syntax checks; mock tests for changed code and existing behavior; manifest paths/dependencies/versions; single-root ZIP integrity.
- [ ] Preserve existing SavedVariables, native macros, UI settings, inventory, recipes and private-pairing state; verify no new dependency or unapproved protocol change.
- [ ] Record real test commands, results, and untested scenarios; avoid claiming live verification from mocks.

## Live gate
- [ ] Backup WTF; test fresh install and upgrade with existing data, both accounts same version.
- [ ] Verify all enabled module UI and disable/enable behavior; no Lua errors or taint. Combat data remains secret-safe. Centered DIES target only on default; custom settings preserved.
- [ ] Big Bag/Book search, scrolling, resizing, character grouping, learned recipes and reagent planner.
- [ ] Pair once; secondary alt swaps, bank/mail/bag/profession scan, incremental sync, peer logout backoff, Battle.net Appear Offline, cache retention, no sync spam. Same-faction working whispers required.
- [ ] Run matched native and custom benchmark scenarios in STABILIZATION.md. Record CPU/memory and page/pool counts; diagnose regressions, not just average.
- [ ] Verify protected macro click/ownership and native health/resource rendering.
- [ ] Owner acceptance; manual CurseForge publishing only after explicit approval. No automated publish/tag from a development commit.

## rc.20 checkpoint
Offline syntax 74/74, manifest paths and ZIP integrity passed. Mock tests for profiling start/stop, combat gating, multi-return/nil preservation, clock accounting, script restoration, counters/reset, missing native API passed. Full module regression, live client, CI and native benchmark NOT verified. Candidate only; do not mark stable.

## rc.21 checkpoint
74 Lua syntax checks, 71 focused mocked runtime assertions, TOC paths, 79-file exact source/ZIP parity and ZIP integrity passed locally. Live Forever tests pending; candidate CI initiated, verify PR #42 checks. Verify `/ksperf last` after logout/reload; native snapshots only out of combat. Run comparable AV and test all affected UI overlays and module toggles. Manual candidate CI verifies rc.21 and runs both focused tests. See handoff for exact artifact.
