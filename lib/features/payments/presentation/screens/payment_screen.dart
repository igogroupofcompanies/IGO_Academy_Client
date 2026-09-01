import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../../../../core/services/supabase_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/storage_url.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_error.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../courses/presentation/providers/course_provider.dart';
import '../../../legal/presentation/widgets/legal_consent_text.dart';
import '../../data/payment_service.dart';

enum _PayStatus { idle, creatingOrder, checkout, verifying, success, failed }

class PaymentScreen extends ConsumerStatefulWidget {
  const PaymentScreen({super.key, required this.courseId});

  final String courseId;

  @override
  ConsumerState<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends ConsumerState<PaymentScreen> {
  late final Razorpay _razorpay;
  _PayStatus _status = _PayStatus.idle;
  String? _error;
  bool _agreedRefund = false;

  @override
  void initState() {
    super.initState();
    _razorpay = Razorpay()
      ..on(Razorpay.EVENT_PAYMENT_SUCCESS, _onPaymentSuccess)
      ..on(Razorpay.EVENT_PAYMENT_ERROR, _onPaymentError)
      ..on(Razorpay.EVENT_EXTERNAL_WALLET, _onExternalWallet);
  }

  @override
  void dispose() {
    _razorpay.clear();
    super.dispose();
  }

  Future<void> _startPayment() async {
    final course = ref.read(courseDetailProvider(widget.courseId)).valueOrNull;
    if (course == null) return;

    setState(() {
      _status = _PayStatus.creatingOrder;
      _error = null;
    });

    final result =
        await ref.read(paymentServiceProvider).createOrder(widget.courseId);
    if (!mounted) return;

    if (result.order == null) {
      setState(() {
        _status = _PayStatus.failed;
        _error = result.failure?.message ?? 'Could not start the payment.';
      });
      return;
    }

    final order = result.order!;
    final user = SupabaseService.currentUser;

    try {
      _razorpay.open({
        'key': order.keyId,
        'order_id': order.orderId,
        'amount': order.amountPaise,
        'currency': order.currency,
        'name': 'IGO Academy',
        'description': course.title,
        'prefill': {
          'email': user?.email ?? '',
          'contact': user?.phone ?? '',
        },
        'theme': {'color': '#10B981'},
        // Surface UPI as the first option, then keep every other enabled
        // method below it. (UPI must also be enabled on the Razorpay account:
        // Dashboard → Account & Settings → Payment Methods → UPI.)
        'config': {
          'display': {
            'blocks': {
              'upi': {
                'name': 'Pay using UPI',
                'instruments': [
                  {'method': 'upi'},
                ],
              },
            },
            'sequence': ['block.upi'],
            'preferences': {'show_default_blocks': true},
          },
        },
      });
      setState(() => _status = _PayStatus.checkout);
    } catch (e) {
      setState(() {
        _status = _PayStatus.failed;
        _error = 'Could not open the payment sheet.';
      });
    }
  }

  Future<void> _onPaymentSuccess(PaymentSuccessResponse response) async {
    setState(() => _status = _PayStatus.verifying);
    final result = await ref.read(paymentServiceProvider).verifyPayment(
          orderId: response.orderId ?? '',
          paymentId: response.paymentId ?? '',
          signature: response.signature ?? '',
        );
    if (!mounted) return;

    if (result.success) {
      ref.invalidate(enrollmentProvider(widget.courseId));
      ref.invalidate(userEnrollmentsStreamProvider);
      setState(() => _status = _PayStatus.success);
      await Future<void>.delayed(const Duration(milliseconds: 1600));
      if (mounted) context.go('/courses/${widget.courseId}');
    } else {
      setState(() {
        _status = _PayStatus.failed;
        _error = result.failure?.message;
      });
    }
  }

  void _onPaymentError(PaymentFailureResponse response) {
    if (!mounted) return;
    setState(() {
      _status = _PayStatus.failed;
      _error = response.message ?? 'Payment was cancelled or failed.';
    });
  }

  void _onExternalWallet(ExternalWalletResponse response) {
    // Razorpay hands the payment off to an external wallet app; the result
    // still comes back through the success/error handlers.
  }

  @override
  Widget build(BuildContext context) {
    final courseAsync = ref.watch(courseDetailProvider(widget.courseId));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Checkout'),
        backgroundColor: AppColors.background,
        elevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
      ),
      body: courseAsync.when(
        loading: () => const AppLoading(),
        error: (e, _) => AppError(message: e.toString()),
        data: (course) {
          if (course == null) {
            return const AppError(message: 'Course not found');
          }
          final busy = _status == _PayStatus.creatingOrder ||
              _status == _PayStatus.checkout ||
              _status == _PayStatus.verifying;

          final fmt = NumberFormat.decimalPattern();
          final payable = (course.effectivePrice ?? course.price ?? 0).round();
          final original = (course.price ?? 0).round();
          final discount = course.hasActiveOffer ? original - payable : 0;

          return SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      _CourseHeader(
                        title: course.title,
                        thumbnailUrl: course.thumbnailUrl,
                        level: course.level.name,
                      ),
                      const SizedBox(height: 24),
                      Text('Order summary',
                          style: AppTextStyles.titleMedium),
                      const SizedBox(height: 12),
                      _row('Course price', '₹${fmt.format(original)}'),
                      if (discount > 0) ...[
                        const SizedBox(height: 8),
                        _row(
                          '${course.offerPercentOff}% offer discount',
                          '– ₹${fmt.format(discount)}',
                          valueColor: AppColors.primary,
                        ),
                      ],
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Divider(),
                      ),
                      _row(
                        'You pay',
                        '₹${fmt.format(payable)}',
                        bold: true,
                      ),
                      const SizedBox(height: 20),
                      if (_status == _PayStatus.success)
                        _StatusBanner(
                          icon: Icons.check_circle_rounded,
                          color: AppColors.primary,
                          text: 'Payment successful! Opening your course…',
                        )
                      else if (_status == _PayStatus.verifying)
                        _StatusBanner(
                          icon: Icons.hourglass_bottom_rounded,
                          color: AppColors.info,
                          text: 'Confirming your payment…',
                        )
                      else if (_status == _PayStatus.failed && _error != null)
                        _StatusBanner(
                          icon: Icons.error_outline_rounded,
                          color: AppColors.error,
                          text: _error!,
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_status != _PayStatus.success) ...[
                        RefundPolicyCheckbox(
                          value: _agreedRefund,
                          onChanged: (v) => setState(() => _agreedRefund = v),
                        ),
                        const SizedBox(height: 12),
                      ],
                      AppButton(
                        label: _status == _PayStatus.success
                            ? 'Paid'
                            : 'Pay ₹${fmt.format(payable)} securely',
                        isLoading: busy,
                        onPressed: (busy ||
                                _status == _PayStatus.success ||
                                !_agreedRefund)
                            ? null
                            : _startPayment,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _row(String label, String value,
      {bool bold = false, Color? valueColor}) {
    final style = bold
        ? AppTextStyles.titleMedium.copyWith(fontWeight: FontWeight.w800)
        : AppTextStyles.bodyMedium;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: style.copyWith(color: AppColors.textSecondary)),
        Text(value, style: style.copyWith(color: valueColor)),
      ],
    );
  }
}

class _CourseHeader extends StatelessWidget {
  const _CourseHeader({
    required this.title,
    required this.thumbnailUrl,
    required this.level,
  });

  final String title;
  final String? thumbnailUrl;
  final String level;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Builder(builder: (context) {
            final url = resolveCourseImageUrl(thumbnailUrl);
            return Container(
              width: 64,
              height: 64,
              color: AppColors.surfaceVariant,
              child: url != null
                  ? Image.network(url, fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const Icon(
                          Icons.play_circle_outline_rounded,
                          color: AppColors.primary))
                  : const Icon(Icons.play_circle_outline_rounded,
                      color: AppColors.primary),
            );
          }),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(level.toUpperCase(),
                  style: AppTextStyles.labelSmall
                      .copyWith(color: AppColors.primary)),
              const SizedBox(height: 2),
              Text(title,
                  style: AppTextStyles.titleMedium,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner(
      {required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text,
                style: AppTextStyles.bodySmall.copyWith(color: color)),
          ),
        ],
      ),
    );
  }
}
