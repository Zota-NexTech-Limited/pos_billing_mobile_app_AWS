import 'package:flutter/material.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';

/// "3 filters applied   Edit · Clear" strip shown under the header.
class ActiveFilterBar extends StatelessWidget {
  final int count;
  final VoidCallback onEdit;
  final VoidCallback onClear;

  const ActiveFilterBar({super.key, required this.count, required this.onEdit, required this.onClear});

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
      child: count == 0
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, 0),
              child: Container(
                padding: const EdgeInsets.only(left: AppSpacing.sm),
                decoration: BoxDecoration(
                  color: COLORS.goldLight,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.filter_alt_rounded, size: 18, color: COLORS.tertiary),
                    AppSpacing.gapXs,
                    Expanded(
                      child: Text(
                        '$count filter${count > 1 ? 's' : ''} applied',
                        style: const TextStyle(fontSize: 13, color: COLORS.tertiary, fontWeight: FontWeight.w600),
                      ),
                    ),
                    TextButton(
                      onPressed: onEdit,
                      style: TextButton.styleFrom(foregroundColor: COLORS.tertiary),
                      child: const Text('Edit'),
                    ),
                    TextButton(
                      onPressed: onClear,
                      style: TextButton.styleFrom(foregroundColor: COLORS.error),
                      child: const Text('Clear'),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
