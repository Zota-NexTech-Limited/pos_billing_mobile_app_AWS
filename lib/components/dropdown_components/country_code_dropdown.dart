import 'package:flutter/material.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/models/common/country_code.dart';

/// Separate country-code selector shown next to the phone field (🇮🇳 +91 ▾).
/// Uses [CountryCode.all] – only India for now.
class CountryCodeDropdown extends StatelessWidget {
  final CountryCode value;
  final ValueChanged<CountryCode> onChanged;
  final double height;

  const CountryCodeDropdown({
    super.key,
    required this.value,
    required this.onChanged,
    this.height = 48,
  });

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<CountryCode>(
      tooltip: 'Country code',
      initialValue: value,
      onSelected: onChanged,
      offset: Offset(0, height + AppSpacing.xxs),
      color: AppColors.dropdownBackground,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      ),
      itemBuilder: (_) => CountryCode.all
          .map(
            (c) => PopupMenuItem<CountryCode>(
              value: c,
              child: Row(
                children: [
                  Text(c.flag, style: const TextStyle(fontSize: 18)),
                  AppSpacing.gapXs,
                  Expanded(
                    child: Text(
                      c.name,
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppColors.dropdownText,
                      ),
                    ),
                  ),
                  Text(
                    c.dialCode,
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppColors.iconDefault,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (c.isoCode == value.isoCode) ...[
                    AppSpacing.gapXs,
                    const Icon(
                      Icons.check_rounded,
                      size: 18,
                      color: AppColors.primary,
                    ),
                  ],
                ],
              ),
            ),
          )
          .toList(),
      child: Container(
        height: height,
        padding: const EdgeInsets.only(
          left: AppSpacing.sm,
          right: AppSpacing.xxs,
        ),
        decoration: BoxDecoration(
          color: AppColors.inputFillFocused,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: AppColors.inputBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(value.flag, style: const TextStyle(fontSize: 18)),
            AppSpacing.gapXs,
            Text(
              value.dialCode,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.inputText,
              ),
            ),
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 20,
              color: AppColors.iconDefault,
            ),
          ],
        ),
      ),
    );
  }
}
