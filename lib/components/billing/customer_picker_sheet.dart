import 'package:flutter/material.dart';
import 'package:pos_billing/components/animation_components/animated_entry.dart';
import 'package:pos_billing/components/billing/billing_sheet.dart';
import 'package:pos_billing/components/common/app_primary_button.dart';
import 'package:pos_billing/components/common/initials_avatar.dart';
import 'package:pos_billing/components/text_field_components/app_text_field.dart';
import 'package:pos_billing/components/text_field_components/search_text_field.dart';
import 'package:pos_billing/components/toast/app_toast.dart';
import 'package:pos_billing/dao/party_dao.dart';
import 'package:pos_billing/helper/app_session.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/models/party/party_list_model.dart';
import 'package:pos_billing/repository/billing_repository.dart';

/// What the customer sheet returns. [party] == null → walk-in (no customer).
class CustomerPick {
  final PartyListModel? party;
  const CustomerPick(this.party);
}

/// Pick the bill's customer, or add a new one (name + phone) without leaving the bill.
class CustomerPickerSheet extends StatefulWidget {
  final String? selectedId;

  const CustomerPickerSheet({super.key, this.selectedId});

  static Future<CustomerPick?> show(
    BuildContext context, {
    String? selectedId,
  }) {
    return BillingSheet.show<CustomerPick>(
      context,
      builder: (_) => CustomerPickerSheet(selectedId: selectedId),
    );
  }

  @override
  State<CustomerPickerSheet> createState() => _CustomerPickerSheetState();
}

class _CustomerPickerSheetState extends State<CustomerPickerSheet> {
  final repo = BillingRepository.instance;
  final searchController = TextEditingController();

  List<PartyListModel> customers = [];
  bool loading = true;
  String? error;

