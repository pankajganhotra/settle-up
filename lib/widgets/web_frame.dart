import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Centres the app in a phone-width column on wide web screens.
class WebFrame extends StatelessWidget {
  const WebFrame({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) return child;
    return ColoredBox(
      color: const Color(0xFF0A0C10),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: const BoxDecoration(
              border: Border.symmetric(
                vertical: BorderSide(color: Color(0xFF1E222B)),
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
