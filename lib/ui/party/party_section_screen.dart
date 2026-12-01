import 'package:flutter/material.dart';
import 'package:pos_billing/components/app_bars/app_header_bar.dart';
import 'package:pos_billing/components/common/app_state_view.dart';
import 'package:pos_billing/components/form_components/form_submit_bar.dart';
import 'package:pos_billing/components/toast/app_toast.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/models/party/party_list_model.dart';
import 'package:pos_billing/models/party/party_section.dart';

/// Placeholder for sections whose APIs are not integrated yet
/// (Contacts, Banking, Payment, Accounting, Address, Patient, Family, Insurance).
///
/// Replace per section with its own screen + bloc. When it saves, pop with
/// the new [PartySectionStatus] so Party Details updates the tick / count:
///   Navigator.pop(context, PartySectionStatus(recordCount: contacts.length));
class PartySectionScreen extends StatelessWidget {
  final PartySection section;
  final PartyListModel party;

  const PartySectionScreen({super.key, required this.section, required this.party});

  @override
  Widget build(BuildContext context) {
    final actionLabel = section.hasMultipleRecords ? 'Add ${section.label}' : 'Fill ${section.label}';
    return Scaffold(
      backgroundColor: COLORS.background,
      body: Column(
        children: [
          AppHeaderBar(
            title: section.label,
            subtitle: party.displayName,
            onBack: () => Navigator.pop(context),
          ),
          Expanded(
            child: AppStateView(
              icon: section.icon,
              title: section.hasMultipleRecords ? 'No ${section.label.toLowerCase()} yet' : section.label,
              message: '${section.description}.\nThis section will be connected to its API soon.',
            ),
          ),
        ],
      ),
      bottomNavigationBar: FormSubmitBar(
        label: actionLabel,
        icon: Icons.add_rounded,
        onPressed: () => AppToast.info(context, 'This section will be connected to its API soon.', title: actionLabel),
      ),
    );
  }
}
