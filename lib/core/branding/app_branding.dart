import 'package:flutter/material.dart';

/// Centralized branding asset references and theme-aware logo resolution
/// for Easy Calculator.
///
/// Both variants preserve the exact approved blue calculator symbol and
/// proportions, adapting only the backing surface to match Light (#FFFFFF)
/// and Dark (#1F1C1C) themes seamlessly.
abstract final class AppBranding {
  /// Light mode logo variant (pure white #FFFFFF background).
  static const String lightLogoAsset = 'assets/branding/app_logo_light.png';

  /// Dark mode logo variant (dark theme #1F1C1C background).
  static const String darkLogoAsset = 'assets/branding/app_logo_dark.png';

  /// Returns the logo asset path matching the provided [brightness].
  static String logoAssetForBrightness(Brightness brightness) {
    return brightness == Brightness.dark ? darkLogoAsset : lightLogoAsset;
  }

  /// Resolves the logo asset path from the active [Theme] in [context].
  static String logoAssetForContext(BuildContext context) {
    return logoAssetForBrightness(Theme.of(context).brightness);
  }
}
