import 'package:material_ui/material_ui.dart';
import 'package:tvc_core/tvc_core.dart';

/// Settle Up palette (TVC-78): cobalt accent, dark is the default theme.
const settleUpLight = TvcPalette(
  brightness: Brightness.light,
  primary: Color(0xFF2F5BD8), onPrimary: Color(0xFFFFFFFF),
  primaryContainer: Color(0xFFDDE5FF), onPrimaryContainer: Color(0xFF0B1F5C),
  secondary: Color(0xFFB3501B), onSecondary: Color(0xFFFFFFFF),
  secondaryContainer: Color(0xFFFFE3D2), onSecondaryContainer: Color(0xFF4A1C04),
  surface: Color(0xFFF3F5FA), surfaceContainerLow: Color(0xFFF3F5FA), surfaceContainerHigh: Color(0xFFE6EAF3),
  onSurface: Color(0xFF111622), onSurfaceVariant: Color(0xFF4C5566),
  outline: Color(0xFFC3C9D6), outlineVariant: Color(0xFFDCE1EB),
  error: Color(0xFFA12F4B), onError: Color(0xFFFFFFFF),
  positive: Color(0xFF17663F), info: Color(0xFF2F5BD8),
);

const settleUpDark = TvcPalette(
  brightness: Brightness.dark,
  primary: Color(0xFF9DB4FF), onPrimary: Color(0xFF0B1F5C),
  primaryContainer: Color(0xFF243A86), onPrimaryContainer: Color(0xFFDDE5FF),
  secondary: Color(0xFFFFB38A), onSecondary: Color(0xFF4A1C04),
  secondaryContainer: Color(0xFF6B300E), onSecondaryContainer: Color(0xFFFFE3D2),
  surface: Color(0xFF0B0E15), surfaceContainerLow: Color(0xFF0B0E15), surfaceContainerHigh: Color(0xFF1A202C),
  onSurface: Color(0xFFF3F5FA), onSurfaceVariant: Color(0xFFA9B1C0),
  outline: Color(0xFF3A4150), outlineVariant: Color(0xFF232A38),
  error: Color(0xFFFF9EB3), onError: Color(0xFF690005),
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

/// Stage, money pair and chips (TVC-210 spec section 4).
extension SuSpec on BuildContext {
  bool get _dark => Theme.of(this).brightness == Brightness.dark;
  List<Color> get suStage => _dark
      ? const [Color(0xFF1D3897), Color(0xFF14286E)]
      : const [Color(0xFF2A4CC0), Color(0xFF1C3A9E)];
  Color get suOwed => _dark ? const Color(0xFF7EE2A8) : const Color(0xFF17663F);
  Color get suOwe => _dark ? const Color(0xFFFF9EB3) : const Color(0xFFA12F4B);
  Color get suChip => _dark ? const Color(0xFF1A202C) : const Color(0xFFE6EAF3);
}
