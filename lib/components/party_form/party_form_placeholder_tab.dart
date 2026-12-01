import 'package:flutter/material.dart';
import 'package:pos_billing/components/common/app_state_view.dart';

/// Temporary content for tabs whose fields are not designed yet.
class PartyFormPlaceholderTab extends StatelessWidget {
  final String title;
  final IconData icon;

  const PartyFormPlaceholderTab({super.key, required this.title, required this.icon});

  @override
  Widget build(BuildContext context) {
    return AppStateView(
      icon: icon,
      title: title,
      message: 'Fields for this section will be added soon.',
    );
  }
}
