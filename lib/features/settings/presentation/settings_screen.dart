import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/utils/layout_constants.dart';
import '../../../core/theme/theme_provider.dart';

import 'widgets/settings_widgets.dart';
import 'settings_extensions_hub.dart';
import 'widgets/settings_dialogs.dart';
import 'full_screen_mode_provider.dart';
import 'general_settings_provider.dart';
import 'app_version_provider.dart';

import 'package:aeroflix/l10n/generated/app_localizations.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/router/app_router.dart';
import 'cache_provider.dart';

class SettingsScreen extends ConsumerWidget {
  final String? initialCategory;
  const SettingsScreen({super.key, this.initialCategory});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;

    if (initialCategory == kSettingsExtensionsCategory) {
      return const SettingsExtensionsHub();
    }

    final versionAsync = ref.watch(appVersionProvider);
    final themeMode = ref.watch(appThemeModeProvider);
    final generalSettings = ref.watch(generalSettingsProvider);

    // The page in StreamLah's order: who you are and what you play from
    // first, then how it plays, how the app looks, its data, and about.
    return SettingsPageScaffold(
      title: l10n.settings,
      children: [
        SettingsGroup(
          title: l10n.accounts,
          children: [
            SettingsTile(
              icon: Icons.manage_accounts_rounded,
              iconColor: const Color(0xFF60A5FA),
              title: l10n.settingsAccountsTitle,
              subtitle: l10n.settingsAccountsSubtitle,
              isLast: true,
              onTap: () => const AccountSettingsRoute().go(context),
            ),
          ],
        ),
        const SizedBox(height: LayoutConstants.spacingLg),
        SettingsGroup(
          title: l10n.extensions,
          children: [
            SettingsTile(
              icon: Icons.extension_rounded,
              iconColor: const Color(0xFF4ADE80),
              title: l10n.manageExtensions,
              subtitle: l10n.settingsExtensionsSubtitle,
              isLast: true,
              onTap: () =>
                  const SettingsRoute(category: kSettingsExtensionsCategory)
                      .push<void>(context),
            ),
          ],
        ),
        const SizedBox(height: LayoutConstants.spacingLg),
        _buildWatchingSettingsGroup(context, ref, l10n, generalSettings),
        const SizedBox(height: LayoutConstants.spacingLg),
        _buildGeneralSettingsGroup(
          context,
          ref,
          l10n,
          themeMode,
          generalSettings,
        ),
        const SizedBox(height: LayoutConstants.spacingLg),
        _buildAppDataSettingsGroup(context, ref, l10n),
        const SizedBox(height: LayoutConstants.spacingLg),
        _buildAboutSettingsGroup(context, l10n, versionAsync),
      ],
    );
  }

  Widget _buildWatchingSettingsGroup(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    GeneralSettings generalSettings,
  ) {
    return SettingsGroup(
      title: l10n.watching,
      children: [
        SettingsTile(
          icon: Icons.play_circle_outline_rounded,
          iconColor: const Color(0xFFF87171),
          title: l10n.player,
          subtitle: l10n.settingsPlayerSubtitle,
          onTap: () => const PlayerSettingsRoute().go(context),
        ),
        SettingsTile(
          icon: Icons.history_rounded,
          title: l10n.recordWatchHistory,
          subtitle: generalSettings.watchHistoryEnabled
              ? l10n.enabled
              : l10n.disabled,
          isLast: true,
          trailing: Switch(
            value: generalSettings.watchHistoryEnabled,
            onChanged: (val) => ref
                .read(generalSettingsProvider.notifier)
                .setWatchHistoryEnabled(val),
          ),
          onTap: () => ref
              .read(generalSettingsProvider.notifier)
              .setWatchHistoryEnabled(!generalSettings.watchHistoryEnabled),
        ),
      ],
    );
  }

  Widget _buildGeneralSettingsGroup(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    ThemeMode themeMode,
    GeneralSettings generalSettings,
  ) {
    final fullScreenModeEnabled = ref.watch(fullScreenModeProvider);
    return SettingsGroup(
      title: l10n.appearance,
      children: [
        SettingsTile(
          icon: Icons.dark_mode_rounded,
          title: l10n.appTheme,
          subtitle: themeMode == ThemeMode.system
              ? l10n.system
              : (themeMode == ThemeMode.dark ? l10n.dark : l10n.light),
          onTap: () => showThemeDialog(context, ref, themeMode),
        ),
        SettingsTile(
          icon: Icons.translate_rounded,
          title: l10n.language,
          subtitle: l10n.languageName,
          onTap: () =>
              showLanguageDialog(context, ref, ref.read(localeProvider)),
        ),
        SettingsTile(
          icon: Icons.home_rounded,
          title: l10n.defaultHomeScreen,
          subtitle: getHomeScreenLabel(generalSettings.defaultHomeScreen, l10n),
          onTap: () => showDefaultHomeScreenDialog(
            context,
            ref,
            generalSettings.defaultHomeScreen,
          ),
        ),
        SettingsTile(
          icon: Icons.title_rounded,
          title: l10n.titlePosition,
          isLast: !_supportsFullScreenMode(context),
          subtitle: getTitlePositionLabel(generalSettings.titlePosition, l10n),
          onTap: () => showTitlePositionDialog(
            context,
            ref,
            generalSettings.titlePosition,
          ),
        ),
        // Only shown where it means something. A phone, a tablet and a
        // television are already the size they are going to be; only a
        // desktop has a window that can change.
        if (_supportsFullScreenMode(context))
          SettingsTile(
            icon: Icons.tv_rounded,
            title: l10n.fullScreenMode,
            subtitle: l10n.fullScreenModeSubtitle,
            isLast: true,
            trailing: Switch(
              value: fullScreenModeEnabled,
              onChanged: (val) =>
                  ref.read(fullScreenModeProvider.notifier).setEnabled(val),
            ),
            onTap: () => ref
                .read(fullScreenModeProvider.notifier)
                .setEnabled(!fullScreenModeEnabled),
          ),
      ],
    );
  }

  Widget _buildAppDataSettingsGroup(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
  ) {
    return SettingsGroup(
      title: '${l10n.appData} & ${l10n.developer}',
      children: [
        if (!kIsWeb)
          SettingsTile(
            icon: Icons.cleaning_services_rounded,
            title: l10n.clearCache,
            subtitle: ref
                .watch(cacheSizeProvider)
                .when(
                  data: (bytes) =>
                      '${l10n.clearCacheSubtitle} • ${_formatBytes(bytes)}',
                  loading: () => l10n.calculating,
                  error: (_, _) => l10n.clearCacheSubtitle,
                ),
            onTap: () => showClearCacheDialog(context, ref),
          ),
        SettingsTile(
          icon: Icons.restore_rounded,
          title: l10n.resetDataKeepExtensions,
          subtitle: l10n.resetDataSubtitle,
          onTap: () => showResetDataDialog(context, ref),
        ),
        SettingsTile(
          icon: Icons.delete_forever_rounded,
          title: l10n.factoryReset,
          subtitle: l10n.factoryResetSubtitle,
          onTap: () => showFactoryResetDialog(context, ref),
        ),
        SettingsTile(
          icon: Icons.developer_mode_rounded,
          title: l10n.developerOptions,
          subtitle: l10n.developerOptionsSubtitle,
          isLast: true,
          onTap: () => const DeveloperOptionsRoute().go(context),
        ),
      ],
    );
  }

  Widget _buildAboutSettingsGroup(
    BuildContext context,
    AppLocalizations l10n,
    AsyncValue<String> versionAsync,
  ) {
    return SettingsGroup(
      title: l10n.about,
      children: [
        SettingsTile(
          icon: Icons.person_outline_rounded,
          title: l10n.developer,
          subtitle: l10n.developedBy('Akash'),
          onTap: () => showDeveloperDialog(context),
        ),
        SettingsTile(
          icon: Icons.forum_outlined,
          title: l10n.discord,
          subtitle: l10n.discordSubtitle,
          onTap: () => launchUrl(
            Uri.parse('https://discord.gg/73XGA8Mxn9'),
            mode: LaunchMode.externalApplication,
          ),
        ),
        SettingsTile(
          icon: Icons.send_rounded,
          title: l10n.telegram,
          subtitle: l10n.telegramSubtitle,
          onTap: () => launchUrl(
            Uri.parse('https://t.me/+Ez5Vsv2pUUFjZmNl'),
            mode: LaunchMode.externalApplication,
          ),
        ),
        // GPL-3.0 asks an interactive program to show its legal notices. The
        // page lists AeroFlix's licence beside every dependency's.
        SettingsTile(
          icon: Icons.gavel_rounded,
          title: l10n.openSourceLicences,
          subtitle: l10n.openSourceLicencesSubtitle,
          onTap: () => showLicensePage(
            context: context,
            applicationName: 'AeroFlix',
            applicationVersion: versionAsync.value,
            applicationLegalese: l10n.appLegalese,
          ),
        ),
        SettingsTile(
          icon: Icons.info_outline_rounded,
          title: l10n.version,
          subtitle: versionAsync.when(
            data: (v) => v,
            loading: () => l10n.loading,
            error: (err, stack) => l10n.unknown,
          ),
          trailing: const SizedBox.shrink(),
          isLast: true,
        ),
      ],
    );
  }
}

String _formatBytes(int bytes) {
  if (bytes <= 0) return '0 B';
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var size = bytes.toDouble();
  var unitIndex = 0;
  while (size >= 1024 && unitIndex < units.length - 1) {
    size /= 1024;
    unitIndex++;
  }
  final value = unitIndex == 0
      ? size.toStringAsFixed(0)
      : size.toStringAsFixed(1);
  return '$value ${units[unitIndex]}';
}

/// Whether the full screen / windowed choice is offered at all.
///
/// It needs a window to make full screen and a form factor worth overriding,
/// which is the three desktops and nowhere else. A phone, a tablet and an
/// Android TV never see the row, so its subtitle never has to hedge about
/// devices that have no window to speak of. Read through [ThemeData.platform]
/// rather than dart:io so a test can state which device it is pretending to
/// be.
bool _supportsFullScreenMode(BuildContext context) {
  if (kIsWeb) return false;
  return switch (Theme.of(context).platform) {
    TargetPlatform.windows ||
    TargetPlatform.linux ||
    TargetPlatform.macOS => true,
    _ => false,
  };
}
