# AURA — repository instructions

## Current mission
Complete the approved Spatial redesign of the existing Flutter/Matrix Android messenger. Start from branch `aura-spatial` (or a Codex task branch based on it). Read `docs/spatial/CODEX_TASK.md` first for the full acceptance contract. Visual source of truth: `docs/spatial/AURA_Spatial.html`; supplementary approved plan: `docs/spatial/AURA_SPATIAL_MASTER_PLAN.md`. Prior implementation is an unverified draft, not a reference. Audit it critically before editing.

## Non-negotiable
- Preserve working Matrix behavior, existing account/session/database/E2EE and all existing actions. Native Flutter, not an HTML WebView. No demo data or dead controls.
- No server/Railway/deployment/billing changes. No new signing key, package ID change, secrets in code/logs, data deletion, destructive migrations, or changes to invitation/security policy.
- Do not directly modify/merge main. Keep work on the task branch; propose a reviewed PR. Use the existing pinned Flutter toolchain and lockfile; avoid dependency or SDK upgrades unless a proven blocking issue warrants them.
- Preserve approved visual composition; no alternative concepts, generic Material/AI-slop styling, or unrequested features. Keep real accessibility and responsive layouts.
- Never claim a build, screenshot, performance measurement or device test passed unless actually observed. Do not disable tests/lints to obtain a green CI.

## Efficient work
Read scoped files and git diff first; use rg to find concrete symbols, not entire-repository dumps. Reuse existing controller actions and widgets; make cohesive changes rather than many tiny commits. Run cheap checks before expensive Android CI. Keep a short checkpoint in `docs/spatial/IMPLEMENTATION_STATUS.md` (findings, decisions, files, checks, remaining blockers) and update when meaningful; do not reread large logs or regenerate unchanged files. Use the three local skills as needed; avoid installing unrelated skills or launching parallel agents by default. Continue autonomously through non-destructive fixes and tests, asking only about true blockers or visual decisions not covered by the reference. Report in Russian, concise and evidence-based.

## Skills
- `$aura-spatial-audit`: compare the draft to the canonical prototype and review prior changes.
- `$aura-flutter-ui`: implement real Flutter screens with preserved functionality.
- `$aura-release-check`: targeted checks, regression testing, CI and signed APK verification.
