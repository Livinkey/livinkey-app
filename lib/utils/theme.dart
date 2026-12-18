import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import '../services/theme_service.dart';
import 'constants.dart';

class AppTheme {
  static ThemeData get darkTheme {
    return ThemeData(
      scaffoldBackgroundColor: kLivinkeyBlack,
      colorScheme: ColorScheme.fromSeed(
        seedColor: kLivinkeyGreen,
        brightness: Brightness.dark,
      ),
      useMaterial3: true,
      appBarTheme: const AppBarTheme(
        backgroundColor: kLivinkeyBlack,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: Colors.white),
        titleTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: kLivinkeyBlack,
        selectedItemColor: kLivinkeyGreen,
        unselectedItemColor: Colors.white38,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
      drawerTheme: const DrawerThemeData(
        backgroundColor: kLivinkeyBlack,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: kLivinkeyBlack,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
  }

  /// The app's ThemeData for each seasonal theme. "normal" is exactly the look the app always had;
  /// winter and christmas only change the colour scheme and the background tint (festive decoration such as
  /// snow, garland and the greeting is drawn by SeasonalOverlay).
  static ThemeData forTheme(AppThemeId id) {
    Color seed;
    Color scaffold;
    Color? secondary;
    switch (id) {
      case AppThemeId.winter:
        seed = const Color(0xFF7CC8F2);
        scaffold = const Color(0xFF04080D);
        break;
      case AppThemeId.christmas:
        seed = const Color(0xFFE5484D);
        scaffold = const Color(0xFF080606);
        secondary = const Color(0xFF3FA36A);
        break;
      case AppThemeId.normal:
        seed = kLivinkeyGreen;
        scaffold = kLivinkeyBlack;
        break;
    }
    var scheme = ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.dark);
    if (secondary != null) scheme = scheme.copyWith(secondary: secondary);
    return ThemeData(
      scaffoldBackgroundColor: scaffold,
      colorScheme: scheme,
      useMaterial3: true,
      // Smooth, consistent page transitions on every platform
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      }),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      visualDensity: VisualDensity.adaptivePlatformDensity,
    );
  }

  static BoxDecoration gradientCard(Color color) {
    return BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          color.withOpacity(0.12),
          color.withOpacity(0.03),
        ],
      ),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(
        color: color.withOpacity(0.15),
        width: 1,
      ),
    );
  }

  static BoxDecoration gradientContainer(Color color) {
    return BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          color.withOpacity(0.08),
          Colors.transparent,
        ],
      ),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(
        color: color.withOpacity(0.1),
        width: 1,
      ),
    );
  }

  static BoxDecoration inputDecoration() {
    return BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          kLivinkeyWhite.withOpacity(0.05),
          kLivinkeyWhite.withOpacity(0.02),
        ],
      ),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(
        color: kLivinkeyWhite.withOpacity(0.1),
        width: 1,
      ),
    );
  }
}