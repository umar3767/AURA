---
name: aura-visual-fidelity
description: Audit and correct AURA's font, icon, button, spacing and geometry differences against the original Spatial HTML using rendered evidence and measured tokens.
---
Read docs/motion/VISUAL_AUDIT.md. Compare final computed HTML CSS and actual Flutter resting renders at matched logical widths, font scale and locale, with the approved identity 11 exception. Measure explicit tokens, compare actual glyphs and tap targets separately, record reference/current/fix/after. Correct only measured discrepancies with shared tokens and existing components; maintain real actions, dark mode, accessibility and split view. Reuse existing goldens but do not treat them as canonical or update them before review. Record actual evidence and any unavailable render/device check. Do not create a new design or use proprietary Apple fonts.
