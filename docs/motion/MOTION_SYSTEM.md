# Motion system · AURA Spatial

## Creative direction
A quiet, tactile, responsive messenger: a sense of continuity, depth and restrained spring motion comparable in polish to native Apple applications, not a clone of iOS and not a showcase of effects. Motion must explain spatial relationships, state or a direct user action. At rest the interface is precisely the approved Spatial layout + identity 11. No new typography/palette/cards/decoration solely for motion. Animate only what changed, retain visual anchors, prefer movement that follows the user, and reverse from the current value rather than snapping. No mandatory wait for a decorative animation.

## Shared timing tokens (starting targets, tune with evidence)
All times are milliseconds. Use centralized native Flutter constants and helpers; do not globally replace every upstream duration.
| Token | Target | Purpose |
|---|---:|---|
| press down | 85 | scale 1 → .96 or subtle highlight |
| release | 160–200 | return to 1 without bounce |
| selection | 180–240 | selected chip, tab indicator, check |
| micro fade | 120–160 | icon/status/small text update |
| content | 200–240 | small panel or filtered content |
| push | 300–340 | hierarchical screen forward |
| pop | 250–300 | reverse, follow gesture where supported |
| sheet | 280–340 | attachment/menu/bottom sheet |
| media | 300–360 | shared element if supported |
| message insert | 160–220 | new local message at live edge |
| dismiss | 160–220 | menus, sheet exit, transient controls |

Use ease-out such as Cubic(.2,.8,.2,1) for arrival and ease-in such as Cubic(.4,0,1,1) for exit, emphasized smooth in-out for changing persistent selection. For direct-manipulation snap use a critically/near-critically damped spring (initial damping ratio .9–1.0, tune ~250–350 ms settling); no visible elastic overshoot on text or whole pages. Keep press feedback short, ~0.96–0.98 scale visual layer only; keep hitbox static. Avoid adding scale to large scrolling surfaces. Fade short distances (4–12 logical px), not excessive full-screen zoom. For actual hierarchical push a directional horizontal movement is allowed, coordinate with existing router and platform predictive back. Preserve RTL direction. System-driven gestures/keyboard use system progress, not hard-coded timing. Use native CurvedAnimation, Tween, AnimatedSwitcher/SlideTransition, AnimatedContainer or explicit controllers only where necessary. Centralize reduce-motion behavior; when disabled use immediate state update or brief non-spatial fade if OS allows, no spring/scale/parallax/looping decoration. Never keep two simultaneous route transitions.

## Motion choreography by surface
P0 = core, required. P1 = important existing flows. P2 = optional refinement only after correctness, skip unsupported functionality. All examples apply only to genuine existing actions.

