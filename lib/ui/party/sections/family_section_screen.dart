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
import 'package:pos_billing/helper/date_helper.dart';
import 'package:pos_billing/helper/party_section_rules.dart';
import 'package:pos_billing/models/party/party_list_model.dart';
import 'package:pos_billing/models/party/party_section.dart';
import 'package:pos_billing/models/party/party_section_models.dart';
import 'package:pos_billing/repository/billing_repository.dart';
import 'package:pos_billing/repository/party_section_repository.dart';

/// Family Info – family members linked to an individual party (/parties/:id/family-members).
class FamilySectionScreen extends StatelessWidget {
  final PartyListModel party;

  const FamilySectionScreen({super.key, required this.party});

  @override
  Widget build(BuildContext context) {
    final repo = PartySectionRepository.instance;
    final id = party.id ?? '';
    return RecordListScreen<FamilyMemberModel>(
      section: PartySection.familyInfo,
      party: party,
      addLabel: 'Add family member',
      emptyMessage:
          'Add family members who buy on this account or are linked to it.',
      load: () => repo.familyMembers(id),
      card: (m) => RecordCardData(
        title: m.fullName.isEmpty ? 'Family member' : m.fullName,
        subtitle: m.relationship.isEmpty
            ? null
            : PartyRules.labelOf(PartyRules.relationships, m.relationship),
        lines: [
          [m.phone, m.email].where((e) => e.isNotEmpty).join('  ·  '),
          m.address,
        ],
        isDefault: m.isDefault,
        chips: [
          if (m.dobDate != null)
            InfoChip(
              label: 'DOB ${DateHelper.format(m.dobDate)}',
              icon: Icons.cake_outlined,
            ),
        ],
      ),
      isDefault: (m) => m.isDefault,
      openForm: (ctx, m, all) => Navigator.push<bool>(
        ctx,
        SlidePageRoute(
          page: FamilyFormScreen(party: party, member: m, all: all),
        ),
      ),
      delete: (m) => repo.deleteFamilyMember(id, m.id),
      setDefault: (m, all) => repo.setDefaultFamilyMember(id, m, all),
    );
  }
}

class FamilyFormScreen extends StatefulWidget {
  final PartyListModel party;
  final FamilyMemberModel? member;
  final List<FamilyMemberModel> all;

  const FamilyFormScreen({
    super.key,
    required this.party,
    required this.member,
    required this.all,
  });

  @override
  State<FamilyFormScreen> createState() => _FamilyFormScreenState();
}

class _FamilyFormScreenState extends State<FamilyFormScreen> {
  final formKey = GlobalKey<FormState>();
  late final FamilyMemberModel m = widget.member ?? FamilyMemberModel();
  late final name = TextEditingController(text: m.fullName);
  late final phone = TextEditingController(text: m.phone);
  late final email = TextEditingController(text: m.email);
  late final address = TextEditingController(text: m.address);
  late String relationship = m.relationship;
  late DateTime? dob = m.dobDate;
  late bool isDefault = m.isDefault;
  bool saving = false;

  /// What the record looked like when the form opened – only changes are sent.
  Map<String, dynamic>? original;

  @override
  void initState() {
    super.initState();
    original = widget.member?.toPayload();
  }

  @override
  void dispose() {
    for (final t in [name, phone, email, address]) {
      t.dispose();
    }
    super.dispose();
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
    m
      ..fullName = name.text.trim()
      ..relationship = relationship
      ..dob = apiDate(dob)
      ..phone = phone.text.trim()
      ..email = email.text.trim()
      ..address = address.text.trim()
      ..isDefault = isDefault;
    setState(() => saving = true);
    try {
      final sent = await PartySectionRepository.instance.saveFamilyMember(
        widget.party.id ?? '',
        m,
        widget.all,
        original: original,
      );
      if (!mounted) return;
      if (!sent) {
        AppToast.info(context, 'Nothing changed.', title: 'No changes');
        Navigator.pop(context, false);
        return;
      }
      AppToast.success(context, '${m.fullName} saved');
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted)
        AppToast.error(
          context,
          e.message,
          title: "Couldn't save family member",
        );
    } catch (_) {
      if (mounted) AppToast.error(context, 'Something went wrong');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SectionFormScaffold(
      title: widget.member == null ? 'New family member' : 'Edit family member',
      subtitle: widget.party.displayName,
      formKey: formKey,
      saving: saving,
      onSave: save,
      saveLabel: 'Save family member',
      cards: [
        FormSectionCard(
          title: 'Family member',
          icon: Icons.family_restroom_outlined,
          children: [
            AppTextField(
              controller: name,
              label: 'Full Name',
              type: FieldType.name,
              isRequired: true,
              validator: (v) => PartyRules.requiredName(v, 'Full name'),
            ),
            FieldPair(
              AppDropdownField<String>(
                label: 'Relationship',
                value: relationship.isEmpty ? null : relationship,
                options: PartyRules.relationships,
                onChanged: (v) => setState(() => relationship = v ?? ''),
              ),
              DatePickerTextField(
                label: 'Date of Birth',
                value: dob,
                lastDate: DateTime.now(),
                onChanged: (d) => setState(() => dob = d),
                validator: (d) => d != null && d.isAfter(DateTime.now())
                    ? 'Date of birth cannot be in the future'
                    : null,
              ),
            ),
            AppTextField(
              controller: phone,
              label: 'Phone',
              type: FieldType.phone,
              validator: PartyRules.phoneOptional,
            ),
            AppTextField(
              controller: email,
              label: 'Email',
              type: FieldType.email,
              validator: PartyRules.emailOptional,
            ),
            AppTextField(
              controller: address,
              label: 'Address',
              type: FieldType.multiline,
            ),
            DefaultToggle(
              value: isDefault,
              onChanged: (v) => setState(() => isDefault = v),
              hint: 'Primary family member',
            ),
          ],
        ),
      ],
    );
  }
}
