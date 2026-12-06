import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'm3_motion_curves.dart';

const ink = Color(0xff121212),
    panel = Color(0xff1d1d1d),
    mint = Color(0xffb29eff),
    vividMint = Color(0xff00e5a3),
    vividRose = Color(0xffff6584);

enum AppThemePreset {
  electricMint(
    id: 'electricMint',
    label: 'Electric Mint',
    subtitle: 'Mint · Lavender · Coral',
    primary: Color(0xff00e5a3),
    secondary: Color(0xffb29eff),
    tertiary: Color(0xffff6584),
  ),
  sunsetEmber(
    id: 'sunsetEmber',
    label: 'Sunset Ember',
    subtitle: 'Coral · Amber · Azure',
    primary: Color(0xffff6e40),
    secondary: Color(0xffffd166),
    tertiary: Color(0xff00d2ff),
  ),
  oceanBreeze(
    id: 'oceanBreeze',
    label: 'Ocean Breeze',
    subtitle: 'Cyan · Lime · Magenta',
    primary: Color(0xff00d2ff),
    secondary: Color(0xff70e000),
    tertiary: Color(0xffff007f),
  ),
  cyberpunk(
    id: 'cyberpunk',
    label: 'Cyber Violet',
    subtitle: 'Lavender · Turquoise · Rose',
    primary: Color(0xffb29eff),
    secondary: Color(0xff00e5a3),
    tertiary: Color(0xffff6584),
  ),
  solarFlare(
    id: 'solarFlare',
    label: 'Solar Flare',
    subtitle: 'Sunlight · Indigo · Crimson',
    primary: Color(0xffffc837),
    secondary: Color(0xff818cf8),
    tertiary: Color(0xfff43f5e),
  );

  final String id;
  final String label;
  final String subtitle;
  final Color primary;
  final Color secondary;
  final Color tertiary;
  const AppThemePreset({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.primary,
    required this.secondary,
    required this.tertiary,
  });
}

class AppThemeController extends ValueNotifier<AppThemePreset> {
  static final instance = AppThemeController._();
  AppThemeController._() : super(AppThemePreset.electricMint);

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final id =
        prefs.getString('app_theme_preset') ?? AppThemePreset.electricMint.id;
    value = AppThemePreset.values.firstWhere(
      (p) => p.id == id,
      orElse: () => AppThemePreset.electricMint,
    );
  }

  Future<void> setPreset(AppThemePreset preset) async {
    value = preset;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('app_theme_preset', preset.id);
  }
}

