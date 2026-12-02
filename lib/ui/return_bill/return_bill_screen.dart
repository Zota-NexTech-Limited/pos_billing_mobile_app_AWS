import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pos_billing/components/auth/account_button.dart';
import 'package:pos_billing/bloc/return_bill/return_bill_bloc/return_bill_bloc.dart';
import 'package:pos_billing/components/animation_components/slide_page_route.dart';
import 'package:pos_billing/components/app_bars/app_header_bar.dart';
import 'package:pos_billing/components/app_bars/header_action_button.dart';
import 'package:pos_billing/components/billing/billing_list_skeleton.dart';
import 'package:pos_billing/components/billing/return_card.dart';
import 'package:pos_billing/components/billing/stat_strip.dart';
import 'package:pos_billing/components/common/scrollable_state_view.dart';
import 'package:pos_billing/components/party/party_list_footer.dart';
import 'package:pos_billing/components/text_field_components/search_text_field.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/models/return_bill/credit_note_model.dart';
import 'package:pos_billing/ui/return_bill/new_return_screen.dart';
import 'package:pos_billing/ui/return_bill/return_detail_screen.dart';

enum ReturnFilter { all, confirmed, voided }

/// Return Bill tab – list of POS credit notes + "New return".
///
///   BlocProvider(
///     create: (context) => ReturnBillBloc(),
///     child: const ReturnBillScreen(),
///   )
class ReturnBillScreen extends StatefulWidget {
  const ReturnBillScreen({super.key});

  @override
  State<ReturnBillScreen> createState() => _ReturnBillScreenState();
}

class _ReturnBillScreenState extends State<ReturnBillScreen> {
  late ReturnBillBloc returnBillBloc;

  TextEditingController searchController = TextEditingController();
  ScrollController scrollController = ScrollController();
  List<CreditNoteModel> returnList = [];

  bool isError = false;
  bool isLoading = false;
  String errorMessage = "";

  /// Pagination
  int limit = 50;
  int offset = 0;
  bool loading = false;
  bool listCheck = false;
  bool hasReachedEnd = false;
  String? loadMoreError;

  ReturnFilter filter = ReturnFilter.all;

  void callEvent() {
    offset = 0;
    listCheck = true;
    loading = false;
    hasReachedEnd = false;
    loadMoreError = null;
    returnBillBloc.add(GetReturnBillListEvent(limit: limit, offset: offset));
  }

  void loadMore() {
    if (loading || hasReachedEnd || isLoading) return;
    setState(() {
      loading = true;
      listCheck = false;
      loadMoreError = null;
    });
    offset = offset + limit;
    returnBillBloc.add(GetReturnBillListEvent(limit: limit, offset: offset));
  }

  void retryLoadMore() {
    offset = offset - limit;
    loadMore();
  }

  @override
  void initState() {
    super.initState();
    returnBillBloc = BlocProvider.of<ReturnBillBloc>(context);
    scrollController.addListener(onScroll);
    callEvent();
  }

  @override
  void dispose() {
    scrollController.dispose();
    searchController.dispose();
    super.dispose();
  }

  void onScroll() {
    if (scrollController.position.pixels >= scrollController.position.maxScrollExtent - 300) {
      loadMore();
    }
  }

  Future<void> openNewReturn() async {
    final created = await Navigator.push<bool>(
      context,
      SlidePageRoute(page: BlocProvider(create: (context) => ReturnBillBloc(), child: const NewReturnScreen())),
    );
    if (created == true && mounted) callEvent();
  }

  Future<void> openDetail(CreditNoteModel note) async {
    final changed = await Navigator.push<bool>(
      context,
      SlidePageRoute(page: BlocProvider(create: (context) => ReturnBillBloc(), child: ReturnDetailScreen(id: note.id))),
    );
    if (changed == true && mounted) callEvent();
  }

  void onReturnStateChanged(BuildContext context, ReturnBillState state) {
    if (state is GetReturnBillListLoadingState && returnList.isEmpty) {
      setState(() {
        isError = false;
        isLoading = true;
      });
    } else if (state is GetReturnBillListSuccessState) {
      setState(() {
        if (listCheck == true) returnList.clear();
        returnList.addAll(state.returns);
        listCheck = false;
        loading = false;
        hasReachedEnd = state.isLastPage;
        isError = false;
        isLoading = false;
      });
    } else if (state is GetReturnBillListFailedState) {
      setState(() {
        if (loading) loadMoreError = state.message;
        loading = false;
        isError = returnList.isEmpty;
        errorMessage = state.message;
        isLoading = false;
      });
    }
  }

