import 'package:flutter/material.dart';
import 'package:aeroflix/shared/widgets/matte_glass_pill.dart';

/// The matte behind a group of the player's bottom-bar controls.
///
/// Solid, not frosted: a backdrop blur over the video re-reads and re-blurs
/// the moving picture on every frame the bar is up. That made playback stutter
/// whenever the controls were open on Windows and on TV boxes (upstream #166),
/// and over the macOS/iOS platform view any filter layer risks black frames.
/// A denser tint keeps the pill as legible as the glass was.
class PlayerMattePill extends StatelessWidget {
  const PlayerMattePill({super.key, required this.child});

  final Widget child;

  /// A light lift off the floating panel the bar sits on: the panel supplies
  /// the darkness behind the glyphs, the pill only groups them.
  static const surface = Color(0x1FFFFFFF);

  @override
  Widget build(BuildContext context) {
    return MatteGlassPill(frosted: false, surfaceColor: surface, child: child);
  }
}
