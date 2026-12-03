import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pos_billing/helper/tab_activation.dart';
import 'package:pos_billing/components/auth/account_button.dart';
import 'package:pos_billing/bloc/billing/billing_bloc/billing_bloc.dart';
import 'package:pos_billing/components/animation_components/slide_page_route.dart';
import 'package:pos_billing/components/app_bars/app_header_bar.dart';
import 'package:pos_billing/components/app_bars/header_action_button.dart';
import 'package:pos_billing/components/billing/bill_card.dart';
import 'package:pos_billing/components/billing/billing_list_skeleton.dart';
import 'package:pos_billing/components/billing/stat_strip.dart';
import 'package:pos_billing/components/common/scrollable_state_view.dart';
import 'package:pos_billing/components/party/party_list_footer.dart';
import 'package:pos_billing/components/text_field_components/search_text_field.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/models/billing/pos_sale_model.dart';
import 'package:pos_billing/ui/billing/bill_detail_screen.dart';
import 'package:pos_billing/ui/billing/new_bill_screen.dart';

enum BillFilter { all, completed, draft, returned, cancelled }

/// Billing tab – list of bills (GET /pos/sales) + "New bill".
///
/// Provide the bloc while navigating:
///
///   BlocProvider(
///     create: (context) => BillingBloc(),
///     child: const BillingScreen(),
///   )
class BillingScreen extends StatefulWidget {
  const BillingScreen({super.key});

