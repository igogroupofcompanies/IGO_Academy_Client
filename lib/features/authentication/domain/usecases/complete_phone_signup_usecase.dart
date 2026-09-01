import '../../../../core/utils/failure.dart';
import '../repositories/auth_repository.dart';

/// Finalises the phone-first registration flow: once the mobile number has been
/// verified via SMS OTP, this registers the chosen email + password (and name),
/// storing the verified phone number on the profile.
class CompletePhoneSignupUseCase {
  final AuthRepository _repository;

  const CompletePhoneSignupUseCase(this._repository);

  Future<({bool success, Failure? failure})> call({
    required String email,
    required String password,
    required String name,
    required String phone,
  }) {
    return _repository.completePhoneSignup(
      email: email,
      password: password,
      name: name,
      phone: phone,
    );
  }
}
