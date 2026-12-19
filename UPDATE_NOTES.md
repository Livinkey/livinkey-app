# Update notes (tenant app)

## Earlier in this release
Animated receipt shows PG + room; responsive story viewer; seasonal theme service; launcher icon switching (Android activity-aliases, iOS alternate icons).

## Festival themes
- 21 new festival themes on top of normal / winter / christmas. The app draws them generically from the definition the server sends
  (`lib/services/theme_service.dart` -> `FestivalDef`, `lib/widgets/common/seasonal_overlay.dart`, `AppTheme.forConfig`):
  particles (petals, sparkles, confetti, hearts, leaves, embers, colour powder, kites, lanterns), a hanging decoration (bunting,
  marigold garland, string lights, lanterns, crescents, hearts), a one-time greeting and a tinted colour scheme.
  Theme ids are strings; a theme this app version cannot draw falls back to the normal theme.
- **23 launcher icons bundled** (one per theme). Android: 23 `<activity-alias>` entries; iOS: 23 alternate icon sets (`AppIcon-<Name>`).
  Regenerate / extend with `python3 tools/generate_seasonal_icons.py` (it also rewrites the manifest block and the Xcode setting).
- Later changes to colours / effects / greetings are server-side (no release). A NEW festival's icon needs an app release,
  so bundle the icons of festivals you plan ahead of time.
- Build: `flutter clean && flutter pub get`, then build as usual.
