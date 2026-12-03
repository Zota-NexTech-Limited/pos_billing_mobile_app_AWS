import 'package:flutter/material.dart';
import 'package:pos_billing/components/billing/billing_list_skeleton.dart';
import 'package:pos_billing/components/common/app_state_view.dart';
import 'package:pos_billing/components/dropdown_components/app_dropdown_field.dart';
import 'package:pos_billing/components/form_components/form_section_card.dart';
import 'package:pos_billing/components/party_section/section_form_scaffold.dart';
import 'package:pos_billing/components/text_field_components/app_text_field.dart';
import 'package:pos_billing/components/text_field_components/date_picker_text_field.dart';
import 'package:pos_billing/components/toast/app_toast.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/helper/party_section_rules.dart';
import 'package:pos_billing/models/party/party_list_model.dart';
import 'package:pos_billing/models/party/party_section.dart';
import 'package:pos_billing/models/party/party_section_models.dart';
import 'package:pos_billing/repository/billing_repository.dart';
import 'package:pos_billing/repository/party_section_repository.dart';

/// Patient Info – medical details of an individual party (/parties/:id/patient-info, one record).
class PatientInfoSectionScreen extends StatefulWidget {
  final PartyListModel party;

  const PatientInfoSectionScreen({super.key, required this.party});

  @override
  State<PatientInfoSectionScreen> createState() =>
      _PatientInfoSectionScreenState();
}

class _PatientInfoSectionScreenState extends State<PatientInfoSectionScreen> {
  final repo = PartySectionRepository.instance;
  final formKey = GlobalKey<FormState>();
  PatientInfoModel info = PatientInfoModel();

  /// Saved patient info when the screen opened (null = none saved yet).
  Map<String, dynamic>? original;

  final patientName = TextEditingController();
  final abha = TextEditingController();
  final weight = TextEditingController();
  final height = TextEditingController();
  final doctor = TextEditingController();
  final idNumber = TextEditingController();
  final history = TextEditingController();
  final allergies = TextEditingController();
  final medications = TextEditingController();
  final emergencyName = TextEditingController();
  final emergencyPhone = TextEditingController();
  String gender = '';
  String bloodGroup = '';
  String idType = '';
  DateTime? dob;

  bool loading = true;
  String? error;
  bool saving = false;

  List<TextEditingController> get _controllers => [
    patientName,
    abha,
    weight,
    height,
    doctor,
    idNumber,
    history,
    allergies,
    medications,
    emergencyName,
    emergencyPhone,
  ];

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final p = await repo.patientInfo(widget.party.id ?? '');
      original = p?.toPayload();
      final party = widget.party;
      final i =
          p ??
          PatientInfoModel(
            patientName: party.displayName,
            gender: party.gender ?? '',
            dob: (party.dob ?? '').length >= 10
                ? party.dob!.substring(0, 10)
                : '',
          );
      if (!mounted) return;
      setState(() {
        info = i;
        patientName.text = i.patientName;
        abha.text = i.abhaNumber;
        weight.text = i.weight;
        height.text = i.height;
        doctor.text = i.primaryDoctor;
        idNumber.text = i.idProofNumber;
        history.text = i.medicalHistory;
        allergies.text = i.allergies;
        medications.text = i.currentMedications;
        emergencyName.text = i.emergencyContact;
        emergencyPhone.text = i.emergencyContactNumber;
        gender = PartyRules.genders.any((g) => g.value == i.gender)
            ? i.gender
            : '';
        bloodGroup = i.bloodGroup;
        idType = i.idProofType;
        dob = i.dobDate;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) setState(() => error = "Couldn't load patient info");
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  String? validateMeasure(
    String? v, {
    required double max,
    required String unit,
    required String what,
  }) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return null;
    final d = double.tryParse(s);
    if (d == null || d <= 0) return 'Enter a $what greater than 0';
    if (d > max) return 'Enter a realistic $what in $unit';
    return null;
  }

