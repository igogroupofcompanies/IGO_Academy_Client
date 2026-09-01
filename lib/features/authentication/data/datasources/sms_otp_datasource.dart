import 'package:dio/dio.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/utils/failure.dart';

/// Delivers a caller-generated OTP code to a phone number over SMS.
///
/// APITxT's `sendOTP` endpoint takes the code as input (it does not generate or
/// verify it), so verification happens client-side for now. When a backend /
/// edge function is available, swap this implementation for a server call that
/// both generates and verifies the code.
abstract class SmsOtpDataSource {
  Future<({bool success, Failure? failure})> sendOtp({
    required String phone,
    required String code,
  });
}

class ApiTxtSmsOtpDataSource implements SmsOtpDataSource {
  ApiTxtSmsOtpDataSource(this._dio);

  final Dio _dio;

  @override
  Future<({bool success, Failure? failure})> sendOtp({
    required String phone,
    required String code,
  }) async {
    // APITxT wants the number in international format with no '+' or spaces.
    final mobile = phone.replaceAll(RegExp(r'\D'), '');

    try {
      final response = await _dio.post(
        ApiConstants.apiTxtSendOtpUrl,
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          responseType: ResponseType.json,
          validateStatus: (_) => true,
        ),
        data: {
          'authkey': ApiConstants.apiTxtAuthKey,
          'mobile': mobile,
          'otp': code,
        },
      );

      final body = response.data;
      final is200 = response.statusCode == 200;
      final status = _readString(body, 'status')?.toLowerCase();

      final ok = is200 &&
          (status == 'success' ||
              status == '200' ||
              status == 'ok' ||
              // Some responses come back as a plain string rather than JSON.
              (status == null &&
                  body is String &&
                  body.toLowerCase().contains('success')));

      if (ok) return (success: true, failure: null);

      final message = _readString(body, 'message') ??
          _readString(body, 'error') ??
          _readErrors(body) ??
          (body is String && body.trim().isNotEmpty && body.length < 200 ? body.trim() : null) ??
          'Could not send the OTP. Please try again.';
      return (success: false, failure: ServerFailure(message));
    } on DioException catch (_) {
      return (
        success: false,
        failure: const NetworkFailure(
          'Could not reach the verification service. Check your connection and try again.',
        ),
      );
    } catch (e) {
      return (success: false, failure: UnexpectedFailure(e.toString()));
    }
  }

  String? _readString(dynamic body, String key) {
    if (body is Map && body[key] != null) return body[key].toString();
    return null;
  }

  String? _readErrors(dynamic body) {
    if (body is Map && body['errors'] is List && (body['errors'] as List).isNotEmpty) {
      final first = (body['errors'] as List).first;
      if (first is Map && first['message'] != null) return first['message'].toString();
      return first.toString();
    }
    return null;
  }
}