  bool _matches(CreditNoteModel n, ReturnFilter f) => switch (f) {
        ReturnFilter.all => true,
        ReturnFilter.confirmed => !n.isVoided,
        ReturnFilter.voided => n.isVoided,
      };

  int _count(ReturnFilter f) => returnList.where((n) => _matches(n, f)).length;

  List<CreditNoteModel> get visibleReturns {
    final q = searchController.text.trim().toLowerCase();
    return returnList.where((n) {
      if (!_matches(n, filter)) return false;
      if (q.isEmpty) return true;
      return n.pcnNumber.toLowerCase().contains(q) ||
          n.billInvoice.toLowerCase().contains(q) ||
          n.displayCustomer.toLowerCase().contains(q) ||
          n.reason.toLowerCase().contains(q);
    }).toList();
  }

  List<StatItem> get stats {
    final live = returnList.where((n) => !n.isVoided);
    final today = live.where((n) => BillDateFormat.isToday(n.created));
    return [
      StatItem(
        label: "Today's refunds",
        value: Money.compact(today.fold(0.0, (s, n) => s + n.totalAmount)),
        icon: Icons.currency_rupee_rounded,
      ),
      StatItem(label: 'Returns today', value: '${today.length}', icon: Icons.assignment_return_rounded),
      StatItem(label: 'Voided', value: '${_count(ReturnFilter.voided)}', icon: Icons.block_rounded),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<ReturnBillBloc, ReturnBillState>(
      listener: onReturnStateChanged,
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Scaffold(
          backgroundColor: COLORS.background,
          body: Column(
            children: [
              AppHeaderBar(
                title: 'Return Bill',
                subtitle: isLoading ? 'Loading…' : '${returnList.length} returns loaded',
                leadingIcon: Icons.assignment_return_rounded,
                actions: [
                  HeaderActionButton(icon: Icons.refresh_rounded, tooltip: 'Refresh', onTap: callEvent),
                  HeaderActionButton(icon: Icons.add_rounded, tooltip: 'New return', filled: true, onTap: openNewReturn),
                  const AccountButton(),
                ],
                bottom: Column(
                  children: [
                    StatStrip(items: stats),
                    AppSpacing.gapSm,
                    AppSearchField(
                      controller: searchController,
                      hint: 'Search return no, bill, customer',
                      onChanged: (_) => setState(() {}),
                      onClear: () => setState(searchController.clear),
                    ),
                  ],
                ),
              ),
              AppSpacing.gapSm,
              ChoiceChipBar<ReturnFilter>(
                selected: filter,
                onSelected: (f) => setState(() => filter = f),
                options: [
                  ChipOption(value: ReturnFilter.all, label: 'All', count: returnList.length),
                  ChipOption(value: ReturnFilter.confirmed, label: 'Active', count: _count(ReturnFilter.confirmed)),
                  ChipOption(value: ReturnFilter.voided, label: 'Voided', count: _count(ReturnFilter.voided)),
                ],
              ),
              Expanded(
                child: RefreshIndicator(
                  color: COLORS.primary,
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
    if (isLoading) return const BillingListSkeleton();

    if (isError) {
      return ScrollableStateView(
        icon: Icons.cloud_off_rounded,
        iconColor: COLORS.error,
        title: 'Couldn\'t load return bills',
        message: errorMessage,
        actionLabel: 'Try again',
        onAction: callEvent,
      );
    }

    final list = visibleReturns;
    if (list.isEmpty) {
      return ScrollableStateView(
        icon: Icons.assignment_return_outlined,
        title: returnList.isEmpty ? 'No returns yet' : 'No returns found',
        message: returnList.isEmpty
            ? 'Tap “New return” to take items back against a bill.'
            : 'Try a different search or filter.',
      );
    }

    // Plain list – no entry animations on list screens.
    return ListView.separated(
      controller: scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.bottomNavSpace),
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
        final note = list[index];
        return ReturnCard(note: note, onTap: () => openDetail(note));
      },
    );
  }
}
