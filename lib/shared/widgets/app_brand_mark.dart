import 'package:flutter/material.dart';

/// The AeroFlix mark: the lime A on its near-black tile.
///
/// Decorative - the window title and the launcher already name the app - so
/// it is left out of the semantics tree and takes no focus.
class AppBrandMark extends StatelessWidget {
  const AppBrandMark({super.key, this.size = 44});

  /// The asset, bundled at 144 px: three times the largest size it is drawn.
  static const String asset = 'assets/images/aeroflix_mark.png';

  final double size;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Image.asset(
        asset,
        width: size,
        height: size,
        filterQuality: FilterQuality.medium,
        // Decoded at the size it is painted, not the 144 px it ships at.
        cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
        // A missing asset leaves the corner empty rather than a red box.
        errorBuilder: (_, _, _) => SizedBox.square(dimension: size),
      ),
    );
  }
}
