import 'package:flutter/material.dart';
import 'package:pos_billing/components/party/party_card.dart';
import 'package:pos_billing/components/party/party_list_footer.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/models/party/party_list_model.dart';

/// Scrollable list of party cards + pagination footer.
class PartyListView extends StatelessWidget {
  final ScrollController controller;
  final List<PartyListModel> parties;
  final bool isLoadingMore;
  final bool hasReachedEnd;
  final String? loadMoreError;
  final VoidCallback onRetryLoadMore;
  final ValueChanged<PartyListModel>? onPartyTap;

  const PartyListView({
    super.key,
    required this.controller,
    required this.parties,
    required this.isLoadingMore,
    required this.hasReachedEnd,
    required this.onRetryLoadMore,
    this.loadMoreError,
    this.onPartyTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      controller: controller,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: AppSpacing.list,
      itemCount: parties.length + 1,
      separatorBuilder: (_, _) => AppSpacing.gapSm,
      itemBuilder: (context, index) {
        if (index == parties.length) {
          return PartyListFooter(
            isLoadingMore: isLoadingMore,
            hasReachedEnd: hasReachedEnd,
            error: loadMoreError,
            onRetry: onRetryLoadMore,
          );
        }
        final party = parties[index];
        return PartyCard(
          party: party,
          onTap: onPartyTap == null ? null : () => onPartyTap!(party),
        );
      },
    );
  }
}
