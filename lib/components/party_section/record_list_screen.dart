import 'package:flutter/material.dart';
import 'package:pos_billing/components/app_bars/app_header_bar.dart';
import 'package:pos_billing/components/billing/billing_list_skeleton.dart';
import 'package:pos_billing/components/common/app_state_view.dart';
import 'package:pos_billing/components/common/confirm_dialog.dart';
import 'package:pos_billing/components/common/info_chip.dart';
import 'package:pos_billing/components/common/secure_screen.dart';
import 'package:pos_billing/components/form_components/form_submit_bar.dart';
import 'package:pos_billing/components/toast/app_toast.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/models/party/party_list_model.dart';
import 'package:pos_billing/models/party/party_section.dart';
import 'package:pos_billing/repository/billing_repository.dart';

/// One record as a card in a section list.
class RecordCardData {
  final String title;
  final String? subtitle;
  final List<String> lines;
  final List<Widget> chips;
  final bool isDefault;

  const RecordCardData({
    required this.title,
    this.subtitle,
    this.lines = const [],
    this.chips = const [],
    this.isDefault = false,
  });
}

/// List screen shared by the multi-record party sections
/// (Contacts, Banking, Address, Family, Insurance):
///  • loads the records, shows cards (no list animations)
///  • "Add …" bottom bar and tap-to-edit open the section's form (returns true when saved)
///  • ⋮ menu: Edit · Set as default · Delete (with confirm)
///  • back pops a [PartySectionStatus] with the record count, so Party Details updates its tick
class RecordListScreen<T> extends StatefulWidget {
  final PartySection section;
  final PartyListModel party;
  final Future<List<T>> Function() load;
  final RecordCardData Function(T record) card;
  final Future<bool?> Function(BuildContext context, T? record, List<T> all)
  openForm;
  final Future<void> Function(T record) delete;
  final Future<void> Function(T record, List<T> all)? setDefault;
  final bool Function(T record)? isDefault;
  final String emptyMessage;
  final String addLabel;

  /// Optional grouping (e.g. Pay To / Ship To addresses).
  final String Function(T record)? groupOf;

  const RecordListScreen({
    super.key,
    required this.section,
    required this.party,
    required this.load,
    required this.card,
    required this.openForm,
    required this.delete,
    required this.emptyMessage,
    required this.addLabel,
    this.setDefault,
    this.isDefault,
    this.groupOf,
  });

  @override
  State<RecordListScreen<T>> createState() => _RecordListScreenState<T>();
}

