import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../providers/signup_provider.dart';

/// Inline OTP step for the sign-up flow. Shows four animated input boxes while
/// verification is pending and a success animation once the number is verified.
///
/// All colours come from [AppColors] — nothing is borrowed from the animation
/// reference.
class OtpVerificationSection extends ConsumerWidget {
  const OtpVerificationSection({super.key, required this.phoneDisplay});

  /// Pretty phone string, e.g. `+91 98765 43210`.
  final String phoneDisplay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(signUpControllerProvider);
    final controller = ref.read(signUpControllerProvider.notifier);

    if (state.phoneVerified) {
      return const Center(child: _OtpSuccessView());
    }

    return TweenAnimationBuilder<double>(
      key: const ValueKey('otp-entry'),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeOut,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(offset: Offset(0, (1 - t) * 12), child: child),
      ),
      child: _OtpEntryView(
        phoneDisplay: phoneDisplay,
        state: state,
        controller: controller,
      ),
    );
  }
}

class _OtpEntryView extends StatelessWidget {
  const _OtpEntryView({
    required this.phoneDisplay,
    required this.state,
    required this.controller,
  });

  final String phoneDisplay;
  final SignUpState state;
  final SignUpController controller;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("Let's verify your number", style: AppTextStyles.headlineSmall),
        const SizedBox(height: 6),
        Text(
          "We've sent a ${_OtpBoxes.length}-digit code to $phoneDisplay. "
          "It'll auto-verify once entered.",
          style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 20),
        _OtpBoxes(
          hasError: state.otpError != null,
          enabled: !state.isVerifyingOtp,
          onChanged: (_) => controller.clearOtpError(),
          onCompleted: (code) => controller.verifyOtp(code),
        ),
        const SizedBox(height: 12),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: _statusRow(),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Text(
              "Didn't get the code?  ",
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.textTertiary),
            ),
            if (state.resendSeconds > 0)
              Text(
                'Resend in ${state.resendSeconds}s',
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              )
            else
              GestureDetector(
                onTap: state.canResend ? controller.resendOtp : null,
                child: Text(
                  'Resend code',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _statusRow() {
    if (state.isVerifyingOtp) {
      return Row(
        key: const ValueKey('verifying'),
        children: [
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
          ),
          const SizedBox(width: 8),
          Text(
            'Verifying…',
            style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
          ),
        ],
      );
    }
    if (state.otpError != null) {
      return Row(
        key: const ValueKey('error'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline_rounded, size: 16, color: AppColors.error),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              state.otpError!,
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.error),
            ),
          ),
        ],
      );
    }
    return const SizedBox(key: ValueKey('idle'), height: 16);
  }
}

/// Four boxes backed by a single hidden field — gives free auto-advance and
/// backspace navigation while letting each digit animate into place.
class _OtpBoxes extends StatefulWidget {
  const _OtpBoxes({
    required this.hasError,
    required this.enabled,
    required this.onChanged,
    required this.onCompleted,
  });

  final bool hasError;
  final bool enabled;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onCompleted;

  /// Length of the SMS OTP. Supabase phone auth issues a 6-digit code by
  /// default; keep this in sync with the project's Auth "OTP length" setting.
  static const int length = 6;
  static const double _gap = 8;

  @override
  State<_OtpBoxes> createState() => _OtpBoxesState();
}