  String? validateIdNumber(String? v) {
    final s = (v ?? '').trim().toUpperCase();
    if (s.isEmpty) return null;
    if (idType.isEmpty) return 'Select an ID proof type first';
    final rule = PartyRules.idProofRules[idType];
    if (rule != null && !RegExp(rule.$1).hasMatch(s))
      return 'Enter a valid ${rule.$2}';
    return null;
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
    info
      ..patientName = patientName.text.trim()
      ..gender = gender
      ..abhaNumber = abha.text.trim()
      ..bloodGroup = bloodGroup
      ..dob = apiDate(dob)
      ..weight = weight.text.trim()
      ..height = height.text.trim()
      ..primaryDoctor = doctor.text.trim()
      ..idProofType = idType
      ..idProofNumber = idNumber.text.trim().toUpperCase()
      ..medicalHistory = history.text.trim()
      ..allergies = allergies.text.trim()
      ..currentMedications = medications.text.trim()
      ..emergencyContact = emergencyName.text.trim()
      ..emergencyContactNumber = emergencyPhone.text.trim();
    if (!info.isFilled) {
      AppToast.info(context, 'Fill at least one field to save patient info.');
      return;
    }
    setState(() => saving = true);
    try {
      final (id, sent) = await repo.savePatientInfo(
        widget.party.id ?? '',
        info,
        original: original,
      );
      if (id.isNotEmpty) info.id = id;
      if (!mounted) return;
      if (!sent) {
        AppToast.info(context, 'Nothing changed.', title: 'No changes');
        Navigator.pop(context, const PartySectionStatus(isComplete: true));
        return;
      }
      AppToast.success(context, 'Patient info saved');
      Navigator.pop(context, const PartySectionStatus(isComplete: true));
    } on ApiException catch (e) {
      if (mounted)
        AppToast.error(context, e.message, title: "Couldn't save patient info");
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
        title: 'Patient Info',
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
    final idRule = PartyRules.idProofRules[idType];
    return SectionFormScaffold(
      title: 'Patient Info',
      subtitle: widget.party.displayName,
      formKey: formKey,
      saving: saving,
      onSave: save,
      saveLabel: 'Save patient info',
      cards: [
        FormSectionCard(
          title: 'Patient',
          subtitle: 'Basic medical profile',
          icon: Icons.monitor_heart_outlined,
          children: [
            AppTextField(
              controller: patientName,
              label: 'Patient Name',
              type: FieldType.name,
            ),
            FieldPair(
              AppDropdownField<String>(
                label: 'Gender',
                value: gender.isEmpty ? null : gender,
                options: PartyRules.genders,
                onChanged: (v) => setState(() => gender = v ?? ''),
              ),
              AppDropdownField<String>(
                label: 'Blood Group',
                value: bloodGroup.isEmpty ? null : bloodGroup,
                options: PartyRules.withSaved(
                  PartyRules.bloodGroups,
                  bloodGroup,
                  'Other',
                ),
                onChanged: (v) => setState(() => bloodGroup = v ?? ''),
              ),
            ),
            DatePickerTextField(
              label: 'Date of Birth',
              value: dob,
              lastDate: DateTime.now(),
              onChanged: (d) => setState(() => dob = d),
              validator: (d) => d != null && d.isAfter(DateTime.now())
                  ? 'Date of birth cannot be in the future'
                  : null,
            ),
            FieldPair(
              AppTextField(
                controller: weight,
                label: 'Weight (kg)',
                type: FieldType.amount,
                validator: (v) =>
                    validateMeasure(v, max: 700, unit: 'kg', what: 'weight'),
              ),
              AppTextField(
                controller: height,
                label: 'Height (cm)',
                type: FieldType.amount,
                validator: (v) =>
                    validateMeasure(v, max: 300, unit: 'cm', what: 'height'),
              ),
            ),
            AppTextField(
              controller: abha,
              label: 'ABHA Number',
              hint: '14-digit health ID',
            ),
            AppTextField(controller: doctor, label: 'Primary Doctor'),
          ],
        ),
        FormSectionCard(
          title: 'ID proof',
          icon: Icons.badge_outlined,
          children: [
            AppDropdownField<String>(
              label: 'ID Proof Type',
              value: idType.isEmpty ? null : idType,
              options: PartyRules.withSaved(
                PartyRules.idProofTypes,
                idType,
                'Other',
              ),
              onChanged: (v) => setState(() => idType = v ?? ''),
            ),
            AppTextField(
              key: ValueKey('id-$idType'),
              controller: idNumber,
              label: 'ID Proof Number',
              type: FieldType.pan, // A–Z / 0–9, upper case
              hint: idRule?.$2 ?? 'Select the ID proof type first',
              maxLength: idRule?.$3 ?? 20,
              validator: validateIdNumber,
            ),
          ],
        ),
        FormSectionCard(
          title: 'Medical details',
          subtitle: 'Optional',
          icon: Icons.medical_information_outlined,
          children: [
            AppTextField(
              controller: history,
              label: 'Medical History',
              type: FieldType.multiline,
            ),
            AppTextField(
              controller: allergies,
              label: 'Allergies',
              type: FieldType.multiline,
            ),
            AppTextField(
              controller: medications,
              label: 'Current Medications',
              type: FieldType.multiline,
            ),
          ],
        ),
        FormSectionCard(
          title: 'Emergency contact',
          icon: Icons.emergency_outlined,
          children: [
            AppTextField(
              controller: emergencyName,
              label: 'Contact Name',
              type: FieldType.name,
            ),
            AppTextField(
              controller: emergencyPhone,
              label: 'Contact Number',
              type: FieldType.phone,
              validator: PartyRules.phoneOptional,
            ),
          ],
        ),
      ],
    );
  }
}