class _RecordListScreenState<T> extends State<RecordListScreen<T>> {
  List<T> records = [];
  bool loading = true;
  String? error;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = records.isEmpty;
      error = null;
    });
    try {
      final list = await widget.load();
      if (mounted) setState(() => records = list);
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted)
        setState(
          () => error = "Couldn't load ${widget.section.label.toLowerCase()}",
        );
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> open([T? record]) async {
    final saved = await widget.openForm(context, record, records);
    if (saved == true && mounted) load();
  }

  Future<void> remove(T record) async {
    final ok = await ConfirmDialog.show(
      context,
      title: 'Delete ${widget.card(record).title}?',
      message:
          'This removes it from ${widget.party.displayName}. This can\'t be undone.',
      confirmLabel: 'Delete',
      isDestructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (!ok || !mounted) return;
    await run(() => widget.delete(record), 'Deleted');
  }

  Future<void> makeDefault(T record) async {
    final fn = widget.setDefault;
    if (fn == null) return;
    await run(() => fn(record, records), 'Set as default');
  }

  Future<void> run(Future<void> Function() action, String success) async {
    setState(() => busy = true);
    try {
      await action();
      if (mounted) AppToast.success(context, success);
      await load();
    } on ApiException catch (e) {
      if (mounted) AppToast.error(context, e.message);
    } catch (_) {
      if (mounted) AppToast.error(context, 'Something went wrong');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void close() =>
      Navigator.pop(context, PartySectionStatus(recordCount: records.length));

  @override
  Widget build(BuildContext context) {
    // customer banking / patient / insurance details – no screenshots
    return SecureScreen(child: _buildScreen(context));
  }

  Widget _buildScreen(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) close();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: Column(
          children: [
            AppHeaderBar(
              title: widget.section.label,
              subtitle: loading
                  ? widget.party.displayName
                  : '${widget.party.displayName} · ${records.length} saved',
              onBack: close,
            ),
            if (busy)
              const LinearProgressIndicator(
                minHeight: 2,
                color: AppColors.primary,
                backgroundColor: Colors.transparent,
              ),
            Expanded(
              child: RefreshIndicator(
                color: AppColors.primary,
                onRefresh: load,
                child: body(),
              ),
            ),
          ],
        ),
        bottomNavigationBar: FormSubmitBar(
          label: widget.addLabel,
          icon: Icons.add_rounded,
          onPressed: () => open(),
        ),
      ),
    );
  }

  Widget body() {
    if (loading) return const BillingListSkeleton(itemCount: 3);
    if (error != null) {
      return ListView(
        children: [
          const SizedBox(height: 80),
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
    if (records.isEmpty) {
      return ListView(
        children: [
          const SizedBox(height: 80),
          AppStateView(
            icon: widget.section.icon,
            title: 'No ${widget.section.label.toLowerCase()} yet',
            message: widget.emptyMessage,
          ),
        ],
      );
    }

    final children = <Widget>[];
    String? lastGroup;
    for (final r in records) {
      final group = widget.groupOf?.call(r);
      if (group != null && group != lastGroup) {
        if (lastGroup != null) children.add(AppSpacing.gapXs);
        children.add(
          Padding(
            padding: const EdgeInsets.only(
              bottom: AppSpacing.xs,
              left: AppSpacing.xxs,
            ),
            child: Text(
              group.toUpperCase(),
              style: const TextStyle(
                fontSize: 11.5,
                letterSpacing: 0.6,
                color: AppColors.iconDefault,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        );
        lastGroup = group;
      }
      children.add(
        _RecordCard(
          data: widget.card(r),
          icon: widget.section.icon,
          enabled: !busy,
          onTap: () => open(r),
          onDelete: () => remove(r),
          onSetDefault:
              widget.setDefault == null || (widget.isDefault?.call(r) ?? false)
              ? null
              : () => makeDefault(r),
        ),
      );
      children.add(AppSpacing.gapSm);
    }
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      children: children,
    );
  }
}

class _RecordCard extends StatelessWidget {
  final RecordCardData data;
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final VoidCallback? onSetDefault;

  const _RecordCard({
    required this.data,
    required this.icon,
    required this.enabled,
    required this.onTap,
    required this.onDelete,
    this.onSetDefault,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.cardBackground,
      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        child: Ink(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.xxs,
            AppSpacing.md,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            border: Border.all(
              color: data.isDefault ? AppColors.primary : AppColors.border,
              width: data.isDefault ? 1.4 : 1,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xxs),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.navyLight,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  ),
                  child: Icon(icon, size: 20, color: AppColors.primary),
                ),
              ),
              AppSpacing.gapSm,
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xxs),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        data.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if ((data.subtitle ?? '').isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          data.subtitle!,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.iconDefault,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      for (final l in data.lines.where(
                        (l) => l.trim().isNotEmpty,
                      )) ...[
                        const SizedBox(height: 3),
                        Text(
                          l,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textPrimary,
                            height: 1.35,
                          ),
                        ),
                      ],
                      if (data.isDefault || data.chips.isNotEmpty) ...[
                        AppSpacing.gapXs,
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: [
                            if (data.isDefault)
                              const InfoChip(
                                label: 'Default',
                                icon: Icons.star_rounded,
                                style: InfoChipStyle.primary,
                              ),
                            ...data.chips,
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              PopupMenuButton<String>(
                enabled: enabled,
                icon: const Icon(
                  Icons.more_vert_rounded,
                  color: AppColors.iconDefault,
                ),
                color: AppColors.dropdownBackground,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                ),
                onSelected: (v) {
                  if (v == 'edit') onTap();
                  if (v == 'default') onSetDefault?.call();
                  if (v == 'delete') onDelete();
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'edit',
                    child: _MenuRow(icon: Icons.edit_outlined, label: 'Edit'),
                  ),
                  if (onSetDefault != null)
                    const PopupMenuItem(
                      value: 'default',
                      child: _MenuRow(
                        icon: Icons.star_border_rounded,
                        label: 'Set as default',
                      ),
                    ),
                  const PopupMenuItem(
                    value: 'delete',
                    child: _MenuRow(
                      icon: Icons.delete_outline_rounded,
                      label: 'Delete',
                      color: AppColors.error,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _MenuRow({
    required this.icon,
    required this.label,
    this.color = AppColors.textPrimary,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 18, color: color),
      AppSpacing.gapSm,
      Text(
        label,
        style: TextStyle(
          fontSize: 14,
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    ],
  );
}
