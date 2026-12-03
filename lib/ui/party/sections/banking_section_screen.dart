import 'package:flutter/material.dart';
import 'package:pos_billing/components/animation_components/slide_page_route.dart';
import 'package:pos_billing/components/common/info_chip.dart';
import 'package:pos_billing/components/form_components/form_section_card.dart';
import 'package:pos_billing/components/party_section/record_list_screen.dart';
import 'package:pos_billing/components/party_section/section_form_scaffold.dart';
import 'package:pos_billing/components/text_field_components/app_text_field.dart';
import 'package:pos_billing/components/toast/app_toast.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/helper/party_section_rules.dart';
import 'package:pos_billing/models/party/party_list_model.dart';
import 'package:pos_billing/models/party/party_section.dart';
import 'package:pos_billing/models/party/party_section_models.dart';
import 'package:pos_billing/repository/billing_repository.dart';
import 'package:pos_billing/repository/party_section_repository.dart';

/// Banking – bank accounts for payments (/parties/:id/bank-details).
class BankingSectionScreen extends StatelessWidget {
  final PartyListModel party;

  const BankingSectionScreen({super.key, required this.party});

  @override
  Widget build(BuildContext context) {
    final repo = PartySectionRepository.instance;
    final id = party.id ?? '';
    return RecordListScreen<BankAccountModel>(
      section: PartySection.banking,
      party: party,
      addLabel: 'Add bank account',
      emptyMessage:
          'Add the bank accounts used to pay or receive money from this party.',
      load: () => repo.bankAccounts(id),
      card: (b) => RecordCardData(
        title: b.bankName.isEmpty ? 'Bank account' : b.bankName,
        subtitle: b.maskedAccount,
        lines: [
          [
            if (b.ifscCode.isNotEmpty) 'IFSC ${b.ifscCode}',
            b.branch,
          ].where((e) => e.isNotEmpty).join('  ·  '),
        ],
        isDefault: b.isDefault,
        chips: [
          if (b.ifscCode.isNotEmpty)
            const InfoChip(label: 'IFSC', icon: Icons.verified_outlined),
        ],
      ),
      isDefault: (b) => b.isDefault,
      openForm: (ctx, b, all) => Navigator.push<bool>(
        ctx,
        SlidePageRoute(
          page: BankFormScreen(party: party, account: b, all: all),
        ),
      ),
      delete: (b) => repo.deleteBankAccount(id, b.id),
      setDefault: (b, all) => repo.setDefaultBankAccount(id, b, all),
    );
  }
}

class BankFormScreen extends StatefulWidget {
  final PartyListModel party;
  final BankAccountModel? account;
  final List<BankAccountModel> all;

  const BankFormScreen({
    super.key,
    required this.party,
    required this.account,
    required this.all,
  });

  @override
  State<BankFormScreen> createState() => _BankFormScreenState();
}

enum _IfscStatus { none, checking, valid, invalid, unverified }

class _BankFormScreenState extends State<BankFormScreen> {
  final repo = PartySectionRepository.instance;
  final formKey = GlobalKey<FormState>();
  late final BankAccountModel b =
      widget.account ?? BankAccountModel(isDefault: widget.all.isEmpty);
  late final bankName = TextEditingController(text: b.bankName);
  late final accountNumber = TextEditingController(text: b.accountNumber);
  late final branch = TextEditingController(text: b.branch);
  late final ifsc = TextEditingController(text: b.ifscCode);
  late bool isDefault = b.isDefault;
  bool saving = false;

  /// What the record looked like when the form opened – only changes are sent.
  Map<String, dynamic>? original;

  _IfscStatus ifscStatus = _IfscStatus.none;
  IfscInfo? ifscInfo;
  String _latestIfsc = '';

  @override
  void initState() {
    super.initState();
    original = widget.account?.toPayload();
    if (b.ifscCode.isNotEmpty) checkIfsc(b.ifscCode);
  }

  @override
  void dispose() {
    for (final t in [bankName, accountNumber, branch, ifsc]) {
      t.dispose();
    }
    super.dispose();
  }

  void checkIfsc(String value) {
    final code = value.trim().toUpperCase();
    _latestIfsc = code;
    if (!PartyRules.ifsc.hasMatch(code)) {
      setState(() {
        ifscStatus = _IfscStatus.none;
        ifscInfo = null;
        // bank / branch belong to a verified IFSC only
        if (code != b.ifscCode) {
          bankName.clear();
          branch.clear();
        }
      });
      return;
    }
    setState(() => ifscStatus = _IfscStatus.checking);
    repo
        .lookupIfsc(code)
        .then((info) {
          if (!mounted || code != _latestIfsc) return;
          setState(() {
            ifscInfo = info;
            ifscStatus = info == null ? _IfscStatus.invalid : _IfscStatus.valid;
            // Bank Name and Branch come from the IFSC (read only)
            if (info != null) {
              bankName.text = info.bank;
              branch.text = info.branch;
            } else {
              bankName.clear();
              branch.clear();
            }
          });
        })
        .catchError((Object _) {
          // service unreachable → don't block the save
          if (mounted && code == _latestIfsc)
            setState(() => ifscStatus = _IfscStatus.unverified);
        });
  }

