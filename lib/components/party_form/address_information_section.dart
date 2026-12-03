import 'package:flutter/material.dart';
import 'package:pos_billing/components/form_components/form_section_card.dart';
import 'package:pos_billing/components/text_field_components/app_text_field.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/models/party/party_form_data.dart';

/// General Info → Address card. Pincode comes first; State/City/Region are
/// locked and filled from the pincode API, Area is pre-filled but editable.
class AddressInformationSection extends StatelessWidget {
  final PartyFormData data;
  final bool isPincodeLoading;
  final bool isPincodeVerified;
  final String? pincodeError;
  final ValueChanged<String> onPincodeChanged;

  const AddressInformationSection({
    super.key,
    required this.data,
    required this.isPincodeLoading,
    required this.isPincodeVerified,
    required this.onPincodeChanged,
    this.pincodeError,
  });

  @override
  Widget build(BuildContext context) {
    return FormSectionCard(
      title: 'Address',
      subtitle: 'Enter pincode to auto-fill the location',
      icon: Icons.location_on_outlined,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppTextField(
              controller: data.pincodeController,
              label: 'Pincode',
              type: FieldType.pincode,
              isLoading: isPincodeLoading,
              isVerified: isPincodeVerified,
              errorText: pincodeError,
              onChanged: onPincodeChanged,
            ),
            AppSpacing.gapXs,
            const Text(
              'Region, State and City come from the pincode (locked). Area is pre-filled and editable.',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.iconDefault,
                height: 1.4,
              ),
            ),
          ],
        ),
        AppTextField(
          controller: data.areaController,
          label: 'Area',
          hint: 'Enter area / locality',
          suggestions: data.areaSuggestions,
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AppTextField(
                controller: data.stateController,
                label: 'State',
                type: FieldType.locked,
              ),
            ),
            AppSpacing.gapSm,
            Expanded(
              child: AppTextField(
                controller: data.cityController,
                label: 'City',
                type: FieldType.locked,
              ),
            ),
          ],
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AppTextField(
                controller: data.regionController,
                label: 'Region',
                type: FieldType.locked,
              ),
            ),
            AppSpacing.gapSm,
            Expanded(
              child: AppTextField(
                controller: data.latitudeController,
                label: 'Latitude',
                type: FieldType.latitude,
              ),
            ),
          ],
        ),
        AppTextField(
          controller: data.addressController,
          type: FieldType.multiline,
          label: 'Address (max 250 characters)',
          hint: 'Enter address',
        ),
      ],
    );
  }
}
