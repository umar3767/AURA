# AURA Spatial · Motion & visual fidelity

This is the next task after identity 11, not another redesign. Start from the current aura-spatial head; preserve all completed work. Verified predecessor recorded in docs/spatial/IMPLEMENTATION_STATUS.md: signed identity 11 build 3584, run 50016478670. That is evidence for the old revision only.

Read [CODEX_MOTION_TASK.md](CODEX_MOTION_TASK.md) first, then [MOTION_SYSTEM.md](MOTION_SYSTEM.md) and [VISUAL_AUDIT.md](VISUAL_AUDIT.md). [motion-preview.html](motion-preview.html) is a disposable browser reference demonstrating a subset of the new motion vocabulary on a copy of the original approved HTML; it is NOT an approved replacement visual design, a native implementation, or a performance measurement. Open locally in a browser. Original [Spatial HTML](../spatial/AURA_Spatial.html) remains immutable and authoritative for static design; [identity 11](../branding/README.md) remains authoritative for branding.

Project skills are discovered in .agents/skills. Use aura-motion-design and aura-visual-fidelity selectively with existing aura-release-check, aura-flutter-ui, aura-spatial-audit and official Flutter skills. Official Flutter integration test and declarative routing skills were added from flutter/agent-plugins with their original licenses. Existing router remains authoritative; do not rebuild it from a generic skill example.

References (consult individual sections only when needed):
- Apple Human Interface Guidelines, Motion: https://developer.apple.com/design/human-interface-guidelines/motion
- Apple reduced motion criteria: https://developer.apple.com/help/app-store-connect/manage-app-accessibility/reduced-motion-evaluation-criteria/
- Flutter animations: https://docs.flutter.dev/ui/animations
- Flutter performance: https://docs.flutter.dev/perf/best-practices
- Flutter profiling: https://docs.flutter.dev/perf/rendering-performance
- Codex skills: https://developers.openai.com/plugins/concepts/skills

Use native Flutter APIs and the installed pinned SDK; no third-party animation engine or proprietary Apple assets. The motion specifications are new proposed implementation targets authorized for this task, not claims about exact Apple animation timings. Calibrate to actual device response and keep the approved resting layout unchanged.

## Required performance gate
[LOW_END_PERFORMANCE.md](LOW_END_PERFORMANCE.md) and `$aura-low-end-performance` are mandatory for this task. Premium motion must remain responsive on weak devices; physical measurements and unverified conditions must be distinguished. This addition preserves the original approved design and current signed baseline.
