---
name: aura-live-protocol
description: Implement and audit AURA's consensual encrypted ephemeral live drafts and recording metadata with strict eligibility, authenticated device binding, bounded state and fail-closed transport.
---
Read docs/live/PROTOCOL.md and VERIFICATION.md. Inspect actual pinned Matrix SDK 20.0.0 source for encryption/decryption provenance, device trust, retry queue and logging before implementing; no guessed APIs. Use only approved verified peers and mutual per-device opt-in, foreground fresh session/challenge, strict parser, TTL/sequence, bounded latest-only sender, no content storage/logging or plaintext fallback. Separate protocol state from adapter and UI; inject clock/transport for cheap tests. Clear on lifecycle, revoke and failure. No new crypto/dependency/server. If actual secure delivery cannot be proven, keep feature unavailable and document blocker. Preserve ordinary messages and existing local own draft.