  // add-new form
  bool adding = false;
  bool saving = false;
  String partyType = 'individual';
  final formKey = GlobalKey<FormState>();
  final nameController = TextEditingController();
  final phoneController = TextEditingController();

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    searchController.dispose();
    nameController.dispose();
    phoneController.dispose();
    super.dispose();
  }

  Future<void> load({bool refresh = false}) async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final list = await repo.allCustomers(refresh: refresh);
      if (mounted) setState(() => customers = list);
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) setState(() => error = "Couldn't load customers");
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  List<PartyListModel> get visible {
    final q = searchController.text.trim().toLowerCase();
    if (q.isEmpty) return customers;
    final digits = q.replaceAll(RegExp(r'\D'), '');
    return customers.where((c) {
      return c.displayName.toLowerCase().contains(q) ||
          (c.partyCode ?? '').toLowerCase().contains(q) ||
          (digits.length >= 3 && (c.phonePrimary ?? '').contains(digits));
    }).toList();
  }

  void openAddForm() {
    final q = searchController.text.trim();
    final isPhone = RegExp(r'^\d{3,}$').hasMatch(q);
    nameController.text = isPhone ? '' : q;
    phoneController.text = isPhone ? q : '';
    setState(() => adding = true);
  }

  Future<void> saveCustomer() async {
    if (!(formKey.currentState?.validate() ?? false) || saving) return;
    final name = nameController.text.trim();
    final phone = phoneController.text.trim();
    final parts = name.split(RegExp(r'\s+'));
    final isIndividual = partyType == 'individual';
    setState(() => saving = true);
    try {
      // No party_code – the backend generates it.
      final r = await PartyDao().createParty(
        body: {
          'party_type': partyType,
          'first_name': isIndividual ? parts.first : '',
          if (isIndividual && parts.length > 1)
            'last_name': parts.skip(1).join(' '),
          if (!isIndividual) 'company_name': name,
          'phone_primary': phone,
          'gst_registration_type': 'unregistered',
          'opening_balance': 0,
          'current_balance': 0,
          'is_active': true,
          'is_inter_company': false,
          'created_by': AppSession.userId,
          'updated_by': AppSession.userId,
        },
      );
      final json = BillingRepository.decode(r);
      final data = BillingRepository.dataMap(json);
      if (!BillingRepository.ok(r) || data == null || data['id'] == null) {
        throw ApiException(
          BillingRepository.messageOf(
            json,
            'Failed to add customer (${r.statusCode})',
          ),
        );
      }
      final party = PartyListModel.fromJson({
        'party_type': partyType,
        'first_name': isIndividual ? parts.first : '',
        'last_name': isIndividual ? parts.skip(1).join(' ') : '',
        'company_name': isIndividual ? '' : name,
        'phone_primary': phone,
        'is_active': true,
        ...data,
      });
      repo.rememberParty(party);
      if (!mounted) return;
      AppToast.success(context, '${party.displayName} added');
      Navigator.pop(context, CustomerPick(party));
    } on ApiException catch (e) {
      if (mounted)
        AppToast.error(context, e.message, title: "Couldn't add customer");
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
        title: adding ? 'New customer' : 'Select customer',
        actionLabel: adding ? null : 'Refresh',
        onAction: adding ? null : () => load(refresh: true),
        footer: adding
            ? AppPrimaryButton(
                label: 'Save & select',
                icon: Icons.person_add_alt_1_rounded,
                isLoading: saving,
                onPressed: saveCustomer,
              )
            : null,
        child: adding
            ? AnimatedEntry(
                direction: AnimationDirection.right,
                duration: const Duration(milliseconds: 350),
                offset: 0.2,
                child: addForm(),
              )
            : pickerView(),
      ),
    );
  }

  Widget pickerView() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Row(
            children: [
              Expanded(
                child: AppSearchField(
                  controller: searchController,
                  hint: 'Name, phone or code',
                  onChanged: (_) => setState(() {}),
                  onClear: () => setState(searchController.clear),
                ),
              ),
              AppSpacing.gapXs,
              SizedBox(
                height: AppSpacing.fieldHeight,
                width: AppSpacing.fieldHeight,
                child: Material(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  child: InkWell(
                    onTap: openAddForm,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    child: const Icon(
                      Icons.person_add_alt_1_rounded,
                      color: AppColors.iconOnPrimary,
                      size: 22,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        AppSpacing.gapSm,
        Expanded(child: listBody()),
      ],
    );
  }

  Widget listBody() {
    if (loading) {
      return const Center(
        child: CircularProgressIndicator(
          color: AppColors.primary,
          strokeWidth: 2.4,
        ),
      );
    }
    if (error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SheetHint(
              icon: Icons.cloud_off_rounded,
              title: "Couldn't load customers",
              message: 'Check your connection and try again.',
            ),
            AppPrimaryButton(
              label: 'Try again',
              icon: Icons.refresh_rounded,
              expand: false,
              height: 44,
              onPressed: () => load(refresh: true),
            ),
          ],
        ),
      );
    }
    final list = visible;
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        _CustomerTile(
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.inputFill,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.border),
            ),
            child: const Icon(
              Icons.storefront_rounded,
              size: 20,
              color: AppColors.iconDefault,
            ),
          ),
          title: 'Walk-in customer',
          subtitle: 'Bill without a customer',
          selected: widget.selectedId == null || widget.selectedId!.isEmpty,
          onTap: () => Navigator.pop(context, const CustomerPick(null)),
        ),
        AppSpacing.gapXs,
        if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.lg),
            child: Column(
              children: [
                const SheetHint(
                  icon: Icons.person_search_rounded,
                  title: 'No customer found',
                  message: 'Add them as a new customer in a few seconds.',
                ),
                AppPrimaryButton(
                  label: 'Add new customer',
                  icon: Icons.person_add_alt_1_rounded,
                  expand: false,
                  height: 44,
                  onPressed: openAddForm,
                ),
              ],
            ),
          )
        else
          for (final c in list.take(200)) ...[
            _CustomerTile(
              leading: InitialsAvatar(initials: c.initials, size: 40),
              title: c.displayName,
              subtitle: [
                if ((c.phonePrimary ?? '').isNotEmpty) c.phonePrimary!,
                if ((c.partyCode ?? '').isNotEmpty) c.partyCode!,
              ].join('  ·  '),
              selected: c.id == widget.selectedId,
              onTap: () => Navigator.pop(context, CustomerPick(c)),
            ),
            AppSpacing.gapXs,
          ],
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
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: saving ? null : () => setState(() => adding = false),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  padding: EdgeInsets.zero,
                ),
                icon: const Icon(Icons.arrow_back_rounded, size: 18),
                label: const Text(
                  'Back to list',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'individual',
                  label: Text('Individual'),
                  icon: Icon(Icons.person_rounded),
                ),
                ButtonSegment(
                  value: 'business',
                  label: Text('Business'),
                  icon: Icon(Icons.business_rounded),
                ),
              ],
              selected: {partyType},
              onSelectionChanged: (s) => setState(() => partyType = s.first),
              showSelectedIcon: false,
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
              controller: nameController,
              label: partyType == 'individual' ? 'Full Name' : 'Company Name',
              type: partyType == 'individual' ? FieldType.name : FieldType.text,
              isRequired: true,
            ),
            AppSpacing.gapMd,
            AppTextField(
              controller: phoneController,
              label: 'Phone',
              type: FieldType.phone,
              isRequired: true,
            ),
          ],
        ),
      ),
    );
  }
}

class _CustomerTile extends StatelessWidget {
  final Widget leading;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _CustomerTile({
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.accentLight : AppColors.cardBackground,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: Ink(
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.border,
            ),
          ),
          child: Row(
            children: [
              leading,
              AppSpacing.gapSm,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.iconDefault,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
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
