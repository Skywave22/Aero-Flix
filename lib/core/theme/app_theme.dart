import 'package:flutter/foundation.dart'
    show LicenseEntryWithLineBreaks, LicenseRegistry;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../shared/focus/app_focus.dart';

class AppTheme {
  /// The bundled application type family.
  ///
  /// The whole ramp used to come from the google_fonts package, which
  /// downloads the .ttf from fonts.gstatic.com on first launch: with no
  /// network the app rendered in a fallback face, and every first launch
  /// reached out to a third-party server before the user had done anything.
  /// The six weights the app uses are now declared in pubspec.yaml under
  /// `fonts:`.
  static const String fontFamily = 'Outfit';

  /// Fonts that ship as bundle assets are not registered with Flutter's
  /// licence registry the way a package's LICENSE file is, so the SIL Open
  /// Font License text that travels with Outfit is registered here. The
  /// package it replaced did the equivalent at runtime; the in-app licence
  /// page keeps showing the entry without it.
  ///
  /// The app's own licence is registered here too, for the same reason:
  /// Flutter lists only what dependencies declare. SkyStream is GPL-3.0, which
  /// asks an interactive program to show where its licence is.
  static bool _fontLicenceRegistered = false;

  static void _registerFontLicence() {
    if (_fontLicenceRegistered) return;
    _fontLicenceRegistered = true;
    LicenseRegistry.addLicense(() async* {
      yield LicenseEntryWithLineBreaks(const <String>[
        fontFamily,
      ], await rootBundle.loadString('assets/fonts/OFL.txt'));
      yield LicenseEntryWithLineBreaks(const <String>[
        'AeroFlix',
      ], await rootBundle.loadString('LICENSE'));
    });
  }

  // Material 3 night: the dark palette, a tonal ramp drawn from the lime
  // seed. The neutrals carry a trace of olive, as Material You's do, so the
  // page, the cards and the navigation read as one family with the accent.
  // One accent - an electric lime - for the things that act (Play, the
  // selected tab, a selected chip). Text is a warm off-white. Everything else
  // stays quiet so the artwork is the loudest thing on screen.
  static const Color background = Color(0xFF0F110C);
  static const Color backgroundRaised = Color(0xFF151810);
  static const Color surface = Color(0xFF1A1D15);
  static const Color surfaceHigh = Color(0xFF21251B);
  static const Color surfaceHighest = Color(0xFF2B3024);
  static const Color primary = Color(0xFFC7F24A); // lime
  static const Color secondary = Color(0xFFA3E635); // deeper lime
  static const Color tertiary = Color(0xFFE4FF8A); // pale lime
  /// Text and icons laid on the accent: 14.6:1 on [primary].
  static const Color onAccent = Color(0xFF10140A);
  static const Color error = Color(0xFFF87171);
  static const Color onSurface = Color(0xFFEFF1E6);
  static const Color textSecondary = Color(0xFFB3B8A6);
  static const Color outline = Color(0xFF474D3E);
  static const Color outlineVariant = Color(0xFF30352A);

