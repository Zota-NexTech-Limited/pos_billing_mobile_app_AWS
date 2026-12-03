import 'package:flutter/material.dart';
import 'package:pos_billing/components/animation_components/slide_page_route.dart';
import 'package:pos_billing/components/common/info_chip.dart';
import 'package:pos_billing/components/form_components/form_section_card.dart';
import 'package:pos_billing/components/party_section/pincode_lookup_mixin.dart';
import 'package:pos_billing/components/party_section/record_list_screen.dart';
import 'package:pos_billing/components/party_section/section_form_scaffold.dart';
import 'package:pos_billing/components/text_field_components/app_text_field.dart';
import 'package:pos_billing/components/toast/app_toast.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/helper/party_section_rules.dart';
import 'package:pos_billing/models/party/party_list_model.dart';
import 'package:pos_billing/models/party/party_section.dart';
import 'package:pos_billing/models/party/party_section_models.dart';
import 'package:pos_billing/repository/billing_repository.dart';
import 'package:pos_billing/repository/party_section_repository.dart';

/// Address – Pay To (billing) and Ship To (shipping) addresses (/parties/:id/addresses).
class AddressSectionScreen extends StatelessWidget {
  final PartyListModel party;

  const AddressSectionScreen({super.key, required this.party});

  @override
  Widget build(BuildContext context) {
    final repo = PartySectionRepository.instance;
    final id = party.id ?? '';
    return RecordListScreen<PartyAddressFullModel>(
      section: PartySection.address,
      party: party,
      addLabel: 'Add address',
      emptyMessage:
          'Add the billing (Pay To) and shipping (Ship To) addresses of this party.',
      load: () async {
        final list = await repo.addresses(id);
        // Pay To first, default first
        list.sort((a, b) {
          if (a.isBilling != b.isBilling) return a.isBilling ? -1 : 1;
          if (a.isDefault != b.isDefault) return a.isDefault ? -1 : 1;
          return 0;
        });
        return list;
      },
      groupOf: (a) => a.isBilling ? 'Pay To · Billing' : 'Ship To · Shipping',
      card: (a) => RecordCardData(
        title: a.label.isNotEmpty
            ? a.label
            : (a.isBilling ? 'Billing address' : 'Shipping address'),
        lines: [
          a.fullAddress,
          [
            if (a.gstin.isNotEmpty) 'GSTIN ${a.gstin}',
            if (a.pan.isNotEmpty) 'PAN ${a.pan}',
          ].join('  ·  '),
        ],
        isDefault: a.isDefault,
        chips: [
          if (a.fssaiNo.isNotEmpty)
            const InfoChip(label: 'FSSAI', style: InfoChipStyle.tertiary),
          if ([a.dl20b, a.dl21b, a.dl21c, a.dl21f].any((d) => d.isNotEmpty))
            const InfoChip(
              label: 'Drug licence',
              style: InfoChipStyle.tertiary,
            ),
        ],
      ),
      isDefault: (a) => a.isDefault,
      openForm: (ctx, a, all) => Navigator.push<bool>(
        ctx,
        SlidePageRoute(
          page: AddressFormScreen(party: party, address: a, all: all),
        ),
      ),
      delete: (a) => repo.deleteAddress(id, a.id),
      setDefault: (a, all) => repo.setDefaultAddress(id, a, all),
    );
  }
}

class AddressFormScreen extends StatefulWidget {
  final PartyListModel party;
  final PartyAddressFullModel? address;
  final List<PartyAddressFullModel> all;

  const AddressFormScreen({
    super.key,
    required this.party,
    required this.address,
    required this.all,
  });

  @override
  State<AddressFormScreen> createState() => _AddressFormScreenState();
}

