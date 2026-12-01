import 'package:flutter/material.dart';
import 'package:pos_billing/components/checkbox_components/checkbox_group_field.dart';
import 'package:pos_billing/components/dropdown_components/app_dropdown_field.dart';
import 'package:pos_billing/components/dropdown_components/multi_select_dropdown_field.dart';
import 'package:pos_billing/components/form_components/form_section_card.dart';
import 'package:pos_billing/components/text_field_components/app_text_field.dart';
import 'package:pos_billing/components/text_field_components/date_picker_text_field.dart';
import 'package:pos_billing/helper/party_form_options.dart';
import 'package:pos_billing/helper/validators.dart';
import 'package:pos_billing/models/party/party_form_data.dart';

/// General Info → Core Information card.
class CoreInformationSection extends StatelessWidget {
  final PartyFormData data;
  final ValueChanged<String> onPartyTypeChanged;
  final VoidCallback onChanged; // parent calls setState

  const CoreInformationSection({
    super.key,
    required this.data,
    required this.onPartyTypeChanged,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return FormSectionCard(
      title: 'Core Information',
      subtitle: 'Essential details about the party',
      icon: Icons.description_outlined,
      children: [
        AppTextField(
          controller: data.fullNameController,
          label: 'Full Name',
          type: FieldType.name,
          isRequired: true,
        ),
        AppDropdownField<String>(
          label: 'Party Type',
          value: data.partyType,
          options: PartyFormOptions.partyTypes,
          isRequired: true,
          onChanged: (v) {
            if (v != null) onPartyTypeChanged(v);
          },
        ),
        AppTextField(
          controller: data.phoneController,
          label: 'Phone',
          type: FieldType.phone,
          isRequired: true,
        ),
        AppTextField(
          controller: data.emailController,
          label: 'Email Address',
          type: FieldType.email,
        ),
        if (data.isIndividual)
          DatePickerTextField(
            label: 'Date of Birth',
            value: data.dateOfBirth,
            lastDate: DateTime.now(),
            validator: (v) => Validators.pastDate(v, fieldName: 'Date of birth'),
            onChanged: (v) {
              data.dateOfBirth = v;
              onChanged();
            },
          ),
        AppDropdownField<String>(
          label: 'Group ID',
          value: data.groupId,
          options: PartyFormOptions.groupIds,
          onChanged: (v) {
            data.groupId = v;
            onChanged();
          },
        ),
        AppDropdownField<String>(
          label: 'Party Category',
          value: data.partyCategory,
          options: PartyFormOptions.partyCategories,
          onChanged: (v) {
            data.partyCategory = v;
            onChanged();
          },
        ),
        CheckboxGroupField(
          label: 'Business Associations',
          options: PartyFormOptions.businessAssociations,
          selected: data.businessAssociations,
          onChanged: (v) {
            data.businessAssociations = v;
            if (!data.isVendor) data.vendorFor = {};
            onChanged();
          },
        ),
        // Only needed when the party is a vendor
        if (data.isVendor)
          MultiSelectDropdownField<String>(
            label: 'Is Vendor For',
            hint: 'Type a warehouse code',
            options: PartyFormOptions.warehouses,
            selected: data.vendorFor,
            isRequired: true,
            onChanged: (v) {
              data.vendorFor = v;
              onChanged();
            },
          ),
      ],
    );
  }
}
