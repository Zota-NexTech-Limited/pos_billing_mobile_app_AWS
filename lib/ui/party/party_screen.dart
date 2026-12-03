import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pos_billing/helper/tab_activation.dart';
import 'package:pos_billing/components/auth/account_button.dart';
import 'package:pos_billing/bloc/address/get_address_by_pin_code_bloc/get_address_by_pin_code_bloc.dart';
import 'package:pos_billing/bloc/party/party_bloc/party_bloc.dart';
import 'package:pos_billing/bloc/warehouse/get_warehouse_by_id_bloc/get_warehouse_by_id_bloc.dart';
import 'package:pos_billing/components/app_bars/app_header_bar.dart';
import 'package:pos_billing/components/app_bars/header_action_button.dart';
import 'package:pos_billing/components/common/active_filter_bar.dart';
import 'package:pos_billing/components/common/scrollable_state_view.dart';
import 'package:pos_billing/components/party/party_card_skeleton.dart';
import 'package:pos_billing/components/party/party_filter_sheet.dart';
import 'package:pos_billing/components/party/party_list_view.dart';
import 'package:pos_billing/components/party/party_search_bar.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/models/party/party_filter_model.dart';
import 'package:pos_billing/models/party/party_list_model.dart';
import 'package:pos_billing/ui/party/general_info_screen.dart';
import 'package:pos_billing/ui/party/party_details_screen.dart';

/// Provide the bloc while navigating:
///
///   BlocProvider(
///     create: (context) => PartyBloc(),
///     child: const PartyScreen(),
///   )
class PartyScreen extends StatefulWidget {
  const PartyScreen({super.key});

  @override
  State<PartyScreen> createState() => _PartyScreenState();
}

class _PartyScreenState extends State<PartyScreen> {
  late PartyBloc partyBloc;

  TextEditingController searchController = TextEditingController();
  ScrollController scrollController = ScrollController();
  List<PartyListModel> partyList = [];

  bool isError = false;
  bool isLoading = false;
  String errorMessage = "";

  /// Pagination
  int limit = 100;
  int offset = 0;
  bool loading = false; // next page is loading
  bool refreshing =
      false; // first page (re)loading – no next-page calls meanwhile
  bool hasReachedEnd = false; // count < limit -> no more pages
  String? loadMoreError;

  /// Search / filter
  PartySearchColumn selectedColumn = PartySearchColumn.all;
  PartyFilterSelection filterSelection = const PartyFilterSelection();
  Timer? searchDebounce;

  /// What the server is asked for: the search box text as name, and "Customer type"
  /// from the filter sheet as party_type. No filtering on the phone.
  String get searchName => searchController.text.trim();

  String get searchPartyType => filterSelection.status?.apiValue ?? '';

  GetPartyListEvent pageEvent() => GetPartyListEvent(
        limit: limit,
        offset: offset,
        name: searchName,
        partyType: searchPartyType,
      );

  void callEvent() {
    searchDebounce?.cancel();
    offset = 0;
    refreshing = true;
    loading = false;
    hasReachedEnd = false;
    loadMoreError = null;
    partyBloc.add(pageEvent());
  }

