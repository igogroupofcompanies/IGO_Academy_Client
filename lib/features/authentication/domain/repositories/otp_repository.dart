import '../../../../core/utils/failure.dart';

abstract class OtpRepository {
  /// Generates a fresh one-time code, delivers it to [phone] over SMS, and
  /// returns the code so the caller can verify it locally until server-side
  /// verification is available.
  Future<({String? code, Failure? failure})> requestOtp(String phone);
}
