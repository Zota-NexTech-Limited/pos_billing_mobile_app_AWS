import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pos_billing/bloc/grn/grn_bloc/grn_bloc.dart';
import 'package:pos_billing/components/animation_components/slide_page_route.dart';
import 'package:pos_billing/components/app_bars/app_header_bar.dart';
import 'package:pos_billing/components/app_bars/header_action_button.dart';
import 'package:pos_billing/components/auth/account_button.dart';
import 'package:pos_billing/components/billing/billing_list_skeleton.dart';
import 'package:pos_billing/components/billing/stat_strip.dart';
import 'package:pos_billing/components/common/scrollable_state_view.dart';
import 'package:pos_billing/components/grn/grn_card.dart';
import 'package:pos_billing/components/grn/grn_pick_sheets.dart';
import 'package:pos_billing/components/purchase_order/purchase_segment_toggle.dart';
import 'package:pos_billing/components/text_field_components/search_text_field.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/helper/tab_activation.dart';
import 'package:pos_billing/models/grn/grn_models.dart';
import 'package:pos_billing/models/purchase_order/purchase_order_models.dart';
import 'package:pos_billing/ui/grn/grn_create_screen.dart';
import 'package:pos_billing/ui/grn/grn_detail_screen.dart';

enum GrnFilter { all, confirmed, draft, voided }

/// GRN side of the Purchase tab – goods receipts of this store and "New GRN" (against a PO or
/// without one).
class GrnListScreen extends StatefulWidget {
  const GrnListScreen({super.key});

  @override
  State<GrnListScreen> createState() => _GrnListScreenState();
}

class _GrnListScreenState extends State<GrnListScreen> {
  late GrnBloc bloc;

  final TextEditingController searchController = TextEditingController();
  List<GrnModel> receipts = [];
  List<PurchaseOrderModel> receivablePos = [];
  bool loaded = false;
  bool isLoading = false;
  bool isError = false;
  String errorMessage = '';
  int seq = 0;
  GrnFilter filter = GrnFilter.all;

  bool get visibleNow =>
      TabActivation.current.value == TabActivation.purchase &&
      TabActivation.purchaseSegment.value == TabActivation.grn;

  @override
  void initState() {
    super.initState();
    bloc = BlocProvider.of<GrnBloc>(context);
    TabActivation.current.addListener(onShown);
    TabActivation.purchaseSegment.addListener(onShown);
    if (visibleNow) callEvent();
  }

  @override
  void dispose() {
    TabActivation.current.removeListener(onShown);
    TabActivation.purchaseSegment.removeListener(onShown);
    searchController.dispose();
    super.dispose();
  }

  /// Reload every time the GRN list comes into view (tab or switch).
  void onShown() {
    if (visibleNow && mounted) callEvent();
  }

  void callEvent() {
    seq++;
    bloc.add(GetGrnListEvent(seq: seq));
  }

  void onStateChanged(BuildContext context, GrnState state) {
    if (state is GetGrnListLoadingState && state.seq == seq) {
      setState(() {
        isLoading = !loaded;
        isError = false;
      });
    } else if (state is GetGrnListSuccessState && state.seq == seq) {
      setState(() {
        receipts = state.receipts;
        receivablePos = state.receivablePos;
        loaded = true;
        isLoading = false;
        isError = false;
      });
    } else if (state is GetGrnListFailedState && state.seq == seq) {
      setState(() {
        isLoading = false;
        isError = !loaded;
        errorMessage = state.message;
      });
    }
  }

  Future<void> openNew({GrnMode? direct}) async {
    final mode = direct ??
        await GrnNewChoiceSheet.show(
          context,
          receivablePoCount: receivablePos.length,
        );
    if (mode == null || !mounted) return;
    final saved = await Navigator.push<GrnSaveResult>(
      context,
      SlidePageRoute(
        page: BlocProvider(
          create: (context) => GrnBloc(),
          child: GrnCreateScreen(mode: mode, receivablePos: receivablePos),
        ),
      ),
    );
    if (saved == null || !mounted) return;
    callEvent();
    if (saved.id.isNotEmpty) await openDetailById(saved.id);
  }

  Future<void> openDetailById(String id) async {
    final changed = await Navigator.push<bool>(
      context,
      SlidePageRoute(
        page: BlocProvider(
          create: (context) => GrnBloc(),
          child: GrnDetailScreen(id: id),
        ),
      ),
    );
    if (changed == true && mounted) callEvent();
  }