| Priority / moment | Motion and behavior | Regression to prevent |
|---|---|---|
| P0 four main tabs | Stable outer glass shell where feasible; selection capsule interpolates between real measured tab bounds, icon/text color crossfade; body transition 180–220 ms slight fade/4–8 px. Header changes in sync, no recreation of entire navigation bar. | Keep route, scroll position, unread updates, account state and correct selected tab; no swipe conflicts, no crossfade duplicate accessible controls. |
| P0 chat open / return | Directional hierarchical push/pop; preserve stable chat list and selected row, subtle shared avatar only if one unique Hero pair and real avatar continuity. Reverse follows back gesture where compatible. | Keep deep links, back stack, predictive Android back, nested navigators, two-column mode; no blank flash, duplicate Heroes or global route rewrite. |
| P0 press states | Immediate restrained highlight/scale for actual buttons, chips, compose, back, send, call, profile and rows; release from current state, cancel on drag/scroll; use ripple/highlight fallback. | No delayed onTap, duplicated callback or changed hit target; focus/keyboard/semantics retained. |
| P0 search & filters | Search focus/fade, clear icon, stable field; selection capsule 180–220; results settle only on meaningful filter changes, no per-keystroke list cascade. | Preserve input, keyboard, search controller, pagination, scroll and actual no-results/loading states. |
| P0 composer / keyboard | Native keyboard inset tracking, composer remains anchored above IME, smooth growth/reply/edit attachment panel and send/mic switch with stable sizes. | No double inset, delayed resize, text selection loss, extra scrolling, hidden security banner, draft loss. |
| P0 new messages | Animate only first insertion of genuinely new local outgoing event or new live-edge event, stable event/transaction IDs and acknowledgement reconciliation. Subtle 6–10 px entry/fade, 160–220 ms; receipts update without replay. | Never animate entire timeline, cached history, edit, decryption or pagination; preserve scroll anchor and unread position, do not force bottom when reading older messages. |
| P0 scrolling | Natural existing platform physics; use smooth scroll-to-bottom only when user requested or existing logic allows, short distance-dependent duration; keep virtualized lists and stable keys. | No forced global bouncing, heavy custom scroll physics, per-row blur or continuous animation. |
| P1 long press / context menu | Subtle selection feedback, actual existing menu anchors, short fade/scale or native sheet. Dismiss via existing back/tap/drag. | Do not alter copy/reply/delete/report/moderation/security flows or block list gestures. |
| P1 attachments / emoji / reply | Use existing sheet/picker entry and exit, anchored panel with native safe areas; no competing IME/sheet animation. Reply/edit bar can reveal without moving unrelated controls. | Preserve media permissions, file picker, voice input, cancel and selection. |
| P1 voice / calls | Existing waveform, timer and active call state transition smoothly, genuine record/start/stop feedback; no decorative ringing animation when not ringing. | Never fabricate call status, mic activity, read receipt, typing or delivery; no changes to RTC/push or permissions. |
| P1 media viewer | Existing thumbnail-to-viewer shared-element transition only if unique matching identity, preserve real aspect ratio; otherwise standard route fade/slide. | Pinch zoom, swipe dismiss if existing, back, media privacy, memory, non-image attachments. |
| P1 settings / profile | Hierarchical row push and pop, switches use native interpolation, grouped panels remain stationary; account chooser and dialog use existing semantics. | Every original settings action, encryption and backup accessible; no new feature or removed control. |
| P1 login / registration | Short controlled form mode/content transition; button loading state reflects actual request; stable fields/focus, errors clear and legible. | Preserve invitation/login/session rules, no fake success, no extra splash delay. |
| P1 dialogs / banners | One modal transition with restrained dim/fade; security banner and snack bar above tab/composer; no bouncing text. | Alerts must not disappear or be occluded; back and focus restoration. |
| P2 startup / resume | Existing Android splash uses identity 11; optional one-time logo settling 120–180 ms only if it does not delay usable first frame. No repeat on warm resume. | No splash extension, black flash or fake loading. |
| P2 loading / empty / errors | Real loading indicator only while needed, short crossfade to content, static reduced-motion fallback. | No shimmer on entire list, no hiding failure/retry, no animation per network refresh. |

## Haptics
Use existing HapticFeedback API only on appropriate supported mobile platforms; optional selectionClick/lightImpact for intentional tab, long press or send confirmation if platform setting permits. At most one tactile event per committed action. Audit existing heavyImpact (chat rows) and replace disproportionate effects if safe. Do not vibrate every keystroke, scroll tick, incoming message, hover, receipt or failed network operation. Respect system preferences, accessibility, unsupported hardware, and existing settings; no permissions/plugins solely for haptics. Do not emulate iPhone Taptic Engine or promise identical hardware feedback.

## Performance & motion ownership
Native Flutter, existing material_ui and GoRouter. Prefer implicit animations for local values, controllers disposed on lifecycle changes, TickerMode for offscreen routes, no timers for decorative loops. Use transforms and localized fades; do not animate BackdropFilter sigma, glass blur, big shadows or the full app gradient every frame. Avoid nested clips/saveLayer, animating entire long lists, replacing keys, full shell rebuilds per tick. Keep only major clipped glass surfaces; measure raster cost before introducing any compositing layer. Retain existing opaque/high contrast/dark fallback and make motion policy independent where appropriate. Never change global animation durations without reviewing upstream usage. Prefer native route mechanics, preserve predictive back and desktop transitions; if a custom transition breaks navigation, use compatible native fallback and document it.

Profile on physical ARM64 Android in profile mode if available, using Flutter DevTools or frame timings; collect warm and cold opening, rapid tab switching, long chat scroll, send, keyboard, back and sheets. At 60Hz UI and raster work should fit the ~16.7ms frame interval, at 120Hz ~8.3ms; target smooth 60fps on modest hardware and use higher refresh when available. Record device, mode, sample count, UI/raster percentiles and janky frames; compare baseline vs final. Do not claim 60/120 FPS without measurements; if no device, provide local widget tests and explicit performance limitation. No artificial waits, decorative ambient animation, confetti, gratuitous parallax, particles, neon, wobble or constantly moving gradient.

**Mandatory weak-device gate:** [LOW_END_PERFORMANCE.md](LOW_END_PERFORMANCE.md) defines the performance budgets, rendering paths and verification. Prefer efficient effects on all hardware. If expensive effects compromise responsiveness, preserve Spatial geometry and simplify rendering cost, not the design or functions. Actual physical low-end validation is required for performance claims.
