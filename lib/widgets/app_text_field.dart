import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../theme.dart';

class AppTextField extends StatelessWidget {
  final String hint;
  final String? label;
  final TextEditingController? controller;
  final TextInputType? keyboardType;
  final bool obscure;
  final Widget? prefix;
  final String? Function(String?)? validator;
  final String? errorText;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;
  final List<TextInputFormatter>? inputFormatters;

  const AppTextField({
    super.key,
    required this.hint,
    this.label,
    this.controller,
    this.keyboardType,
    this.obscure = false,
    this.prefix,
    this.validator,
    this.errorText,
    this.focusNode,
    this.onChanged,
    this.inputFormatters,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscure,
      style: AppTheme.bodyLarge,
      validator: validator,
      focusNode: focusNode,
      onChanged: onChanged,
      // Name the mistake when leaving the field, not only on Save.
      autovalidateMode: AutovalidateMode.onUnfocus,
      inputFormatters: inputFormatters,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        // Hint needs >=4.5:1 on the field fill (theme textMuted is ~3.5:1).
        hintStyle: AppTheme.bodyMedium.copyWith(color: const Color(0xFF9099A8)),
        prefixIcon: prefix,
        errorText: errorText,
      ),
    );
  }
}
