---
name: aura-live-transport
description: Implement secure transient AURA draft transport with existing Flutter WebRTC and authenticated Matrix signaling; prove identity, consent and no draft persistence before enabling.
---
Read docs/live/TRANSPORT.md. Inspect only installed pinned API paths; first minimal synthetic two-peer test. Matrix Olm may persist/retry signaling, never draft text. Bind DTLS fingerprint to authenticated verified peer; both opt in, replay/expiry/scope checks, bounded latest-only channel, no media permissions, no custom crypto. Honor foreground, revoke/dispose, no unsafe fallback or silent relay cost. Test spoofed and stale signals, actual wire/DB/log absence, cross-network connection. Prefer existing verified safe SDK alternative only with proof. Record precise blockers and chosen path in STATUS.md.
