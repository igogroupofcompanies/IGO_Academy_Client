import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/utils/failure.dart';

/// Result of the `create-order` edge function.
class PaymentOrder {
  const PaymentOrder({
    required this.orderId,
    required this.amountPaise,
    required this.currency,
    required this.keyId,
  });

  final String orderId;
  final int amountPaise;
  final String currency;
  final String keyId;
}

/// Talks to the Supabase Edge Functions that own the Razorpay flow.
/// The order amount and the payment verification both happen server-side — the
/// client never sees the Razorpay key secret and never sends the price.
class PaymentService {
  PaymentService(this._dio);

  final Dio _dio;

  Map<String, String> get _headers {
    final jwt = SupabaseService.client.auth.currentSession?.accessToken ?? '';
    return {
      'Authorization': 'Bearer $jwt',
      'apikey': ApiConstants.supabaseAnonKey,
      'Content-Type': 'application/json',
    };
  }

  dynamic _body(Response res) =>
      res.data is String && (res.data as String).isNotEmpty
          ? jsonDecode(res.data as String)
          : res.data;

  Future<({PaymentOrder? order, Failure? failure})> createOrder(
      String courseId) async {
    try {
      final res = await _dio.post(
        ApiConstants.createOrderFn,
        options: Options(headers: _headers, validateStatus: (_) => true),
        data: {'course_id': courseId},
      );
      final body = _body(res);
      if (res.statusCode == 200 && body is Map && body['order_id'] != null) {
        return (
          order: PaymentOrder(
            orderId: body['order_id'] as String,
            amountPaise: (body['amount'] as num).toInt(),
            currency: (body['currency'] as String?) ?? 'INR',
            keyId: (body['key_id'] as String?) ?? ApiConstants.razorpayKeyId,
          ),
          failure: null,
        );
      }
      final msg = (body is Map ? body['error'] : null)?.toString();
      return (order: null, failure: ServerFailure(msg ?? 'Could not start the payment. Please try again.'));
    } on DioException catch (_) {
      return (
        order: null,
        failure: const NetworkFailure('Could not reach the payment service. Check your connection.'),
      );
    } catch (e) {
      return (order: null, failure: UnexpectedFailure(e.toString()));
    }
  }

  Future<({bool success, Failure? failure})> verifyPayment({
    required String orderId,
    required String paymentId,
    required String signature,
  }) async {
    try {
      final res = await _dio.post(
        ApiConstants.verifyPaymentFn,
        options: Options(headers: _headers, validateStatus: (_) => true),
        data: {
          'razorpay_order_id': orderId,
          'razorpay_payment_id': paymentId,
          'razorpay_signature': signature,
        },
      );
      final body = _body(res);
      if (res.statusCode == 200 && body is Map && body['success'] == true) {
        return (success: true, failure: null);
      }
      final msg = (body is Map ? body['error'] : null)?.toString();
      return (success: false, failure: ServerFailure(msg ?? 'Payment verification failed. If money was deducted it will be refunded.'));
    } catch (e) {
      return (success: false, failure: UnexpectedFailure(e.toString()));
    }
  }
}

final paymentServiceProvider = Provider<PaymentService>((ref) {
  return PaymentService(Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 20),
    receiveTimeout: const Duration(seconds: 20),
  )));
});
