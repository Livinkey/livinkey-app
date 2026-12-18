# Update notes (tenant app)

## What changed
- Animated receipt shows **PG name** and **Room no.**
- Story viewer is responsive: the whole image/video is always visible (letterboxed over a blurred copy), caption sits below the media, long text stories scale down instead of overflowing.
- **Seasonal themes**: `lib/services/theme_service.dart` (fetch on start + on resume, cached offline), `lib/utils/theme.dart` (`AppTheme.forTheme`), `lib/widgets/common/seasonal_overlay.dart` (snow, garland/frost strip loaded from the server, greeting). Unknown/failed fetch = normal theme.
- **App icon switching**: `lib/services/app_icon_service.dart` + native code. No new Flutter packages needed.
  - Android: `AndroidManifest.xml` now has one `<activity-alias>` per icon; the real activity is `LivinkeyActivity` (old `MainActivity` name is kept as the default alias so existing home-screen shortcuts keep working). Icon is switched when the app goes to the background.
  - iOS: alternate icon sets `AppIcon-Christmas/Winter/Ramadan/Eid` in `Assets.xcassets`, listed in the build setting `ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES` (needs Xcode 14+). iOS always shows its own popup on change.
- `tools/generate_seasonal_icons.py` regenerates all icons (see the header for adding a season).

## Build
`flutter clean && flutter pub get`, then build as usual. Icons must ship in this release; older app versions simply keep the default icon.