  /// Typing → wait for a pause, then ask the server.
  void onSearchChanged() {
    searchDebounce?.cancel();
    searchDebounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) callEvent();
    });
  }

  void loadMore() {
    if (loading || hasReachedEnd || isLoading || refreshing) return;
    setState(() {
      loading = true;
      loadMoreError = null;
    });
    offset = offset + limit;
    partyBloc.add(pageEvent());
  }

  void retryLoadMore() {
    // failed page wasn't added, so go back one page and try again
    offset = offset - limit;
    loadMore();
  }

  @override
  void initState() {
    super.initState();
    partyBloc = BlocProvider.of<PartyBloc>(context);
    scrollController.addListener(onScroll);
    TabActivation.current.addListener(onTabActivated);
    callEvent();
  }

  /// Switched to this tab → reload, so bills / returns made elsewhere show straight away.
  void onTabActivated() {
    if (TabActivation.current.value == TabActivation.party && mounted)
      callEvent();
  }

  @override
  void dispose() {
    searchDebounce?.cancel();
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

  /// "+" → New Party (General Info). After create it moves to Party Details.
  Future<void> openNewParty() async {
    final changed = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => MultiBlocProvider(
          providers: [
            BlocProvider(create: (context) => PartyBloc()),
            BlocProvider(create: (context) => GetAddressByPinCodeBloc()),
            BlocProvider(create: (context) => GetWarehouseByIdBloc()),
          ],
          child: const GeneralInfoScreen(),
        ),
      ),
    );
    if (changed == true && mounted) callEvent();
  }

  /// Card tap → Party Details (all sections).
  Future<void> openPartyDetails(PartyListModel party) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (context) => PartyDetailsScreen(party: party)),
    );
    if (changed == true && mounted) callEvent();
  }

  Future<void> openFilter() async {
    final result = await PartyFilterSheet.show(context, filterSelection);
    if (result == null) return;
    final typeChanged = result.status != filterSelection.status;
    setState(() => filterSelection = result);
    if (typeChanged) callEvent();
  }

  ///****************************************************
  /// Bloc listener

  void onPartyStateChanged(BuildContext context, PartyState state) {
    if (state is GetPartyListLoadingState && partyList.isEmpty) {
      setState(() {
        isError = false;
        isLoading = true;
      });
    } else if (state is GetPartyListSuccessState) {
      // a page for an older search (the text changed since) is ignored
      if (state.name != searchName || state.partyType != searchPartyType) return;
      final isFirstPage = state.offset == 0;
      // a late page from before a refresh (or a repeat) is ignored
      if (!isFirstPage && (refreshing || state.offset != offset)) return;
      setState(() {
        if (isFirstPage) partyList.clear();
        final seen = partyList.map((e) => e.id).toSet();
        partyList.addAll(state.partyList.where((e) => seen.add(e.id)));
        refreshing = false;
        loading = false;
        hasReachedEnd =
            state.isLastPage; // fewer than a page back -> end of list
        isError = false;
        isLoading = false;
      });
    } else if (state is GetPartyListFailedState) {
      setState(() {
        refreshing = false;
        if (loading) loadMoreError = state.message;
        loading = false;
        isError = partyList.isEmpty;
        errorMessage = state.message;
        isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<PartyBloc, PartyState>(
      listener: onPartyStateChanged,
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: Column(
            children: [
              /// Fixed header – doesn't scroll with the list
              AppHeaderBar(
                title: 'Parties',
                subtitle: isLoading
                    ? 'Loading…'
                    : '${partyList.length} parties loaded',
                leadingIcon: Icons.groups_2_rounded,
                actions: [
                  HeaderActionButton(
                    icon: Icons.tune_rounded,
                    tooltip: 'Filter',
                    badgeCount: filterSelection.count,
                    onTap: openFilter,
                  ),
                  HeaderActionButton(
                    icon: Icons.add_rounded,
                    tooltip: 'New party',
                    filled: true,
                    onTap: openNewParty,
                  ),
                  const AccountButton(),
                ],
                bottom: PartySearchBar(
                  controller: searchController,
                  column: selectedColumn,
                  onColumnChanged: (c) => setState(() => selectedColumn = c),
                  onSearchChanged: (_) => onSearchChanged(),
                  onSearchCleared: () {
                    setState(searchController.clear);
                    callEvent();
                  },
                ),
              ),
              ActiveFilterBar(
                count: filterSelection.count,
                onEdit: openFilter,
                onClear: () {
                  final hadType = filterSelection.status != null;
                  setState(() => filterSelection = const PartyFilterSelection());
                  if (hadType) callEvent();
                },
              ),
              Expanded(
                child: RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: () {
                    return Future.delayed(
                      const Duration(milliseconds: 200),
                      () {
                        callEvent();
                      },
                    );
                  },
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
    if (isLoading) {
      return const PartyListSkeleton();
    }

    if (isError) {
      return ScrollableStateView(
        icon: Icons.cloud_off_rounded,
        iconColor: AppColors.error,
        title: 'Couldn\'t load parties',
        message: errorMessage,
        actionLabel: 'Try again',
        onAction: callEvent,
      );
    }

    // The server already searched / filtered – show exactly what it returned.
    final visibleList = partyList;

    if (visibleList.isEmpty) {
      return const ScrollableStateView(
        icon: Icons.groups_2_outlined,
        title: 'No parties found',
        message: 'Try a different search or filter.',
      );
    }

    return PartyListView(
      controller: scrollController,
      parties: visibleList,
      isLoadingMore: loading,
      hasReachedEnd: hasReachedEnd,
      loadMoreError: loadMoreError,
      onRetryLoadMore: retryLoadMore,
      onPartyTap: openPartyDetails,
    );
  }
}