  /// IFSC is required – it is what fills Bank Name and Branch.
  String? validateIfsc(String? v) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return 'IFSC code is required';
    if (!PartyRules.ifsc.hasMatch(s))
      return 'Enter a valid 11-character IFSC code (e.g. HDFC0001234)';
    if (ifscStatus == _IfscStatus.invalid)
      return 'This IFSC code does not exist';
    if (ifscStatus == _IfscStatus.checking) return 'Verifying IFSC code…';
    return null;
  }

  String? validateBankName(String? v) {
    if ((v ?? '').trim().isNotEmpty) return null;
    return bankEditable
        ? 'Bank name is required'
        : 'Enter a valid IFSC code to fill the bank name';
  }

  /// Only when the IFSC service can't be reached are Bank Name / Branch typed by hand.
  bool get bankEditable => ifscStatus == _IfscStatus.unverified;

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
    b
      ..bankName = bankName.text.trim()
      ..accountNumber = accountNumber.text.trim()
      ..branch = branch.text.trim()
      ..ifscCode = ifsc.text.trim().toUpperCase()
      ..isDefault = isDefault;
    setState(() => saving = true);
    try {
      final sent = await repo.saveBankAccount(
        widget.party.id ?? '',
        b,
        widget.all,
        original: original,
      );
      if (!mounted) return;
      if (!sent) {
        AppToast.info(context, 'Nothing changed.', title: 'No changes');
        Navigator.pop(context, false);
        return;
      }
      AppToast.success(context, 'Bank account saved');
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted)
        AppToast.error(context, e.message, title: "Couldn't save bank account");
    } catch (_) {
      if (mounted) AppToast.error(context, 'Something went wrong');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = ifscInfo;
    return SectionFormScaffold(
      title: widget.account == null ? 'New bank account' : 'Edit bank account',
      subtitle: widget.party.displayName,
      formKey: formKey,
      saving: saving,
      onSave: save,
      saveLabel: 'Save bank account',
      cards: [
        FormSectionCard(
          title: 'Bank details',
          subtitle: 'Used for payments – double-check every digit',
          icon: Icons.account_balance_outlined,
          children: [
            AppTextField(
              controller: ifsc,
              label: 'IFSC Code',
              isRequired: true,
              type: FieldType.pan, // A–Z / 0–9, upper case
              hint: 'HDFC0001234',
              maxLength: 11,
              validator: validateIfsc,
              onChanged: checkIfsc,
              isLoading: ifscStatus == _IfscStatus.checking,
              isVerified: ifscStatus == _IfscStatus.valid,
            ),
            if (info != null && ifscStatus == _IfscStatus.valid)
              FormHint(
                '${info.bank} · ${info.branch}',
                icon: Icons.verified_rounded,
              )
            else if (ifscStatus == _IfscStatus.unverified)
              const FormHint(
                "Couldn't verify the IFSC right now – enter the bank name and branch yourself.",
                icon: Icons.wifi_off_rounded,
              ),
            AppTextField(
              controller: bankName,
              label: 'Bank Name',
              isRequired: true,
              type: bankEditable ? FieldType.text : FieldType.locked,
              hint: bankEditable
                  ? 'Enter bank name'
                  : 'Fills in from the IFSC code',
              validator: validateBankName,
            ),
            AppTextField(
              controller: accountNumber,
              label: 'Account Number',
              type: FieldType.phone, // digits-only keyboard + filter
              isRequired: true,
              hint: '9–18 digits',
              maxLength: 18,
              validator: (v) {
                final s = (v ?? '').trim();
                if (s.isEmpty) return 'Account number is required';
                return PartyRules.accountNumber.hasMatch(s)
                    ? null
                    : 'Account number must be 9–18 digits';
              },
              prefix: const Icon(
                Icons.numbers_rounded,
                size: 20,
                color: AppColors.inputPrefixIcon,
              ),
            ),
            AppTextField(
              controller: branch,
              label: 'Branch Name',
              type: bankEditable ? FieldType.text : FieldType.locked,
              hint: bankEditable
                  ? 'Enter branch name'
                  : 'Fills in from the IFSC code',
            ),
            DefaultToggle(
              value: isDefault,
              onChanged: (v) => setState(() => isDefault = v),
              hint: 'Used first for payments',
            ),
          ],
        ),
        const FormHint(
          'Enter the IFSC code – Bank Name and Branch fill in from it. You can add several accounts for different purposes.',
          icon: Icons.lightbulb_outline_rounded,
        ),
      ],
    );
  }
}
