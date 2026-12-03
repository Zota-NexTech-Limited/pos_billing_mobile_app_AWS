import 'package:flutter/material.dart';
import 'package:pos_billing/components/common/pulse_animation.dart';
import 'package:pos_billing/components/common/skeleton_box.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';

/// Loading placeholder for the bill / return lists (same pulse as the party skeleton).
class BillingListSkeleton extends StatelessWidget {
  final int itemCount;

  const BillingListSkeleton({super.key, this.itemCount = 6});

  @override
  Widget build(BuildContext context) {
    return PulseAnimation(
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: AppSpacing.list,
        itemCount: itemCount,
        separatorBuilder: (_, _) => AppSpacing.gapSm,
        itemBuilder: (_, _) => const _CardSkeleton(),
      ),
    );
  }
}

class _CardSkeleton extends StatelessWidget {
  const _CardSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: AppSpacing.card,
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: AppColors.border),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(width: 120, height: 14),
                    AppSpacing.gapXs,
                    SkeletonBox(width: 160, height: 11),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  SkeletonBox(width: 70, height: 16),
                  AppSpacing.gapXs,
                  SkeletonBox(width: 90, height: 10),
                ],
              ),
            ],
          ),
          AppSpacing.gapSm,
          Row(children: [
            SkeletonBox(width: 80, height: 22, radius: 11),
            AppSpacing.gapXs,
            SkeletonBox(width: 56, height: 22, radius: 11),
            AppSpacing.gapXs,
            SkeletonBox(width: 60, height: 22, radius: 11),
          ]),
        ],
      ),
    );
  }
}

/// Loading placeholder for detail / form screens.
class BillingFormSkeleton extends StatelessWidget {
  const BillingFormSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    // minHeight (not a fixed height) so the content can never overflow the card
    Widget block(double h) => Container(
          constraints: BoxConstraints(minHeight: h),
          decoration: BoxDecoration(
            color: AppColors.cardBackground,
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            border: Border.all(color: AppColors.border),
          ),
          padding: AppSpacing.card,
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                SkeletonBox(width: 36, height: 36, radius: 12),
                AppSpacing.gapSm,
                SkeletonBox(width: 120, height: 14),
              ]),
              AppSpacing.gapMd,
              SkeletonBox(width: double.infinity, height: 12),
              AppSpacing.gapXs,
              SkeletonBox(width: 180, height: 12),
            ],
          ),
        );
    return PulseAnimation(
      child: ListView(
        padding: AppSpacing.card,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          block(150),
          AppSpacing.gapSm,
          block(110),
          AppSpacing.gapSm,
          block(220),
        ],
      ),
    );
  }
}
