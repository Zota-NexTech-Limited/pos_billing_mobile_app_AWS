import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pos_billing/bloc/address/get_address_by_pin_code_bloc/get_address_by_pin_code_bloc.dart';
import 'package:pos_billing/bloc/party/party_bloc/party_bloc.dart';
import 'package:pos_billing/bloc/warehouse/get_warehouse_by_id_bloc/get_warehouse_by_id_bloc.dart';
import 'package:pos_billing/components/animation_components/slide_page_route.dart';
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
import 'package:pos_billing/repository/party_section_repository.dart';
import 'package:pos_billing/ui/party/general_info_screen.dart';
import 'package:pos_billing/ui/party/sections/accounting_section_screen.dart';
import 'package:pos_billing/ui/party/sections/address_section_screen.dart';
import 'package:pos_billing/ui/party/sections/banking_section_screen.dart';
import 'package:pos_billing/ui/party/sections/contacts_section_screen.dart';
import 'package:pos_billing/ui/party/sections/family_section_screen.dart';
import 'package:pos_billing/ui/party/sections/insurance_section_screen.dart';
import 'package:pos_billing/ui/party/sections/patient_info_section_screen.dart';
import 'package:pos_billing/ui/party/sections/payment_section_screen.dart';

/// Hub for one party: every section is a row that opens its own screen (own CRUD API).
/// [isNewlyCreated] = opened right after Create Party → shows setup prompts + "Done for now".
///
/// Pops with `true` when something changed, so the list can refresh.
class PartyDetailsScreen extends StatefulWidget {
  final PartyListModel party;
  final bool isNewlyCreated;

  const PartyDetailsScreen({
    super.key,
    required this.party,
    this.isNewlyCreated = false,
  });

  @override
  State<PartyDetailsScreen> createState() => _PartyDetailsScreenState();
}

class _PartyDetailsScreenState extends State<PartyDetailsScreen> {
  late PartyListModel party = widget.party;
  late bool showCreatedBanner = widget.isNewlyCreated;
  bool hasChanges = false;

  /// Each section's tick / count – loaded from its own API.
  late Map<PartySection, PartySectionStatus> statuses = {
    PartySection.generalInfo: const PartySectionStatus(isComplete: true),
  };
  bool loadingStatuses = true;

  @override
  void initState() {
    super.initState();
    loadStatuses();
  }

  Future<void> loadStatuses() async {
    final id = party.id ?? '';
    if (id.isEmpty) {
      setState(() => loadingStatuses = false);
      return;
    }
    final result = await PartySectionRepository.instance.statuses(
      id,
      party.partyType,
    );
    if (!mounted) return;
    setState(() {
      statuses = {...statuses, ...result};
      loadingStatuses = false;
    });
  }

  Widget sectionScreen(PartySection section) => switch (section) {
    PartySection.contacts => ContactsSectionScreen(party: party),
    PartySection.banking => BankingSectionScreen(party: party),
    PartySection.payment => PaymentSectionScreen(party: party),
    PartySection.accounting => AccountingSectionScreen(party: party),
    PartySection.address => AddressSectionScreen(party: party),
    PartySection.patientInfo => PatientInfoSectionScreen(party: party),
    PartySection.familyInfo => FamilySectionScreen(party: party),
    PartySection.insurance => InsuranceSectionScreen(party: party),
    PartySection.generalInfo => const SizedBox.shrink(),
  };

  /// Sections in display order: General Info, then Individual-only
  /// sections, then the rest. Recommended next follows this order too.
  List<PartySection> get sections {
    final all = PartySection.forPartyType(party.partyType);
    return [
      ...all.where((s) => s == PartySection.generalInfo),
      ...all.where((s) => s.individualOnly),
      ...all.where((s) => !s.individualOnly && s != PartySection.generalInfo),
    ];
  }

  PartySectionStatus statusOf(PartySection s) =>
      statuses[s] ?? PartySectionStatus.empty;

  bool isDone(PartySection s) =>
      statusOf(s).isComplete || statusOf(s).recordCount > 0;

  /// Sections the user can fill (read-only ones like Accounting are left out of progress).
  List<PartySection> get fillableSections =>
      sections.where((s) => !s.readOnly).toList();

  int get completedCount => fillableSections.where(isDone).length;

  /// Sections that must be filled for this party (shown with a red dot).
  Set<PartySection> get requiredSections => {
    if (party.businessTypes.contains('Vendor')) PartySection.banking,
    // a business party must have a price list (Payment)
    if (party.partyType == 'business') PartySection.payment,
  };

  /// First empty section – required ones first.
  PartySection? get recommendedNext {
    // Wait for the real statuses, otherwise every section looks empty.
    if (loadingStatuses) return null;
    final pending = fillableSections.where((s) => !isDone(s)).toList();
    if (pending.isEmpty) return null;
    return pending.firstWhere(
      (s) => requiredSections.contains(s),
      orElse: () => pending.first,
    );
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
      SlidePageRoute(page: sectionScreen(section)),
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
    final hasGeneral = sections.contains(PartySection.generalInfo);
    final individualSections = sections.where((s) => s.individualOnly).toList();
    final otherSections = sections
        .where((s) => !s.individualOnly && s != PartySection.generalInfo)
        .toList();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) close();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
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
                totalSections: fillableSections.length,
              ),
            ),
            if (loadingStatuses)
              const LinearProgressIndicator(
                minHeight: 2,
                color: AppColors.primary,
                backgroundColor: Colors.transparent,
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
                      message:
                          'Add more details now, or come back to it any time.',
                      onClose: () => setState(() => showCreatedBanner = false),
                    ),
                    AppSpacing.gapSm,
                  ],
                  if (next != null) ...[
                    RecommendedNextCard(
                      section: next,
                      onTap: () => openSection(next),
                    ),
                    AppSpacing.gapMd,
                  ],
                  // General Info first
                  if (hasGeneral) ...[
                    _tile(PartySection.generalInfo),
                    AppSpacing.gapSm,
                  ],
                  // Individual-only sections right below General Info
                  if (individualSections.isNotEmpty) ...[
                    AppSpacing.gapXs,
                    const GroupLabel('Individual only'),
                    AppSpacing.gapSm,
                    for (final s in individualSections) ...[
                      _tile(s),
                      AppSpacing.gapSm,
                    ],
                  ],
                  // Remaining sections at the end
                  if (otherSections.isNotEmpty) ...[
                    if (individualSections.isNotEmpty) ...[
                      AppSpacing.gapXs,
                      const GroupLabel('Other details'),
                      AppSpacing.gapSm,
                    ],
                    for (final s in otherSections) ...[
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
            ? FormSubmitBar(
                label: 'Done for now',
                icon: Icons.check_rounded,
                onPressed: close,
              )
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

  String _generalSummary() => [
    party.partyTypeLabel,
    party.phonePrimary,
  ].where((e) => (e ?? '').isNotEmpty).join(' · ');
}
