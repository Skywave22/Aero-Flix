import 'package:flutter/widgets.dart';

/// What a page puts where its hero would be when there is none: room for the
/// header floating over the top of the page - the phone's app bar, or the
/// wide layouts' header - so the first row starts below it, not under it.
///
/// The page's top padding is that header's height: Scaffold reports the app
/// bar there, and the wide Explore layout reports its floating header.
class HeroAbsentSpacer extends StatelessWidget {
  const HeroAbsentSpacer({super.key});

  @override
  Widget build(BuildContext context) =>
      SizedBox(height: MediaQuery.paddingOf(context).top);
}
