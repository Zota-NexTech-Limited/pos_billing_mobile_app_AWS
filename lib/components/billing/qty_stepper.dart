import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/helper/colors.dart';

/// [ − ]  12  [ + ]  – tap the number to type a quantity.
class QtyStepper extends StatelessWidget {
  final double value;
  final double min;
  final double? max;
  final ValueChanged<double> onChanged;
  final bool enabled;
  final bool compact;

  const QtyStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max,
    this.enabled = true,
    this.compact = false,
  });

  double _clamp(double v) {
    var x = v < min ? min : v;
    if (max != null && x > max!) x = max!;
    return x;
  }

  Future<void> _typeValue(BuildContext context) async {
    final entered = await showDialog<double>(
      context: context,
      builder: (_) => _QtyDialog(initial: value, max: max),
    );
    if (entered != null) onChanged(_clamp(entered));
  }

  @override
  Widget build(BuildContext context) {
    final size = compact ? 30.0 : 36.0;
    final canDec = enabled && value > min;
    final canInc = enabled && (max == null || value < max!);
    return Container(
      decoration: BoxDecoration(
        color: AppColors.inputFill,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      padding: const EdgeInsets.all(3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _StepButton(
            icon: Icons.remove_rounded,
            size: size,
            onTap: canDec ? () => onChanged(_clamp(value - 1)) : null,
          ),
          InkWell(
            onTap: enabled ? () => _typeValue(context) : null,
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            child: Container(
              constraints: BoxConstraints(minWidth: compact ? 34 : 42),
              height: size,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
              child: Text(
                Money.qty(value),
                style: TextStyle(
                  fontSize: compact ? 14 : 15.5,
                  fontWeight: FontWeight.w800,
                  color: enabled
                      ? AppColors.textPrimary
                      : AppColors.iconDisabled,
                ),
              ),
            ),
          ),
          _StepButton(
            icon: Icons.add_rounded,
            size: size,
            filled: true,
            onTap: canInc ? () => onChanged(_clamp(value + 1)) : null,
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  final IconData icon;
  final double size;
  final bool filled;
  final VoidCallback? onTap;

  const _StepButton({
    required this.icon,
    required this.size,
    this.filled = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final bg = !enabled
        ? Colors.transparent
        : filled
        ? AppColors.primary
        : AppColors.cardBackground;
    final fg = !enabled
        ? AppColors.iconDisabled
        : filled
        ? AppColors.iconOnPrimary
        : AppColors.primary;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      child: InkWell(
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, size: size * 0.55, color: fg),
        ),
      ),
    );
  }
}

class _QtyDialog extends StatefulWidget {
  final double initial;
  final double? max;

  const _QtyDialog({required this.initial, this.max});

  @override
  State<_QtyDialog> createState() => _QtyDialogState();
}

class _QtyDialogState extends State<_QtyDialog> {
  late final TextEditingController controller = TextEditingController(
    text: Money.qty(widget.initial),
  );

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void _submit() {
    final v = double.tryParse(controller.text.trim());
    Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.cardBackground,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
      ),
      title: const Text(
        'Quantity',
        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
      ),
      content: TextField(
        controller: controller,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,3}')),
        ],
        cursorColor: AppColors.inputCursor,
        onSubmitted: (_) => _submit(),
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        decoration: InputDecoration(
          helperText: widget.max == null
              ? null
              : 'Max ${Money.qty(widget.max!)}',
          focusedBorder: const UnderlineInputBorder(
            borderSide: BorderSide(color: AppColors.primary, width: 2),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(
            'Cancel',
            style: TextStyle(color: AppColors.iconDefault),
          ),
        ),
        TextButton(
          onPressed: _submit,
          child: const Text(
            'Done',
            style: TextStyle(
              color: AppColors.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
