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

/// Sign in – same fields as the web: Email, Password, optional Warehouse Code.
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
    loginBloc.add(LoginSubmitEvent(
      email: emailController.text,
      password: passwordController.text,
      warehouseCode: "WH0001",
    ));
  }

  void onLoginStateChanged(BuildContext context, LoginState state) {
    if (state is LoginLoadingState) {
      setState(() => loading = true);
    } else if (state is LoginSuccessState) {
      setState(() => loading = false);
      HapticFeedback.lightImpact();
      BlocProvider.of<AuthenticationBloc>(context).add(LoggedInEvent(session: state.session, persist: keepSignedIn));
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
          backgroundColor: COLORS.background,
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
      padding: EdgeInsets.fromLTRB(AppSpacing.lg, top + AppSpacing.lg + AppSpacing.sm, AppSpacing.lg, 64),
      decoration: const BoxDecoration(
        gradient: AppGradients.appBar,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppLogoBadge(size: 60),
          SizedBox(height: AppSpacing.md),
          Text('Welcome back', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: COLORS.textOnPrimary)),
          SizedBox(height: 4),
          Text('Sign in to continue billing',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: Color(0xD9FFFFFF))),
        ],
      ),
    );
  }

  Widget _formCard() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: COLORS.cardBackground,
        borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
        border: Border.all(color: COLORS.border),
        boxShadow: [BoxShadow(color: COLORS.shadow.withValues(alpha: 0.18), blurRadius: 24, offset: const Offset(0, 10))],
      ),
      child: Form(
        key: formKey,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Sign In', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: COLORS.textPrimary)),
              const SizedBox(height: 2),
              const Text('Please enter your details.', style: TextStyle(fontSize: 13, color: COLORS.iconDefault)),
              AppSpacing.gapLg,

              // Email
              AppTextField(
                controller: emailController,
                label: 'Email',
                type: FieldType.email,
                isRequired: true,
                hint: 'Enter your email',
                enabled: !loading,
                prefix: const Icon(Icons.mail_outline_rounded, size: 20, color: COLORS.inputPrefixIcon),
                validator: (v) {
                  final s = LoginBloc.cleanEmail(v ?? '');
                  if (s.isEmpty) return 'Email is required';
                  return Validators.email(s, isRequired: true) == null ? null : 'Invalid email';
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
                cursorColor: COLORS.inputCursor,
                style: AppInputDecoration.inputText,
                decoration: AppInputDecoration.build(
                  hint: 'Enter your password',
                  prefix: const Icon(Icons.lock_outline_rounded, size: 20, color: COLORS.inputPrefixIcon),
                  suffix: IconButton(
                    tooltip: obscure ? 'Show password' : 'Hide password',
                    onPressed: () => setState(() => obscure = !obscure),
                    icon: Icon(obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                        size: 20, color: COLORS.inputSuffixIcon),
                  ),
                ),
              ),
              AppSpacing.gapMd,

              // Warehouse Code (optional, like the web)
            /*  AppTextField(
                controller: warehouseController,
                label: 'Warehouse Code',
                hint: 'e.g. STR-0001',
                enabled: !loading,
                prefix: const Icon(Icons.storefront_outlined, size: 20, color: COLORS.inputPrefixIcon),
                validator: (_) => null,
              ),*/
              const SizedBox(height: 6),
              const Text(
                'Optional — leave blank for a back-office login covering all your assigned warehouses.',
                style: TextStyle(fontSize: 12, color: COLORS.iconDefault, height: 1.35),
              ),
              AppSpacing.gapSm,

              // Keep me signed in (web "Remember me")
              InkWell(
                onTap: loading ? null : () => setState(() => keepSignedIn = !keepSignedIn),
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
                          onChanged: loading ? null : (v) => setState(() => keepSignedIn = v ?? true),
                          activeColor: COLORS.selectionActive,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
                        ),
                      ),
                      AppSpacing.gapXs,
                      const Text('Keep me signed in',
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: COLORS.textPrimary)),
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
