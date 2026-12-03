import 'package:flutter/material.dart';
import 'package:pos_billing/components/animation_components/animated_entry.dart';
import 'package:pos_billing/components/billing/billing_sheet.dart';
import 'package:pos_billing/components/common/app_primary_button.dart';
import 'package:pos_billing/components/common/info_chip.dart';
import 'package:pos_billing/components/text_field_components/app_text_field.dart';
import 'package:pos_billing/components/toast/app_toast.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/models/billing/billing_lookup_models.dart';
import 'package:pos_billing/repository/billing_repository.dart';

/// Address Details (web "L"): the bill customer's addresses – billing first, then shipping.
/// Mostly read-only (full editing stays in Party), but the cashier can add one and pick the
/// default straight from the bill.
class AddressSheet extends StatefulWidget {
  final String partyId;
  final String partyName;

  const AddressSheet({
    super.key,
    required this.partyId,
    required this.partyName,
  });

  static Future<void> show(
    BuildContext context, {
    required String partyId,
    required String partyName,
  }) {
    return BillingSheet.show<void>(
      context,
      builder: (_) => AddressSheet(partyId: partyId, partyName: partyName),
    );
  }

  @override
  State<AddressSheet> createState() => _AddressSheetState();
}

class _AddressSheetState extends State<AddressSheet> {
  final repo = BillingRepository.instance;
  List<PartyAddressModel> addresses = [];
  bool loading = true;
  String? error;
  String? settingDefaultId;

  // add form
  bool adding = false;
  bool saving = false;
  String type = 'billing';
  final formKey = GlobalKey<FormState>();
  final label = TextEditingController();
  final line = TextEditingController();
  final area = TextEditingController();
  final landmark = TextEditingController();
  final town = TextEditingController();
  final pincode = TextEditingController();
  final gstin = TextEditingController();
  final pan = TextEditingController();

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    for (final c in [label, line, area, landmark, town, pincode, gstin, pan]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final list = await repo.partyAddresses(widget.partyId);
      if (mounted) setState(() => addresses = list);
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) setState(() => error = 'Failed to load customer addresses');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void openForm() {
    for (final c in [label, line, area, landmark, town, pincode, gstin, pan]) {
      c.clear();
    }
    setState(() {
      type = 'billing';
      adding = true;
    });
  }

