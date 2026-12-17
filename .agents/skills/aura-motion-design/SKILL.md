---
name: aura-motion-design
description: Implement AURA Spatial's native motion, gestures, microinteractions and reduced-motion behavior without changing resting layout or Matrix functionality.
---
Read docs/motion/MOTION_SYSTEM.md and CODEX_MOTION_TASK.md. Audit actual animation ownership, route builders, state keys, scrolling and IME. Implement shared timing/policy and the smallest reusable Flutter primitives needed; prioritize navigation, press, composer and new-message behavior. Preserve platform back/semantics, real callbacks and user state. Never animate historical lists, blur sigma or entire screens unnecessarily. Check interruption and reduced motion, then targeted deterministic tests and profile measurements if available. Record evidence and unsupported states. Use official routing/integration skills only if needed; no wholesale route rewrite, new animation package or decorative effects. Keep resting design fixed.

For this task also read docs/motion/LOW_END_PERFORMANCE.md and use aura-low-end-performance. Animation quality must never take priority over responsiveness on weak hardware.
