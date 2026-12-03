import 'package:flutter/material.dart';
import 'package:pos_billing/components/billing/billing_sheet.dart';
import 'package:pos_billing/components/common/app_primary_button.dart';
import 'package:pos_billing/components/text_field_components/search_text_field.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/models/billing/pos_sale_model.dart';
import 'package:pos_billing/repository/billing_repository.dart';

/// Pick the completed bill to return against. Only bills without a return are offered
/// (one return per bill).
class BillPickerSheet extends StatefulWidget {
  const BillPickerSheet({super.key});

  static Future<PosSaleModel?> show(BuildContext context) {
    return BillingSheet.show<PosSaleModel>(
      context,
      builder: (_) => const BillPickerSheet(),
    );
  }

  @override
  State<BillPickerSheet> createState() => _BillPickerSheetState();
}

class _BillPickerSheetState extends State<BillPickerSheet> {
  final repo = BillingRepository.instance;
  final searchController = TextEditingController();
  List<PosSaleModel> bills = [];
  bool loading = true;
  bool searchingServer = false;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final page = await repo.fetchSales(limit: 100, offset: 0);
      if (mounted)
        setState(
          () => bills = page.items.where((b) => b.canBeReturned).toList(),
        );
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) setState(() => error = "Couldn't load bills");
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  /// Older bills aren't in the first 100 – look the invoice number up on the server.
  Future<void> searchServer() async {
    final q = searchController.text.trim();
    if (q.isEmpty || searchingServer) return;
    setState(() => searchingServer = true);
    try {
      final byInvoice = await repo.fetchSales(
        limit: 20,
        offset: 0,
        filters: {'invoice_number': q},
      );
      final byPhone = RegExp(r'^\d{6,}$').hasMatch(q)
          ? await repo.fetchSales(
              limit: 20,
              offset: 0,
              filters: {'customer_phone': q},
            )
          : null;
      final found = [
        ...byInvoice.items,
        ...?byPhone?.items,
      ].where((b) => b.canBeReturned);
      final known = bills.map((b) => b.id).toSet();
      if (mounted)
        setState(
          () =>
              bills = [...bills, ...found.where((b) => !known.contains(b.id))],
        );
    } catch (_) {
      // keep what we have
    } finally {
      if (mounted) setState(() => searchingServer = false);
    }
  }

  List<PosSaleModel> get visible {
    final q = searchController.text.trim().toLowerCase();
    if (q.isEmpty) return bills;
    return bills
        .where(
          (b) =>
              b.invoiceNumber.toLowerCase().contains(q) ||
              b.displayCustomer.toLowerCase().contains(q) ||
              b.customerPhone.contains(q),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return BillingSheet(
      title: 'Select bill to return',
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: AppSearchField(
              controller: searchController,
              hint: 'Invoice no, customer or phone',
              onChanged: (_) => setState(() {}),
              onClear: () => setState(searchController.clear),
            ),
          ),
          AppSpacing.gapSm,
          Expanded(child: body()),
        ],
      ),
    );
  }

  Widget body() {
    if (loading)
      return const Center(
        child: CircularProgressIndicator(
          color: AppColors.primary,
          strokeWidth: 2.4,
        ),
      );
    if (error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SheetHint(
              icon: Icons.cloud_off_rounded,
              title: "Couldn't load bills",
              message: error!,
            ),
            AppPrimaryButton(
              label: 'Try again',
              icon: Icons.refresh_rounded,
              expand: false,
              height: 44,
              onPressed: load,
            ),
          ],
        ),
      );
    }
    final list = visible;
    if (list.isEmpty) {
      final q = searchController.text.trim();
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SheetHint(
              icon: Icons.receipt_long_outlined,
              title: 'No returnable bill found',
              message: q.isEmpty
                  ? 'Only completed bills without a return show here.'
                  : 'Not in the recent bills. Search all bills for “$q”?',
            ),
            if (q.isNotEmpty)
              AppPrimaryButton(
                label: 'Search all bills',
                icon: Icons.manage_search_rounded,
                expand: false,
                height: 44,
                isLoading: searchingServer,
                onPressed: searchServer,
              ),
          ],
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: list.length,
      separatorBuilder: (_, _) => AppSpacing.gapXs,
      itemBuilder: (context, i) {
        final b = list[i];
        return Material(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          child: InkWell(
            onTap: () => Navigator.pop(context, b),
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            child: Ink(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.navyLight,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.receipt_long_rounded,
                      size: 20,
                      color: AppColors.primary,
                    ),
                  ),
                  AppSpacing.gapSm,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          b.invoiceNumber,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${b.displayCustomer}  ·  ${BillDateFormat.dateTime(b.created)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.iconDefault,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  AppSpacing.gapXs,
                  Text(
                    Money.format(b.totalAmount),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.iconDefault,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
