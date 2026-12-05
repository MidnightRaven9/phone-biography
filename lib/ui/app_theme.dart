import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// App-wide "Midnight Violet" theme and its semantic color tokens.
///
/// Near-black surfaces dominate. Violet is reserved for hierarchy, selection
/// and the one primary action on a screen; it is never used as a decorative
/// wash across ordinary chrome.
///
/// The exported story card keeps its own navy palette in the share renderer;
/// this theme only controls the app around it.
class AppTheme {
  const AppTheme._();

  // Surfaces -----------------------------------------------------------------
  /// Scaffold background on every screen.
  static const Color page = Color(0xFF0B0A0F);

  /// Subtle violet lift used behind a page masthead.
  static const Color glow = Color(0xFF151021);

  /// Panel and bottom-bar surface.
  static const Color surface = Color(0xFF14121B);

  /// Inputs, recessed tracks and raised controls.
  static const Color elevated = Color(0xFF1C1826);

  /// Hairlines and quiet separators.
  static const Color divider = Color(0xFF2A2536);

  /// Text and icon on the deepest surfaces.
  static const Color ink = Color(0xFFF2EFF7);

  /// Secondary text and metadata.
  static const Color muted = Color(0xFFACA5BD);

  // Accent -------------------------------------------------------------------
  /// Primary violet. 7.25:1 on [page]; [page] text on it also passes AA.
  static const Color accent = Color(0xFFA78BFA);

  /// Deep violet for pressed decoration and gradient ends. Never place body
  /// text directly on it: it misses 4.5:1 against [page] and [ink].
  static const Color accentDeep = Color(0xFF7C5CE6);

  /// 12% violet wash for badges and selected tracks.
  static const Color accentWash = Color(0x1FA78BFA);

  /// Interactive boundaries. 3.65:1 on [page] and 3.22:1 on [elevated].
  static const Color outline = Color(0xFF6E6682);

  /// Destructive action text. 10.03:1 on [page].
  static const Color danger = Color(0xFFF0A6A1);

  static const Color shadow = Color(0x66000000);

  // Type ---------------------------------------------------------------------
  static const String displayFont = 'Newsreader';
  static const String uiFont = 'Inter';

  // Spacing ------------------------------------------------------------------
  static const double space1 = 4;
  static const double space2 = 8;
  static const double space3 = 12;
  static const double space4 = 16;
  static const double space5 = 20;
  static const double space6 = 24;
  static const double space8 = 32;
  static const double space10 = 40;

  /// Horizontal gutter used by every page.
  static const double gutter = 24;

  static const SystemUiOverlayStyle systemUiOverlayStyle = SystemUiOverlayStyle(
    statusBarColor: page,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarColor: page,
    systemNavigationBarIconBrightness: Brightness.light,
  );

  static final ThemeData dark = _buildDark();

  /// Material roles carry the editorial scale; [AppType] holds the extra roles.
  static TextTheme _buildTextTheme(TextTheme base) {
    return base
        .apply(fontFamily: uiFont, bodyColor: ink, displayColor: ink)
        .copyWith(
          displaySmall: const TextStyle(
            fontFamily: displayFont,
            fontWeight: FontWeight.w500,
            fontSize: 34,
            height: 1.176,
            letterSpacing: -0.4,
            color: ink,
          ),
          headlineSmall: const TextStyle(
            fontFamily: displayFont,
            fontWeight: FontWeight.w500,
            fontSize: 28,
            height: 1.214,
            letterSpacing: -0.2,
            color: ink,
          ),
          titleLarge: const TextStyle(
            fontFamily: displayFont,
            fontWeight: FontWeight.w500,
            fontSize: 22,
            height: 1.273,
            letterSpacing: -0.1,
            color: ink,
          ),
          titleMedium: const TextStyle(
            fontFamily: uiFont,
            fontWeight: FontWeight.w600,
            fontSize: 16,
            height: 1.4,
            letterSpacing: 0,
            color: ink,
          ),
          bodyLarge: const TextStyle(
            fontFamily: uiFont,
            fontWeight: FontWeight.w400,
            fontSize: 16,
            height: 1.5,
            letterSpacing: 0,
            color: ink,
          ),
          bodyMedium: const TextStyle(
            fontFamily: uiFont,
            fontWeight: FontWeight.w400,
            fontSize: 15,
            height: 1.533,
            letterSpacing: 0,
            color: ink,
          ),
          bodySmall: const TextStyle(
            fontFamily: uiFont,
            fontWeight: FontWeight.w400,
            fontSize: 13,
            height: 1.538,
            letterSpacing: 0,
            color: muted,
          ),
          labelLarge: const TextStyle(
            fontFamily: uiFont,
            fontWeight: FontWeight.w600,
            fontSize: 14,
            height: 1.429,
            letterSpacing: 0.1,
            color: ink,
          ),
          labelMedium: const TextStyle(
            fontFamily: uiFont,
            fontWeight: FontWeight.w600,
            fontSize: 12,
            height: 1.333,
            letterSpacing: 1.0,
            color: ink,
          ),
          labelSmall: const TextStyle(
            fontFamily: uiFont,
            fontWeight: FontWeight.w600,
            fontSize: 11,
            height: 1.273,
            letterSpacing: 2.0,
            color: muted,
          ),
        );
  }

