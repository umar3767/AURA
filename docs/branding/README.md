# AURA · Identity 11 — MINIMAL

**The owner selected concept №11 only.** This directory is the branding handoff for Codex. It is not a request to redesign the application. Existing Spatial UI remains the approved reference ([HTML](../spatial/AURA_Spatial.html), [master plan](../spatial/AURA_SPATIAL_MASTER_PLAN.md)).

## 1. Canonical visual source

![Selected concept 11](reference-11.webp)

[Original concept sheet overview](concept-sheet-overview.webp) — downscaled overview for provenance, not a set of options to implement. Only the third icon of the bottom row is selected. The selected crop is taken from the original generated board at native crop resolution (237 × 229 px), encoded as WebP. No generative reinterpretation. If there is any disagreement between the vector reconstruction and the crop, **the crop wins**.

## 2. Proposed implementation assets

The SVGs below are editable vector reconstructions and size-specific derivatives of the selected shape, not independently approved alternatives. Use them as a starting point and compare visually against the crop before generating production resources.

![Color icon](assets/aura-launcher-preview.svg)

| File | Intended use |
|---|---|
| [aura-mark.svg](assets/aura-mark.svg) | Transparent full-color symbol, large surfaces |
| [aura-launcher-square.svg](assets/aura-launcher-square.svg) | Full-bleed square master for legacy Android, web/PWA and existing other platform icon generators |
| [aura-launcher-preview.svg](assets/aura-launcher-preview.svg) | Rounded tile preview only; do not bake rounded corners into adaptive layers |
| [aura-adaptive-foreground.svg](assets/aura-adaptive-foreground.svg) | 108-unit adaptive foreground, transparent margins |
| [aura-adaptive-background.svg](assets/aura-adaptive-background.svg) | 108-unit full-bleed adaptive background |
| [aura-adaptive-monochrome.svg](assets/aura-adaptive-monochrome.svg) | Android themed icon, single alpha silhouette |
| [aura-mark-dark.svg](assets/aura-mark-dark.svg), [aura-mark-white.svg](assets/aura-mark-white.svg) | Small in-app symbol, high contrast |
| [aura-notification.svg](assets/aura-notification.svg) | 24-unit white transparent notification glyph, not a colored app tile |
| [aura-wordmark.svg](assets/aura-wordmark.svg) | Optional horizontal lockup on light background |

## 3. Visual application map (12 mockups)

![Brand usage mockups](mockups.svg)

[Open the full-size board](mockups.svg). These are reference placements, not screenshots of the installed app. Keep existing controls, routing, text, spacing and approved Spatial layouts. Never replace a user's profile/avatar with this brand.

## 4. Implementation

Read [CODEX_BRANDING_TASK.md](CODEX_BRANDING_TASK.md) and root [AGENTS.md](../../AGENTS.md). The brand folder is a design handoff, not production Android resources. The source SVGs use gradients; rasterize with an existing trusted SVG renderer if the app's drawable/Flutter SVG support does not handle them. Do not ship docs/sample images or duplicate them in runtime assets unnecessarily. Compare the resulting APK against this directory.

Canonical crop Git blob SHA: cab5d4fd418297b502fd4fb43e4301ec7ccbcf13. Source sheet overview Git blob SHA: f02b917820e8a1f6815eb9c9857e4a485c2c1183.