  @override
  State<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends State<BillingScreen> {
  late BillingBloc billingBloc;

  TextEditingController searchController = TextEditingController();
  ScrollController scrollController = ScrollController();
  List<PosSaleModel> billList = [];

  bool isError = false;
  bool isLoading = false;
  String errorMessage = "";

  /// Pagination
  int limit = 50;
  int offset = 0;
  bool loading = false;
  bool refreshing =
      false; // first page (re)loading – no next-page calls meanwhile
  bool hasReachedEnd = false;
  String? loadMoreError;

  BillFilter filter = BillFilter.all;

  void callEvent() {
    offset = 0;
    refreshing = true;
    loading = false;
    hasReachedEnd = false;
    loadMoreError = null;
    billingBloc.add(GetBillListEvent(limit: limit, offset: offset));
  }

  void loadMore() {
    if (loading || hasReachedEnd || isLoading || refreshing) return;
    setState(() {
      loading = true;
      loadMoreError = null;
    });
    offset = offset + limit;
    billingBloc.add(GetBillListEvent(limit: limit, offset: offset));
  }

  void retryLoadMore() {
    offset = offset - limit;
    loadMore();
  }

  @override
  void initState() {
    super.initState();
    billingBloc = BlocProvider.of<BillingBloc>(context);
    scrollController.addListener(onScroll);
    TabActivation.current.addListener(onTabActivated);
    callEvent();
  }

  /// Switched to this tab → reload, so bills / returns made elsewhere show straight away.
  void onTabActivated() {
    if (TabActivation.current.value == TabActivation.billing && mounted)
      callEvent();
  }

  @override
  void dispose() {
    TabActivation.current.removeListener(onTabActivated);
    scrollController.dispose();
    searchController.dispose();
    super.dispose();
  }

  void onScroll() {
    if (scrollController.position.pixels >=
        scrollController.position.maxScrollExtent - 300) {
      loadMore();
    }
  }

  ///****************************************************
  /// Navigation

  Future<void> openNewBill() async {
    await Navigator.push(
      context,
      SlidePageRoute(
        page: BlocProvider(
          create: (context) => BillingBloc(),
          child: const NewBillScreen(),
        ),
      ),
    );
    if (mounted) callEvent();
  }

  Future<void> openBill(PosSaleModel bill) async {
    final Widget page = bill.orderStatus == BillOrderStatus.draft
        ? BlocProvider(
            create: (context) => BillingBloc(),
            child: NewBillScreen(saleId: bill.id),
          )
        : BlocProvider(
            create: (context) => BillingBloc(),
            child: BillDetailScreen(saleId: bill.id),
          );
    final changed = await Navigator.push(context, SlidePageRoute(page: page));
    if (mounted &&
        (changed == true || bill.orderStatus == BillOrderStatus.draft))
      callEvent();
  }

  ///****************************************************
  /// Bloc listener

  void onBillingStateChanged(BuildContext context, BillingState state) {
    if (state is GetBillListLoadingState && billList.isEmpty) {
      setState(() {
        isError = false;
        isLoading = true;
      });
    } else if (state is GetBillListSuccessState) {
      final isFirstPage = state.offset == 0;
      // a late page from before a refresh (or a repeat) is ignored
      if (!isFirstPage && (refreshing || state.offset != offset)) return;
      setState(() {
        if (isFirstPage) billList.clear();
        final seen = billList.map((e) => e.id).toSet();
        billList.addAll(state.bills.where((e) => seen.add(e.id)));
        refreshing = false;
        loading = false;
        hasReachedEnd =
            state.isLastPage; // fewer than a page back -> end of list
        isError = false;
        isLoading = false;
      });
    } else if (state is GetBillListFailedState) {
      setState(() {
        refreshing = false;
        if (loading) loadMoreError = state.message;
        loading = false;
        isError = billList.isEmpty;
        errorMessage = state.message;
        isLoading = false;
      });
    }
  }

  ///****************************************************
  /// Filtering (client side over loaded pages)

  bool _matchesFilter(PosSaleModel b, BillFilter f) => switch (f) {
    BillFilter.all => true,
    BillFilter.completed =>
      b.orderStatus == BillOrderStatus.completed && !b.isReturned,
    BillFilter.draft => b.orderStatus == BillOrderStatus.draft,
    BillFilter.returned => b.isReturned,
    BillFilter.cancelled => b.orderStatus == BillOrderStatus.cancelled,
  };

  List<PosSaleModel> get visibleBills {
    final q = searchController.text.trim().toLowerCase();
    return billList.where((b) {
      if (!_matchesFilter(b, filter)) return false;
      if (q.isEmpty) return true;
      return b.invoiceNumber.toLowerCase().contains(q) ||
          b.displayCustomer.toLowerCase().contains(q) ||
          b.customerPhone.contains(q) ||
          b.doctorName.toLowerCase().contains(q);
    }).toList();
  }

  int _count(BillFilter f) =>
      billList.where((b) => _matchesFilter(b, f)).length;

  @override
  Widget build(BuildContext context) {
    return BlocListener<BillingBloc, BillingState>(
      listener: onBillingStateChanged,
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: Column(
            children: [
              AppHeaderBar(
                title: 'Billing',
                subtitle: isLoading
                    ? 'Loading…'
                    : '${billList.length} bills loaded',
                leadingIcon: Icons.receipt_long_rounded,
                actions: [
                  HeaderActionButton(
                    icon: Icons.add_rounded,
                    tooltip: 'New bill',
                    filled: true,
                    onTap: openNewBill,
                  ),
                  const AccountButton(),
                ],
                bottom: AppSearchField(
                  controller: searchController,
                  hint: 'Search invoice, customer, phone',
                  onChanged: (_) => setState(() {}),
                  onClear: () => setState(searchController.clear),
                ),
              ),
              AppSpacing.gapSm,
              ChoiceChipBar<BillFilter>(
                selected: filter,
                onSelected: (f) => setState(() => filter = f),
                options: [
                  ChipOption(
                    value: BillFilter.all,
                    label: 'All',
                    count: billList.length,
                  ),
                  ChipOption(
                    value: BillFilter.completed,
                    label: 'Completed',
                    count: _count(BillFilter.completed),
                  ),
                  ChipOption(
                    value: BillFilter.draft,
                    label: 'Drafts',
                    count: _count(BillFilter.draft),
                  ),
                  ChipOption(
                    value: BillFilter.returned,
                    label: 'Returned',
                    count: _count(BillFilter.returned),
                  ),
                  //ChipOption(value: BillFilter.cancelled, label: 'Cancelled', count: _count(BillFilter.cancelled)),
                ],
              ),
              Expanded(
                child: RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: () => Future.delayed(
                    const Duration(milliseconds: 200),
                    callEvent,
                  ),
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
    if (isLoading) return const BillingListSkeleton();

    if (isError) {
      return ScrollableStateView(
        icon: Icons.cloud_off_rounded,
        iconColor: AppColors.error,
        title: 'Couldn\'t load bills',
        message: errorMessage,
        actionLabel: 'Try again',
        onAction: callEvent,
      );
    }

    final list = visibleBills;
    if (list.isEmpty) {
      return ScrollableStateView(
        icon: Icons.receipt_long_outlined,
        title: billList.isEmpty ? 'No bills yet' : 'No bills found',
        message: billList.isEmpty
            ? 'Tap “New bill” to create your first bill.'
            : 'Try a different search or filter.',
      );
    }

    // Plain list – no entry animations on list screens.
    return ListView.separated(
      controller: scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.bottomNavSpace,
      ),
      itemCount: list.length + 1,
      separatorBuilder: (_, _) => AppSpacing.gapSm,
      itemBuilder: (context, index) {
        if (index == list.length) {
          return PartyListFooter(
            isLoadingMore: loading,
            hasReachedEnd: hasReachedEnd,
            error: loadMoreError,
            onRetry: retryLoadMore,
          );
        }
        final bill = list[index];
        return BillCard(bill: bill, onTap: () => openBill(bill));
      },
    );
  }
}
