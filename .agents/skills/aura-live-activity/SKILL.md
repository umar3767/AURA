---
name: aura-live-activity
description: Integrate real Matrix presence, typing, authenticated recording activity and consensual live preview into AURA Spatial without UI regression or costly rebuilds.
---
Read docs/live/CODEX_LIVE_TASK.md, UI_SPEC.md and relevant verification rows. Reuse existing ChatController typing callbacks, PresenceBuilder, chat list typing/avatar, recording actual success hooks, Spatial components and L10n. Inspect only affected files. No fake presence, no raw draft list/history, no full screen rebuild per input, no per-row network polling; respect existing privacy, reduced motion and lifecycle. Local fixed-geometry statuses and bounded matte bubble, actual foreground session indicator, consent off by default. Test responsive layout, scroll/IME, normal send, recording failure, old client fallback. Invoke aura-live-protocol for secure path; use existing Flutter testing/low-end/release skills selectively.
