# Next build notes (v2.2, prepared while Salman asleep 2026-12-21)

## Split-per-ABI small APK (workflow change, needs browser edit)
Muse GitHub App has no workflows permission, so `.github/workflows/build.yml`
cannot be pushed via connector — edit it in the browser once:

- Change build step to:
  `flutter build apk --release --split-per-abi`
- APKs land in `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`
  (Salman's Helio 150 = arm64, ~18.5MB vs 53MB universal),
  plus app-armeabi-v7a-release.apk / app-x86_64-release.apk.
- Publish step: `cp build/app/outputs/flutter-apk/app-arm64-v8a-release.apk MuktoPath.apk`
- upload-artifact path: `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`
- Apply same split rule to Baksho/Dekha builds.

## v2.2 code changes (local, ready to push)
- Reading resume: scroll position saved per article, restored with toast
- TOC sheet (headings, tap to jump, jelly-fast scroll)
- Saved: swipe-to-delete with Undo
- Home: greeting + stats strip (saved/highlights/notes), paste auto-reads Medium/http links, URL validation
- Onboarding dark theme text readable; controllers disposed
- Hero image shimmer + fade-in; PDF export error toast
- Settings clear-all also clears highlights