  static ThemeData _buildDark() {
    final base = ThemeData.dark();
    final textTheme = _buildTextTheme(base.textTheme);
    final scheme = ColorScheme.dark(
      primary: accent,
      onPrimary: page,
      secondary: accent,
      onSecondary: page,
      surface: surface,
      onSurface: ink,
      error: danger,
      onError: page,
    ).copyWith(
      onSurfaceVariant: muted,
      outline: outline,
      outlineVariant: divider,
      surfaceContainerHighest: elevated,
      surfaceContainerLow: surface,
      surfaceDim: page,
      inversePrimary: accentDeep,
    );
    final border = OutlineInputBorder(
      borderRadius: AppRadius.controlAll,
      borderSide: const BorderSide(color: outline),
    );
    final focusedBorder = OutlineInputBorder(
      borderRadius: AppRadius.controlAll,
      borderSide: const BorderSide(color: accent, width: 2),
    );

    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: page,
      canvasColor: page,
      cardColor: surface,
      dividerColor: divider,
      appBarTheme: const AppBarTheme(
        backgroundColor: page,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        iconTheme: IconThemeData(color: ink),
        systemOverlayStyle: systemUiOverlayStyle,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll<Size>(Size(0, 48)),
          shape: const WidgetStatePropertyAll<OutlinedBorder>(
            RoundedRectangleBorder(borderRadius: AppRadius.controlAll),
          ),
          elevation: const WidgetStatePropertyAll<double>(0),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.disabled) ? elevated : accent;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.disabled) ? muted : page;
          }),
          overlayColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.pressed)) {
              return page.withValues(alpha: 0.12);
            }
            if (states.contains(WidgetState.hovered)) {
              return page.withValues(alpha: 0.08);
            }
            return null;
          }),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll<Size>(Size(0, 48)),
          shape: const WidgetStatePropertyAll<OutlinedBorder>(
            RoundedRectangleBorder(borderRadius: AppRadius.controlAll),
          ),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.disabled) ? muted : ink;
          }),
          side: WidgetStateProperty.resolveWith((states) {
            return BorderSide(
              color: states.contains(WidgetState.disabled) ? divider : outline,
            );
          }),
          overlayColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.pressed) ||
                states.contains(WidgetState.hovered)) {
              return accent.withValues(alpha: 0.10);
            }
            return null;
          }),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll<Size>(Size(0, 48)),
          shape: const WidgetStatePropertyAll<OutlinedBorder>(
            RoundedRectangleBorder(borderRadius: AppRadius.controlAll),
          ),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.disabled) ? muted : accent;
          }),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll<Size>(Size(48, 48)),
          foregroundColor: const WidgetStatePropertyAll<Color>(ink),
          iconSize: const WidgetStatePropertyAll<double>(22),
        ),
      ),
      chipTheme: const ChipThemeData(
        backgroundColor: elevated,
        selectedColor: accent,
        secondarySelectedColor: accent,
        disabledColor: surface,
        showCheckmark: false,
        checkmarkColor: page,
        side: BorderSide(color: outline),
        shape: StadiumBorder(),
        labelStyle: TextStyle(color: ink),
        secondaryLabelStyle: TextStyle(color: page),
        brightness: Brightness.dark,
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: elevated,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        labelStyle: const TextStyle(color: muted),
        hintStyle: const TextStyle(color: muted),
        prefixIconColor: accent,
        suffixIconColor: muted,
        enabledBorder: border,
        focusedBorder: focusedBorder,
        border: border,
        disabledBorder: OutlineInputBorder(
          borderRadius: AppRadius.controlAll,
          borderSide: const BorderSide(color: divider),
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: accent,
        selectionColor: accent.withValues(alpha: 0.35),
        selectionHandleColor: accent,
      ),
      dividerTheme: const DividerThemeData(
        color: divider,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: elevated,
        contentTextStyle: TextStyle(color: ink),
        actionTextColor: accent,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.controlAll),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: elevated,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.panelAll),
        titleTextStyle: TextStyle(
          fontFamily: displayFont,
          fontWeight: FontWeight.w500,
          fontSize: 22,
          color: ink,
        ),
        contentTextStyle: TextStyle(
          fontFamily: uiFont,
          fontSize: 15,
          height: 1.533,
          color: ink,
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: accent),
      iconTheme: const IconThemeData(color: ink, size: 22),
      listTileTheme: const ListTileThemeData(
        iconColor: muted,
        textColor: ink,
        titleTextStyle: TextStyle(color: ink),
        subtitleTextStyle: TextStyle(color: muted),
      ),
      textTheme: textTheme,
      primaryTextTheme: textTheme,
    );
  }
}

