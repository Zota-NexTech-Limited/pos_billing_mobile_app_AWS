import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';

class AppSearchField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  final VoidCallback? onClear;
  final List<TextInputFormatter>? inputFormatters;
  final bool autofocus;
  final TextCapitalization textCapitalization;

  const AppSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
    this.hint = 'Search',
    this.onClear,
    this.inputFormatters,
    this.autofocus = false,
    this.textCapitalization = TextCapitalization.none,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AppSpacing.fieldHeight,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        inputFormatters: inputFormatters,
        autofocus: autofocus,
        textCapitalization: textCapitalization,
        cursorColor: COLORS.inputCursor,
        textAlignVertical: TextAlignVertical.center,
        style: const TextStyle(fontSize: 14, color: COLORS.inputText),
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          isDense: true,
          hintText: hint,
          hintStyle: const TextStyle(color: COLORS.inputHint, fontSize: 14),
          prefixIcon: const Icon(Icons.search_rounded, color: COLORS.inputPrefixIcon, size: 20),
          suffixIcon: ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (_, value, _) => value.text.isEmpty
                ? const SizedBox.shrink()
                : IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18, color: COLORS.inputSuffixIcon),
                    onPressed: onClear,
                  ),
          ),
          filled: true,
          fillColor: COLORS.inputFillFocused,
          contentPadding: EdgeInsets.zero,
          border: _border(COLORS.inputBorder),
          enabledBorder: _border(COLORS.inputBorder),
          focusedBorder: _border(COLORS.inputBorderFocused, 1.4),
        ),
      ),
    );
  }

  OutlineInputBorder _border(Color c, [double w = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        borderSide: BorderSide(color: c, width: w),
      );
}
