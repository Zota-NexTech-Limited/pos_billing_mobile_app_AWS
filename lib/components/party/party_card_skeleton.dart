import 'package:flutter/material.dart';
import 'package:pos_billing/components/common/pulse_animation.dart';
import 'package:pos_billing/components/common/skeleton_box.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';

/// Loading placeholder list shown while the first page is loading.
class PartyListSkeleton extends StatelessWidget {
  final int itemCount;

  const PartyListSkeleton({super.key, this.itemCount = 6});

  @override
  Widget build(BuildContext context) {
    return PulseAnimation(
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: AppSpacing.list,
        itemCount: itemCount,
        separatorBuilder: (_, _) => AppSpacing.gapSm,
        itemBuilder: (_, _) => const _PartyCardSkeleton(),
      ),
    );
  }
}

class _PartyCardSkeleton extends StatelessWidget {
  const _PartyCardSkeleton();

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
              SkeletonBox(width: 44, height: 44, radius: 22),
              AppSpacing.gapSm,
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(width: 160, height: 14),
                  AppSpacing.gapXs,
                  SkeletonBox(width: 90, height: 10),
                ],
              ),
            ],
          ),
          AppSpacing.gapSm,
          Row(
            children: [
              SkeletonBox(width: 70, height: 22),
              AppSpacing.gapXs,
              SkeletonBox(width: 60, height: 22),
            ],
          ),
          AppSpacing.gapSm,
          Row(
            children: [
              Expanded(child: SkeletonBox(width: double.infinity, height: 28)),
              AppSpacing.gapSm,
              Expanded(child: SkeletonBox(width: double.infinity, height: 28)),
            ],
          ),
        ],
      ),
    );
  }
}
