import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pos_billing/bloc/address/get_address_by_pin_code_bloc/get_address_by_pin_code_bloc.dart';
import 'package:pos_billing/bloc/party/party_bloc/party_bloc.dart';
import 'package:pos_billing/bloc/warehouse/get_warehouse_by_id_bloc/get_warehouse_by_id_bloc.dart';
import 'package:pos_billing/components/app_bars/app_header_bar.dart';
import 'package:pos_billing/components/common/confirm_dialog.dart';
import 'package:pos_billing/components/form_components/form_submit_bar.dart';
import 'package:pos_billing/components/party_form/additional_information_section.dart';
import 'package:pos_billing/components/party_form/address_information_section.dart';
import 'package:pos_billing/components/party_form/core_information_section.dart';
import 'package:pos_billing/components/toast/app_toast.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/helper/config.dart';
import 'package:pos_billing/helper/jwt_helper.dart';
import 'package:pos_billing/models/party/party_form_data.dart';
import 'package:pos_billing/models/party/party_list_model.dart';
import 'package:pos_billing/ui/party/party_details_screen.dart';

/// Create a party (party == null) or edit its General Info.
///
///  • Create → on save, replaces itself with Party Details (setup mode).
///  • Edit   → on save, pops and returns the updated party.
///
/// Provide the blocs while navigating:
///
///   Navigator.push(context, MaterialPageRoute(
///     builder: (context) => MultiBlocProvider(
///       providers: [
///         BlocProvider(create: (context) => PartyBloc()),
///         BlocProvider(create: (context) => GetAddressByPinCodeBloc()),
///         BlocProvider(create: (context) => GetWarehouseByIdBloc()),
///       ],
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
  late PartyBloc partyBloc;
  late GetAddressByPinCodeBloc getAddressByPinCodeBloc;
  late GetWarehouseByIdBloc getWarehouseByIdBloc;

  final GlobalKey<FormState> formKey = GlobalKey<FormState>();
  final ScrollController scrollController = ScrollController();
  final PartyFormData data = PartyFormData();
  late String initialSnapshot;

  bool isSaving = false;
  bool isLoadingParty = false;
  bool isLoadingWarehouses = false;

  /// Latest party from GET /parties/code/{code} (edit). Used as base for PATCH.
  PartyListModel? party;
  bool isPincodeLoading = false;
  bool isPincodeVerified = false;
  String? pincodeError;

  bool get isEdit => widget.party != null;

  @override
  void initState() {
    super.initState();
    partyBloc = BlocProvider.of<PartyBloc>(context);
    getAddressByPinCodeBloc = BlocProvider.of<GetAddressByPinCodeBloc>(context);
    getWarehouseByIdBloc = BlocProvider.of<GetWarehouseByIdBloc>(context);

    party = widget.party;
    if (party != null) {
      // show list data straight away, then refresh with the full party from the API
      data.fillFrom(party!);
      if ((party!.partyCode ?? '').isNotEmpty) {
        partyBloc.add(GetPartyByCodeEvent(partyCode: party!.partyCode!));
      } else {
        loadVendorWarehouses();
      }
    }
    initialSnapshot = data.snapshot();
  }

  /// "Is Vendor For" ids → GET /warehouse/{id} for each, then auto-select them.
  void loadVendorWarehouses() {
    final ids = data.vendorFor;
    if (ids.isEmpty) return;
    getWarehouseByIdBloc.add(FetchWarehousesByIdsEvent(warehouseIds: ids));
  }

  void onWarehouseStateChanged(
    BuildContext context,
    GetWarehouseByIdState state,
  ) {
    if (state is GetWarehouseByIdLoadingState) {
      setState(() => isLoadingWarehouses = true);
    } else if (state is GetWarehouseByIdSuccessState) {
      setState(() {
        isLoadingWarehouses = false;
        // replace the id-only placeholders with full warehouses (keeps order)
        final byId = {for (final w in state.warehouseList) w.id: w};
        data.vendorForWarehouses = data.vendorForWarehouses
            .map((w) => byId[w.id] ?? w)
            .toList();
      });
    } else if (state is GetWarehouseByIdFailedState) {
      setState(() => isLoadingWarehouses = false);
      AppToast.warning(
        context,
        'Selected warehouses are kept, but their names could not be loaded.',
        title: "Couldn't load warehouses",
      );
    }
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
    } else if (isPincodeVerified ||
        pincodeError != null ||
        data.stateController.text.isNotEmpty) {
      setState(() {
        data.clearPincodeAddress();
        isPincodeVerified = false;
        pincodeError = null;
      });
    }
  }

  void onPincodeStateChanged(
    BuildContext context,
    GetAddressByPinCodeState state,
  ) {
    if (state is FetchAddressByPinCodeLoadingState) {
      setState(() {
        isPincodeLoading = true;
        pincodeError = null;
      });
    } else if (state is FetchAddressByPinCodeSuccessState) {
      if (state.pinCode != data.pincodeController.text)
        return; // user changed pincode meanwhile
      setState(() {
        isPincodeLoading = false;
        isPincodeVerified = true;
        data.stateController.text = state.stateList.isNotEmpty
            ? state.stateList.first
            : '';
        data.cityController.text = state.cityList.isNotEmpty
            ? state.cityList.first
            : '';
        data.regionController.text = state.regionList.isNotEmpty
            ? state.regionList.first
            : '';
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
    FocusManager.instance.primaryFocus?.unfocus();
    final isValid = formKey.currentState?.validate() ?? false;
    if (!isValid || pincodeError != null) {
      AppToast.error(
        context,
        pincodeError ?? 'Please fix the highlighted fields and try again.',
        title: 'Check the details',
      );
      return;
    }

    final userId = Config.userId.isNotEmpty
        ? Config.userId
        : JwtHelper.userId(Config.accessToken);

    if (isEdit) {
      // PATCH /parties/{id}
      partyBloc.add(
        UpdatePartyEvent(
          partyId: party!.id ?? '',
          body: data.toUpdateJson(base: party!, userId: userId),
        ),
      );
      return;
    }

    // POST /parties
    partyBloc.add(CreatePartyEvent(body: data.toCreateJson(userId: userId)));
  }

  void onPartyStateChanged(BuildContext context, PartyState state) {
    if (state is CreatePartyLoadingState) {
      setState(() => isSaving = true);
    } else if (state is CreatePartySuccessState) {
      setState(() => isSaving = false);
      AppToast.success(context, state.message, title: 'Party created');
      // use the party returned by the API; fall back to the form values
      final createdParty = state.party ?? data.toPartyModel();
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) =>
              PartyDetailsScreen(party: createdParty, isNewlyCreated: true),
        ),
        result: true,
      );
    } else if (state is CreatePartyFailedState) {
      setState(() => isSaving = false);
      AppToast.error(context, state.message, title: 'Could not create party');
    }
    /// Edit: load full party
    else if (state is GetPartyByCodeLoadingState) {
      setState(() => isLoadingParty = true);
    } else if (state is GetPartyByCodeSuccessState) {
      setState(() {
        isLoadingParty = false;
        party = state.party;
        data.fillFrom(state.party);
        initialSnapshot = data.snapshot();
      });
      loadVendorWarehouses();
    } else if (state is GetPartyByCodeFailedState) {
      setState(() => isLoadingParty = false);
      AppToast.warning(
        context,
        'Showing the details from the list. ${state.message}',
        title: "Couldn't load latest details",
      );
      loadVendorWarehouses();
    }
    /// Edit: save
    else if (state is UpdatePartyLoadingState) {
      setState(() => isSaving = true);
    } else if (state is UpdatePartySuccessState) {
      setState(() => isSaving = false);
      AppToast.success(context, state.message, title: 'Party updated');
      Navigator.pop(context, state.party ?? data.toPartyModel(base: party));
    } else if (state is UpdatePartyFailedState) {
      setState(() => isSaving = false);
      AppToast.error(context, state.message, title: 'Could not update party');
    }
  }

  /// Ask before leaving with unsaved changes.
  Future<void> onBackPressed() async {
    if (isSaving) return; // don't leave while the API call is running
    if (isLoadingParty) {
      Navigator.pop(context);
      return;
    }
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
      child: MultiBlocListener(
        listeners: [
          BlocListener<PartyBloc, PartyState>(listener: onPartyStateChanged),
          BlocListener<GetAddressByPinCodeBloc, GetAddressByPinCodeState>(
            listener: onPincodeStateChanged,
          ),
          BlocListener<GetWarehouseByIdBloc, GetWarehouseByIdState>(
            listener: onWarehouseStateChanged,
          ),
        ],
        child: GestureDetector(
          onTap: () => FocusScope.of(context).unfocus(),
          child: Scaffold(
            backgroundColor: AppColors.background,
            body: Column(
              children: [
                AppHeaderBar(
                  title: isEdit ? 'Edit General Info' : 'New Party',
                  subtitle: isEdit
                      ? [
                          party!.displayName,
                          party!.partyCode,
                        ].where((e) => (e ?? '').isNotEmpty).join(' · ')
                      : 'Only the basics – add more details later',
                  onBack: onBackPressed,
                ),
                // slim loader while the latest party details load
                AnimatedSize(
                  duration: const Duration(milliseconds: 200),
                  child: isLoadingParty
                      ? const LinearProgressIndicator(
                          minHeight: 3,
                          color: AppColors.primary,
                          backgroundColor: AppColors.navyLight,
                        )
                      : const SizedBox(width: double.infinity),
                ),
                Expanded(
                  // form is read-only until the latest data has loaded
                  child: AbsorbPointer(
                    absorbing: isLoadingParty,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 200),
                      opacity: isLoadingParty ? 0.5 : 1,
                      child: Form(
                        key: formKey,
                        child: ListView(
                          controller: scrollController,
                          padding: const EdgeInsets.all(AppSpacing.md),
                          children: [
                            CoreInformationSection(
                              data: data,
                              isLoadingWarehouses: isLoadingWarehouses,
                              onPartyTypeChanged: (type) =>
                                  setState(() => data.partyType = type),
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
                  ),
                ),
              ],
            ),
            bottomNavigationBar: FormSubmitBar(
              label: isEdit ? 'Save Changes' : 'Create Party',
              icon: isEdit
                  ? Icons.check_rounded
                  : Icons.person_add_alt_1_rounded,
              isLoading: isSaving,
              onPressed: isLoadingParty ? () {} : onSave,
            ),
          ),
        ),
      ),
    );
  }
}