  bool _matches(GrnModel g, GrnFilter f) => switch (f) {
    GrnFilter.all => true,
    GrnFilter.confirmed => g.status == GrnStatus.confirmed,
    GrnFilter.draft => g.status == GrnStatus.draft,
    GrnFilter.voided => g.status == GrnStatus.voided,
  };

  int _count(GrnFilter f) => receipts.where((g) => _matches(g, f)).length;

  List<GrnModel> get visible {
    final q = searchController.text.trim().toLowerCase();
    return receipts.where((g) {
      if (!_matches(g, filter)) return false;
      if (q.isEmpty) return true;
      return g.prNumber.toLowerCase().contains(q) ||
          g.poNumber.toLowerCase().contains(q) ||
          g.vendorName.toLowerCase().contains(q) ||
          g.vendorDeliveryNumber.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<GrnBloc, GrnState>(
      listener: onStateChanged,
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: Column(
            children: [
              AppHeaderBar(
                title: 'Goods Receipt',
                subtitle: !loaded ? 'Loading…' : '${receipts.length} GRNs',
                leadingIcon: Icons.move_to_inbox_rounded,
                actions: [
                  HeaderActionButton(
                    icon: Icons.add_rounded,
                    tooltip: 'New GRN',
                    filled: true,
                    onTap: () => openNew(),
                  ),
                  const AccountButton(),
                ],
                bottom: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const PurchaseSegmentToggle(),
                    AppSpacing.gapSm,
                    AppSearchField(
                      controller: searchController,
                      hint: 'Search GRN no, PO no, vendor',
                      onChanged: (_) => setState(() {}),
                      onClear: () => setState(searchController.clear),
                    ),
                  ],
                ),
              ),
              if (loaded && receivablePos.isNotEmpty)
                _PendingPoBanner(
                  count: receivablePos.length,
                  onTap: () => openNew(direct: GrnMode.purchaseOrder),
                ),
              AppSpacing.gapSm,
              ChoiceChipBar<GrnFilter>(
                selected: filter,
                onSelected: (f) => setState(() => filter = f),
                options: [
                  ChipOption(value: GrnFilter.all, label: 'All', count: receipts.length),
                  ChipOption(
                    value: GrnFilter.confirmed,
                    label: 'Confirmed',
                    count: _count(GrnFilter.confirmed),
                  ),
                  ChipOption(value: GrnFilter.draft, label: 'Draft', count: _count(GrnFilter.draft)),
                  ChipOption(value: GrnFilter.voided, label: 'Voided', count: _count(GrnFilter.voided)),
                ],
              ),
              Expanded(
                child: RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: () => Future.delayed(const Duration(milliseconds: 200), callEvent),
                  child: listContent(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget listContent() {
    if (isLoading || (!loaded && !isError)) return const BillingListSkeleton();
    if (isError) {
      return ScrollableStateView(
        icon: Icons.cloud_off_rounded,
        iconColor: AppColors.error,
        title: 'Couldn\'t load goods receipts',
        message: errorMessage,
        actionLabel: 'Try again',
        onAction: callEvent,
      );
    }
    final list = visible;
    if (list.isEmpty) {
      return ScrollableStateView(
        icon: Icons.move_to_inbox_outlined,
        title: receipts.isEmpty ? 'No goods receipts yet' : 'No goods receipts found',
        message: receipts.isEmpty
            ? 'Tap “+” when goods arrive – against a purchase order or without one.'
            : 'Try a different search or filter.',
        actionLabel: receipts.isEmpty ? 'New GRN' : null,
        onAction: receipts.isEmpty ? () => openNew() : null,
      );
    }
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.bottomNavSpace,
      ),
      itemCount: list.length,
      separatorBuilder: (_, _) => AppSpacing.gapSm,
      itemBuilder: (context, i) => GrnCard(
        grn: list[i],
        onTap: () => openDetailById(list[i].id),
      ),
    );
  }
}

/// "3 purchase orders waiting for goods   Receive ›"
class _PendingPoBanner extends StatelessWidget {
  final int count;
  final VoidCallback onTap;

  const _PendingPoBanner({required this.count, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, 0),
      child: Material(
        color: AppColors.accentLight,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
            child: Row(
              children: [
                const Icon(Icons.pending_actions_rounded, color: AppColors.primary),
                AppSpacing.gapXs,
                Expanded(
                  child: Text(
                    '$count purchase order${count == 1 ? '' : 's'} waiting for goods',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                const Text(
                  'Receive',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.primary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