  /// The accent as a fill: pale lime into lime into a deeper lime. The
  /// primary action and the selected navigation item wear it; a flat
  /// [primary] is the fallback wherever a gradient cannot go.
  static const LinearGradient accentGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [tertiary, primary, secondary],
  );

  // Light theme: the lime darkened to an olive that reads on white, over warm
  // neutral paper.
  static const Color lightBackground = Color(0xFFF4F5F0);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceHighlight = Color(0xFFE6E8E0);
  static const Color lightTextPrimary = Color(0xFF121410);
  static const Color lightTextSecondary = Color(0xFF50534A);

  /// 4.6:1 on the scaffold, 5.0:1 on white.
  static const Color lightAccent = Color(0xFF4D7C0F);

  static SnackBarThemeData snackBarThemeFor(ColorScheme colorScheme) {
    final isDark = colorScheme.brightness == Brightness.dark;
    return SnackBarThemeData(
      backgroundColor: isDark ? surface : colorScheme.surfaceContainerHigh,
      contentTextStyle: TextStyle(
        color: isDark ? onSurface : colorScheme.onSurface,
      ),
      actionTextColor: colorScheme.primary,
    );
  }

  /// Every Material control's focus indicator, in one place.
  ///
  /// Before this existed, a [FilledButton] in this app had no focus state that
  /// could be seen at all: Material 3 answers focus with an overlay of about
  /// a tenth of the foreground colour, which on an accent-filled pill is
  /// invisible on a phone and simply not there from a sofa. On a television
  /// that is not a cosmetic problem - a fresh install sends the viewer to
  /// Extensions -> Repositories -> Add Repository, and with nothing on screen
  /// telling them which button the remote is pointing at, the app reads as
  /// locked. This is the fix for that, and because it is a theme every button,
  /// tab and list row in the app gets it without being touched.
  ///
  /// Material reports [WidgetState.focused] for any button that holds focus,
  /// and a button can hold it under a thumb - autofocused for a remote, or
  /// handed focus back as a dialog closes - so the ring also asks
  /// [FocusVisibility], the one rule every focus indicator in the app follows.
  /// See `shared/focus/app_focus.dart`.
  static FilledButtonThemeData _filledButtonTheme(ColorScheme cs) =>
      FilledButtonThemeData(style: ButtonStyle(side: AppFocus.buttonSide(cs)));

  static ElevatedButtonThemeData _elevatedButtonTheme(ColorScheme cs) =>
      ElevatedButtonThemeData(
        style: ButtonStyle(side: AppFocus.buttonSide(cs)),
      );

  static TextButtonThemeData _textButtonTheme(ColorScheme cs) =>
      TextButtonThemeData(style: ButtonStyle(side: AppFocus.buttonSide(cs)));

  /// An outlined button already wears a border, so its resolver has to hand
  /// back that border in every state but focused.
  static OutlinedButtonThemeData _outlinedButtonTheme(ColorScheme cs) =>
      OutlinedButtonThemeData(
        style: ButtonStyle(
          side: AppFocus.buttonSide(
            cs,
            unfocused: BorderSide(color: cs.outline),
          ),
        ),
      );

  static IconButtonThemeData _iconButtonTheme(ColorScheme cs) =>
      IconButtonThemeData(style: ButtonStyle(side: AppFocus.buttonSide(cs)));

  /// Tabs and segmented buttons are ink responses rather than shaped buttons,
  /// so they take the wash instead of the ring.
  ///
  /// The indicator is a short rounded bar under the label rather than a line
  /// across the whole tab, and the bar's full-width divider is the page's
  /// hairline.
  static TabBarThemeData _tabBarTheme(ColorScheme cs) => TabBarThemeData(
    overlayColor: AppFocus.overlay(cs),
    indicatorSize: TabBarIndicatorSize.label,
    indicator: UnderlineTabIndicator(
      borderSide: BorderSide(color: cs.primary, width: 3),
      borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
    ),
    dividerColor: cs.outlineVariant,
    labelColor: cs.primary,
    unselectedLabelColor: cs.onSurfaceVariant,
    labelStyle: const TextStyle(
      fontFamily: fontFamily,
      fontSize: 14,
      fontWeight: FontWeight.w700,
    ),
    unselectedLabelStyle: const TextStyle(
      fontFamily: fontFamily,
      fontSize: 14,
      fontWeight: FontWeight.w500,
    ),
  );

  /// Rows: rounded, so a row's hover and focus wash has the card's corners.
  static ListTileThemeData _listTileTheme(ColorScheme cs) => ListTileThemeData(
    iconColor: cs.onSurfaceVariant,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
  );

  /// The accent track with dark ink on the thumb when on; a plain raised
  /// track when off. Focus keeps its thumb glyph, set where the theme is
  /// built.
  static WidgetStateProperty<Color?> _switchTrack(ColorScheme cs) =>
      WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return cs.onSurface.withValues(alpha: 0.12);
        }
        return states.contains(WidgetState.selected)
            ? cs.primary
            : cs.surfaceContainerHighest;
      });

  static WidgetStateProperty<Color?> _switchThumb(ColorScheme cs) =>
      WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return cs.onSurface.withValues(alpha: 0.38);
        }
        return states.contains(WidgetState.selected)
            ? cs.onPrimary
            : cs.onSurfaceVariant;
      });

  /// The off track's edge, so an off switch on a card is still a shape.
  static WidgetStateProperty<Color?> _switchOutline(ColorScheme cs) =>
      WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? Colors.transparent
            : cs.outline,
      );

  /// A segmented control in the Library switch's terms: a tinted accent
  /// segment on a hairline track.
  static SegmentedButtonThemeData _segmentedTheme(ColorScheme cs) =>
      SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? cs.primary.withValues(alpha: 0.18)
                : Colors.transparent,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? cs.primary
                : cs.onSurfaceVariant,
          ),
          side: WidgetStatePropertyAll(BorderSide(color: cs.outlineVariant)),
          overlayColor: AppFocus.overlay(cs),
        ),
      );

  /// The dark scheme is spelled out rather than seeded. A seed hands back
  /// whatever tonal palette Material derives from it, and the brand is these
  /// exact colours. Android 12's wallpaper colours are not applied either: on
  /// such a phone they replaced the accent outright, so the app never looked
  /// like itself on the devices most of its viewers use.
  static const ColorScheme darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: primary,
    onPrimary: onAccent,
    primaryContainer: Color(0xFF34420F),
    onPrimaryContainer: Color(0xFFE4FF9E),
    secondary: secondary,
    onSecondary: onAccent,
    secondaryContainer: Color(0xFF283414),
    onSecondaryContainer: Color(0xFFD9F99D),
    tertiary: tertiary,
    onTertiary: onAccent,
    tertiaryContainer: Color(0xFF34401A),
    onTertiaryContainer: Color(0xFFF0FFC2),
    error: error,
    onError: Color(0xFF2A0505),
    errorContainer: Color(0xFF5B1414),
    onErrorContainer: Color(0xFFFECACA),
    surface: background,
    onSurface: onSurface,
    onSurfaceVariant: textSecondary,
    surfaceDim: background,
    surfaceBright: surfaceHighest,
    surfaceContainerLowest: Color(0xFF0A0C08),
    surfaceContainerLow: backgroundRaised,
    surfaceContainer: surface,
    surfaceContainerHigh: surfaceHigh,
    surfaceContainerHighest: surfaceHighest,
    outline: outline,
    outlineVariant: outlineVariant,
    shadow: Colors.black,
    scrim: Colors.black,
    inverseSurface: onSurface,
    onInverseSurface: surface,
    inversePrimary: lightAccent,
    // No tint over raised surfaces: elevation is the surface ramp above.
    surfaceTint: Colors.transparent,
  );

  static ThemeData createDarkTheme() {
    _registerFontLicence();
    const colorScheme = darkScheme;

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: background,
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        surfaceTintColor: Colors.transparent,
        titleTextStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: onSurface,
        ),
      ),

      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: surface,
        showDragHandle: false,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),

      // Panels: the first surface step, a hairline edge and the 18 px
      // corner every card in the app shares. No shadow: on a near-black page
      // the edge is what separates a card.
      cardTheme: const CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(18)),
          side: BorderSide(color: outlineVariant),
        ),
      ),

      // Material 3 Color Scheme
      colorScheme: colorScheme,

      // Typography
      textTheme: ThemeData.dark().textTheme
          .apply(fontFamily: fontFamily)
          .copyWith(
            displayLarge: const TextStyle(
              fontFamily: fontFamily,
              fontSize: 32,
              fontWeight: FontWeight.bold,
              color: onSurface,
            ),
            displayMedium: const TextStyle(
              fontFamily: fontFamily,
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: onSurface,
            ),
            displaySmall: const TextStyle(
              fontFamily: fontFamily,
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: onSurface,
            ),
            headlineMedium: const TextStyle(
              fontFamily: fontFamily,
              fontSize: 24,
              fontWeight: FontWeight.w600,
              color: onSurface,
            ),
            titleLarge: const TextStyle(
              fontFamily: fontFamily,
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: onSurface,
            ),
            titleMedium: const TextStyle(
              fontFamily: fontFamily,
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: onSurface,
            ),
            bodyLarge: const TextStyle(
              fontFamily: fontFamily,
              fontSize: 16,
              color: onSurface,
            ),
            bodyMedium: const TextStyle(
              fontFamily: fontFamily,
              fontSize: 14,
              color: textSecondary,
            ),
            // WCAG AA (4.5:1) for 12 sp body text, which is the settings
            // subtitle stating the current value of every setting: 6.7:1 on
            // the scaffold, 6.2:1 on a dialog or sheet, and still 4.9:1 on
            // the highest surface.
            bodySmall: const TextStyle(
              fontFamily: fontFamily,
              fontSize: 12,
              color: Color(0xFF879A92),
            ),
            labelLarge: const TextStyle(
              fontFamily: fontFamily,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.1,
              color: onSurface,
            ),
          ),

      // AppBar
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        elevation: 0,
        centerTitle: false,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
      ),

      // Bottom Navigation
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: background,
        selectedItemColor: colorScheme.primary,
        unselectedItemColor: colorScheme.onSurfaceVariant,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        showSelectedLabels: false,
        showUnselectedLabels: false,
        landscapeLayout: BottomNavigationBarLandscapeLayout.spread,
      ),

      // Keep SnackBars visually consistent with the dark application instead
      // of Material's default inverse (light) surface.
      snackBarTheme: snackBarThemeFor(colorScheme),

      // Input Decoration
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceHigh,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colorScheme.primary, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 16,
        ),
      ),

      dividerColor: outlineVariant,
      dividerTheme: const DividerThemeData(
        thickness: 1,
        space: 1,
        color: outlineVariant,
      ),

      chipTheme: ChipThemeData(
        backgroundColor: surfaceHigh,
        selectedColor: primary.withValues(alpha: 0.2),
        secondarySelectedColor: primary.withValues(alpha: 0.2),
        disabledColor: onSurface.withValues(alpha: 0.12),
        labelStyle: const TextStyle(
          fontFamily: fontFamily,
          fontWeight: FontWeight.w500,
          color: onSurface,
        ),
        secondaryLabelStyle: const TextStyle(
          fontFamily: fontFamily,
          fontWeight: FontWeight.w600,
          color: tertiary,
        ),
        checkmarkColor: tertiary,
        side: const BorderSide(color: outlineVariant),
        shape: const StadiumBorder(),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: primary,
        inactiveTrackColor: primary.withValues(alpha: 0.24),
        thumbColor: tertiary,
        overlayColor: primary.withValues(alpha: 0.12),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: primary,
        linearTrackColor: surfaceHighest,
        circularTrackColor: Colors.transparent,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: onAccent,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surfaceHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: primary,
        selectionColor: primary.withValues(alpha: 0.3),
        selectionHandleColor: primary,
      ),

      // One focus indicator for every Material control. See
      // [_filledButtonTheme] for why this is a theme and not a widget.
      filledButtonTheme: _filledButtonTheme(colorScheme),
      elevatedButtonTheme: _elevatedButtonTheme(colorScheme),
      textButtonTheme: _textButtonTheme(colorScheme),
      outlinedButtonTheme: _outlinedButtonTheme(colorScheme),
      iconButtonTheme: _iconButtonTheme(colorScheme),
      tabBarTheme: _tabBarTheme(colorScheme),
      listTileTheme: _listTileTheme(colorScheme),
      segmentedButtonTheme: _segmentedTheme(colorScheme),
      // Every bare [InkWell] and [ListTile] in the app reads this one, so a
      // row that is not a button still shows where the remote is.
      focusColor: colorScheme.onSurface.withValues(alpha: 0.16),

      // Switch Theme
      switchTheme: SwitchThemeData(
        trackColor: _switchTrack(colorScheme),
        thumbColor: _switchThumb(colorScheme),
        trackOutlineColor: _switchOutline(colorScheme),
        thumbIcon: WidgetStateProperty.resolveWith<Icon?>((states) {
          if ((states.contains(WidgetState.focused) &&
                  FocusVisibility.visible) ||
              states.contains(WidgetState.hovered)) {
            if (states.contains(WidgetState.selected)) {
              return const Icon(Icons.check_rounded, size: 14);
            } else {
              return const Icon(Icons.close_rounded, size: 14);
            }
          }
          return null;
        }),
      ),
    );
  }

  static ThemeData createLightTheme() {
    _registerFontLicence();
    const colorScheme = ColorScheme.light(
      primary: lightAccent,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFE7F7C0),
      onPrimaryContainer: Color(0xFF1A2E05),
      secondary: Color(0xFF3F6212),
      onSecondary: Colors.white,
      secondaryContainer: lightSurfaceHighlight,
      onSecondaryContainer: lightTextPrimary,
      tertiary: lightAccent,
      onTertiary: Colors.white,
      tertiaryContainer: Color(0xFFE7F7C0),
      onTertiaryContainer: Color(0xFF1A2E05),
      surface: lightBackground,
      onSurface: lightTextPrimary,
      onSurfaceVariant: lightTextSecondary,
      outline: Color(0xFFBFC2B6),
      outlineVariant: Color(0xFFDADCD2),
      error: Color(0xFFBA1A1A),
      onError: Colors.white,
      surfaceContainerLowest: lightSurface,
      surfaceContainerLow: Color(0xFFF8F9F5),
      surfaceContainer: Color(0xFFEEF0E9),
      surfaceContainerHigh: lightSurfaceHighlight,
      surfaceContainerHighest: Color(0xFFDCDFD4),
      surfaceTint: Colors.transparent,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: colorScheme.surface,

      // Dialog Theme
      dialogTheme: DialogThemeData(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: colorScheme.onSurface,
        ),
      ),

      // Bottom Sheet Theme
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: colorScheme.surface,
      ),

      // Card Theme
      cardTheme: CardThemeData(
        color: colorScheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        elevation: 1,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      ),

      // Material 3 Color Scheme
      colorScheme: colorScheme,

      // Typography
      textTheme: ThemeData.light().textTheme
          .apply(fontFamily: fontFamily)
          .copyWith(
            displayLarge: TextStyle(
              fontFamily: fontFamily,
              fontSize: 32,
              fontWeight: FontWeight.bold,
              color: colorScheme.onSurface,
            ),
            headlineMedium: TextStyle(
              fontFamily: fontFamily,
              fontSize: 24,
              fontWeight: FontWeight.w600,
              color: colorScheme.onSurface,
            ),
            titleLarge: TextStyle(
              fontFamily: fontFamily,
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: colorScheme.onSurface,
            ),
            bodyLarge: TextStyle(
              fontFamily: fontFamily,
              fontSize: 16,
              color: colorScheme.onSurface,
            ),
            bodyMedium: TextStyle(
              fontFamily: fontFamily,
              fontSize: 14,
              color: colorScheme.onSurfaceVariant,
            ),
            // Full-strength onSurfaceVariant, not 80% of it: the alpha
            // blended 0xFF5C5C5C down to 0xFF7B7A79 on the 0xFFF5F1EC
            // scaffold, which is 3.81:1 and fails WCAG AA. Undimmed it is
            // 5.95:1 on the scaffold and 4.80:1 on the darkest container.
            bodySmall: TextStyle(
              fontFamily: fontFamily,
              fontSize: 12,
              color: colorScheme.onSurfaceVariant,
            ),
          ),

      // AppBar
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surface,
        elevation: 0,
        centerTitle: false,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: colorScheme.onSurface),
        titleTextStyle: TextStyle(
          color: colorScheme.onSurface,
          fontSize: 20,
          fontWeight: FontWeight.w600,
          fontFamily: fontFamily,
        ),
      ),

      // Bottom Navigation
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: colorScheme.surface,
        selectedItemColor: colorScheme.primary,
        unselectedItemColor: colorScheme.onSurfaceVariant,
        type: BottomNavigationBarType.fixed,
        elevation: 8,
        showSelectedLabels: false,
        showUnselectedLabels: false,
      ),

      // Input Decoration
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surfaceContainerHigh,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),

      // Chip Theme
      chipTheme: ChipThemeData(
        backgroundColor: colorScheme.surfaceContainerHigh,
        disabledColor: colorScheme.onSurface.withValues(alpha: 0.12),
        selectedColor: colorScheme.primary.withValues(alpha: 0.15),
        secondarySelectedColor: colorScheme.primary.withValues(alpha: 0.15),
        // The family by name: a chip's label style does not inherit it from
        // the text theme, so without it light chips drew in the platform face.
        labelStyle: TextStyle(
          fontFamily: fontFamily,
          color: colorScheme.onSurface,
        ),
        secondaryLabelStyle: TextStyle(
          fontFamily: fontFamily,
          color: colorScheme.primary,
        ),
        checkmarkColor: colorScheme.primary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
          side: BorderSide.none,
        ),
      ),

      // Switch Theme
      switchTheme: SwitchThemeData(
        trackColor: _switchTrack(colorScheme),
        thumbColor: _switchThumb(colorScheme),
        trackOutlineColor: _switchOutline(colorScheme),
        thumbIcon: WidgetStateProperty.resolveWith<Icon?>((states) {
          if ((states.contains(WidgetState.focused) &&
                  FocusVisibility.visible) ||
              states.contains(WidgetState.hovered)) {
            if (states.contains(WidgetState.selected)) {
              return const Icon(Icons.check_rounded, size: 14);
            } else {
              return const Icon(Icons.close_rounded, size: 14);
            }
          }
          return null;
        }),
      ),

      // Slider Theme
      sliderTheme: SliderThemeData(
        activeTrackColor: colorScheme.primary,
        inactiveTrackColor: colorScheme.primary.withValues(alpha: 0.24),
        thumbColor: colorScheme.primary,
        overlayColor: colorScheme.primary.withValues(alpha: 0.12),
      ),

      // Floating Action Button Theme
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
      ),

      // SnackBar Theme
      snackBarTheme: snackBarThemeFor(colorScheme),

      // Ripple / Splash / Highlights
      splashColor: colorScheme.primary.withValues(alpha: 0.1),
      hoverColor: colorScheme.primary.withValues(alpha: 0.04),
      highlightColor: colorScheme.primary.withValues(alpha: 0.05),

      // Selection Text Theme
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: colorScheme.primary,
        selectionColor: colorScheme.primary.withValues(alpha: 0.3),
        selectionHandleColor: colorScheme.primary,
      ),

      dividerColor: colorScheme.outlineVariant,
      dividerTheme: DividerThemeData(
        thickness: 1,
        space: 1,
        color: colorScheme.outlineVariant,
      ),

      // The same focus indicator as the dark theme; the ring colour comes
      // from the scheme, so it is near-black here and near-white there.
      filledButtonTheme: _filledButtonTheme(colorScheme),
      elevatedButtonTheme: _elevatedButtonTheme(colorScheme),
      textButtonTheme: _textButtonTheme(colorScheme),
      outlinedButtonTheme: _outlinedButtonTheme(colorScheme),
      iconButtonTheme: _iconButtonTheme(colorScheme),
      tabBarTheme: _tabBarTheme(colorScheme),
      listTileTheme: _listTileTheme(colorScheme),
      segmentedButtonTheme: _segmentedTheme(colorScheme),
      // Every bare [InkWell] and [ListTile] in the app reads this one, so a
      // row that is not a button still shows where the remote is.
      focusColor: colorScheme.onSurface.withValues(alpha: 0.16),
    );
  }
}
