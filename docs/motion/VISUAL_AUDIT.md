# Static visual fidelity — mandatory before final motion

The user reports font, button and size mismatches. Audit the actual app against the immutable docs/spatial/AURA_Spatial.html, not current Flutter goldens (which may encode existing mistakes). Branding 11 is an approved exception to the old HTML AURA label/mark. Motion preview is not a static source of truth. CSS final computed cascade matters: the original file contains earlier Classic declarations overridden by Spatial. Render it in browser at 320/360/390/412 logical CSS pixels and larger where feasible; match Flutter logical viewport, DPR, system font scale, safe areas and locale. Reference desktop mockup max-width differs from native desktop split layout: preserve real split layout while applying tokens.

## Known static code observations at baseline 47af2254 (not screenshot findings)
- lib/widgets/spatial/spatial_frame.dart uses Material outline icons for four tabs; original HTML inline paths use thin 24×24 outline strokes 1.7, distinct shapes. Compare rendered outlines/optical bounds and use original equivalent paths or existing matching icons with semantics.
- Chat list header filter labels in chat_list_header.dart use fontSize 13; inspect computed HTML filter size (Classic base 14, Spatial override may preserve it). Actual horizontal list padding 14 outside narrow mode vs original CSS .chat padding 0 18px unless overridden; measure combined parent insets rather than changing blindly.
- SpatialTokens.heading already has 30 / w700 / -1; avatar 52 and narrow 46, row min 76 already exist. Do not churn correct values. Existing text height, line breaks, font metrics and actual row geometry still need render comparison.
- chat_input_row.dart includes existing send icon size 16 in one branch; distinguish normal send vs special state before changing. Original normal send circle 40, 24px outline upward arrow. Inspect actual normal composer hitbox, visible glyph, keyboard and multiline text.
- routes.dart has NoTransitionPage and MaterialPage paths; themes.dart general animation 250ms easeInOut, existing motion uses it. Audit current scope, do not replace all routes or animation constants globally.

## Reference token checklist
| Item | Reference resting target / measure |
|---|---|
| Main frame | outer 12, gap 10; <=360 outer/gap 7; match safe area |
| Glass | header radius26 alpha44%; main radius28 alpha40%; nav radius30 alpha57%; thread alpha16%; composer radius30 alpha63%; settings groups radius22 alpha52%; compare border/blur/shadows visually, CSS blur != Flutter sigma |
| Background | lavender #E5D8F3, blue #91B7D4, base #C6D6E5 to #E5DCD4; ink #253143, muted #526378, accent #245FBD, outgoing #315F9D, unread #3267AD |
| Heading | 30 logical px, w700, tracking -1, computed line height/baseline; system font metrics |
| Chat rows | >=76, avatar52/46 narrow, name16 w600, preview14, time12; measure vertical gaps, separators, unread badge and text baselines; long text truncation |
| Navigation | icons24 with 1.7 outline, labels11, capsule radius22, nav inner padding6 gap2, button visual vertical padding7 horizontal2; touch target >=48 where feasible; measure selected pill and inset |
| Search/filter | search radius18; inspect computed field height/padding, chip text size, actual active state, label fit, empty state |
| Thread | header avatar40, name17, true status only, bubble max82% (of available thread), padding10x14, radius22, line-height1.35, gap12, stamp10; header back/call, date and read receipt spacing |
| Composer | radius30, visible send circle40, 24 icon target, input inset/padding12, multiline/attachment controls; keep >=48 tap region without inflating visible circle |
| Settings | profile avatar82, name24, grouped rows radius22 and actual computed padding; do not remove existing settings rows |
| Calls/contacts | match header/list typography and row proportions; genuine data, no fake status/history |
| Brand | identity 11, current approved implementation assets; no old cat mark regression or user avatar substitution |

Use Android system typography or legally available existing font; do not bundle SF Pro or change platform font globally. Match perceived hierarchy/weight/baselines across Cyrillic and Latin using system font metrics. Compare visible glyph sizes separately from accessible touch bounds. Dark theme, sign-in, media, call screens and errors are extensions not fully defined in original HTML: use same tokens and existing design, preserve actual functions, label any new decisions.

## Evidence and acceptance
1. Capture baseline reference + Flutter resting frames (same viewport/locale/font scale/fixtures), record actual geometry using browser computed styles and Flutter tester.getRect/text styles as possible. Use existing fake Matrix fixtures, no private chat data. Capture at least chats, conversation, settings, calls, contacts; auth and other existing states as extensions. Use representative realistic long names/messages and empty states. Document missing environment.
2. Maintain a short audit matrix: surface, reference value, measured current value, root cause, correction, verification, acceptable deviation. Prioritize wrong hierarchy, fonts, button size, spacing, clipping, contrast and visible glyph mismatches; avoid speculative full redesign. Reuse shared tokens and real components; preserve text scale 1.0/1.3/1.6+, RTL if supported, keyboard, accessibility, 48dp touch targets and desktop/two-column. Do not force fixed heights or truncate essential text just to match a screenshot. Distinguish system font/safe area differences.
3. At default scale aim for matching explicit logical tokens exactly and key resting geometry within ~2 logical px where equivalent layout and fonts permit; document justified differences (real extra actions, native font metrics, OS insets, accessibility). Do not assert pixel-perfect or numerical score without actual measurements.
4. Capture after screenshots at matching viewport, compare side-by-side, record visible differences and fix them. Do not update goldens before reviewing changes; preserve tests, use deterministic fonts/fixtures, reset animation states and compare settled frames. No blanket golden regeneration to bless defects. Avoid duplicate screenshot sets unless needed; save compact audit report and meaningful before/after comparisons under docs/motion/verification/ or CI artifacts.
5. Verify actual motion start/mid/end frames and reduced motion, not only resting screenshots. Physical Android verification remains separate. No claims of live Matrix/device testing from mocked data.