class _OtpBoxesState extends State<_OtpBoxes> with SingleTickerProviderStateMixin {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  late final AnimationController _shakeController;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _focusNode.addListener(() => setState(() {}));
  }

  @override
  void didUpdateWidget(covariant _OtpBoxes oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.hasError && !oldWidget.hasError) {
      _shakeController.forward(from: 0);
      _controller.clear();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focusNode.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    _shakeController.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    setState(() {});
    widget.onChanged(value);
    if (value.length == _OtpBoxes.length) {
      _focusNode.unfocus();
      widget.onCompleted(value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = _controller.text;

    return AnimatedBuilder(
      animation: _shakeController,
      builder: (context, child) {
        final dx = math.sin(_shakeController.value * math.pi * 4) *
            10 *
            (1 - _shakeController.value);
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _focusNode.requestFocus(),
          child: Stack(
            children: [
              Row(
                children: [
                  for (var i = 0; i < _OtpBoxes.length; i++) ...[
                    if (i > 0) const SizedBox(width: _OtpBoxes._gap),
                    Expanded(
                      child: _OtpBox(
                        digit: i < text.length ? text[i] : '',
                        isActive: widget.enabled &&
                            _focusNode.hasFocus &&
                            i == text.length,
                        hasError: widget.hasError,
                        index: i,
                      ),
                    ),
                  ],
                ],
              ),
              Positioned.fill(
                child: Opacity(
                  opacity: 0,
                  child: TextField(
                    controller: _controller,
                    focusNode: _focusNode,
                    enabled: widget.enabled,
                    autofocus: true,
                    showCursor: false,
                    enableInteractiveSelection: false,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.done,
                    maxLength: _OtpBoxes.length,
                    style: const TextStyle(height: 1),
                    decoration: const InputDecoration(
                      counterText: '',
                      border: InputBorder.none,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(_OtpBoxes.length),
                    ],
                    onChanged: _onChanged,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OtpBox extends StatelessWidget {
  const _OtpBox({
    required this.digit,
    required this.isActive,
    required this.hasError,
    required this.index,
  });

  final String digit;
  final bool isActive;
  final bool hasError;
  final int index;

  @override
  Widget build(BuildContext context) {
    final filled = digit.isNotEmpty;

    final Color borderColor = hasError
        ? AppColors.error
        : (filled || isActive)
            ? AppColors.primary
            : AppColors.border;

    return AspectRatio(
      aspectRatio: 1,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: filled
              ? AppColors.primary.withValues(alpha: 0.06)
              : AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: borderColor,
            width: (isActive || hasError) ? 2 : 1.5,
          ),
          boxShadow: isActive
              ? [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.18),
                    blurRadius: 10,
                    spreadRadius: 1,
                  ),
                ]
              : null,
        ),
        alignment: Alignment.center,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          transitionBuilder: _digitTransition,
          child: filled
              ? Text(
                  digit,
                  key: ValueKey('d$index-$digit'),
                  style: AppTextStyles.headlineMedium.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                )
              : SizedBox(key: ValueKey('empty$index')),
        ),
      ),
    );
  }

  static Widget _digitTransition(Widget child, Animation<double> animation) {
    // `animation` is a plain 0..1 driver here (no switch curve on the parent),
    // so it's safe to feed an overshooting curve like easeOutBack.
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutBack,
      reverseCurve: Curves.easeIn,
    );
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.55),
          end: Offset.zero,
        ).animate(curved),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.6, end: 1).animate(curved),
          child: RotationTransition(
            turns: Tween<double>(begin: -0.05, end: 0).animate(curved),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Polished, one-shot success animation shown after the number is verified.
class _OtpSuccessView extends StatefulWidget {
  const _OtpSuccessView();

  @override
  State<_OtpSuccessView> createState() => _OtpSuccessViewState();
}

class _OtpSuccessViewState extends State<_OtpSuccessView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))
      ..forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Animation<double> _interval(double begin, double end, Curve curve) {
    return CurvedAnimation(parent: _c, curve: Interval(begin, end, curve: curve));
  }

  Widget _fadeSlide(Animation<double> anim, Widget child) {
    return FadeTransition(
      opacity: anim,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.3), end: Offset.zero)
            .animate(anim),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ringAnim = _interval(0.0, 0.45, Curves.easeOut);
    final circleAnim = _interval(0.0, 0.55, Curves.elasticOut);
    final checkAnim = _interval(0.28, 0.7, Curves.easeOutBack);
    final line1 = _interval(0.5, 0.75, Curves.easeOut);
    final line2 = _interval(0.62, 0.86, Curves.easeOut);
    final pill = _interval(0.8, 1.0, Curves.easeOut);

    return Column(
      children: [
        SizedBox(
          height: 104,
          width: 104,
          child: Stack(
            alignment: Alignment.center,
            children: [
              FadeTransition(
                opacity: ringAnim,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.6, end: 1).animate(ringAnim),
                  child: Container(
                    width: 104,
                    height: 104,
                    decoration: const BoxDecoration(
                      color: AppColors.successLight,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
              ScaleTransition(
                scale: circleAnim,
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: const BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                  ),
                  child: ScaleTransition(
                    scale: checkAnim,
                    child: const Icon(Icons.check_rounded, color: Colors.white, size: 40),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _fadeSlide(
          line1,
          Text('Verified successfully', style: AppTextStyles.headlineSmall),
        ),
        const SizedBox(height: 6),
        _fadeSlide(
          line2,
          Text(
            'Your phone number has been verified.',
            style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 14),
        _fadeSlide(
          pill,
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: AppColors.successLight,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.verified_rounded, size: 16, color: AppColors.primary),
                const SizedBox(width: 6),
                Text(
                  'Verified & Secured',
                  style: AppTextStyles.labelMedium.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
