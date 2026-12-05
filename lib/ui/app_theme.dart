import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// App-wide dark grey theme and its semantic color tokens.
///
/// The exported story card has its own navy palette ([StoryCard]); this theme
/// only controls the app chrome around it.
class AppTheme {
  const AppTheme._();

  static const Color page = Color(0xFF1B1B1D);
  static const Color surface = Color(0xFF232326);
  static const Color elevated = Color(0xFF2C2C30);
  static const Color divider = Color(0xFF3A3A3F);
  static const Color outline = Color(0xFF7C7C84);
  static const Color cardEdge = Color(0xFF3A4058);
  static const Color ink = Color(0xFFF3F1EA);
  static const Color muted = Color(0xFFA9A9A2);
  static const Color accent = Color(0xFFE6B85C);
  static const Color danger = Color(0xFFE0A79C);
  static const Color shadow = Color(0x66000000);

  static const String displayFont = 'Newsreader';
  static const String uiFont = 'Inter';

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
      onSurfaceVariant: muted,
      outline: outline,
    );
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: outline),
    );
    final focusedBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: accent, width: 2),
    );
    const buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(10)),
    );

    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: page,
      canvasColor: page,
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
          shape: const WidgetStatePropertyAll<OutlinedBorder>(buttonShape),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.disabled) ? elevated : accent;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.disabled) ? muted : page;
          }),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll<Size>(Size(0, 48)),
          shape: const WidgetStatePropertyAll<OutlinedBorder>(buttonShape),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.disabled) ? muted : ink;
          }),
          side: WidgetStateProperty.resolveWith((states) {
            return BorderSide(
              color: states.contains(WidgetState.disabled) ? divider : outline,
            );
          }),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll<Size>(Size(0, 44)),
          shape: const WidgetStatePropertyAll<OutlinedBorder>(buttonShape),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.disabled) ? muted : accent;
          }),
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
        labelStyle: const TextStyle(color: muted),
        hintStyle: const TextStyle(color: muted),
        prefixIconColor: accent,
        suffixIconColor: muted,
        enabledBorder: border,
        focusedBorder: focusedBorder,
        border: border,
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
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
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: elevated,
        titleTextStyle: TextStyle(
          color: ink,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
        contentTextStyle: TextStyle(color: ink),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: accent),
      iconTheme: const IconThemeData(color: ink),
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

  /// Small section heading beside a brass marker.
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
    letterSpacing: 0.6,
    color: AppTheme.muted,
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
