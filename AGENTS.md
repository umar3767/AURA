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

## Official Flutter skills (vendored, use on demand)
- `$flutter-build-responsive-layout`: verify responsive layout, constraints and safe areas.
- `$flutter-fix-layout-issues`: diagnose overflow and constraint failures; use local analyzer/tests if Flutter MCP is unavailable.
- `$flutter-add-widget-test`: regression tests for navigation, composition, keyboard, interactions and layout.
These are upstream Flutter Authors skills from https://github.com/flutter/agent-plugins, preserved with their licenses. Use only the relevant skill; do not read all six skills at startup. The AURA brief and original HTML override generic design suggestions. Do not install a broad web-design plugin or generate a replacement mockup for this native Flutter task. Optional official OpenAI Product Design/Browser tools can help render and compare the HTML when available, but they are not a replacement for Flutter/device tests. Do not require external plugins or spend time installing them if the environment cannot support them.

## Current task: Motion & Fidelity (after identity 11)
For the current user-requested polish task, use docs/motion/CODEX_MOTION_TASK.md as the task entry point; docs/spatial/CODEX_TASK.md is the historical full implementation contract, not an instruction to redo completed work. The immutable Spatial HTML and approved identity 11 remain authoritative. Read docs/motion/MOTION_SYSTEM.md and VISUAL_AUDIT.md. New local skills: $aura-motion-design and $aura-visual-fidelity; additional vendored official skills $flutter-add-integration-test and $flutter-setup-declarative-routing (only when needed, no router rewrite). Use only relevant skill bodies, not all ten. Preserve existing stable signed release and all non-negotiables. Avoid broad web skills, new dependencies and unnecessary CI runs. Actual implementation + verification, not another proposal. Update IMPLEMENTATION_STATUS.md as checkpoints.

## Mandatory low-end performance gate
The owner explicitly requires animation, effects and approved Spatial design to remain smooth on weak Android hardware. Read docs/motion/LOW_END_PERFORMANCE.md and use $aura-low-end-performance for this task. Preserve geometry, functionality and accessibility; optimize render cost and use a stable visually faithful efficient path where necessary. Actual device profile evidence is required to claim measured performance; otherwise report low-end physical validation pending. Do not install unnecessary skills or dependencies. This requirement supersedes optional-only wording in previous motion notes.

## Current owner task: AURA Live (after Motion & Fidelity 3585)
Use docs/live/CODEX_LIVE_TASK.md as the current task entry point, then PROTOCOL.md, UI_SPEC.md and VERIFICATION.md. Prior motion docs are completed history/constraints, not a request to redo. Use $aura-live-protocol and $aura-live-activity selectively; reuse prior skills. Default off mutual opt-in, authenticated verified-device E2EE, no draft history or plaintext, fail closed. Native statuses first; secure transport proof before draft activation. Preserve low-end performance, Spatial/identity11, existing signed upgrade path, main and server. Update IMPLEMENTATION_STATUS.md and docs/live/verification/README.md at checkpoints. No repeated reading or unnecessary full CI runs.
