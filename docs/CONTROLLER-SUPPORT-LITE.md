# KS Controller Support Lite — proposed scope

Owner request 2026-12-07: after rc.21 runtime priorities, build lightweight controller support into KoolSupport. No controller code in rc.21. The goal is comfortable WoW Forever play on a Windows handheld/controller without replacing the entire Blizzard UI or duplicating ConsolePort.

## P0 discovery and boundaries
Verify actual Forever build supports native gamepad APIs, binding tokens and CVars in game. Never assume retail API names or bypass unsupported client restrictions. Read current rc.21 source and handoff first. Keep feature optional/off by default with independent settings, no per-frame polling when disabled. No automated spell/target selection, input broadcasting, combat-driven remapping, unattended actions or external input injection.

## Proposed MVP for product-owner review
- One Controller Lite settings page with API availability diagnostics, clear setup/help and enable/disable state.
- User-triggered native gamepad enable/configuration where available, with previous settings captured and explicit restore. Fail closed if API unavailable.
- Native gamepad action-bar binding editor and simple modifier/chord presets only after binding tokens validated in Forever. Preview conflicts and preserve existing bindings; apply/restore only on explicit out-of-combat clicks. Never overwrite keyboard/mouse binds silently.
- Readable controller glyphs/labels for selected KS UI controls or binding preview, using native assets where supported. Keep the standard mouse/keyboard UI fully functional.
- Minimal UI navigation: use client-native navigation where exposed; do not invent secure-action workarounds or emulate input. No full bag/menu replacement, radial action system or global UI rewrite in MVP.

## Test and rollout
Fresh and upgraded installs; disabled dormant; real controller and handheld; native gamepad unavailable path; binding conflict and restore; controller disconnect/reconnect; combat lockdown; normal keyboard/mouse; performance comparison with feature off/on; no regression of current KS modules. No new public tag without explicit acceptance. Decide first which controller behavior is already handled natively and what KoolSupport actually needs to add.
