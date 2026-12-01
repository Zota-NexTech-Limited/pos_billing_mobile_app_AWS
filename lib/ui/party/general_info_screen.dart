import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pos_billing/bloc/address/get_address_by_pin_code_bloc/get_address_by_pin_code_bloc.dart';
import 'package:pos_billing/components/app_bars/app_header_bar.dart';
import 'package:pos_billing/components/common/confirm_dialog.dart';
import 'package:pos_billing/components/form_components/form_submit_bar.dart';
import 'package:pos_billing/components/party_form/additional_information_section.dart';
import 'package:pos_billing/components/party_form/address_information_section.dart';
import 'package:pos_billing/components/party_form/core_information_section.dart';
import 'package:pos_billing/components/toast/app_toast.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/models/party/party_form_data.dart';
import 'package:pos_billing/models/party/party_list_model.dart';
import 'package:pos_billing/ui/party/party_details_screen.dart';

/// Create a party (party == null) or edit its General Info.
///
///  • Create → on save, replaces itself with Party Details (setup mode).
///  • Edit   → on save, pops and returns the updated party.
///
/// Provide the bloc while navigating:
///
///   Navigator.push(context, MaterialPageRoute(
///     builder: (context) => BlocProvider(
///       create: (context) => GetAddressByPinCodeBloc(),
///       child: GeneralInfoScreen(party: party),
///     ),
///   ));
class GeneralInfoScreen extends StatefulWidget {
  final PartyListModel? party;

  const GeneralInfoScreen({super.key, this.party});

  @override
  State<GeneralInfoScreen> createState() => _GeneralInfoScreenState();
}

class _GeneralInfoScreenState extends State<GeneralInfoScreen> {
  late GetAddressByPinCodeBloc getAddressByPinCodeBloc;

  final GlobalKey<FormState> formKey = GlobalKey<FormState>();
  final ScrollController scrollController = ScrollController();
  final PartyFormData data = PartyFormData();
  late String initialSnapshot;

  bool isSaving = false;
  bool isPincodeLoading = false;
  bool isPincodeVerified = false;
  String? pincodeError;

  bool get isEdit => widget.party != null;

  @override
  void initState() {
    super.initState();
    getAddressByPinCodeBloc = BlocProvider.of<GetAddressByPinCodeBloc>(context);
    if (widget.party != null) data.fillFrom(widget.party!);
    initialSnapshot = data.snapshot();
  }

  @override
  void dispose() {
    data.dispose();
    scrollController.dispose();
    super.dispose();
  }

  ///****************************************************
  /// Pincode – call the API only when exactly 6 digits are entered

  void onPincodeChanged(String value) {
    if (value.length == 6) {
      getAddressByPinCodeBloc.add(FetchAddressByPinCodeEvent(pinCode: value));
    } else if (isPincodeVerified || pincodeError != null || data.stateController.text.isNotEmpty) {
      setState(() {
        data.clearPincodeAddress();
        isPincodeVerified = false;
        pincodeError = null;
      });
    }
  }

  void onPincodeStateChanged(BuildContext context, GetAddressByPinCodeState state) {
    if (state is FetchAddressByPinCodeLoadingState) {
      setState(() {
        isPincodeLoading = true;
        pincodeError = null;
      });
    } else if (state is FetchAddressByPinCodeSuccessState) {
      if (state.pinCode != data.pincodeController.text) return; // user changed pincode meanwhile
      setState(() {
        isPincodeLoading = false;
        isPincodeVerified = true;
        data.stateController.text = state.stateList.isNotEmpty ? state.stateList.first : '';
        data.cityController.text = state.cityList.isNotEmpty ? state.cityList.first : '';
        data.regionController.text = state.regionList.isNotEmpty ? state.regionList.first : '';
        data.areaSuggestions = state.areaList;
        if (data.areaController.text.isEmpty && state.areaList.isNotEmpty) {
          data.areaController.text = state.areaList.first;
        }
      });
    } else if (state is FetchAddressByPinCodeFailedState) {
      setState(() {
        isPincodeLoading = false;
        isPincodeVerified = false;
        pincodeError = state.message;
        data.clearPincodeAddress();
      });
    }
  }

  ///****************************************************
  /// Save / back

  void onSave() {
    FocusScope.of(context).unfocus();
    final isValid = formKey.currentState?.validate() ?? false;
    if (!isValid || pincodeError != null) {
      AppToast.error(
        context,
        pincodeError ?? 'Please fix the highlighted fields and try again.',
        title: 'Check the details',
      );
      return;
    }

    // TODO: call create / update party API with data.toJson() and use the party it returns.
    print("Party payload : ${data.toJson()}");
    final savedParty = data.toPartyModel(base: widget.party);

    if (isEdit) {
      Navigator.pop(context, savedParty);
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => PartyDetailsScreen(party: savedParty, isNewlyCreated: true)),
        result: true,
      );
    }
  }

  /// Ask before leaving with unsaved changes.
  Future<void> onBackPressed() async {
    if (data.snapshot() == initialSnapshot) {
      Navigator.pop(context);
      return;
    }
    final discard = await ConfirmDialog.show(
      context,
      title: isEdit ? 'Discard changes?' : 'Discard this party?',
      message: 'The details you entered will be lost.',
      confirmLabel: 'Discard',
      cancelLabel: 'Keep editing',
      isDestructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (discard && mounted) Navigator.pop(context);
  }

  ///****************************************************
  /// UI

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onBackPressed();
      },
      child: BlocListener<GetAddressByPinCodeBloc, GetAddressByPinCodeState>(
        listener: onPincodeStateChanged,
        child: GestureDetector(
          onTap: () => FocusScope.of(context).unfocus(),
          child: Scaffold(
            backgroundColor: COLORS.background,
            body: Column(
              children: [
                AppHeaderBar(
                  title: isEdit ? 'Edit General Info' : 'New Party',
                  subtitle: isEdit ? widget.party!.displayName : 'Only the basics – add more details later',
                  onBack: onBackPressed,
                ),
                Expanded(
                  child: Form(
                    key: formKey,
                    child: ListView(
                      controller: scrollController,
                      padding: const EdgeInsets.all(AppSpacing.md),
                      children: [
                        CoreInformationSection(
                          data: data,
                          onPartyTypeChanged: (type) => setState(() => data.partyType = type),
                          onChanged: () => setState(() {}),
                        ),
                        AppSpacing.gapSm,
                        AddressInformationSection(
                          data: data,
                          isPincodeLoading: isPincodeLoading,
                          isPincodeVerified: isPincodeVerified,
                          pincodeError: pincodeError,
                          onPincodeChanged: onPincodeChanged,
                        ),
                        AppSpacing.gapSm,
                        AdditionalInformationSection(
                          data: data,
                          onChanged: () => setState(() {}),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            bottomNavigationBar: FormSubmitBar(
              label: isEdit ? 'Save Changes' : 'Create Party',
              icon: isEdit ? Icons.check_rounded : Icons.person_add_alt_1_rounded,
              isLoading: isSaving,
              onPressed: onSave,
            ),
          ),
        ),
      ),
    );
  }
}
