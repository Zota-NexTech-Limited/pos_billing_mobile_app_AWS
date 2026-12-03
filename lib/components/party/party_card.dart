import 'package:flutter/material.dart';
import 'package:pos_billing/components/common/info_chip.dart';
import 'package:pos_billing/components/common/initials_avatar.dart';
import 'package:pos_billing/components/common/labeled_value.dart';
import 'package:pos_billing/components/common/status_badge.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/helper/date_helper.dart';
import 'package:pos_billing/models/party/party_list_model.dart';

/// One party row in the list.
class PartyCard extends StatelessWidget {
  final PartyListModel party;
  final VoidCallback? onTap;

  const PartyCard({super.key, required this.party, this.onTap});

  @override
  Widget build(BuildContext context) {
    final isActive = party.isActive ?? false;
    return Material(
      color: AppColors.cardBackground,
      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        child: Ink(
          padding: AppSpacing.card,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Avatar | name + code | status
              Row(
                children: [
                  InitialsAvatar(initials: party.initials, isActive: isActive),
                  AppSpacing.gapSm,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          party.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                        AppSpacing.gapXxs,
                        Text(
                          party.partyCode ?? '',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.inputHint,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  AppSpacing.gapXs,
                  StatusBadge(isActive: isActive),
                ],
              ),
              if (_hasChips) ...[
                AppSpacing.gapSm,
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    if (party.partyTypeLabel.isNotEmpty)
                      InfoChip(
                        label: party.partyTypeLabel,
                        icon: party.partyType == 'business'
                            ? Icons.business_rounded
                            : Icons.person_rounded,
                        style: InfoChipStyle.primary,
                      ),
                    if (party.partyCategoryLabel.isNotEmpty)
                      InfoChip(
                        label: party.partyCategoryLabel,
                        icon: Icons.sell_outlined,
                        style: InfoChipStyle.tertiary,
                      ),
                    ...party.businessTypes.map((t) => InfoChip(label: t)),
                  ],
                ),
              ],
              AppSpacing.gapSm,
              const Divider(height: 1, color: AppColors.divider),
              AppSpacing.gapSm,
              Row(
                children: [
                  Expanded(
                    child: LabeledValue(
                      label: 'Active from',
                      value: DateHelper.format(party.activeFromDate),
                    ),
                  ),
                  AppSpacing.gapSm,
                  Expanded(
                    child: LabeledValue(
                      label: 'Last activity',
                      value: DateHelper.format(party.lastActivityDate),
                    ),
                  ),
                ],
              ),
              AppSpacing.gapSm,
              Row(
                children: [
                  Expanded(
                    child: LabeledValue(
                      label: 'Phone',
                      value: (party.phonePrimary ?? '').isEmpty
                          ? '—'
                          : party.phonePrimary!,
                    ),
                  ),
                  AppSpacing.gapSm,
                  Expanded(
                    child: LabeledValue(
                      label: 'Store',
                      value: _shortId(party.storeId),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool get _hasChips =>
      party.partyTypeLabel.isNotEmpty ||
      party.partyCategoryLabel.isNotEmpty ||
      party.businessTypes.isNotEmpty;

  /// API sends only store_id (uuid) – show a short form until store name is available.
  String _shortId(String? id) {
    if (id == null || id.isEmpty) return '—';
    return id.length > 8 ? '${id.substring(0, 8).toUpperCase()}…' : id;
  }
}
