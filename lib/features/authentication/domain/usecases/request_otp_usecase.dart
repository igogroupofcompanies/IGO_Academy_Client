import '../../../../core/utils/failure.dart';
import '../repositories/otp_repository.dart';

/// Requests an SMS OTP for the given phone number.
class RequestOtpUseCase {
  const RequestOtpUseCase(this._repository);

  final OtpRepository _repository;

  Future<({String? code, Failure? failure})> call(String phone) {
    return _repository.requestOtp(phone);
  }
}
