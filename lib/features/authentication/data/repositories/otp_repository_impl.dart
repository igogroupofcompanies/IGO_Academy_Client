import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../../core/utils/failure.dart';
import '../../domain/repositories/otp_repository.dart';
import '../datasources/sms_otp_datasource.dart';

class OtpRepositoryImpl implements OtpRepository {
  const OtpRepositoryImpl(this._smsOtpDataSource);

  final SmsOtpDataSource _smsOtpDataSource;

  static const int _codeLength = 6;

  @override
  Future<({String? code, Failure? failure})> requestOtp(String phone) async {
    final code = _generateCode();
    if (kDebugMode) {
      debugPrint('[OTP] code for $phone = $code');
    }
    final result = await _smsOtpDataSource.sendOtp(phone: phone, code: code);
    if (!result.success) {
      return (code: null, failure: result.failure);
    }
    return (code: code, failure: null);
  }

  String _generateCode() {
    final rng = Random.secure();
    return List.generate(_codeLength, (_) => rng.nextInt(10)).join();
  }
}