class _AddressFormScreenState extends State<AddressFormScreen>
    with PincodeLookupMixin {
  final formKey = GlobalKey<FormState>();
  // a new address starts with the party's PAN / GSTIN (same as the web "Add Ship To")
  late final PartyAddressFullModel a =
      widget.address ??
      PartyAddressFullModel(
        addressType: widget.all.any((x) => x.isBilling)
            ? 'shipping'
            : 'billing',
        pan: widget.party.pan ?? '',
        gstin: widget.party.gstin ?? '',
      );
  late String type = a.addressType;
  late bool isDefault =
      a.isDefault ||
      (widget.address == null &&
          !widget.all.any((x) => x.addressType == a.addressType));
  late final label = TextEditingController(text: a.label);
  late final pincode = TextEditingController(text: a.pincode);
  late final street = TextEditingController(text: a.street);
  late final area = TextEditingController(text: a.area);
  late final landmark = TextEditingController(text: a.landmark);
  late final town = TextEditingController(text: a.townOrVillage);
  late final city = TextEditingController(text: a.city);
  late final district = TextEditingController(text: a.district);
  late final stateName = TextEditingController(text: a.state);
  late final country = TextEditingController(text: a.country);
  late final gstin = TextEditingController(text: a.gstin);
  late final pan = TextEditingController(text: a.pan);
  late final fssai = TextEditingController(text: a.fssaiNo);
  late final dl20b = TextEditingController(text: a.dl20b);
  late final dl21b = TextEditingController(text: a.dl21b);
  late final dl21c = TextEditingController(text: a.dl21c);
  late final dl21f = TextEditingController(text: a.dl21f);
  List<String> localities = [];
  bool saving = false;

  /// What the record looked like when the form opened – only changes are sent.
  late final Map<String, dynamic>? original = widget.address?.toPayload();

  @override
  void initState() {
    super.initState();
    original; // capture now, before anything is edited
  }

  List<TextEditingController> get _all => [
    label,
    pincode,
    street,
    area,
    landmark,
    town,
    city,
    district,
    stateName,
    country,
    gstin,
    pan,
    fssai,
    dl20b,
    dl21b,
    dl21c,
    dl21f,
  ];

  @override
  void dispose() {
    for (final t in _all) {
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
    final edited = PartyAddressFullModel(
      id: a.id,
      addressType: type,
      label: label.text.trim(),
      street: street.text.trim(),
      area: area.text.trim(),
      landmark: landmark.text.trim(),
      townOrVillage: town.text.trim(),
      city: city.text.trim(),
      district: district.text.trim(),
      state: stateName.text.trim(),
      country: country.text.trim(),
      pincode: pincode.text.trim(),
      gstin: gstin.text.trim().toUpperCase(),
      pan: pan.text.trim().toUpperCase(),
      fssaiNo: fssai.text.trim(),
      dl20b: dl20b.text.trim(),
      dl21b: dl21b.text.trim(),
      dl21c: dl21c.text.trim(),
      dl21f: dl21f.text.trim(),
      isDefault: isDefault,
    );
    // no two addresses of one type may be the same place
    final dup = widget.all.where(
      (x) =>
          x.id != edited.id &&
          x.addressType == edited.addressType &&
          x.placeKey == edited.placeKey,
    );
    if (dup.isNotEmpty) {
      AppToast.error(
        context,
        'This ${type == 'billing' ? 'billing' : 'shipping'} address is already saved.',
        title: 'Duplicate address',
      );
      return;
    }
    setState(() => saving = true);
    try {
      final sent = await PartySectionRepository.instance.saveAddress(
        widget.party.id ?? '',
        edited,
        widget.all,
        original: original,
      );
      if (!mounted) return;
      if (!sent) {
        AppToast.info(context, 'Nothing changed.', title: 'No changes');
        Navigator.pop(context, false);
        return;
      }
      AppToast.success(context, 'Address saved');
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted)
        AppToast.error(context, e.message, title: "Couldn't save address");
    } catch (_) {
      if (mounted) AppToast.error(context, 'Something went wrong');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SectionFormScaffold(
      title: widget.address == null ? 'New address' : 'Edit address',
      subtitle: widget.party.displayName,
      formKey: formKey,
      saving: saving,
      onSave: save,
      saveLabel: 'Save address',
      cards: [
        FormSectionCard(
          title: 'Address',
          subtitle:
              'City, District, State and Country fill in from the pincode',
          icon: Icons.location_on_outlined,
          children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'billing',
                  label: Text('Pay To'),
                  icon: Icon(Icons.receipt_long_rounded),
                ),
                ButtonSegment(
                  value: 'shipping',
                  label: Text('Ship To'),
                  icon: Icon(Icons.local_shipping_outlined),
                ),
              ],
              selected: {type},
              showSelectedIcon: false,
              onSelectionChanged: (s) => setState(() => type = s.first),
              style: ButtonStyle(
                backgroundColor: WidgetStateProperty.resolveWith(
                  (st) => st.contains(WidgetState.selected)
                      ? AppColors.accentLight
                      : AppColors.cardBackground,
                ),
                foregroundColor: WidgetStateProperty.resolveWith(
                  (st) => st.contains(WidgetState.selected)
                      ? AppColors.primary
                      : AppColors.textPrimary,
                ),
                side: const WidgetStatePropertyAll(
                  BorderSide(color: AppColors.border),
                ),
              ),
            ),
            AppTextField(
              controller: label,
              label: 'Company / Label',
              hint: 'e.g. Main store, Warehouse',
            ),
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
                stateName.text = info?.state ?? '';
                country.text = info?.country ?? '';
                localities = info?.localities ?? [];
                if (info != null &&
                    area.text.trim().isEmpty &&
                    localities.isNotEmpty)
                  area.text = localities.first;
              }),
            ),
            AppTextField(
              controller: street,
              label: 'Street Address',
              isRequired: true,
              hint: 'Building / street',
            ),
            FieldPair(
              AppTextField(
                controller: area,
                label: 'Area',
                suggestions: localities,
              ),
              AppTextField(controller: landmark, label: 'Landmark'),
            ),
            AppTextField(controller: town, label: 'Town / Village'),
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
                controller: stateName,
                label: 'State',
                type: FieldType.locked,
              ),
              AppTextField(
                controller: country,
                label: 'Country',
                type: FieldType.locked,
              ),
            ),
            DefaultToggle(
              value: isDefault,
              onChanged: (v) => setState(() => isDefault = v),
              hint:
                  'Default ${type == 'billing' ? 'Pay To' : 'Ship To'} address',
            ),
          ],
        ),
        FormSectionCard(
          title: 'Tax & licences',
          subtitle: 'Optional',
          icon: Icons.badge_outlined,
          children: [
            AppTextField(
              controller: pan,
              label: 'PAN Number',
              type: FieldType.pan,
              onChanged: (_) => setState(() {}),
            ),
            AppTextField(
              controller: gstin,
              label: 'GST Number',
              type: FieldType.gst,
              panValue: pan.text,
            ),
            AppTextField(
              controller: fssai,
              label: 'FSSAI Number',
              type: FieldType.pincode, // digits only
              maxLength: 14,
              hint: '14 digits',
              prefix: const Icon(
                Icons.restaurant_outlined,
                size: 20,
                color: AppColors.inputPrefixIcon,
              ),
              validator: (v) => PartyRules.check(
                v,
                PartyRules.fssai,
                'FSSAI number must be 14 digits',
              ),
            ),
            FieldPair(
              AppTextField(
                controller: dl20b,
                label: 'DL No. 20/20B',
                hint: 'Drug licence',
              ),
              AppTextField(
                controller: dl21b,
                label: 'DL No. 21/21B',
                hint: 'Drug licence',
              ),
            ),
            FieldPair(
              AppTextField(
                controller: dl21c,
                label: 'DL No. 21C',
                hint: 'Drug licence',
              ),
              AppTextField(
                controller: dl21f,
                label: 'DL No. 21F',
                hint: 'Drug licence',
              ),
            ),
          ],
        ),
      ],
    );
  }
}
