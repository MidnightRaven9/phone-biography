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

  static const SystemUiOverlayStyle systemUiOverlayStyle = SystemUiOverlayStyle(
    statusBarColor: page,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarColor: page,
    systemNavigationBarIconBrightness: Brightness.light,
  );

  static final ThemeData dark = _buildDark();

  static ThemeData _buildDark() {
    final base = ThemeData.dark();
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
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: outline),
    );
    final focusedBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: accent, width: 2),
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
        prefixIconColor: muted,
        suffixIconColor: muted,
        enabledBorder: border,
        focusedBorder: focusedBorder,
        border: border,
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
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
      textTheme: base.textTheme.apply(bodyColor: ink, displayColor: ink),
    );
  }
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