  Future<void> save() async {
    if (!(formKey.currentState?.validate() ?? false) || saving) return;
    final body = <String, dynamic>{
      'address_type': type,
      'address_line': line.text.trim(),
      // the first address of a type becomes that type's default
      'is_default': !addresses.any((a) => a.addressType == type),
    };
    void put(String key, TextEditingController c) {
      if (c.text.trim().isNotEmpty) body[key] = c.text.trim();
    }

    put('label', label);
    put('area', area);
    put('landmark', landmark);
    put('town_or_village', town);
    put('pincode', pincode);
    put('gstin', gstin);
    put('pan', pan);
    setState(() => saving = true);
    try {
      await repo.createPartyAddress(widget.partyId, body);
      if (!mounted) return;
      AppToast.success(context, 'Address added');
      setState(() => adding = false);
      load();
    } on ApiException catch (e) {
      if (mounted)
        AppToast.error(context, e.message, title: "Couldn't add address");
    } catch (_) {
      if (mounted) AppToast.error(context, 'Something went wrong');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> makeDefault(PartyAddressModel a) async {
    setState(() => settingDefaultId = a.id);
    try {
      await repo.setDefaultAddress(widget.partyId, a);
      await load();
    } on ApiException catch (e) {
      if (mounted) AppToast.error(context, e.message);
    } catch (_) {
      if (mounted) AppToast.error(context, 'Failed to set default address');
    } finally {
      if (mounted) setState(() => settingDefaultId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !adding,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => adding = false);
      },
      child: BillingSheet(
        title: adding ? 'New address' : 'Addresses · ${widget.partyName}',
        actionLabel: adding ? 'Cancel' : null,
        onAction: adding ? () => setState(() => adding = false) : null,
        footer: adding
            ? AppPrimaryButton(
                label: 'Save address',
                icon: Icons.check_rounded,
                isLoading: saving,
                onPressed: save,
              )
            : AppPrimaryButton(
                label: 'Add address',
                icon: Icons.add_location_alt_rounded,
                onPressed: openForm,
              ),
        child: adding
            ? AnimatedEntry(
                direction: AnimationDirection.right,
                duration: const Duration(milliseconds: 350),
                offset: 0.2,
                child: form(),
              )
            : listView(),
      ),
    );
  }

  Widget listView() {
    if (loading)
      return const Center(
        child: CircularProgressIndicator(
          color: AppColors.primary,
          strokeWidth: 2.4,
        ),
      );
    if (error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SheetHint(
              icon: Icons.cloud_off_rounded,
              title: "Couldn't load addresses",
              message: error!,
            ),
            AppPrimaryButton(
              label: 'Try again',
              icon: Icons.refresh_rounded,
              expand: false,
              height: 44,
              onPressed: load,
            ),
          ],
        ),
      );
    }
    if (addresses.isEmpty) {
      return const SheetHint(
        icon: Icons.location_off_outlined,
        title: 'No addresses yet',
        message: 'Add a billing or shipping address for this customer.',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      itemCount: addresses.length,
      separatorBuilder: (_, _) => AppSpacing.gapSm,
      itemBuilder: (context, i) {
        final a = addresses[i];
        return Container(
          padding: AppSpacing.card,
          decoration: BoxDecoration(
            color: AppColors.cardBackground,
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            border: Border.all(
              color: a.isDefault ? AppColors.primary : AppColors.border,
              width: a.isDefault ? 1.4 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    a.isBilling
                        ? Icons.receipt_long_rounded
                        : Icons.local_shipping_outlined,
                    size: 18,
                    color: AppColors.primary,
                  ),
                  AppSpacing.gapXs,
                  Expanded(
                    child: Text(
                      a.label.isNotEmpty ? a.label : '${a.typeLabel} address',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  InfoChip(
                    label: a.typeLabel,
                    style: a.isBilling
                        ? InfoChipStyle.primary
                        : InfoChipStyle.tertiary,
                  ),
                  if (a.isDefault) ...[
                    AppSpacing.gapXxs,
                    const InfoChip(
                      label: 'Default',
                      icon: Icons.star_rounded,
                      style: InfoChipStyle.primary,
                    ),
                  ],
                ],
              ),
              AppSpacing.gapXs,
              Text(
                a.fullAddress.isEmpty ? '—' : a.fullAddress,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textPrimary,
                  height: 1.4,
                ),
              ),
              if (a.gstin.isNotEmpty || a.pan.isNotEmpty) ...[
                AppSpacing.gapXs,
                Text(
                  [
                    if (a.gstin.isNotEmpty) 'GSTIN ${a.gstin}',
                    if (a.pan.isNotEmpty) 'PAN ${a.pan}',
                  ].join('  ·  '),
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.iconDefault,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              if (!a.isDefault) ...[
                AppSpacing.gapXs,
                Align(
                  alignment: Alignment.centerRight,
                  child: settingDefaultId == a.id
                      ? const Padding(
                          padding: EdgeInsets.all(AppSpacing.xs),
                          child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.primary,
                            ),
                          ),
                        )
                      : TextButton.icon(
                          onPressed: settingDefaultId == null
                              ? () => makeDefault(a)
                              : null,
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.primary,
                          ),
                          icon: const Icon(Icons.star_border_rounded, size: 18),
                          label: Text(
                            'Set as default ${a.typeLabel.toLowerCase()}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget form() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'billing',
                  label: Text('Billing'),
                  icon: Icon(Icons.receipt_long_rounded),
                ),
                ButtonSegment(
                  value: 'shipping',
                  label: Text('Shipping'),
                  icon: Icon(Icons.local_shipping_outlined),
                ),
              ],
              selected: {type},
              showSelectedIcon: false,
              onSelectionChanged: (s) => setState(() => type = s.first),
              style: ButtonStyle(
                backgroundColor: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.selected)
                      ? AppColors.accentLight
                      : AppColors.cardBackground,
                ),
                foregroundColor: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.selected)
                      ? AppColors.primary
                      : AppColors.textPrimary,
                ),
                side: const WidgetStatePropertyAll(
                  BorderSide(color: AppColors.border),
                ),
              ),
            ),
            AppSpacing.gapMd,
            AppTextField(
              controller: label,
              label: 'Label',
              hint: 'Home, Clinic …',
            ),
            AppSpacing.gapMd,
            AppTextField(
              controller: line,
              label: 'Address',
              isRequired: true,
              hint: 'House / street',
            ),
            AppSpacing.gapMd,
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: AppTextField(controller: area, label: 'Area'),
                ),
                AppSpacing.gapSm,
                Expanded(
                  child: AppTextField(controller: landmark, label: 'Landmark'),
                ),
              ],
            ),
            AppSpacing.gapMd,
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: AppTextField(
                    controller: town,
                    label: 'Town / Village',
                  ),
                ),
                AppSpacing.gapSm,
                Expanded(
                  child: AppTextField(
                    controller: pincode,
                    label: 'Pincode',
                    type: FieldType.pincode,
                  ),
                ),
              ],
            ),
            AppSpacing.gapMd,
            AppTextField(
              controller: gstin,
              label: 'GSTIN',
              type: FieldType.gst,
            ),
            AppSpacing.gapMd,
            AppTextField(controller: pan, label: 'PAN', type: FieldType.pan),
          ],
        ),
      ),
    );
  }
}
