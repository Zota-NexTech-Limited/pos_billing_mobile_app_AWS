import 'package:flutter/material.dart';
import 'package:pos_billing/components/animation_components/slide_page_route.dart';
import 'package:pos_billing/components/common/info_chip.dart';
import 'package:pos_billing/components/dropdown_components/app_dropdown_field.dart';
import 'package:pos_billing/components/form_components/form_section_card.dart';
import 'package:pos_billing/components/party_section/record_list_screen.dart';
import 'package:pos_billing/components/party_section/section_form_scaffold.dart';
import 'package:pos_billing/components/text_field_components/app_text_field.dart';
import 'package:pos_billing/components/text_field_components/date_picker_text_field.dart';
import 'package:pos_billing/components/toast/app_toast.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/helper/date_helper.dart';
import 'package:pos_billing/helper/party_section_rules.dart';
import 'package:pos_billing/models/party/party_list_model.dart';
import 'package:pos_billing/models/party/party_section.dart';
import 'package:pos_billing/models/party/party_section_models.dart';
import 'package:pos_billing/repository/billing_repository.dart';
import 'package:pos_billing/repository/party_section_repository.dart';

/// Insurance – insurance policies of an individual party (/parties/:id/insurance-policies).
class InsuranceSectionScreen extends StatelessWidget {
  final PartyListModel party;

  const InsuranceSectionScreen({super.key, required this.party});

  @override
  Widget build(BuildContext context) {
    final repo = PartySectionRepository.instance;
    final id = party.id ?? '';
    return RecordListScreen<InsurancePolicyModel>(
      section: PartySection.insurance,
      party: party,
      addLabel: 'Add policy',
      emptyMessage:
          'Add the insurance policies of this customer – holder, policy number and period.',
      load: () => repo.insurancePolicies(id),
      card: (p) => RecordCardData(
        title: p.policyNumber.isEmpty ? 'Policy' : p.policyNumber,
        subtitle: [
          if (p.insuranceProvider.isNotEmpty)
            PartyRules.labelOf(
              PartyRules.insuranceProviders,
              p.insuranceProvider,
            ),
          if (p.policyType.isNotEmpty)
            PartyRules.labelOf(PartyRules.policyTypes, p.policyType),
        ].join('  ·  '),
        lines: [
          if (p.policyHolderName.isNotEmpty) 'Holder: ${p.policyHolderName}',
          if (p.fromDate != null || p.toDate != null)
            '${DateHelper.format(p.fromDate)} – ${DateHelper.format(p.toDate)}',
        ],
        chips: [
          if (p.premiumAmount.isNotEmpty)
            InfoChip(
              label:
                  'Premium ${Money.format(BillingCalc.toDouble(p.premiumAmount))}',
              style: InfoChipStyle.tertiary,
            ),
          if (p.isExpired)
            const InfoChip(label: 'Expired', icon: Icons.history_rounded),
        ],
      ),
      openForm: (ctx, p, all) => Navigator.push<bool>(
        ctx,
        SlidePageRoute(
          page: InsuranceFormScreen(party: party, policy: p),
        ),
      ),
      delete: (p) => repo.deleteInsurancePolicy(id, p.id),
    );
  }
}

class InsuranceFormScreen extends StatefulWidget {
  final PartyListModel party;
  final InsurancePolicyModel? policy;

  const InsuranceFormScreen({
    super.key,
    required this.party,
    required this.policy,
  });

  @override
  State<InsuranceFormScreen> createState() => _InsuranceFormScreenState();
}

class _InsuranceFormScreenState extends State<InsuranceFormScreen> {
  final formKey = GlobalKey<FormState>();
  late final InsurancePolicyModel p =
      widget.policy ??
      InsurancePolicyModel(policyHolderName: widget.party.displayName);
  late final holder = TextEditingController(text: p.policyHolderName);
  late final number = TextEditingController(text: p.policyNumber);
  late final premium = TextEditingController(text: p.premiumAmount);
  late final contact = TextEditingController(text: p.contactPerson);
  late final coverage = TextEditingController(text: p.coverageDetails);
  late final claims = TextEditingController(text: p.claimHistory);
  late String policyType = p.policyType;
  late String provider = p.insuranceProvider;
  late DateTime? from = p.fromDate;
  late DateTime? to = p.toDate;
  bool saving = false;

  /// What the record looked like when the form opened – only changes are sent.
  Map<String, dynamic>? original;

  @override
  void initState() {
    super.initState();
    original = widget.policy?.toPayload();
  }

  @override
  void dispose() {
    for (final t in [holder, number, premium, contact, coverage, claims]) {
      t.dispose();
    }
    super.dispose();
  }