/// Corner radii shared by controls, panels and the story hero.
class AppRadius {
  const AppRadius._();

  /// Buttons, inputs, tone pills, archive rows.
  static const double control = 12;

  /// Settings/voice panels.
  static const double panel = 18;

  /// Large editorial surfaces.
  static const double hero = 24;

  static const BorderRadius controlAll = BorderRadius.all(
    Radius.circular(control),
  );
  static const BorderRadius panelAll = BorderRadius.all(
    Radius.circular(panel),
  );
  static const BorderRadius heroAll = BorderRadius.all(Radius.circular(hero));
}

/// Editorial roles with no direct Material [TextTheme] counterpart.
class AppType {
  const AppType._();

  /// Tracked, muted overline above a page title.
  static const TextStyle eyebrow = TextStyle(
    fontFamily: AppTheme.uiFont,
    fontWeight: FontWeight.w600,
    fontSize: 11,
    height: 1.273,
    letterSpacing: 2.0,
    color: AppTheme.muted,
  );

  /// Story title on the reading surface: editorial serif, 26–30sp.
  static const TextStyle storyTitle = TextStyle(
    fontFamily: AppTheme.displayFont,
    fontWeight: FontWeight.w500,
    fontSize: 28,
    height: 1.214,
    letterSpacing: -0.2,
    color: AppTheme.ink,
  );

  /// Small section heading beside a violet marker.
  static const TextStyle section = TextStyle(
    fontFamily: AppTheme.uiFont,
    fontWeight: FontWeight.w600,
    fontSize: 12,
    height: 1.333,
    letterSpacing: 1.0,
    color: AppTheme.ink,
  );
  /// Caption and metadata text.
  static const TextStyle micro = TextStyle(
    fontFamily: AppTheme.uiFont,
    fontWeight: FontWeight.w500,
    fontSize: 11,
    height: 1.455,
    letterSpacing: 0.4,
    color: AppTheme.muted,
  );

  /// Metadata with fixed-width digits, so counts never shift the row.
  static const TextStyle metadata = TextStyle(
    fontFamily: AppTheme.uiFont,
    fontWeight: FontWeight.w500,
    fontSize: 12,
    height: 1.333,
    letterSpacing: 0.2,
    color: AppTheme.muted,
    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
  );
}

/// A quiet violet wash behind a page masthead.
class AppBackdrop extends StatelessWidget {
  const AppBackdrop({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment(0, 0.55),
        colors: <Color>[AppTheme.glow, AppTheme.page],
      ),
    ),
    child: child,
  );
}

/// Applies [AppTheme.systemUiOverlayStyle] to a route without an AppBar.
///
/// The loading scaffold has no AppBar to supply the system-bar style, so it
/// uses this wrapper directly.
class AppSystemBars extends StatelessWidget {
  const AppSystemBars({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: AppTheme.systemUiOverlayStyle,
    child: child,
  );
}
