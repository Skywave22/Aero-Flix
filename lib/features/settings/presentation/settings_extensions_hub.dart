import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:aeroflix/l10n/generated/app_localizations.dart';

import '../../../core/router/app_router.dart';
import '../../../core/utils/layout_constants.dart';
import 'widgets/settings_widgets.dart';

/// The `category` of [SettingsRoute] that opens [SettingsExtensionsHub].
const String kSettingsExtensionsCategory = 'extensions';

/// A page of Settings: the page's name as the headline at the top of the
/// list, at display weight, scrolling away with it - no app bar. A sub-page
/// ([onBack] set) has a round back button before its name.
class SettingsPageScaffold extends StatelessWidget {
  const SettingsPageScaffold({
    super.key,
    required this.title,
    required this.children,
    this.intro,
    this.onBack,
  });

  final String title;
  final List<Widget> children;

  /// A line under the headline saying what the page is for.
  final String? intro;

  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isWide = MediaQuery.sizeOf(context).width >= 700;
    final isSubPage = onBack != null;
    final fontSize = isSubPage
        ? (isWide ? 44.0 : 30.0)
        : (isWide ? 56.0 : 36.0);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: FocusTraversalGroup(
              policy: ReadingOrderTraversalPolicy(),
              child: ListView(
                // Vertical only. SettingsGroup already insets its title and
                // its card by spacingMd, so a horizontal inset here would be
                // paid for twice and the cards would sit further in than on
                // the Accounts screen, which never added one.
                padding:
                    const EdgeInsets.symmetric(
                      vertical: LayoutConstants.spacingSm,
                    ).copyWith(
                      bottom: LayoutConstants.shellBottomContentPadding(
                        context,
                      ),
                    ),
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      LayoutConstants.spacingMd,
                      isWide ? 36 : 16,
                      LayoutConstants.spacingMd,
                      intro != null ? 8 : (isWide ? 28 : 18),
                    ),
                    child: Row(
                      children: [
                        if (isSubPage) ...[
                          IconButton.filledTonal(
                            tooltip: MaterialLocalizations.of(context)
                                .backButtonTooltip,
                            onPressed: onBack,
                            icon: const Icon(Icons.arrow_back_rounded),
                          ),
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          child: Text(
                            title,
                            style: theme.textTheme.displaySmall?.copyWith(
                              fontSize: fontSize,
                              fontWeight: FontWeight.w800,
                              letterSpacing: isWide ? -1.8 : -1.1,
                              height: 1.05,
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (intro != null)
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        LayoutConstants.spacingMd,
                        0,
                        LayoutConstants.spacingMd,
                        isWide ? 28 : 18,
                      ),
                      child: Text(
                        intro!,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ...children,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Settings -> Extensions: every kind of extension AeroFlix plays from, in
/// the owner's order - SkyStream, CloudStream, Aniyomi, Vega, Seanime,
/// Nuvio, Stremio - each opening its own page. StreamLah keeps its kinds on
/// one page of their own under Settings in the same way, so Settings itself
/// stays a short list of sections.
class SettingsExtensionsHub extends StatelessWidget {
  const SettingsExtensionsHub({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return SettingsPageScaffold(
      title: l10n.extensions,
      intro: l10n.settingsExtensionsIntro,
      onBack: () =>
          context.canPop() ? context.pop() : const SettingsRoute().go(context),
      children: [
        SettingsGroup(
          title: l10n.extensions,
          children: [
            SettingsTile(
              icon: Icons.extension_rounded,
              title: 'SkyStream Providers',
              subtitle: l10n.installRemoveProviders,
              onTap: () => const ExtensionsRoute().push<void>(context),
            ),
            SettingsTile(
              icon: Icons.cloud_rounded,
              title: l10n.cloudStreamExtensions,
              isBeta: true,
              subtitle: l10n.cloudStreamExtensionsSubtitle,
              onTap: () => const CloudStreamRoute().push<void>(context),
            ),
            SettingsTile(
              icon: Icons.extension_rounded,
              title: l10n.aniyomiExtensions,
              isBeta: true,
              subtitle: l10n.aniyomiExtensionsSubtitle,
              onTap: () => const AniyomiRoute().push<void>(context),
            ),
            SettingsTile(
              icon: Icons.bolt_rounded,
              title: l10n.vegaProviders,
              isBeta: true,
              subtitle: l10n.vegaProvidersSubtitle,
              onTap: () => const VegaRoute().push<void>(context),
            ),
            SettingsTile(
              icon: Icons.auto_awesome_rounded,
              title: l10n.seanimeExtensions,
              isBeta: true,
              subtitle: l10n.seanimeExtensionsSubtitle,
              onTap: () => const SeanimeRoute().push<void>(context),
            ),
            SettingsTile(
              icon: Icons.hub_rounded,
              title: 'Nuvio Plugins',
              subtitle: 'Manage and configure Nuvio scrapers',
              onTap: () => const NuvioPluginsRoute().push<void>(context),
            ),
            SettingsTile(
              icon: Icons.dashboard_customize_rounded,
              title: 'Stremio Add-ons',
              subtitle: 'Manage and discover installed add-ons',
              isLast: true,
              onTap: () => const AddonsRoute().push<void>(context),
            ),
          ],
        ),
      ],
    );
  }
}
