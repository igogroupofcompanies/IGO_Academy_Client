import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/route_names.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../legal/presentation/widgets/legal_consent_text.dart';
import '../providers/signup_provider.dart';
import '../widgets/otp_verification_section.dart';

/// Registration flow:
/// Full Name → Email → Mobile Number → OTP verification → New Password →
/// Re-enter Password → Sign Up.
///
/// Business logic lives in [SignUpController]; this widget only wires the
/// existing design-system widgets together and reflects controller state.
class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({super.key});

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _mobileController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _agreedToTerms = false;

  static const String _countryCode = '+91';

  @override
  void initState() {
    super.initState();
    for (final c in [
      _nameController,
      _emailController,
      _mobileController,
      _passwordController,
      _confirmController,
    ]) {
      c.addListener(_onFieldChanged);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _mobileController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _onFieldChanged() {
    if (mounted) setState(() {});
  }

  String get _mobileDigits => _mobileController.text.replaceAll(RegExp(r'\D'), '');

  String get _phoneE164 => '$_countryCode$_mobileDigits';

  String get _phoneDisplay {
    final d = _mobileDigits;
    if (d.length == 10) {
      return '$_countryCode ${d.substring(0, 5)} ${d.substring(5)}';
    }
    return '$_countryCode $d';
  }

  bool get _mobileValid => Validators.mobileNumber(_mobileController.text) == null;

  bool get _detailsValid =>
      Validators.required(_nameController.text, fieldName: 'Full Name') == null &&
      Validators.email(_emailController.text) == null &&
      _mobileValid;

  bool get _passwordsValid =>
      Validators.password(_passwordController.text) == null &&
      Validators.confirmPassword(_confirmController.text, _passwordController.text) == null;

  bool _signUpEnabled(SignUpState state) =>
      _detailsValid &&
      state.phoneVerified &&
      _passwordsValid &&
      _agreedToTerms &&
      !state.isSubmitting;

  void _showSnack(String message, {required bool isError}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.error : AppColors.success,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _getOtp() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final controller = ref.read(signUpControllerProvider.notifier);
    final ok = await controller.requestOtp(_phoneE164);
    if (!ok && mounted) {
      final error = ref.read(signUpControllerProvider).otpError;
      _showSnack(error ?? 'Could not send the OTP. Please try again.', isError: true);
    }
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final state = ref.read(signUpControllerProvider);
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (!state.phoneVerified) {
      _showSnack('Please verify your mobile number first.', isError: true);
      return;
    }
    if (!_agreedToTerms) {
      _showSnack(
        'Please accept the Terms & Conditions and Privacy Policy.',
        isError: true,
      );
      return;
    }

    final result = await ref.read(signUpControllerProvider.notifier).submit(
          name: _nameController.text.trim(),
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );

    if (!mounted) return;
    if (result.success) {
      // Clear any lingering SnackBar and navigate on the next frame so this
      // screen isn't torn down from inside an async callback (avoids framework
      // teardown asserts involving the in-flight Scaffold / SnackBar).
      ScaffoldMessenger.of(context).clearSnackBars();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go(RouteNames.home);
      });
    } else if (result.error != null) {
      _showSnack(result.error!, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final signUpState = ref.watch(signUpControllerProvider);
    final controller = ref.read(signUpControllerProvider.notifier);

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.go(RouteNames.login),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Image.asset(
                    'assets/logo/IGO Academy.jpg',
                    width: 64,
                    height: 64,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(height: 24),
                Text('Create Account', style: Theme.of(context).textTheme.displayMedium),
                const SizedBox(height: 8),
                Text(
                  'Start your learning journey today',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                ),
                const SizedBox(height: 32),

                // 1. Full Name
                AppTextField(
                  label: 'Full Name',
                  hint: 'John Doe',
                  controller: _nameController,
                  keyboardType: TextInputType.name,
                  textInputAction: TextInputAction.next,
                  prefixIcon: const Icon(Icons.person_outline_rounded, size: 20),
                  validator: (value) => Validators.required(value, fieldName: 'Full Name'),
                ),
                const SizedBox(height: 16),

                // 2. Email Address
                AppTextField(
                  label: 'Email Address',
                  hint: 'you@example.com',
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  prefixIcon: const Icon(Icons.email_outlined, size: 20),
                  validator: Validators.email,
                ),
                const SizedBox(height: 16),

                // 3. Mobile Number
                _buildMobileField(signUpState),
                const SizedBox(height: 12),

                // Get OTP / Change number
                _buildOtpTrigger(signUpState, controller),

                // 4. OTP verification (revealed after Get OTP).
                // The section runs its own entrance animation; kept out of an
                // AnimatedSize so its subtree tears down cleanly on navigation.
                if (signUpState.otpRequested)
                  Padding(
                    padding: const EdgeInsets.only(top: 20, bottom: 4),
                    child: OtpVerificationSection(phoneDisplay: _phoneDisplay),
                  ),

                // 5 & 6. Passwords (revealed after the number is verified)
                if (signUpState.phoneVerified) _buildPasswordFields(),

                const SizedBox(height: 24),

                // Consent — required before Sign Up
                TermsPrivacyCheckbox(
                  value: _agreedToTerms,
                  onChanged: (v) => setState(() => _agreedToTerms = v),
                ),
                const SizedBox(height: 16),

                // 7. Sign Up
                AppButton(
                  label: 'Sign Up',
                  onPressed: _signUpEnabled(signUpState) ? _submit : null,
                  isLoading: signUpState.isSubmitting,
                ),
                const SizedBox(height: 20),

                Center(
                  child: GestureDetector(
                    onTap: () => context.go(RouteNames.login),
                    child: RichText(
                      text: TextSpan(
                        text: 'Already have an account? ',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                        children: const [
                          TextSpan(
                            text: 'Sign In',
                            style: TextStyle(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMobileField(SignUpState state) {
    final locked = state.otpRequested; // can't change the number after requesting
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Mobile Number', style: AppTextStyles.labelLarge),
        const SizedBox(height: 6),
        AppTextField(
          hint: '98765 43210',
          controller: _mobileController,
          readOnly: locked,
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.done,
          maxLength: 10,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(10),
          ],
          prefixIcon: const _CountryCodePrefix(code: _countryCode),
          suffixIcon: state.phoneVerified
              ? const Icon(Icons.check_circle_rounded, size: 20, color: AppColors.primary)
              : null,
          validator: Validators.mobileNumber,
        ),
      ],
    );
  }

  Widget _buildOtpTrigger(SignUpState state, SignUpController controller) {
    if (state.phoneVerified) {
      return const SizedBox.shrink();
    }
    if (state.otpRequested) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: controller.editPhoneNumber,
          style: TextButton.styleFrom(padding: EdgeInsets.zero),
          icon: const Icon(Icons.edit_outlined, size: 16),
          label: const Text('Change number'),
        ),
      );
    }
    return AppButton(
      label: 'Get OTP',
      variant: AppButtonVariant.secondary,
      isLoading: state.isRequestingOtp,
      onPressed: _mobileValid ? _getOtp : null,
    );
  }

  Widget _buildPasswordFields() {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(offset: Offset(0, (1 - t) * 10), child: child),
      ),
      child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 4),
        AppTextField(
          label: 'Create a New Password',
          hint: '••••••••',
          controller: _passwordController,
          obscureText: _obscurePassword,
          textInputAction: TextInputAction.next,
          prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
          suffixIcon: IconButton(
            icon: Icon(
              _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
              size: 20,
            ),
            onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
          ),
          validator: Validators.password,
        ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Re-Enter Password',
          hint: '••••••••',
          controller: _confirmController,
          obscureText: _obscureConfirm,
          textInputAction: TextInputAction.done,
          prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
          suffixIcon: IconButton(
            icon: Icon(
              _obscureConfirm ? Icons.visibility_outlined : Icons.visibility_off_outlined,
              size: 20,
            ),
            onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
          ),
          validator: (value) =>
              Validators.confirmPassword(value, _passwordController.text),
        ),
        const SizedBox(height: 8),
      ],
      ),
    );
  }
}

class _CountryCodePrefix extends StatelessWidget {
  const _CountryCodePrefix({required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 14, right: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            code,
            style: AppTextStyles.bodyLarge.copyWith(
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
