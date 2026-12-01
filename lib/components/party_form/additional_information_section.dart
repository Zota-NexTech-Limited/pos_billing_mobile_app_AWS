import 'package:flutter/material.dart';
import 'package:pos_billing/components/dropdown_components/app_dropdown_field.dart';
import 'package:pos_billing/components/form_components/form_section_card.dart';
import 'package:pos_billing/components/text_field_components/app_text_field.dart';
import 'package:pos_billing/helper/party_form_options.dart';
import 'package:pos_billing/models/party/party_form_data.dart';

/// General Info → Additional Information card (tax, payment, shipping).
class AdditionalInformationSection extends StatelessWidget {
  final PartyFormData data;
  final VoidCallback onChanged;

  const AdditionalInformationSection({super.key, required this.data, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return FormSectionCard(
      title: 'Additional Information',
      subtitle: 'Tax, payment and shipping preferences',
      icon: Icons.receipt_long_outlined,
      children: [
        AppDropdownField<String>(
          label: 'Acquired Source',
          value: data.acquiredSource,
          options: PartyFormOptions.acquiredSources,
          onChanged: (v) {
            data.acquiredSource = v;
            onChanged();
          },
        ),
        AppTextField(
          controller: data.balanceController,
          label: 'Balance',
          type: FieldType.amount,
        ),
        AppDropdownField<String>(
          label: 'GST Registration Type',
          value: data.gstRegistrationType,
          options: PartyFormOptions.gstRegistrationTypes,
          onChanged: (v) {
            data.gstRegistrationType = v ?? 'unregistered';
            onChanged();
          },
        ),
        AppTextField(
          controller: data.panController,
          label: 'PAN Number',
          type: FieldType.pan,
          onChanged: (_) => onChanged(),
        ),
        // GST becomes required when the party is GST-registered
        AppTextField(
          controller: data.gstController,
          label: 'GST Number',
          type: FieldType.gst,
          panValue: data.panController.text,
          isRequired: data.isGstRegistered,
        ),
        AppDropdownField<String>(
          label: 'Payment Terms',
          value: data.paymentTerms,
          options: PartyFormOptions.paymentTerms,
          onChanged: (v) {
            data.paymentTerms = v;
            onChanged();
          },
        ),
        AppDropdownField<String>(
          label: 'Shipping Method',
          value: data.shippingMethod,
          options: PartyFormOptions.shippingMethods,
          onChanged: (v) {
            data.shippingMethod = v;
            onChanged();
          },
        ),
        AppDropdownField<String>(
          label: 'Sector',
          value: data.sector,
          options: PartyFormOptions.sectors,
          onChanged: (v) {
            data.sector = v;
            onChanged();
          },
        ),
      ],
    );
  }
}
