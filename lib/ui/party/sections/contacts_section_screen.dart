import 'package:flutter/material.dart';
import 'package:pos_billing/components/animation_components/slide_page_route.dart';
import 'package:pos_billing/components/common/info_chip.dart';
import 'package:pos_billing/components/form_components/form_section_card.dart';
import 'package:pos_billing/components/party_section/pincode_lookup_mixin.dart';
import 'package:pos_billing/components/party_section/record_list_screen.dart';
import 'package:pos_billing/components/party_section/section_form_scaffold.dart';
import 'package:pos_billing/components/text_field_components/app_text_field.dart';
import 'package:pos_billing/components/toast/app_toast.dart';
import 'package:pos_billing/helper/party_section_rules.dart';
import 'package:pos_billing/models/party/party_list_model.dart';
import 'package:pos_billing/models/party/party_section.dart';
import 'package:pos_billing/models/party/party_section_models.dart';
import 'package:pos_billing/repository/billing_repository.dart';
import 'package:pos_billing/repository/party_section_repository.dart';

/// Contacts – people to reach at this party (/parties/:id/contact-persons).
class ContactsSectionScreen extends StatelessWidget {
  final PartyListModel party;

  const ContactsSectionScreen({super.key, required this.party});

  @override
  Widget build(BuildContext context) {
    final repo = PartySectionRepository.instance;
    final id = party.id ?? '';
    return RecordListScreen<ContactPersonModel>(
      section: PartySection.contacts,
      party: party,
      addLabel: 'Add contact',
      emptyMessage:
          'Add the people you deal with at this party – name, phone, email and address.',
      load: () => repo.contacts(id),
      card: (c) => RecordCardData(
        title: c.name.isEmpty ? 'Contact' : c.name,
        subtitle: c.designation,
        lines: [
          [c.phone, c.email].where((e) => e.isNotEmpty).join('  ·  '),
          c.addressLine,
        ],
        isDefault: c.isDefault,
        chips: [
          if (c.hasAddress)
            const InfoChip(label: 'Address', icon: Icons.location_on_outlined),
        ],
      ),
      isDefault: (c) => c.isDefault,
      openForm: (ctx, c, all) => Navigator.push<bool>(
        ctx,
        SlidePageRoute(
          page: ContactFormScreen(party: party, contact: c, all: all),
        ),
      ),
      delete: (c) => repo.deleteContact(id, c),
      setDefault: (c, all) => repo.setDefaultContact(id, c, all),
    );
  }
}

class ContactFormScreen extends StatefulWidget {
  final PartyListModel party;
  final ContactPersonModel? contact;
  final List<ContactPersonModel> all;

  const ContactFormScreen({
    super.key,
    required this.party,
    required this.contact,
    required this.all,
  });

  @override
  State<ContactFormScreen> createState() => _ContactFormScreenState();
}

class _ContactFormScreenState extends State<ContactFormScreen>
    with PincodeLookupMixin {
  final formKey = GlobalKey<FormState>();
  late final ContactPersonModel c =
      widget.contact ?? ContactPersonModel(isDefault: widget.all.isEmpty);
  late final name = TextEditingController(text: c.name);
  late final designation = TextEditingController(text: c.designation);
  late final phone = TextEditingController(text: c.phone);
  late final email = TextEditingController(text: c.email);
  late final pincode = TextEditingController(text: c.pincode);
  late final address = TextEditingController(text: c.address);
  late final city = TextEditingController(text: c.city);
  late final district = TextEditingController(text: c.district);
  late final state = TextEditingController(text: c.state);
  late final country = TextEditingController(text: c.country);
  late bool isDefault = c.isDefault;
  bool saving = false;

  /// What the record looked like when the form opened – only changes are sent.
  Map<String, dynamic>? original;
  Map<String, dynamic>? originalAddress;

  @override
  void initState() {
    super.initState();
    final o = widget.contact;
    if (o != null) {
      original = o.toPayload(addressId: o.addressId);
      if (o.addressId.isNotEmpty) originalAddress = o.addressPayload();
    }
  }

  @override
  void dispose() {
    for (final t in [
      name,
      designation,
      phone,
      email,
      pincode,
      address,
      city,
      district,
      state,
      country,
    ]) {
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
    c
      ..name = name.text.trim()
      ..designation = designation.text.trim()
      ..phone = phone.text.trim()
      ..email = email.text.trim()
      ..pincode = pincode.text.trim()
      ..address = address.text.trim()
      ..city = city.text.trim()
      ..district = district.text.trim()
      ..state = state.text.trim()
      ..country = country.text.trim()
      ..isDefault = isDefault;
    setState(() => saving = true);
    try {
      final sent = await PartySectionRepository.instance.saveContact(
        widget.party.id ?? '',
        c,
        widget.all,
        original: original,
        originalAddress: originalAddress,
      );
      if (!mounted) return;
      if (!sent) {
        AppToast.info(context, 'Nothing changed.', title: 'No changes');
        Navigator.pop(context, false);
        return;
      }
      AppToast.success(context, '${c.name} saved');
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted)
        AppToast.error(context, e.message, title: "Couldn't save contact");
    } catch (_) {
      if (mounted) AppToast.error(context, 'Something went wrong');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SectionFormScaffold(
      title: widget.contact == null ? 'New contact' : 'Edit contact',
      subtitle: widget.party.displayName,
      formKey: formKey,
      saving: saving,
      onSave: save,
      saveLabel: 'Save contact',
      cards: [
        FormSectionCard(
          title: 'Contact person',
          subtitle: 'Who to reach at this party',
          icon: Icons.person_outline_rounded,
          children: [
            AppTextField(
              controller: name,
              label: 'Full Name',
              type: FieldType.name,
              isRequired: true,
              validator: (v) => PartyRules.requiredName(v, 'Full name'),
            ),
            AppTextField(
              controller: designation,
              label: 'Designation',
              hint: 'e.g. Purchase manager',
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
            DefaultToggle(
              value: isDefault,
              onChanged: (v) => setState(() => isDefault = v),
              hint: 'Main contact for this party',
            ),
          ],
        ),
        FormSectionCard(
          title: 'Address',
          subtitle:
              'Optional – City, District, State and Country fill in from the pincode',
          icon: Icons.location_on_outlined,
          children: [
            AppTextField(
              controller: pincode,
              label: 'Pincode',
              type: FieldType.pincode,
              isLoading: pinLoading,
              isVerified: pinVerified,
              errorText: pinError,
              onChanged: (v) => onPincodeChanged(v, (info) {
                city.text = info?.city ?? '';
                district.text = info?.district ?? '';
                state.text = info?.state ?? '';
                country.text = info?.country ?? '';
              }),
            ),
            AppTextField(
              controller: address,
              label: 'Address',
              type: FieldType.multiline,
              hint: 'House / street / area',
            ),
            FieldPair(
              AppTextField(
                controller: city,
                label: 'City',
                type: FieldType.locked,
              ),
              AppTextField(
                controller: district,
                label: 'District',
                type: FieldType.locked,
              ),
            ),
            FieldPair(
              AppTextField(
                controller: state,
                label: 'State',
                type: FieldType.locked,
              ),
              AppTextField(
                controller: country,
                label: 'Country',
                type: FieldType.locked,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
