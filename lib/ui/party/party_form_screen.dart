import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pos_billing/bloc/address/get_address_by_pin_code_bloc/get_address_by_pin_code_bloc.dart';
import 'package:pos_billing/components/app_bars/app_header_bar.dart';
import 'package:pos_billing/components/form_components/form_bottom_bar.dart';
import 'package:pos_billing/components/form_components/form_tab_bar.dart';
import 'package:pos_billing/components/form_components/step_progress_bar.dart';
import 'package:pos_billing/components/party_form/additional_information_section.dart';
import 'package:pos_billing/components/party_form/address_information_section.dart';
import 'package:pos_billing/components/party_form/core_information_section.dart';
import 'package:pos_billing/components/party_form/party_form_placeholder_tab.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/models/party/party_form_data.dart';
import 'package:pos_billing/models/party/party_form_tab.dart';
import 'package:pos_billing/models/party/party_list_model.dart';

/// Add / Edit Party. Pass [party] for edit, null for add.
///
/// Provide the bloc while navigating:
///
///   Navigator.push(context, MaterialPageRoute(
///     builder: (context) => BlocProvider(
///       create: (context) => GetAddressByPinCodeBloc(),
///       child: PartyFormScreen(party: item),
///     ),
///   ));
class PartyFormScreen extends StatefulWidget {
  final PartyListModel? party;

  const PartyFormScreen({super.key, this.party});

  @override
  State<PartyFormScreen> createState() => _PartyFormScreenState();
}

class _PartyFormScreenState extends State<PartyFormScreen> {
  late GetAddressByPinCodeBloc getAddressByPinCodeBloc;

  final PartyFormData data = PartyFormData();
  final Map<PartyFormTab, GlobalKey<FormState>> formKeys = {
    for (final t in PartyFormTab.values) t: GlobalKey<FormState>(),
  };

  PartyFormTab currentTab = PartyFormTab.generalInfo;

  bool isPincodeLoading = false;
  bool isPincodeVerified = false;
  String? pincodeError;

  bool get isEdit => widget.party != null;

  List<PartyFormTab> get tabs => PartyFormTab.forPartyType(data.partyType);

  int get currentIndex => tabs.indexOf(currentTab);

  bool get isLastStep => currentIndex == tabs.length - 1;

  @override
  void initState() {
    super.initState();
    getAddressByPinCodeBloc = BlocProvider.of<GetAddressByPinCodeBloc>(context);
    if (widget.party != null) data.fillFrom(widget.party!);
  }

  @override
  void dispose() {
    data.dispose();
    super.dispose();
  }

  ///****************************************************
  /// Party type -> tabs

  void onPartyTypeChanged(String type) {
    setState(() {
      data.partyType = type;
      // current tab may not exist for Business
      if (!tabs.contains(currentTab)) currentTab = PartyFormTab.generalInfo;
    });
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
      // ignore old responses if the user already changed the pincode
      if (state.pinCode != data.pincodeController.text) return;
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
  /// Navigation between steps

  bool validateTab(PartyFormTab tab) => formKeys[tab]?.currentState?.validate() ?? true;

  void goToTab(PartyFormTab tab) {
    FocusScope.of(context).unfocus();
    setState(() => currentTab = tab);
  }

  void onBack() {
    if (currentIndex > 0) goToTab(tabs[currentIndex - 1]);
  }

  void onNext() {
    if (!validateTab(currentTab)) return;
    if (isLastStep) {
      onSave();
    } else {
      goToTab(tabs[currentIndex + 1]);
    }
  }

  void onSave() {
    // validate every tab; jump to the first one with errors
    for (final tab in tabs) {
      if (!validateTab(tab)) {
        goToTab(tab);
        return;
      }
    }
    if (pincodeError != null) {
      goToTab(PartyFormTab.generalInfo);
      return;
    }
    // TODO: call create / update party API with data.toJson()
    print("Party form payload : ${data.toJson()}");
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('All details are valid. Save API is not connected yet.')),
    );
  }

  ///****************************************************
  /// UI

  @override
  Widget build(BuildContext context) {
    return BlocListener<GetAddressByPinCodeBloc, GetAddressByPinCodeState>(
      listener: onPincodeStateChanged,
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Scaffold(
          backgroundColor: COLORS.background,
          body: Column(
            children: [
              AppHeaderBar(
                title: isEdit ? 'Edit Party' : 'New Party',
                subtitle: isEdit ? (widget.party!.partyCode ?? '') : 'Fill the details to add a party',
                onBack: () => Navigator.pop(context),
                bottom: StepProgressBar(current: currentIndex + 1, total: tabs.length),
              ),
              AppSpacing.gapSm,
              FormTabBar(
                tabs: tabs.map((t) => FormTabItem(label: t.label, icon: t.icon)).toList(),
                currentIndex: currentIndex,
                onTap: (i) => goToTab(tabs[i]),
              ),
              Expanded(
                child: IndexedStack(
                  index: currentIndex,
                  children: tabs.map(tabContent).toList(),
                ),
              ),
            ],
          ),
          bottomNavigationBar: FormBottomBar(
            showBack: currentIndex > 0,
            isLastStep: isLastStep,
            onBack: onBack,
            onNext: onNext,
            saveLabel: isEdit ? 'Update' : 'Save',
          ),
        ),
      ),
    );
  }

  Widget tabContent(PartyFormTab tab) {
    switch (tab) {
      case PartyFormTab.generalInfo:
        return Form(
          key: formKeys[tab],
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              CoreInformationSection(
                data: data,
                onPartyTypeChanged: onPartyTypeChanged,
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
        );
      default:
        return Form(
          key: formKeys[tab],
          child: PartyFormPlaceholderTab(title: tab.label, icon: tab.icon),
        );
    }
  }
}
