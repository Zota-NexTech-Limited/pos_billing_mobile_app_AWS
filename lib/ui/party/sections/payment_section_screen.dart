import 'package:flutter/material.dart';
import 'package:pos_billing/components/common/app_state_view.dart';
import 'package:pos_billing/components/billing/billing_list_skeleton.dart';
import 'package:pos_billing/components/dropdown_components/app_dropdown_field.dart';
import 'package:pos_billing/components/form_components/form_section_card.dart';
import 'package:pos_billing/components/party_section/section_form_scaffold.dart';
import 'package:pos_billing/components/text_field_components/app_text_field.dart';
import 'package:pos_billing/components/toast/app_toast.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/helper/party_section_rules.dart';
import 'package:pos_billing/models/common/dropdown_option.dart';
import 'package:pos_billing/models/party/party_list_model.dart';
import 'package:pos_billing/models/party/party_section.dart';
import 'package:pos_billing/models/party/party_section_models.dart';
import 'package:pos_billing/repository/billing_repository.dart';
import 'package:pos_billing/repository/party_section_repository.dart';

/// Payment – payment terms, limits, discount and price list (PUT /parties/:id/payment-term).
/// A business party must have a price list.
class PaymentSectionScreen extends StatefulWidget {
  final PartyListModel party;

  const PaymentSectionScreen({super.key, required this.party});

  @override
  State<PaymentSectionScreen> createState() => _PaymentSectionScreenState();
}

class _PaymentSectionScreenState extends State<PaymentSectionScreen> {
  final repo = PartySectionRepository.instance;
  final formKey = GlobalKey<FormState>();
  final creditLimit = TextEditingController();
  final commitmentLimit = TextEditingController();
  final totalDiscount = TextEditingController();
  String paymentTerm = '';
  String discountGroup = '';
  String priceList = '';
  List<DropdownOption<String>> priceLists = [];

  /// Saved payment terms when the screen opened (null = none saved yet).
  Map<String, dynamic>? original;

  bool loading = true;
  String? error;
  bool saving = false;

  bool get isBusiness => widget.party.partyType == 'business';

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    creditLimit.dispose();
    commitmentLimit.dispose();
    totalDiscount.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final id = widget.party.id ?? '';
      final saved = await repo.paymentTerm(id);
      original = saved?.toPayload();
      final pt =
          saved ??
          PaymentTermModel(priceListId: widget.party.priceListId ?? '');
      final lists = await repo.priceLists(keepId: pt.priceListId);
      if (!mounted) return;
      setState(() {
        paymentTerm = pt.paymentTerm;
        discountGroup = pt.discountGroupId;
        priceList = pt.priceListId;
        creditLimit.text = pt.creditLimit;
        commitmentLimit.text = pt.commitmentLimit;
        totalDiscount.text = pt.totalDiscountPct;
        priceLists = lists;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) setState(() => error = "Couldn't load payment terms");
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> save() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (!(formKey.currentState?.validate() ?? false)) {
      AppToast.error(
        context,
        'Please fix the highlighted fields',
        title: 'Check details',
      );
      return;
    }
    final pt = PaymentTermModel(
      paymentTerm: paymentTerm,
      creditLimit: creditLimit.text.trim(),
      commitmentLimit: commitmentLimit.text.trim(),
      totalDiscountPct: totalDiscount.text.trim(),
      discountGroupId: discountGroup,
      priceListId: priceList,
    );
    setState(() => saving = true);
    try {
      final sent = await repo.savePaymentTerm(
        widget.party.id ?? '',
        pt,
        original: original,
      );
      if (!mounted) return;
      if (!sent) {
        AppToast.info(context, 'Nothing changed.', title: 'No changes');
        Navigator.pop(context, PartySectionStatus(isComplete: pt.isFilled));
        return;
      }
      AppToast.success(context, 'Payment terms saved');
      Navigator.pop(context, PartySectionStatus(isComplete: pt.isFilled));
    } on ApiException catch (e) {
      if (mounted)
        AppToast.error(
          context,
          e.message,
          title: "Couldn't save payment terms",
        );
    } catch (_) {
      if (mounted) AppToast.error(context, 'Something went wrong');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading || error != null) {
      return SectionFormScaffold(
        title: 'Payment',
        subtitle: widget.party.displayName,
        formKey: formKey,
        saving: false,
        onSave: () {},
        cards: [
          if (loading)
            const SizedBox(height: 400, child: BillingFormSkeleton())
          else
            AppStateView(
              icon: Icons.cloud_off_rounded,
              iconColor: AppColors.error,
              title: "Couldn't load",
              message: error,
              actionLabel: 'Try again',
              onAction: load,
            ),
        ],
      );
    }
    final listOptions = PartyRules.withSaved(
      priceLists,
      priceList,
      'Unknown price list',
    );
    return SectionFormScaffold(
      title: 'Payment',
      subtitle: widget.party.displayName,
      formKey: formKey,
      saving: saving,
      onSave: save,
      saveLabel: 'Save payment terms',
      cards: [
        FormSectionCard(
          title: 'Payment terms',
          subtitle: 'Payment options and financial terms for this party',
          icon: Icons.credit_card_outlined,
          children: [
            AppDropdownField<String>(
              label: 'Payment Terms',
              value: paymentTerm.isEmpty ? null : paymentTerm,
              options: PartyRules.withSaved(
                PartyRules.paymentTerms,
                paymentTerm,
                'Other',
              ),
              onChanged: (v) => setState(() => paymentTerm = v ?? ''),
            ),
            AppDropdownField<String>(
              label: 'Price List',
              isRequired: isBusiness,
              value: priceList.isEmpty ? null : priceList,
              options: listOptions,
              onChanged: (v) => setState(() => priceList = v ?? ''),
            ),
            if (isBusiness)
              const FormHint('A business party must be assigned a price list.'),
          ],
        ),
        FormSectionCard(
          title: 'Limits & discount',
          icon: Icons.account_balance_wallet_outlined,
          children: [
            FieldPair(
              AppTextField(
                controller: creditLimit,
                label: 'Credit Limit',
                type: FieldType.amount,
                validator: (v) => PartyRules.amountOptional(v),
              ),
              AppTextField(
                controller: commitmentLimit,
                label: 'Commitment Limit',
                type: FieldType.amount,
                validator: (v) => PartyRules.amountOptional(v),
              ),
            ),
            FieldPair(
              AppTextField(
                controller: totalDiscount,
                label: 'Total Discount %',
                type: FieldType.amount,
                prefix: const Icon(
                  Icons.percent_rounded,
                  size: 18,
                  color: AppColors.inputPrefixIcon,
                ),
                validator: (v) => PartyRules.amountOptional(
                  v,
                  max: 100,
                  maxMessage: 'Enter a discount between 0 and 100',
                ),
              ),
              AppDropdownField<String>(
                label: 'Discount Group',
                value: discountGroup.isEmpty ? null : discountGroup,
                options: PartyRules.withSaved(
                  PartyRules.discountGroups,
                  discountGroup,
                  'Other discount group',
                ),
                onChanged: (v) => setState(() => discountGroup = v ?? ''),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