  /// Period is a pair (both or neither) and To must be after From.
  String? validateFrom(DateTime? d) {
    if (d == null && to != null)
      return 'Enter the From date for this policy period';
    return null;
  }

  String? validateTo(DateTime? d) {
    if (d == null && from != null)
      return 'Enter the To date for this policy period';
    if (d != null && from != null && !d.isAfter(from!))
      return 'To date must be after the From date';
    return null;
  }

  Future<void> save() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (!(formKey.currentState?.validate() ?? false)) {
      AppToast.error(
        context,
        'Please fix the highlighted fields',
        title: 'Check details',
      );
      return;
    }
    p
      ..policyHolderName = holder.text.trim()
      ..policyNumber = number.text.trim().toUpperCase()
      ..policyType = policyType
      ..insuranceProvider = provider
      ..premiumAmount = premium.text.trim()
      ..periodFrom = apiDate(from)
      ..periodTo = apiDate(to)
      ..contactPerson = contact.text.trim()
      ..coverageDetails = coverage.text.trim()
      ..claimHistory = claims.text.trim();
    setState(() => saving = true);
    try {
      final sent = await PartySectionRepository.instance.saveInsurancePolicy(
        widget.party.id ?? '',
        p,
        original: original,
      );
      if (!mounted) return;
      if (!sent) {
        AppToast.info(context, 'Nothing changed.', title: 'No changes');
        Navigator.pop(context, false);
        return;
      }
      AppToast.success(context, 'Policy ${p.policyNumber} saved');
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted)
        AppToast.error(context, e.message, title: "Couldn't save policy");
    } catch (_) {
      if (mounted) AppToast.error(context, 'Something went wrong');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SectionFormScaffold(
      title: widget.policy == null ? 'New policy' : 'Edit policy',
      subtitle: widget.party.displayName,
      formKey: formKey,
      saving: saving,
      onSave: save,
      saveLabel: 'Save policy',
      cards: [
        FormSectionCard(
          title: 'Policy',
          icon: Icons.verified_user_outlined,
          children: [
            AppTextField(
              controller: holder,
              label: 'Policy Holder Name',
              isRequired: true,
              validator: (v) => (v ?? '').trim().isEmpty
                  ? 'Policy holder name is required'
                  : null,
            ),
            AppTextField(
              controller: number,
              label: 'Policy Number',
              isRequired: true,
              hint: 'e.g. P/211117/01/2023/012345',
              maxLength: 30,
              validator: (v) {
                final s = (v ?? '').trim().toUpperCase();
                if (s.isEmpty) return 'Policy number is required';
                return PartyRules.policyNumber.hasMatch(s)
                    ? null
                    : PartyRules.policyNumberMessage;
              },
            ),
            FieldPair(
              AppDropdownField<String>(
                label: 'Policy Type',
                value: policyType.isEmpty ? null : policyType,
                options: PartyRules.withSaved(
                  PartyRules.policyTypes,
                  policyType,
                  'Other',
                ),
                onChanged: (v) => setState(() => policyType = v ?? ''),
              ),
              AppDropdownField<String>(
                label: 'Provider',
                value: provider.isEmpty ? null : provider,
                options: PartyRules.withSaved(
                  PartyRules.insuranceProviders,
                  provider,
                  'Other provider',
                ),
                onChanged: (v) => setState(() => provider = v ?? ''),
              ),
            ),
            FieldPair(
              DatePickerTextField(
                label: 'Period From',
                value: from,
                firstDate: DateTime(1900),
                lastDate: to ?? DateTime(2100),
                onChanged: (d) => setState(() => from = d),
                validator: validateFrom,
              ),
              DatePickerTextField(
                label: 'Period To',
                value: to,
                firstDate: from ?? DateTime(1900),
                lastDate: DateTime(2100),
                onChanged: (d) => setState(() => to = d),
                validator: validateTo,
              ),
            ),
            AppTextField(
              controller: premium,
              label: 'Premium Amount',
              type: FieldType.amount,
              validator: (v) => PartyRules.amountOptional(v),
            ),
          ],
        ),
        FormSectionCard(
          title: 'More details',
          subtitle: 'Optional',
          icon: Icons.notes_rounded,
          children: [
            AppTextField(controller: contact, label: 'Contact Person'),
            AppTextField(
              controller: coverage,
              label: 'Coverage Details',
              type: FieldType.multiline,
            ),
            AppTextField(
              controller: claims,
              label: 'Claim History',
              type: FieldType.multiline,
            ),
          ],
        ),
      ],
    );
  }
}
