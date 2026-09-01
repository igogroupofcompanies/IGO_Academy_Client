import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/usecases/complete_phone_signup_usecase.dart';
import '../../domain/usecases/request_otp_usecase.dart';
import 'auth_provider.dart';

/// Where the user currently is in the phone-first registration flow.
enum SignUpPhase { collectingDetails, otpSent, verified }

class SignUpState {
  final SignUpPhase phase;

  /// Full E.164 number the OTP was sent to, e.g. `+919876543210`.
  final String phoneE164;

  final bool isRequestingOtp;
  final bool isVerifyingOtp;
  final bool isSubmitting;

  /// Seconds left before the user may request another OTP. 0 == allowed.
  final int resendSeconds;

  final String? otpError;

  const SignUpState({
    this.phase = SignUpPhase.collectingDetails,
    this.phoneE164 = '',
    this.isRequestingOtp = false,
    this.isVerifyingOtp = false,
    this.isSubmitting = false,
    this.resendSeconds = 0,
    this.otpError,
  });

  bool get otpRequested =>
      phase == SignUpPhase.otpSent || phase == SignUpPhase.verified;

  bool get phoneVerified => phase == SignUpPhase.verified;

  bool get canResend =>
      resendSeconds == 0 && !isRequestingOtp && !isVerifyingOtp;

  SignUpState copyWith({
    SignUpPhase? phase,
    String? phoneE164,
    bool? isRequestingOtp,
    bool? isVerifyingOtp,
    bool? isSubmitting,
    int? resendSeconds,
    String? otpError,
    bool clearOtpError = false,
  }) {
    return SignUpState(
      phase: phase ?? this.phase,
      phoneE164: phoneE164 ?? this.phoneE164,
      isRequestingOtp: isRequestingOtp ?? this.isRequestingOtp,
      isVerifyingOtp: isVerifyingOtp ?? this.isVerifyingOtp,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      resendSeconds: resendSeconds ?? this.resendSeconds,
      otpError: clearOtpError ? null : (otpError ?? this.otpError),
    );
  }
}

/// Orchestrates the sign-up flow. Talks only to use cases — no Supabase or
/// business logic in the widgets.
class SignUpController extends StateNotifier<SignUpState> {
  SignUpController({
    required RequestOtpUseCase requestOtp,
    required CompletePhoneSignupUseCase completeSignup,
    required Ref ref,
  })  : _requestOtp = requestOtp,
        _completeSignup = completeSignup,
        _ref = ref,
        super(const SignUpState());

  final RequestOtpUseCase _requestOtp;
  final CompletePhoneSignupUseCase _completeSignup;
  final Ref _ref;

  static const int _resendWindowSeconds = 60;
  static const Duration _codeTtl = Duration(minutes: 5);

  Timer? _resendTimer;

  /// The code we asked APITxT to deliver. Verified locally until a backend
  /// verify endpoint exists. Never exposed in [state].
  String? _sentCode;
  DateTime? _sentAt;

  /// Requests an OTP for [phoneE164]. Returns true when the request succeeded
  /// and the OTP UI should be revealed.
  Future<bool> requestOtp(String phoneE164) async {
    if (state.isRequestingOtp || state.isVerifyingOtp) return false;
    state = state.copyWith(
      isRequestingOtp: true,
      phoneE164: phoneE164,
      clearOtpError: true,
    );

    final result = await _requestOtp(phoneE164);
    if (!mounted) return false;

    if (result.code == null) {
      state = state.copyWith(
        isRequestingOtp: false,
        otpError: result.failure?.message ?? 'Could not send the OTP. Please try again.',
      );
      return false;
    }

    _sentCode = result.code;
    _sentAt = DateTime.now();
    state = state.copyWith(
      isRequestingOtp: false,
      phase: SignUpPhase.otpSent,
    );
    _startResendCountdown();
    return true;
  }

  /// Re-requests an OTP, but only if the resend timer allows it.
  Future<bool> resendOtp() async {
    if (!state.canResend) return false;
    return requestOtp(state.phoneE164);
  }

  /// Verifies the entered [code] against the code we had delivered.
  Future<bool> verifyOtp(String code) async {
    if (state.isVerifyingOtp) return false;
    state = state.copyWith(isVerifyingOtp: true, clearOtpError: true);

    // Brief pause so the loading state is visible before the result lands.
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return false;

    final expired = _sentAt == null || DateTime.now().difference(_sentAt!) > _codeTtl;
    if (expired) {
      state = state.copyWith(
        isVerifyingOtp: false,
        otpError: 'This code has expired. Request a new one.',
      );
      return false;
    }

    if (_sentCode == null || code != _sentCode) {
      state = state.copyWith(
        isVerifyingOtp: false,
        otpError: 'That code is incorrect. Please try again.',
      );
      return false;
    }

    _resendTimer?.cancel();
    _sentCode = null;
    state = state.copyWith(
      isVerifyingOtp: false,
      phase: SignUpPhase.verified,
      resendSeconds: 0,
    );
    return true;
  }

  /// Finalises registration once every field is valid and the phone is verified.
  Future<({bool success, String? error})> submit({
    required String name,
    required String email,
    required String password,
  }) async {
    if (state.isSubmitting) return (success: false, error: null);
    if (!state.phoneVerified) {
      return (success: false, error: 'Please verify your mobile number first.');
    }

    state = state.copyWith(isSubmitting: true);
    final result = await _completeSignup(
      name: name,
      email: email,
      password: password,
      phone: state.phoneE164,
    );
    if (!mounted) return (success: false, error: null);
    state = state.copyWith(isSubmitting: false);

    if (!result.success) {
      return (success: false, error: result.failure?.message ?? 'Registration failed. Please try again.');
    }

    await _ref.read(authProvider.notifier).refreshUser();
    return (success: true, error: null);
  }

  /// User wants to change the number after an OTP was already sent.
  void editPhoneNumber() {
    _resendTimer?.cancel();
    _sentCode = null;
    _sentAt = null;
    state = const SignUpState();
  }

  void clearOtpError() {
    if (state.otpError != null) state = state.copyWith(clearOtpError: true);
  }

  void _startResendCountdown() {
    _resendTimer?.cancel();
    state = state.copyWith(resendSeconds: _resendWindowSeconds);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final next = state.resendSeconds - 1;
      if (next <= 0) {
        timer.cancel();
        state = state.copyWith(resendSeconds: 0);
      } else {
        state = state.copyWith(resendSeconds: next);
      }
    });
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    super.dispose();
  }
}

final signUpControllerProvider =
    StateNotifierProvider.autoDispose<SignUpController, SignUpState>((ref) {
  return SignUpController(
    requestOtp: ref.watch(requestOtpUseCaseProvider),
    completeSignup: ref.watch(completePhoneSignupUseCaseProvider),
    ref: ref,
  );
});