ThemeData buildAppTheme([AppThemePreset? preset]) {
  final current = preset ?? AppThemeController.instance.value;
  final baseScheme = ColorScheme.fromSeed(
    seedColor: current.primary,
    brightness: Brightness.dark,
  );
  final colorScheme = baseScheme.copyWith(
    primary: current.primary,
    secondary: current.secondary,
    tertiary: current.tertiary,
    surface: ink,
    surfaceDim: const Color(0xff0d0d0d),
    surfaceBright: const Color(0xff3a3a3a),
    surfaceContainerLowest: const Color(0xff090909),
    surfaceContainerLow: const Color(0xff181818),
    surfaceContainer: panel,
    surfaceContainerHigh: const Color(0xff252525),
    surfaceContainerHighest: const Color(0xff2e2e2e),
    outlineVariant: const Color(0xff2b2b2b),
    outline: const Color(0xff424242),
    onSurface: const Color(0xffe6e6e6),
    onSurfaceVariant: const Color(0xff969696),
  );
  const sharpBorder = RoundedRectangleBorder(borderRadius: BorderRadius.zero);
  OutlineInputBorder inputBorder(Color color, {double width = 1}) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(color: color, width: width),
      );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    splashFactory: InkSparkle.splashFactory,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: M3ExpressivePageTransitionsBuilder(),
        TargetPlatform.iOS: M3ExpressivePageTransitionsBuilder(),
        TargetPlatform.linux: M3ExpressivePageTransitionsBuilder(),
        TargetPlatform.macOS: M3ExpressivePageTransitionsBuilder(),
        TargetPlatform.windows: M3ExpressivePageTransitionsBuilder(),
      },
    ),
    colorScheme: colorScheme,
    scaffoldBackgroundColor: colorScheme.surface,
    appBarTheme: AppBarTheme(
      toolbarHeight: kMinInteractiveDimension,
      backgroundColor: colorScheme.surfaceContainerLow,
      foregroundColor: colorScheme.onSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      shape: Border(bottom: BorderSide(color: colorScheme.outlineVariant)),
      titleTextStyle: TextStyle(
        color: colorScheme.onSurface,
        fontSize: 15,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: colorScheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.zero,
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: colorScheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      indicatorColor: colorScheme.secondaryContainer,
      height: 68,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
    ),
    dividerTheme: DividerThemeData(
      color: colorScheme.outlineVariant,
      thickness: 1,
      space: 1,
    ),
    sliderTheme: SliderThemeData(
      trackHeight: 4,
      activeTrackColor: colorScheme.primary,
      inactiveTrackColor: colorScheme.surfaceContainerHighest,
      thumbColor: colorScheme.primary,
      overlayColor: colorScheme.primary.withValues(alpha: 0.12),
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colorScheme.surfaceContainerLow,
      isDense: true,
      constraints: const BoxConstraints(minHeight: 40),
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      labelStyle: TextStyle(color: colorScheme.onSurfaceVariant),
      hintStyle: TextStyle(
        color: colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
      ),
      helperStyle: TextStyle(color: colorScheme.onSurfaceVariant, fontSize: 12),
      border: inputBorder(colorScheme.outline),
      enabledBorder: inputBorder(colorScheme.outline),
      focusedBorder: inputBorder(colorScheme.primary, width: 1.5),
      disabledBorder: inputBorder(colorScheme.outlineVariant),
      errorBorder: inputBorder(colorScheme.error),
      focusedErrorBorder: inputBorder(colorScheme.error, width: 1.5),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: sharpBorder,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        textStyle: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.1,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: sharpBorder,
        side: BorderSide(color: colorScheme.outline),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        textStyle: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.1,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: sharpBorder,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        textStyle: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.1,
        ),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: colorScheme.primaryContainer,
      foregroundColor: colorScheme.onPrimaryContainer,
      elevation: 3,
      shape: sharpBorder,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: colorScheme.surfaceContainerLow,
      selectedColor: colorScheme.secondaryContainer,
      disabledColor: colorScheme.surfaceContainerLowest,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: colorScheme.onSurfaceVariant,
      ),
      secondaryLabelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: colorScheme.onSecondaryContainer,
      ),
      side: BorderSide(color: colorScheme.outlineVariant),
      shape: sharpBorder,
      showCheckmark: false,
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        visualDensity: VisualDensity.compact,
        shape: const WidgetStatePropertyAll(sharpBorder),
        side: WidgetStatePropertyAll(
          BorderSide(color: colorScheme.outlineVariant),
        ),
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.secondaryContainer;
          }
          return colorScheme.surfaceContainerLow;
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.onSecondaryContainer;
          }
          return colorScheme.onSurfaceVariant;
        }),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbIcon: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const Icon(Icons.check, size: 14);
        }
        return null;
      }),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: colorScheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.zero,
        side: BorderSide(color: colorScheme.outline),
      ),
      titleTextStyle: TextStyle(
        color: colorScheme.onSurface,
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colorScheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.zero,
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: colorScheme.surfaceContainerHigh,
      contentTextStyle: TextStyle(color: colorScheme.onSurface),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.zero,
        side: BorderSide(color: colorScheme.outline),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: colorScheme.surfaceContainer,
      surfaceTintColor: Colors.transparent,
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.zero,
        side: BorderSide(color: colorScheme.outline),
      ),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: colorScheme.onSurfaceVariant,
      shape: sharpBorder,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: colorScheme.primary,
      linearTrackColor: colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.zero,
    ),
  );
}
