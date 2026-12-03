import 'package:flutter/material.dart';
import 'package:pos_billing/components/animation_components/animated_entry.dart';
import 'package:pos_billing/components/app_bars/app_header_bar.dart';
import 'package:pos_billing/components/billing/billing_list_skeleton.dart';
import 'package:pos_billing/components/common/app_state_view.dart';
import 'package:pos_billing/components/common/info_chip.dart';
import 'package:pos_billing/components/form_components/form_section_card.dart';
import 'package:pos_billing/components/party_section/section_form_scaffold.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/models/party/party_list_model.dart';
import 'package:pos_billing/models/party/party_section.dart';
import 'package:pos_billing/models/party/party_section_models.dart';
import 'package:pos_billing/repository/billing_repository.dart';
import 'package:pos_billing/repository/party_section_repository.dart';

/// Accounting – read only, same as the web (business partner + consolidation options).
class AccountingSectionScreen extends StatefulWidget {
  final PartyListModel party;

  const AccountingSectionScreen({super.key, required this.party});

  @override
  State<AccountingSectionScreen> createState() =>
      _AccountingSectionScreenState();
}

class _AccountingSectionScreenState extends State<AccountingSectionScreen> {
  AccountingModel? accounting;
  String partnerName = '';
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final a =
          await PartySectionRepository.instance.accounting(
            widget.party.id ?? '',
          ) ??
          const AccountingModel();
      var name = '';
      if (a.connectedPartyId.isNotEmpty) {
        name =
            (await BillingRepository.instance.partyNames([
              a.connectedPartyId,
            ]))[a.connectedPartyId] ??
            '';
      }
      if (mounted) {
        setState(() {
          accounting = a;
          partnerName = name;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) setState(() => error = "Couldn't load accounting details");
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = accounting;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          AppHeaderBar(
            title: 'Accounting',
            subtitle: widget.party.displayName,
            onBack: () => Navigator.pop(
              context,
              PartySectionStatus(isComplete: a?.isFilled ?? false),
            ),
          ),
          Expanded(
            child: loading
                ? const BillingFormSkeleton()
                : error != null
                ? AppStateView(
                    icon: Icons.cloud_off_rounded,
                    iconColor: AppColors.error,
                    title: "Couldn't load",
                    message: error,
                    actionLabel: 'Try again',
                    onAction: load,
                  )
                : ListView(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    children: [
                      const AnimatedEntry(
                        child: FormHint(
                          'Accounting details are managed by the accounts team and are read only here.',
                          icon: Icons.lock_outline_rounded,
                        ),
                      ),
                      AppSpacing.gapSm,
                      AnimatedEntry(
                        delay: const Duration(milliseconds: 80),
                        child: FormSectionCard(
                          title: 'Business partner',
                          subtitle: 'Linked party for accounting',
                          icon: Icons.handshake_outlined,
                          children: [
                            _ReadOnlyRow(
                              label: 'Business Partner',
                              value: partnerName.isNotEmpty
                                  ? partnerName
                                  : (a!.connectedPartyId.isEmpty
                                        ? 'Not linked'
                                        : 'Linked party'),
                            ),
                          ],
                        ),
                      ),
                      AppSpacing.gapSm,
                      AnimatedEntry(
                        delay: const Duration(milliseconds: 160),
                        child: FormSectionCard(
                          title: 'Consolidation options',
                          icon: Icons.layers_outlined,
                          children: [
                            _FlagRow(
                              label: 'Payment Consolidation',
                              hint: 'Combine payments across documents',
                              value: a?.paymentConsolidation ?? false,
                            ),
                            _FlagRow(
                              label: 'Delivery Consolidation',
                              hint: 'Combine deliveries across orders',
                              value: a?.deliveryConsolidation ?? false,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _ReadOnlyRow extends StatelessWidget {
  final String label;
  final String value;

  const _ReadOnlyRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.inputFillDisabled,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.inputBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: const TextStyle(
              fontSize: 10,
              letterSpacing: 0.6,
              color: AppColors.inputHint,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _FlagRow extends StatelessWidget {
  final String label;
  final String hint;
  final bool value;

  const _FlagRow({
    required this.label,
    required this.hint,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          value
              ? Icons.check_box_rounded
              : Icons.check_box_outline_blank_rounded,
          color: value ? AppColors.primary : AppColors.iconDisabled,
        ),
        AppSpacing.gapSm,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                hint,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.iconDefault,
                ),
              ),
            ],
          ),
        ),
        InfoChip(
          label: value ? 'On' : 'Off',
          style: value ? InfoChipStyle.primary : InfoChipStyle.secondary,
        ),
      ],
    );
  }
}
