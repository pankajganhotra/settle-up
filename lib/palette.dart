import 'package:material_ui/material_ui.dart';
import 'package:tvc_core/tvc_core.dart';

/// Settle Up palette (TVC-78): cobalt accent, dark is the default theme.
const settleUpLight = TvcPalette(
  brightness: Brightness.light,
  primary: Color(0xFF2F5BD8), onPrimary: Color(0xFFFFFFFF),
  primaryContainer: Color(0xFFDDE5FF), onPrimaryContainer: Color(0xFF0B1F5C),
  secondary: Color(0xFFB3501B), onSecondary: Color(0xFFFFFFFF),
  secondaryContainer: Color(0xFFFFE3D2), onSecondaryContainer: Color(0xFF4A1C04),
  surface: Color(0xFFF6F8FC), surfaceContainerLow: Color(0xFFFFFFFF), surfaceContainerHigh: Color(0xFFECEFF6),
  onSurface: Color(0xFF12151C), onSurfaceVariant: Color(0xFF545C6B),
  outline: Color(0xFFC3C9D6), outlineVariant: Color(0xFFE1E5EE),
  error: Color(0xFFB3261E), onError: Color(0xFFFFFFFF),
  positive: Color(0xFF1E6E45), info: Color(0xFF2F5BD8),
);

const settleUpDark = TvcPalette(
  brightness: Brightness.dark,
  primary: Color(0xFF9DB4FF), onPrimary: Color(0xFF0B1F5C),
  primaryContainer: Color(0xFF243A86), onPrimaryContainer: Color(0xFFDDE5FF),
  secondary: Color(0xFFFFB38A), onSecondary: Color(0xFF4A1C04),
  secondaryContainer: Color(0xFF6B300E), onSecondaryContainer: Color(0xFFFFE3D2),
  surface: Color(0xFF0F1115), surfaceContainerLow: Color(0xFF171A21), surfaceContainerHigh: Color(0xFF1E222B),
  onSurface: Color(0xFFF5F7FA), onSurfaceVariant: Color(0xFFB0B7C3),
  outline: Color(0xFF3A4150), outlineVariant: Color(0xFF2B313D),
  error: Color(0xFFFFB4AB), onError: Color(0xFF690005),
  positive: Color(0xFF7EE2A8), info: Color(0xFF9DB4FF),
);

/// Theme-aware neutrals, so screens follow light/dark instead of the dark-only AppTheme constants.
extension SuColors on BuildContext {
  ColorScheme get _cs => Theme.of(this).colorScheme;
  Color get suBg => _cs.surface;
  Color get suCard => _cs.surfaceContainerLow;
  Color get suBorder => _cs.outlineVariant;
  Color get suText => _cs.onSurface;
  Color get suMuted => _cs.onSurfaceVariant;
}
