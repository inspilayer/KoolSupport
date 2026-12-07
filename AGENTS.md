# KoolSupport engineering instructions

Read [docs/CHAT-TRANSITION.md](docs/CHAT-TRANSITION.md) first, then [stabilization plan](docs/STABILIZATION.md), [architecture](docs/ARCHITECTURE.md) (historical until source reconciliation), and [release checklist](docs/RELEASE-CHECKLIST.md). Verify the latest manual candidate in the canonical handoff; `manual-candidate/KoolSupport/` and `baselines/` currently mirror rc.20, while rc.21 local ZIP is newer. Reconcile before coding; never use the 1.0.0 tree under addons/. Both baseline paths are excluded from legacy packaging. Reconcile legacy packaging separately.

## Non-negotiable rules
- Preserve one-folder KoolSupport installation, per-character KoolSupportDB and account-wide KSVaultDB / KSAfflictionsTrackerDB. Never clear user data, pairing credentials, native macros or module preferences to fix bugs.
- No automation of protected gameplay, cross-client inputs, secure-action workarounds, or reading/branching on secret values. Explicit user clicks for secure macro actions outside combat.
- Modules own their events, timers, frames and caches. Disabled modules should eventually be dormant; stop subscriptions and animations cleanly. No new perpetual timer without a measured need.
- Keep UI native, compact and lazy; reuse frames and pools, avoid allocations on hot paths. Separate advanced controls from default experience.
- Use guarded Forever APIs; distinguish unavailable data from zero. Keep cached data when scans are partial or communication fails. Do not bypass private-sync authentication or expose secrets in diagnostics.
- Instrumentation is opt-in/session-only; no payloads, character names, pairing keys or secret combat values in reports. Do not sum inclusive nested timings; native CPU and memory measurements must be collected separately.
- Build from the exact current candidate, not a stale repository tree. Run syntax, mock regressions, manifest/dependency and ZIP checks; report actual results and distinguish in-client validation. No publishing, tag or CurseForge upload without product-owner approval.
- Use focused branches/PRs for source changes. Update the canonical handoff and checklist in every substantive PR or manual ZIP candidate. No speculative version or test claims.
