# Spatial checkpoint
Base e47bfacd, draft fce4213, audited aura-spatial 881186dab (only skills/docs since draft). Prior CI 49876487864 covers draft only.
- P1 ChatListHeader hid ClientChooserButton at width 0. ChatListView selected Chats unconditionally, opened new DM instead of Contacts and omitted Calls. Header fixed height risks clipping with text scaling. Light ink and glass overridden independently of dark theme.
- P2 Filters outside header, missing list/thread panels, full-width app bars, gradient bubbles, oversized settings avatar and ungrouped controls. Keep Matrix controllers, event widgets and GoRouter settings tree.
- Rendered original HTML in Chromium at 320/360/390/412/820 × 844, all five views. Chat header 200, row 76, avatars 46/52. No Android device attached. Calls can show cached synced Matrix invitations and RTC notifications, not outcomes or complete history.

## Implementation
- Replaced the draft nav with four GoRouter destinations, retained settings routes, room actions, chooser, spaces and tags. Contacts deduplicates joined DMs. Calls reads up to 64 local events in each of up to 50 joined rooms, with refresh and retry. No phonebook or server queries for history.
- SpatialFrame, SpatialSurface, Avatar and chat list now use separate clipped surfaces, responsive insets, dark/matte fallbacks. Conversation keeps the original rich message, RTC, thread, security, input and attachment controls. Composer occupies its own layout space. Fixed stale search and stopped automatic pagination retry loops on errors. Grouped settings, styled invitation sign-in. Build code 3583.
- Flutter 3.50.3 (493b58a7), enforced lockfile. Compared fake Matrix widget renders with HTML at listed widths, plus invitation, conversation, empty calls, contacts and settings at 390. Test fonts differ from Android. Fixed obscured ink, filter clipping, avatar contrast, search and keyboard issues. Existing SDK fixture rejects older /messages requests, exercising failure UI. Root-level tests passed (17 including 9 registration tests and 3 upstream placeholders). No device, live Matrix, upgrade or frame-rate verification.
- Direct GitHub blob downloads returned 403, so verify package, code, ABI, signer and checksum on runner before upload. No signing inputs changed. Final run and download verification are recorded below. Review unreferenced states and perform real-device checks before merging.

## Follow-up verification
- Reproduced a hang crossing into two-column mode. VM stack showed GoRouterState.of looping in ChatListView. Both route builders now pass the selected destination explicitly. The regression test changes width across 1024 and back.
- Reserved Scaffold bottom bars for tabs and composer after observing a verification alert obscuring them. Kept the security warning and its device action. Tested with simulated keyboard, 1.6 text scaling, and light/dark fixtures. The older draft run 49963450708 was cancelled to avoid building the affected revision.
- Compared the old chat-list images to the new layout, refreshed 28 en/de test goldens (system font substitutes, no Apple font installation), then reran flutter test --no-pub --concurrency=2 without updating. 18 passed including golden checks and upstream placeholders. Targeted dart analyze on 24 files clean. Fake notification platform does not implement launch details.

## Final local gate
- Added a long-draft, enlarged text, keyboard and back regression after the fake API rejected typing notifications. Treat those transient failures as nonfatal without recording the message. Fixed two baseline lint findings (import order and braces), retained registration assertions.
- Flutter analyze of entire checkout clean, all 26 edited Dart files formatted. Full local flutter test passed again (18 tests, including 28 screenshot comparisons and three empty upstream tests). No real messages sent. Superseded build 49964351591 stopped before release.

## Release verification
- Branch 377565581, run 49967396290 built the APK, then rejected an empty parsed signer. Reproduced with the same reference APK on SDK Build Tools 36 and 37. Version 37 starts its certificate line with “V3.0 Signer:” instead of “Signer #1”. The anchored parser ignored that line.
- Kept apksigner verification and the #12 fingerprint. VerifiedApkSigner.java reads the unique verified X.509 certificate directly from the SDK apksig library. Upload the raw APK, download it again on the runner and compare every byte. Only packaging and verification changed after 127b42f66. No new UI or server changes.

## Signed ARM64 test build · b51b5b529
- [Actions 50003962375](https://github.com/umar3767/AURA/actions/runs/50003962375) passed validate and android. [AURA.apk](https://github.com/umar3767/AURA/actions/runs/50003962375/artifacts/17094175448) is a raw 104,943,768-byte artifact. The runner downloaded it again and cmp verified byte equality. GitHub lists expiry 2026-12-31 08:04 UTC.
- APK SHA-256 `91d98e379a075679a09386cf4160575fe03a15d83a22e3fef7e1bf2ac911262e`. APK signer SHA-256 `6389db9c74551863b75566e1f73bc4dd488d08e7f8478a87827e2811d4676ffd` matches build #12. Verified package im.aura.messenger, code 3583 (stable #12 used 3582), arm64-v8a engine and app libraries.
- The application remains at tested 127b42f66. Five screens compared at five widths using a fake Matrix client. Next gate is physical ARM64 upgrade from #12 without clearing data, session and encrypted history, invitation and alternate login with isolated accounts, text/image/voice and audio/video calls, push and notification launch, keyboard, accessibility and frame pacing. No live-server or device claims. No merge to main.
