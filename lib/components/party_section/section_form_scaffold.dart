import 'package:flutter/material.dart';
import 'package:pos_billing/components/animation_components/animated_entry.dart';
import 'package:pos_billing/components/app_bars/app_header_bar.dart';
import 'package:pos_billing/components/common/secure_screen.dart';
import 'package:pos_billing/components/form_components/form_submit_bar.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';

/// Header + scrolling form cards + fixed Save bar – same look as General Info.
/// Cards slide in one after another (form screen, not a list).
class SectionFormScaffold extends StatelessWidget {
  final String title;
  final String subtitle;
  final GlobalKey<FormState> formKey;
  final List<Widget> cards;
  final bool saving;
  final String saveLabel;
  final VoidCallback onSave;
  final List<Widget> headerActions;

  const SectionFormScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.formKey,
    required this.cards,
    required this.saving,
    required this.onSave,
    this.saveLabel = 'Save',
    this.headerActions = const [],
  });

  @override
  Widget build(BuildContext context) {
    // customer banking / patient / insurance details – no screenshots
    return SecureScreen(child: _build(context));
  }

  Widget _build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: Column(
          children: [
            AppHeaderBar(
              title: title,
              subtitle: subtitle,
              onBack: () => Navigator.pop(context),
              actions: headerActions,
            ),
            Expanded(
              child: Form(
                key: formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.lg,
                  ),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  children: [
                    for (int i = 0; i < cards.length; i++) ...[
                      if (i > 0) AppSpacing.gapSm,
                      AnimatedEntry(
                        delay: Duration(milliseconds: 70 * i),
                        duration: const Duration(milliseconds: 450),
                        child: cards[i],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: FormSubmitBar(
          label: saveLabel,
          icon: Icons.check_rounded,
          isLoading: saving,
          onPressed: onSave,
        ),
      ),
    );
  }
}

/// "Set as default" switch row.
class DefaultToggle extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  final String label;
  final String? hint;

  const DefaultToggle({
    super.key,
    required this.value,
    required this.onChanged,
    this.label = 'Set as default',
    this.hint,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: value ? AppColors.accentLight : AppColors.inputFill,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(
          color: value ? AppColors.secondary : AppColors.border,
        ),
      ),
      child: SwitchListTile.adaptive(
        value: value,
        onChanged: onChanged,
        activeTrackColor: AppColors.primary,
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        title: Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        subtitle: hint == null
            ? null
            : Text(
                hint!,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.iconDefault,
                ),
              ),
      ),
    );
  }
}

/// Grey info note at the top of a form card.
class FormHint extends StatelessWidget {
  final String text;
  final IconData icon;

  const FormHint(
    this.text, {
    super.key,
    this.icon = Icons.info_outline_rounded,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.accentLight,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: AppColors.primary),
          AppSpacing.gapXs,
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.accentDark,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Two fields side by side.
class FieldPair extends StatelessWidget {
  final Widget left;
  final Widget right;

  const FieldPair(this.left, this.right, {super.key});

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: left),
      AppSpacing.gapSm,
      Expanded(child: right),
    ],
  );
}
