---
name: aura-live-ui
description: Integrate simple mutual Live Typing switches and real-time draft/recording UI into existing Spatial screens with correct lifecycle and low render cost.
---
Read TASK.md sections A,C and ACCEPTANCE.md. Reuse LivePermissions, ChatController userInput and lifecycle, Matrix client-scoped ActivityFeed, composer, existing theme/L10n/Spatial widgets. Off until independent consent; no extra wizard for already trusted pairs. Truthful waiting/active/off/unavailable, sender eye label and one matte LIVE preview outside timeline. No restored private text, group or IME leakage, full screen rebuild, per-character animation, force scroll or permanent ticker. Keep real sends independent. Unit/widget tests with injected clock and fake transport, use official widget skill only as needed. 
