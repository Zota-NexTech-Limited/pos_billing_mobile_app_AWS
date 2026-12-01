import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pos_billing/bloc/address/get_address_by_pin_code_bloc/get_address_by_pin_code_bloc.dart';
import 'package:pos_billing/bloc/party/party_bloc/party_bloc.dart';
import 'package:pos_billing/bloc/warehouse/get_warehouse_by_id_bloc/get_warehouse_by_id_bloc.dart';
import 'package:pos_billing/components/app_bars/app_header_bar.dart';
import 'package:pos_billing/components/app_bars/header_action_button.dart';
import 'package:pos_billing/components/common/group_label.dart';
import 'package:pos_billing/components/common/success_banner.dart';
import 'package:pos_billing/components/form_components/form_submit_bar.dart';
import 'package:pos_billing/components/party_details/party_profile_summary.dart';
import 'package:pos_billing/components/party_details/recommended_next_card.dart';
import 'package:pos_billing/components/party_details/section_tile.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/models/party/party_list_model.dart';
import 'package:pos_billing/models/party/party_section.dart';
import 'package:pos_billing/ui/party/general_info_screen.dart';
import 'package:pos_billing/ui/party/party_section_screen.dart';

/// Hub for one party: every section is a row that opens its own screen (own CRUD API).
/// [isNewlyCreated] = opened right after Create Party → shows setup prompts + "Done for now".
///
/// Pops with `true` when something changed, so the list can refresh.
class PartyDetailsScreen extends StatefulWidget {
  final PartyListModel party;
  final bool isNewlyCreated;

  const PartyDetailsScreen({super.key, required this.party, this.isNewlyCreated = false});

  @override
  State<PartyDetailsScreen> createState() => _PartyDetailsScreenState();
}

class _PartyDetailsScreenState extends State<PartyDetailsScreen> {
  late PartyListModel party = widget.party;
  late bool showCreatedBanner = widget.isNewlyCreated;
  bool hasChanges = false;

  /// TODO: load each section's status from its API (count / filled).
  late Map<PartySection, PartySectionStatus> statuses = {
    PartySection.generalInfo: const PartySectionStatus(isComplete: true),
  };

  List<PartySection> get sections => PartySection.forPartyType(party.partyType);

  PartySectionStatus statusOf(PartySection s) => statuses[s] ?? PartySectionStatus.empty;

  bool isDone(PartySection s) => statusOf(s).isComplete || statusOf(s).recordCount > 0;

  int get completedCount => sections.where(isDone).length;

  /// Sections that must be filled for this party (shown with a red dot).
  Set<PartySection> get requiredSections => {
        if (party.businessTypes.contains('Vendor')) PartySection.banking,
      };

  /// First empty section – required ones first.
  PartySection? get recommendedNext {
    final pending = sections.where((s) => !isDone(s)).toList();
    if (pending.isEmpty) return null;
    return pending.firstWhere((s) => requiredSections.contains(s), orElse: () => pending.first);
  }

  ///****************************************************
  /// Navigation

  Future<void> openSection(PartySection section) async {
    if (section == PartySection.generalInfo) {
      final updated = await Navigator.push<PartyListModel>(
        context,
        MaterialPageRoute(
          builder: (context) => MultiBlocProvider(
            providers: [
              BlocProvider(create: (context) => PartyBloc()),
              BlocProvider(create: (context) => GetAddressByPinCodeBloc()),
              BlocProvider(create: (context) => GetWarehouseByIdBloc()),
            ],
            child: GeneralInfoScreen(party: party),
          ),
        ),
      );
      if (updated != null && mounted) {
        setState(() {
          party = updated;
          hasChanges = true;
        });
      }
      return;
    }

    final status = await Navigator.push<PartySectionStatus>(
      context,
      MaterialPageRoute(builder: (context) => PartySectionScreen(section: section, party: party)),
    );
    if (status != null && mounted) {
      setState(() {
        statuses[section] = status;
        hasChanges = true;
      });
    }
  }

  void close() => Navigator.pop(context, hasChanges || widget.isNewlyCreated);

  ///****************************************************
  /// UI

  @override
  Widget build(BuildContext context) {
    final next = recommendedNext;
    final commonSections = sections.where((s) => !s.individualOnly).toList();
    final individualSections = sections.where((s) => s.individualOnly).toList();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) close();
      },
      child: Scaffold(
        backgroundColor: COLORS.background,
        body: Column(
          children: [
            AppHeaderBar(
              title: 'Party Details',
              onBack: close,
              actions: [
                HeaderActionButton(
                  icon: Icons.edit_outlined,
                  tooltip: 'Edit general info',
                  onTap: () => openSection(PartySection.generalInfo),
                ),
              ],
              bottom: PartyProfileSummary(
                party: party,
                completedSections: completedCount,
                totalSections: sections.length,
              ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  widget.isNewlyCreated ? AppSpacing.md : AppSpacing.lg,
                ),
                children: [
                  if (showCreatedBanner) ...[
                    SuccessBanner(
                      title: 'Party created',
                      message: 'Add more details now, or come back to it any time.',
                      onClose: () => setState(() => showCreatedBanner = false),
                    ),
                    AppSpacing.gapSm,
                  ],
                  if (next != null) ...[
                    RecommendedNextCard(section: next, onTap: () => openSection(next)),
                    AppSpacing.gapMd,
                  ],
                  for (final s in commonSections) ...[
                    _tile(s),
                    AppSpacing.gapSm,
                  ],
                  if (individualSections.isNotEmpty) ...[
                    AppSpacing.gapXs,
                    const GroupLabel('Individual only'),
                    AppSpacing.gapSm,
                    for (final s in individualSections) ...[
                      _tile(s),
                      AppSpacing.gapSm,
                    ],
                  ],
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: widget.isNewlyCreated
            ? FormSubmitBar(label: 'Done for now', icon: Icons.check_rounded, onPressed: close)
            : null,
      ),
    );
  }

  Widget _tile(PartySection s) {
    return SectionTile(
      section: s,
      status: statusOf(s),
      isRequired: requiredSections.contains(s),
      subtitle: s == PartySection.generalInfo ? _generalSummary() : null,
      onTap: () => openSection(s),
    );
  }

  String _generalSummary() =>
      [party.partyTypeLabel, party.phonePrimary].where((e) => (e ?? '').isNotEmpty).join(' · ');
}
