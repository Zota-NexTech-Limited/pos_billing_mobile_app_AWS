import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pos_billing/bloc/auth/authentication_bloc/authentication_bloc.dart';
import 'package:pos_billing/components/app_bars/header_action_button.dart';
import 'package:pos_billing/components/billing/billing_sheet.dart';
import 'package:pos_billing/components/billing/info_grid.dart';
import 'package:pos_billing/components/common/confirm_dialog.dart';
import 'package:pos_billing/components/common/initials_avatar.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/helper/session_store.dart';
import 'package:pos_billing/models/auth/auth_session_model.dart';

/// Header button (top right of each tab) → signed-in user, store and Log out.
class AccountButton extends StatelessWidget {
  const AccountButton({super.key});

  @override
  Widget build(BuildContext context) {
    return HeaderActionButton(
      icon: Icons.account_circle_outlined,
      tooltip: 'Account',
      onTap: () => AccountSheet.show(context),
    );
  }
}

class AccountSheet extends StatelessWidget {
  final AuthSessionModel session;

  const AccountSheet({super.key, required this.session});

  static Future<void> show(BuildContext context) {
    final session = SessionStore.current;
    if (session == null) return Future.value();
    final authBloc = BlocProvider.of<AuthenticationBloc>(context);
    return BillingSheet.show<void>(
      context,
      expand: false,
      builder: (_) => BlocProvider.value(
        value: authBloc,
        child: AccountSheet(session: session),
      ),
    );
  }

  Future<void> logout(BuildContext context) async {
    final ok = await ConfirmDialog.show(
      context,
      title: 'Log out?',
      message: 'You will need to sign in again to continue billing.',
      confirmLabel: 'Log out',
      isDestructive: true,
      icon: Icons.logout_rounded,
    );
    if (!ok || !context.mounted) return;
    BlocProvider.of<AuthenticationBloc>(context).add(const LogoutEvent());
  }

  @override
  Widget build(BuildContext context) {
    final s = session;
    final store = s.isBackOffice
        ? 'Back-office · ${s.warehouseIds.length} assigned ${s.warehouseIds.length == 1 ? 'store' : 'stores'}'
        : [
            s.warehouseName,
            if (s.warehouseCode.isNotEmpty) '(${s.warehouseCode})',
          ].where((e) => e.isNotEmpty).join(' ');
    return BillingSheet(
      title: 'Account',
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.lg,
        ),
        child: Column(
          children: [
            Row(
              children: [
                InitialsAvatar(initials: s.initials, size: 56),
                AppSpacing.gapSm,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.displayName,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        s.email,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.iconDefault,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            AppSpacing.gapMd,
            InfoSection(
              title: 'Signed in',
              icon: Icons.verified_user_outlined,
              items: [
                InfoItem('Role', s.roleName),
                InfoItem('Phone', s.phone),
                InfoItem(
                  'Store',
                  store.isEmpty ? 'Store' : store,
                  color: s.isBackOffice ? AppColors.warning : AppColors.primary,
                ),
              ],
            ),
            if (s.isBackOffice) ...[
              AppSpacing.gapSm,
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.goldLight,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 16,
                      color: AppColors.tertiary,
                    ),
                    SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        'No store selected. To bill or take returns, log out and sign in with your Warehouse Code.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.tertiary,
                          height: 1.4,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            AppSpacing.gapLg,
            SizedBox(
              width: double.infinity,
              height: 50,
              child: OutlinedButton.icon(
                onPressed: () => logout(context),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.error,
                  side: BorderSide(
                    color: AppColors.error.withValues(alpha: 0.5),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  ),
                ),
                icon: const Icon(Icons.logout_rounded),
                label: const Text(
                  'Log out',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
