import 'package:flutter/material.dart';
import 'package:easy_calculator/core/branding/app_branding.dart';

/// Reusable theme-aware Easy Calculator logo widget.
///
/// Automatically selects the Light (`#FFFFFF`) or Dark (`#1F1C1C`) logo asset
/// according to the active theme brightness. Precaches both variants and uses
/// `gaplessPlayback` inside fixed dimensions so theme switches occur with zero
/// flickering and zero layout shift.
class AppLogo extends StatefulWidget {
  const AppLogo({
    super.key,
    this.size = 32.0,
    this.brightnessOverride,
    this.borderRadius,
    this.semanticLabel = 'Easy Calculator logo',
  });

  /// Square width and height in logical pixels.
  final double size;

  /// Optional explicit brightness override (defaults to `Theme.of(context).brightness`).
  final Brightness? brightnessOverride;

  /// Optional corner rounding applied around the square logo container.
  final BorderRadius? borderRadius;

  /// Accessibility semantic description.
  final String semanticLabel;

  @override
  State<AppLogo> createState() => _AppLogoState();
}

class _AppLogoState extends State<AppLogo> {
  bool _hasPrecached = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_hasPrecached) {
      _hasPrecached = true;
      // Precache both theme variants so Light <-> Dark transitions never flicker.
      precacheImage(const AssetImage(AppBranding.lightLogoAsset), context);
      precacheImage(const AssetImage(AppBranding.darkLogoAsset), context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final brightness =
        widget.brightnessOverride ?? Theme.of(context).brightness;
    final assetPath = AppBranding.logoAssetForBrightness(brightness);

    Widget image = Image.asset(
      assetPath,
      width: widget.size,
      height: widget.size,
      fit: BoxFit.contain,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      semanticLabel: widget.semanticLabel,
    );

    if (widget.borderRadius != null) {
      image = ClipRRect(borderRadius: widget.borderRadius!, child: image);
    }

    return SizedBox(width: widget.size, height: widget.size, child: image);
  }
}
