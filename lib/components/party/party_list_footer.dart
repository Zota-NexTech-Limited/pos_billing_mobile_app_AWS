import 'package:flutter/material.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';

/// Bottom of the list: loader while fetching next page, retry on error,
/// or "end of list" when count < limit.
class PartyListFooter extends StatelessWidget {
  final bool isLoadingMore;
  final bool hasReachedEnd;
  final String? error;
  final VoidCallback onRetry;

  const PartyListFooter({
    super.key,
    required this.isLoadingMore,
    required this.hasReachedEnd,
    required this.onRetry,
    this.error,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Center(child: _content()),
    );
  }

  Widget _content() {
    if (isLoadingMore) {
      return const SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator(
          strokeWidth: 2.4,
          color: AppColors.primary,
        ),
      );
    }
    if (error != null) {
      return TextButton.icon(
        onPressed: onRetry,
        icon: const Icon(
          Icons.refresh_rounded,
          color: AppColors.error,
          size: 18,
        ),
        label: const Text(
          'Couldn\'t load more · Retry',
          style: TextStyle(color: AppColors.error),
        ),
      );
    }
    if (hasReachedEnd) {
      return const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(width: 28, child: Divider(color: AppColors.border)),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: Text(
              'You\'ve reached the end',
              style: TextStyle(fontSize: 12, color: AppColors.inputHint),
            ),
          ),
          SizedBox(width: 28, child: Divider(color: AppColors.border)),
        ],
      );
    }
    return const SizedBox(height: 24);
  }
}
