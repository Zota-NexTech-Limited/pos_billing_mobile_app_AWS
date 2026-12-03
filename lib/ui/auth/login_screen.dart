import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pos_billing/bloc/auth/authentication_bloc/authentication_bloc.dart';
import 'package:pos_billing/bloc/auth/login_bloc/login_bloc.dart';
import 'package:pos_billing/components/animation_components/animated_entry.dart';
import 'package:pos_billing/components/common/app_primary_button.dart';
import 'package:pos_billing/components/text_field_components/app_text_field.dart';
import 'package:pos_billing/components/text_field_components/field_label.dart';
import 'package:pos_billing/components/toast/app_toast.dart';
import 'package:pos_billing/helper/app_gradients.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/helper/input_decorations.dart';
import 'package:pos_billing/helper/validators.dart';
import 'package:pos_billing/ui/auth/splash_screen.dart';

/// Sign in – Email, Password and Warehouse Code (all required).
///
///   BlocProvider(create: (_) => LoginBloc(), child: const LoginScreen())
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  late LoginBloc loginBloc;
  final formKey = GlobalKey<FormState>();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final warehouseController = TextEditingController();
  final passwordFocus = FocusNode();
  bool obscure = true;
  bool keepSignedIn = true;
  bool loading = false;

  @override
  void initState() {
    super.initState();
    loginBloc = BlocProvider.of<LoginBloc>(context);
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    warehouseController.dispose();
    passwordFocus.dispose();
    super.dispose();
  }

  void submit() {
    FocusManager.instance.primaryFocus?.unfocus();
    if (!(formKey.currentState?.validate() ?? false)) return;
    loginBloc.add(
      LoginSubmitEvent(
        email: emailController.text,
        password: passwordController.text,
        warehouseCode: warehouseController.text,
      ),
    );
  }

  void onLoginStateChanged(BuildContext context, LoginState state) {
    if (state is LoginLoadingState) {
      setState(() => loading = true);
    } else if (state is LoginSuccessState) {
      setState(() => loading = false);
      HapticFeedback.lightImpact();
      BlocProvider.of<AuthenticationBloc>(
        context,
      ).add(LoggedInEvent(session: state.session, persist: keepSignedIn));
    } else if (state is LoginFailedState) {
      setState(() => loading = false);
      AppToast.error(context, state.message, title: "Couldn't sign in");
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<LoginBloc, LoginState>(
      listener: onLoginStateChanged,
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Column(
              children: [
                _hero(context),
                Transform.translate(
                  offset: const Offset(0, -36),
                  child: Padding(
                    padding: AppSpacing.screen,
                    child: AnimatedEntry(
                      duration: const Duration(milliseconds: 550),
                      child: _formCard(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _hero(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        top + AppSpacing.lg + AppSpacing.sm,
        AppSpacing.lg,
        64,
      ),
      decoration: const BoxDecoration(
        gradient: AppGradients.appBar,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          AppLogoBadge(size: 60),
          SizedBox(height: AppSpacing.md),
          Text(
            'Welcome back',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: AppColors.textOnPrimary,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Sign in to continue billing',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: Color(0xD9FFFFFF),
            ),
          ),
        ],
      ),
    );
  }

  Widget _formCard() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow.withValues(alpha: 0.18),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Form(
        key: formKey,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Sign In',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              const Text(
                'Please enter your details.',
                style: TextStyle(fontSize: 13, color: AppColors.iconDefault),
              ),
              AppSpacing.gapLg,

              // Email
              AppTextField(
                controller: emailController,
                label: 'Email',
                type: FieldType.email,
                isRequired: true,
                hint: 'Enter your email',
                enabled: !loading,
                prefix: const Icon(
                  Icons.mail_outline_rounded,
                  size: 20,
                  color: AppColors.inputPrefixIcon,
                ),
                validator: (v) {
                  final s = LoginBloc.cleanEmail(v ?? '');
                  if (s.isEmpty) return 'Email is required';
                  return Validators.email(s, isRequired: true) == null
                      ? null
                      : 'Invalid email';
                },
              ),
              AppSpacing.gapMd,

              // Password
              const FieldLabel(label: 'Password', isRequired: true),
              AppSpacing.gapXs,
              TextFormField(
                controller: passwordController,
                focusNode: passwordFocus,
                obscureText: obscure,
                enabled: !loading,
                autofillHints: const [AutofillHints.password],
                textInputAction: TextInputAction.next,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                validator: (v) {
                  if ((v ?? '').isEmpty) return 'Password is required';
                  if (v!.length < 6) return 'Min 6 characters';
                  return null;
                },
                cursorColor: AppColors.inputCursor,
                style: AppInputDecoration.inputText,
                decoration: AppInputDecoration.build(
                  hint: 'Enter your password',
                  prefix: const Icon(
                    Icons.lock_outline_rounded,
                    size: 20,
                    color: AppColors.inputPrefixIcon,
                  ),
                  suffix: IconButton(
                    tooltip: obscure ? 'Show password' : 'Hide password',
                    onPressed: () => setState(() => obscure = !obscure),
                    icon: Icon(
                      obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 20,
                      color: AppColors.inputSuffixIcon,
                    ),
                  ),
                ),
              ),
              AppSpacing.gapMd,

              // Warehouse Code – required: the app always bills from one store.
              AppTextField(
                controller: warehouseController,
                label: 'Warehouse Code',
                isRequired: true,
                hint: 'e.g. STR-0001',
                enabled: !loading,
                prefix: const Icon(
                  Icons.storefront_outlined,
                  size: 20,
                  color: AppColors.inputPrefixIcon,
                ),
                validator: (v) => (v ?? '').trim().isEmpty
                    ? 'Warehouse code is required'
                    : null,
              ),
              AppSpacing.gapSm,

              // Keep me signed in (web "Remember me")
              InkWell(
                onTap: loading
                    ? null
                    : () => setState(() => keepSignedIn = !keepSignedIn),
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: Checkbox(
                          value: keepSignedIn,
                          onChanged: loading
                              ? null
                              : (v) => setState(() => keepSignedIn = v ?? true),
                          activeColor: AppColors.selectionActive,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                      ),
                      AppSpacing.gapXs,
                      const Text(
                        'Keep me signed in',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              AppSpacing.gapLg,

              AppPrimaryButton(
                label: loading ? 'Signing in…' : 'Sign In',
                icon: Icons.arrow_forward_rounded,
                isLoading: loading,
                onPressed: submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
