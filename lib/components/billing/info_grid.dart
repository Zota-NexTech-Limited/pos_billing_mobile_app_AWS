import 'package:flutter/material.dart';
import 'package:pos_billing/components/billing/billing_sheet.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/models/billing/pos_sale_model.dart';

class InfoItem {
  final String label;
  final String value;
  final Color? color;

  const InfoItem(this.label, this.value, {this.color});
}

/// Two-column caption / value grid. Empty values show "—".
class InfoGrid extends StatelessWidget {
  final List<InfoItem> items;

  const InfoGrid({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final w = (c.maxWidth - AppSpacing.sm) / 2;
        return Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final i in items)
              SizedBox(
                width: w,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      i.label.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 10,
                        letterSpacing: 0.6,
                        color: AppColors.inputHint,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      i.value.trim().isEmpty ? '—' : i.value,
                      style: TextStyle(
                        fontSize: 13,
                        color: i.color ?? AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Section = small uppercase caption + grid inside a white card.
class InfoSection extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<InfoItem> items;
  final Widget? child;

  const InfoSection({
    super.key,
    required this.title,
    required this.icon,
    this.items = const [],
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: AppSpacing.card,
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: AppColors.primary),
              AppSpacing.gapXs,
              Text(
                title.toUpperCase(),
                style: const TextStyle(
                  fontSize: 11.5,
                  letterSpacing: 0.6,
                  color: AppColors.iconDefault,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          AppSpacing.gapSm,
          if (items.isNotEmpty) InfoGrid(items: items),
          if (child != null) ...[
            if (items.isNotEmpty) AppSpacing.gapSm,
            child!,
          ],
        ],
      ),
    );
  }
}

/// Read-only details of one line (bill detail / return lines).
class LineDetailsSheet extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<InfoSection> sections;

  const LineDetailsSheet({
    super.key,
    required this.title,
    required this.subtitle,
    required this.sections,
  });

  static Future<void> show(
    BuildContext context, {
    required String title,
    required String subtitle,
    required List<InfoSection> sections,
  }) {
    return BillingSheet.show<void>(
      context,
      expand: false,
      builder: (_) => LineDetailsSheet(
        title: title,
        subtitle: subtitle,
        sections: sections,
      ),
    );
  }

  /// Details of a saved bill / return line.
  static Future<void> showSaleLine(
    BuildContext context,
    PosSaleLineModel l, {
    List<InfoItem> extra = const [],
  }) {
    return show(
      context,
      title: l.displayName,
      subtitle: [
        l.itemCode,
        if (l.genericName.isNotEmpty) l.genericName,
      ].join('  ·  '),
      sections: [
        if (extra.isNotEmpty)
          InfoSection(
            title: 'Return',
            icon: Icons.assignment_return_rounded,
            items: extra,
          ),
        InfoSection(
          title: 'Item',
          icon: Icons.medication_outlined,
          items: [
            InfoItem('Manufacturer', l.manufacturerName),
            InfoItem('Schedule', l.itemSchedule),
            InfoItem('HSN', l.hsnCode),
            InfoItem('UOM', l.uomName),
          ],
        ),
        InfoSection(
          title: 'Batch & location',
          icon: Icons.inventory_2_outlined,
          items: [
            InfoItem('Batch', l.batchNumber),
            InfoItem('Expiry', BillDateFormat.date(l.expiryDate)),
            InfoItem('Location', l.locationPath),
            InfoItem('MRP', l.mrp > 0 ? Money.format(l.mrp) : ''),
          ],
        ),
        InfoSection(
          title: 'Amounts',
          icon: Icons.currency_rupee_rounded,
          items: [
            InfoItem('Quantity', Money.qty(l.quantity)),
            InfoItem('Free qty', Money.qty(l.freeQuantity)),
            InfoItem('Price', Money.format(l.unitPrice)),
            InfoItem(
              'Discount',
              l.discountAmount > 0
                  ? '${Money.qty(l.discountPercentage)}% · −${Money.format(l.discountAmount)}'
                  : '—',
            ),
            InfoItem('GST', '${Money.qty(l.gstPercentage)}%'),
            InfoItem('Taxable', Money.format(l.taxable)),
            InfoItem(
              'CGST + SGST',
              '${Money.format(l.cgst)} + ${Money.format(l.sgst)}',
            ),
            InfoItem(
              'Line total',
              Money.format(l.totalAmount),
              color: AppColors.primary,
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return BillingSheet(
      title: 'Item details',
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.lg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            if (subtitle.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.iconDefault,
                ),
              ),
            ],
            for (final s in sections) ...[AppSpacing.gapSm, s],
          ],
        ),
      ),
    );
  }
}
