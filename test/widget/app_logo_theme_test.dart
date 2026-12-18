import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:easy_calculator/core/branding/app_branding.dart';
import 'package:easy_calculator/core/theme/app_colors.dart';
import 'package:easy_calculator/core/theme/app_theme.dart';
import 'package:easy_calculator/main.dart';
import 'package:easy_calculator/shared/widgets/app_logo.dart';

void main() {
  group('Theme-Aware Branding & AppLogo Tests', () {
    test(
      'AppBranding resolves exact asset paths for Light and Dark themes',
      () {
        expect(
          AppBranding.logoAssetForBrightness(Brightness.light),
          'assets/branding/app_logo_light.png',
        );
        expect(
          AppBranding.logoAssetForBrightness(Brightness.dark),
          'assets/branding/app_logo_dark.png',
        );
        // Brand primary blue and theme backgrounds remain unchanged
        expect(AppColors.primaryBlue, const Color(0xFF64AFFA));
        expect(AppColors.lightBackground, const Color(0xFFFFFFFF));
        expect(AppColors.darkBackground, const Color(0xFF1F1C1C));
      },
    );

    testWidgets('Both light and dark logo PNG assets exist in asset bundle', (
      tester,
    ) async {
      final lightBytes = await rootBundle.load(AppBranding.lightLogoAsset);
      final darkBytes = await rootBundle.load(AppBranding.darkLogoAsset);

      expect(lightBytes.lengthInBytes, greaterThan(0));
      expect(darkBytes.lengthInBytes, greaterThan(0));
    });

    testWidgets(
      'AppLogo switches automatically between light and dark assets with gaplessPlayback and zero layout shift',
      (tester) async {
        final themeMode = ValueNotifier<ThemeMode>(ThemeMode.light);
        addTearDown(themeMode.dispose);

        await tester.pumpWidget(
          ValueListenableBuilder<ThemeMode>(
            valueListenable: themeMode,
            builder: (context, mode, _) {
              return MaterialApp(
                theme: AppTheme.lightTheme,
                darkTheme: AppTheme.darkTheme,
                themeMode: mode,
                home: const Scaffold(body: Center(child: AppLogo(size: 48))),
              );
            },
          ),
        );
        await tester.pumpAndSettle();

        // Verify Light Mode asset
        var imageWidget = tester.widget<Image>(find.byType(Image));
        var assetImage = imageWidget.image as AssetImage;
        expect(assetImage.assetName, AppBranding.lightLogoAsset);
        expect(imageWidget.gaplessPlayback, isTrue);

        final lightRect = tester.getRect(find.byType(AppLogo));
        expect(lightRect.size, const Size(48, 48));

        // Switch dynamically to Dark Mode
        themeMode.value = ThemeMode.dark;
        await tester.pumpAndSettle();

        imageWidget = tester.widget<Image>(find.byType(Image));
        assetImage = imageWidget.image as AssetImage;
        expect(assetImage.assetName, AppBranding.darkLogoAsset);
        expect(imageWidget.gaplessPlayback, isTrue);

        // Zero layout shift: exact same rect and size
        final darkRect = tester.getRect(find.byType(AppLogo));
        expect(darkRect, lightRect);

        // Switch back to Light Mode
        themeMode.value = ThemeMode.light;
        await tester.pumpAndSettle();

        imageWidget = tester.widget<Image>(find.byType(Image));
        assetImage = imageWidget.image as AssetImage;
        expect(assetImage.assetName, AppBranding.lightLogoAsset);
        expect(tester.getRect(find.byType(AppLogo)), lightRect);
      },
    );

    testWidgets(
      'CalculatorScreen displays theme-aware AppLogo cleanly across small, standard, tablet, and landscape screen sizes',
      (tester) async {
        final testSizes = <Size>[
          const Size(320, 568), // Small phone portrait
          const Size(412, 915), // Standard phone portrait
          const Size(800, 1280), // Tablet portrait
          const Size(915, 412), // Phone landscape
        ];

        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        for (final size in testSizes) {
          for (final brightness in [Brightness.light, Brightness.dark]) {
            tester.view.physicalSize = size * 2.0;
            tester.view.devicePixelRatio = 2.0;
            tester.platformDispatcher.platformBrightnessTestValue = brightness;

            await tester.pumpWidget(const EasyCalculatorApp());
            await tester.pumpAndSettle();

            expect(
              tester.takeException(),
              isNull,
              reason: 'No overflow on $size in $brightness mode',
            );

            final logoFinder = find.byType(AppLogo);
            expect(logoFinder, findsOneWidget);

            final img = tester.widget<Image>(
              find.descendant(of: logoFinder, matching: find.byType(Image)),
            );
            final asset = img.image as AssetImage;
            expect(
              asset.assetName,
              AppBranding.logoAssetForBrightness(brightness),
            );
          }
        }

        tester.platformDispatcher.clearPlatformBrightnessTestValue();
      },
    );
  });
}
