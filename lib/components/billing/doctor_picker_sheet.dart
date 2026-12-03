import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pos_billing/components/animation_components/animated_entry.dart';
import 'package:pos_billing/components/billing/billing_sheet.dart';
import 'package:pos_billing/components/common/app_primary_button.dart';
import 'package:pos_billing/components/text_field_components/app_text_field.dart';
import 'package:pos_billing/components/text_field_components/search_text_field.dart';
import 'package:pos_billing/components/toast/app_toast.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/models/billing/billing_lookup_models.dart';
import 'package:pos_billing/repository/billing_repository.dart';

/// What the doctor sheet returns. [doctor] == null → no doctor on the bill.
class DoctorPick {
  final DoctorModel? doctor;
  const DoctorPick(this.doctor);
}

/// Prescribing doctor – typeahead over GET /doctors/search, or add a new one.
class DoctorPickerSheet extends StatefulWidget {
  final String? selectedId;

  const DoctorPickerSheet({super.key, this.selectedId});

  static Future<DoctorPick?> show(BuildContext context, {String? selectedId}) {
    return BillingSheet.show<DoctorPick>(
      context,
      builder: (_) => DoctorPickerSheet(selectedId: selectedId),
    );
  }

  @override
  State<DoctorPickerSheet> createState() => _DoctorPickerSheetState();
}

class _DoctorPickerSheetState extends State<DoctorPickerSheet> {
  final repo = BillingRepository.instance;
  final searchController = TextEditingController();
  Timer? debounce;
  int seq = 0;
  List<DoctorModel> results = [];
  bool searching = false;

  bool adding = false;
  bool saving = false;
  final formKey = GlobalKey<FormState>();
  final nameController = TextEditingController();
  final phoneController = TextEditingController();

  @override
  void dispose() {
    debounce?.cancel();
    searchController.dispose();
    nameController.dispose();
    phoneController.dispose();
    super.dispose();
  }

  void onSearch(String v) {
    debounce?.cancel();
    final q = v.trim();
    if (q.isEmpty) {
      seq++;
      setState(() {
        results = [];
        searching = false;
      });
      return;
    }
    setState(() => searching = true);
    debounce = Timer(const Duration(milliseconds: 300), () async {
      final id = ++seq;
      final found = await repo.searchDoctors(q);
      if (!mounted || id != seq) return;
      setState(() {
        results = found;
        searching = false;
      });
    });
  }

  Future<void> save() async {
    if (!(formKey.currentState?.validate() ?? false) || saving) return;
    setState(() => saving = true);
    try {
      final d = await repo.createDoctor(
        name: nameController.text.trim(),
        phone: phoneController.text.trim(),
      );
      if (!mounted) return;
      AppToast.success(context, 'Dr. ${d.name} added');
      Navigator.pop(context, DoctorPick(d));
    } on ApiException catch (e) {
      if (mounted)
        AppToast.error(context, e.message, title: "Couldn't add doctor");
    } catch (_) {
      if (mounted) AppToast.error(context, 'Something went wrong');
    } finally {
      if (mounted) setState(() => saving = false);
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
        title: adding ? 'New doctor' : 'Prescribing doctor',
        footer: adding
            ? AppPrimaryButton(
                label: 'Save & select',
                icon: Icons.check_rounded,
                isLoading: saving,
                onPressed: save,
              )
            : null,
        child: adding
            ? AnimatedEntry(
                direction: AnimationDirection.right,
                duration: const Duration(milliseconds: 350),
                offset: 0.2,
                child: addForm(),
              )
            : searchView(),
      ),
    );
  }

  Widget searchView() {
    final q = searchController.text.trim();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: AppSearchField(
            controller: searchController,
            hint: 'Search doctor by name',
            autofocus: true,
            onChanged: onSearch,
            onClear: () {
              searchController.clear();
              onSearch('');
            },
          ),
        ),
        SizedBox(
          height: 3,
          child: searching
              ? const LinearProgressIndicator(
                  minHeight: 2,
                  color: AppColors.primary,
                  backgroundColor: Colors.transparent,
                )
              : null,
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.md,
              AppSpacing.lg,
            ),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              if (widget.selectedId != null &&
                  widget.selectedId!.isNotEmpty) ...[
                _DoctorTile(
                  icon: Icons.close_rounded,
                  title: 'No doctor',
                  subtitle: 'Remove the doctor from this bill',
                  onTap: () => Navigator.pop(context, const DoctorPick(null)),
                ),
                AppSpacing.gapXs,
              ],
              _DoctorTile(
                icon: Icons.person_add_alt_1_rounded,
                title: q.isEmpty ? 'Add new doctor' : 'Add “$q” as new doctor',
                subtitle: 'Name and phone',
                highlight: true,
                onTap: () {
                  nameController.text = q;
                  phoneController.clear();
                  setState(() => adding = true);
                },
              ),
              AppSpacing.gapSm,
              if (q.isEmpty)
                const SheetHint(
                  icon: Icons.medical_services_outlined,
                  title: 'Search doctors',
                  message: 'Type a name to find the prescribing doctor.',
                )
              else if (!searching && results.isEmpty)
                const SheetHint(
                  icon: Icons.search_off_rounded,
                  title: 'No doctor found',
                  message: 'Add them as a new doctor.',
                )
              else
                for (final d in results) ...[
                  _DoctorTile(
                    icon: Icons.medical_services_rounded,
                    title: 'Dr. ${d.name}',
                    subtitle: d.phone,
                    selected: d.id == widget.selectedId,
                    onTap: () => Navigator.pop(context, DoctorPick(d)),
                  ),
                  AppSpacing.gapXs,
                ],
            ],
          ),
        ),
      ],
    );
  }

  Widget addForm() {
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
            TextButton.icon(
              onPressed: saving ? null : () => setState(() => adding = false),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primary,
                padding: EdgeInsets.zero,
              ),
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: const Text(
                'Back to search',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            AppTextField(
              controller: nameController,
              label: 'Doctor Name',
              type: FieldType.name,
              isRequired: true,
            ),
            AppSpacing.gapMd,
            AppTextField(
              controller: phoneController,
              label: 'Phone',
              type: FieldType.phone,
            ),
          ],
        ),
      ),
    );
  }
}

class _DoctorTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final bool highlight;
  final VoidCallback onTap;

  const _DoctorTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.selected = false,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected || highlight
          ? AppColors.accentLight
          : AppColors.cardBackground,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: Ink(
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(
              color: selected
                  ? AppColors.primary
                  : (highlight ? AppColors.secondary : AppColors.border),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: highlight ? AppColors.primary : AppColors.navyLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  icon,
                  size: 19,
                  color: highlight
                      ? AppColors.iconOnPrimary
                      : AppColors.primary,
                ),
              ),
              AppSpacing.gapSm,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: highlight
                            ? AppColors.accentDark
                            : AppColors.textPrimary,
                      ),
                    ),
                    if (subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.iconDefault,
                        ),
                      ),
                  ],
                ),
              ),
              if (selected)
                const Icon(
                  Icons.check_circle_rounded,
                  color: AppColors.primary,
                  size: 20,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
